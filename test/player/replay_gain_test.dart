// Volume normalisation for streams that lost their tags.
//
// A transcode usually drops the file's ReplayGain tags, which leaves mpv
// nothing to normalise by. Plex and Jellyfin measure loudness themselves; their
// gain is mpv's `replaygain-fallback`, which mpv applies only to a file without
// tags of its own.

import 'dart:convert';

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:dart_plex/dart_plex.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/servers/jellyfin/jellyfin_mapper.dart';
import 'package:flumael/infrastructure/servers/plex/plex_mapper.dart';
import 'package:flumael/player/audio/core/mpv_player.dart';
import 'package:flumael/player/audio/core/replay_gain_plan.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/models/playback_enums.dart';
import 'package:flumael/player/models/playback_prefs.dart';
import 'package:flumael/player/models/playback_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpv_audio_kit/mpv_audio_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A full Plex track (`/library/metadata/{id}`): its audio stream carries
/// the server's loudness analysis.
const _plexTrack = '''
{"ratingKey":"101","type":"track","title":"One","parentRatingKey":"10",
 "grandparentRatingKey":"1","parentTitle":"Album","grandparentTitle":"Artist",
 "Media":[{"id":1,"audioCodec":"flac","Part":[{"id":2,"key":"/library/parts/2/file.flac",
   "Stream":[{"id":3,"streamType":2,"codec":"flac","selected":true,
     "gain":-7.48,"albumGain":-7.66,"peak":0.988,"albumPeak":1.0,
     "loudness":-10.52,"lra":5.1}]}]}]}''';

/// Plex sent the loudness, not the gain.
const _plexLoudnessOnly = '''
{"ratingKey":"102","type":"track","title":"Two",
 "Media":[{"id":1,"Part":[{"id":2,"key":"/library/parts/2/file.mp3",
   "Stream":[{"id":3,"streamType":2,"codec":"mp3","loudness":-12.0}]}]}]}''';

const _jellyfinTrack = '''
{"Id":"j1","Name":"One","Type":"Audio","AlbumId":"ja",
 "NormalizationGain":-6.2,"AlbumNormalizationGain":-5.9}''';

ReplayGainSettings _plan(
  ReplayGainMode mode, {
  ReplayGainContext context = ReplayGainContext.none,
  double preamp = 0,
  double fallback = 0,
  bool clip = true,
}) => effectiveReplayGain(
  mode: mode,
  preamp: preamp,
  fallback: fallback,
  clip: clip,
  context: context,
);

PlayableTrack _entry(String id, {String? album, double? gain}) => PlayableTrack(
  track: MediaEntity(
    id: id,
    name: id,
    type: MediaItemType.song,
    albumId: album,
    trackGain: gain,
  ),
  mediaId: 'mpv-$id',
  playSessionId: 's',
  playbackSource: 'Streaming',
);

/// Records the ReplayGain settings mpv is given.
class _Player implements Player {
  final replayGains = <ReplayGainSettings>[];

  @override
  PlayerState get state => const PlayerState();

  @override
  Future<void> setReplayGain(ReplayGainSettings settings) async =>
      replayGains.add(settings);

  @override
  dynamic noSuchMethod(Invocation i) => Future<void>.value();
}

void main() {
  group('the mappers read the server loudness', () {
    test('Plex: gains and peaks from the full item\'s audio stream', () {
      final e = PlexMapper.fromMetadata(
        PlexMetadata.fromJson(jsonDecode(_plexTrack) as Map<String, Object?>),
      );
      expect(e.trackGain, -7.48);
      expect(e.albumGain, -7.66);
      expect(e.trackPeak, 0.988);
      expect(e.albumPeak, 1.0);
    });

    test('Plex: a loudness without its gain is measured to -18 LUFS', () {
      final e = PlexMapper.fromMetadata(
        PlexMetadata.fromJson(
          jsonDecode(_plexLoudnessOnly) as Map<String, Object?>,
        ),
      );
      expect(e.trackGain, -6.0);
      expect(e.albumGain, isNull);
    });

    test('Jellyfin: NormalizationGain and AlbumNormalizationGain', () {
      final e = JellyfinMapper.fromItem(
        JellyfinItem.fromJson(
          jsonDecode(_jellyfinTrack) as Map<String, Object?>,
        ),
      );
      expect(e.trackGain, -6.2);
      expect(e.albumGain, -5.9);
      expect(e.trackPeak, isNull);
    });

    test('the gains survive the queue\'s JSON (persisted queue)', () {
      const e = MediaEntity(
        id: 'x',
        name: 'x',
        type: MediaItemType.song,
        trackGain: -3.5,
        albumGain: -4,
        trackPeak: 0.9,
        albumPeak: 0.95,
      );
      expect(
        MediaEntity.fromJson(
          jsonDecode(jsonEncode(e.toJson())) as Map<String, dynamic>,
        ),
        e,
      );
    });
  });

  group('effectiveReplayGain', () {
    const gains = ReplayGainContext(
      trackGain: -7.5,
      albumGain: -6,
      trackPeak: 0.9,
      albumPeak: 0.95,
    );

    test('off: mode no, and no fallback (mpv applies it when off)', () {
      final rg = _plan(ReplayGainMode.none, context: gains, fallback: 3);
      expect(rg.mode, ReplayGain.no);
      expect(rg.fallback, 0);
    });

    test('track: the server\'s track gain, plus the preamp', () {
      final rg = _plan(ReplayGainMode.track, context: gains, preamp: 2);
      expect(rg.mode, ReplayGain.track);
      expect(rg.fallback, closeTo(-5.5, 1e-9));
      expect(rg.preamp, 2);
    });

    test('album: the album gain, else the track\'s', () {
      expect(_plan(ReplayGainMode.album, context: gains).fallback, -6);
      expect(
        _plan(ReplayGainMode.album, context: gains).mode,
        ReplayGain.album,
      );
      expect(
        _plan(
          ReplayGainMode.album,
          context: const ReplayGainContext(trackGain: -7.5),
        ).fallback,
        -7.5,
      );
      expect(
        _plan(
          ReplayGainMode.track,
          context: const ReplayGainContext(albumGain: -6),
        ).fallback,
        -6,
      );
    });

    test('auto: album gain in order, track gain otherwise', () {
      final inOrder = _plan(
        ReplayGainMode.auto,
        context: const ReplayGainContext(
          trackGain: -7.5,
          albumGain: -6,
          albumInOrder: true,
        ),
      );
      expect(inOrder.mode, ReplayGain.album);
      expect(inOrder.fallback, -6);
      final shuffled = _plan(ReplayGainMode.auto, context: gains);
      expect(shuffled.mode, ReplayGain.track);
      expect(shuffled.fallback, -7.5);
    });

    test('without clipping, the gain stays under the peak', () {
      const loud = ReplayGainContext(trackGain: 6, trackPeak: 0.9);
      // -20·log10(0.9) ≈ 0.915 dB of headroom.
      expect(
        _plan(ReplayGainMode.track, context: loud, clip: false).fallback,
        closeTo(0.915, 1e-3),
      );
      expect(_plan(ReplayGainMode.track, context: loud).fallback, 6);
    });

    test('no server gain: the user\'s own fallback', () {
      final rg = _plan(ReplayGainMode.track, fallback: -2);
      expect(rg.mode, ReplayGain.track);
      expect(rg.fallback, -2);
    });
  });

  group('ReplayGainContext.of', () {
    final queue = [
      _entry('a1', album: 'A'),
      _entry('a2', album: 'A', gain: -4),
      _entry('b1', album: 'B'),
    ];

    test('an album heard in order', () {
      final c = ReplayGainContext.of(queue[1], queue, index: 1, shuffle: false);
      expect(c.albumInOrder, isTrue);
      expect(c.trackGain, -4);
    });

    test('shuffled, or among other albums, is not', () {
      expect(
        ReplayGainContext.of(
          queue[1],
          queue,
          index: 1,
          shuffle: true,
        ).albumInOrder,
        isFalse,
      );
      expect(
        ReplayGainContext.of(
          queue[2],
          queue,
          index: 2,
          shuffle: false,
        ).albumInOrder,
        isFalse,
      );
    });

    test('a song queued twice is where it plays', () {
      final twice = [
        _entry('a1', album: 'A'),
        _entry('b1', album: 'B'),
        _entry('a1', album: 'A'),
        _entry('a2', album: 'A'),
      ];
      bool inOrder(int at) => ReplayGainContext.of(
        twice[at],
        twice,
        index: at,
        shuffle: false,
      ).albumInOrder;
      expect(inOrder(0), isFalse);
      expect(inOrder(2), isTrue);
    });
  });

  group('the engine', () {
    Future<(MpvPlayer, _Player, PlaybackSettings)> engine(
      ReplayGainMode mode,
    ) async {
      SharedPreferences.setMockInitialValues({
        PlaybackPrefs.replaygain: mode.name,
      });
      final settings = loadPlaybackSettings(
        await SharedPreferences.getInstance(),
      );
      final player = _Player();
      final mpv = MpvPlayer.withPlayer(player);
      await mpv.updateSettings(engineSettingsOf(settings));
      return (mpv, player, settings);
    }

    const track = ReplayGainContext(trackGain: -7.5, albumGain: -6);
    const inOrder = ReplayGainContext(
      trackGain: -7.5,
      albumGain: -6,
      albumInOrder: true,
    );

    for (final (mode, context, mpvMode, fallback) in [
      (ReplayGainMode.none, track, ReplayGain.no, 0.0),
      (ReplayGainMode.track, track, ReplayGain.track, -7.5),
      (ReplayGainMode.album, track, ReplayGain.album, -6.0),
      (ReplayGainMode.auto, track, ReplayGain.track, -7.5),
      (ReplayGainMode.auto, inOrder, ReplayGain.album, -6.0),
    ]) {
      test('${mode.name}${context.albumInOrder ? ' in order' : ''}: '
          '${mpvMode.mpvValue}, fallback $fallback dB', () async {
        final (mpv, player, _) = await engine(mode);
        player.replayGains.clear();
        await mpv.setReplayGainContext(context);
        if (mode == ReplayGainMode.none) {
          // Off writes nothing new: the gain does not apply.
          expect(player.replayGains, isEmpty);
        } else {
          expect(player.replayGains.single.mode, mpvMode);
          expect(player.replayGains.single.fallback, fallback);
        }
      });
    }

    test('an unchanged track writes nothing; a new gain writes once', () async {
      final (mpv, player, settings) = await engine(ReplayGainMode.track);
      await mpv.setReplayGainContext(track);
      player.replayGains.clear();

      await mpv.setReplayGainContext(track);
      await mpv.updateSettings(engineSettingsOf(settings));
      expect(player.replayGains, isEmpty);

      await mpv.setReplayGainContext(const ReplayGainContext(trackGain: -3));
      expect(player.replayGains.single.fallback, -3);

      // A settings change is worked out with the track playing.
      player.replayGains.clear();
      await mpv.updateSettings(
        engineSettingsOf(settings.copyWith(replaygainPreamp: 2)),
      );
      expect(player.replayGains.single.fallback, -1);
    });
  });
}
