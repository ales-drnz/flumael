// The Info page's reading of a track: the server's file, the transcode,
// what the engine reads, the effects and what leaves for the speakers.

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/providers/playback_settings_provider.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/widgets/track_info/conversion_status.dart';
import 'package:flumael/shared/widgets/track_info/track_info_data.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _song = MediaEntity(
  id: 's1',
  name: 'Grow Up',
  type: MediaItemType.song,
  artist: 'Paramore',
  album: 'Paramore',
);

PlayableTrack _playing({String source = 'Streaming', int? requested}) =>
    PlayableTrack(
      track: _song,
      mediaId: 'm',
      playSessionId: 'p',
      playbackSource: source,
      requestedBitrate: requested,
      requestedCodec: requested == null ? null : 'opus',
    );

class _FakePlaybackService implements PlaybackService {
  @override
  Future<void> updateSettings(Map<String, dynamic> extras) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  late PlaybackSettings defaults;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        playbackServiceProvider.overrideWithValue(_FakePlaybackService()),
      ],
    );
    // Kept alive: the controller pushes its settings to the engine after
    // building, through its ref.
    addTearDown(c.dispose);
    defaults = c.read(playbackSettingsControllerProvider);
  });

  test('values read as people read them', () {
    expect(TrackInfoData.formatBitrate(2300000), '2.3 Mbps');
    expect(TrackInfoData.formatBitrate(320000), '320 kbps');
    expect(TrackInfoData.formatSampleRate(44100), '44.1 kHz');
    expect(TrackInfoData.formatSampleRate(48000), '48 kHz');
    expect(TrackInfoData.formatChannels(6), '5.1');
    expect(TrackInfoData.formatBitrate(0), isNull);
  });

  test('a streamed, transcoded track has a transcode station', () {
    final d = TrackInfoData.from(
      entity: _song,
      playable: _playing(requested: 128000),
      settings: defaults,
      engineStats: const {'codec': 'opus', 'bitrate': '128000'},
    );
    expect(d.playing, isTrue);
    expect(d.sourceKind, TrackSourceKind.streaming);
    expect(d.transcoding, isTrue);
    expect(d.transcodeCodec, 'OPUS');
    expect(d.transcodeBitrate, '128 kbps');
    expect(d.engineCodec, 'OPUS');
  });

  test('an offline track is never transcoded, and is on the device', () {
    final d = TrackInfoData.from(
      entity: _song,
      playable: _playing(source: 'Offline (Cache)', requested: 128000),
      settings: defaults,
      download: const {'codec': 'flac', 'format': 'flac', 'bitrate': 900000},
    );
    expect(d.sourceKind, TrackSourceKind.offline);
    expect(d.transcoding, isFalse);
    expect(d.downloaded, isTrue);
    expect(d.localCodec, 'FLAC');
    expect(d.localContainer, '.flac');
  });

  test('from a menu: the file and the tags, nothing about the engine', () {
    final d = TrackInfoData.from(
      entity: _song,
      settings: defaults.copyWith(eqEnabled: true),
      engineStats: const {'codec': 'mp3'},
    );
    expect(d.playing, isFalse);
    expect(d.engineCodec, isNull);
    expect(d.effects, isEmpty);
    expect(d.tags['artist'], 'Paramore');
  });

  group('output conversions', () {
    test('the engine adapting on its own is "converted"', () {
      final v = TrackInfoData.sampleRateConversion('44100', '48000', defaults);
      expect(v!.converted, isTrue);
      expect(v.output, '48 kHz');
      expect(v.status, ConversionStatus.autoConverted);
    });

    test('a value passing through is plain', () {
      final v = TrackInfoData.sampleRateConversion('44100', '44100', defaults);
      expect(v!.converted, isFalse);
      expect(v.status, ConversionStatus.passthrough);
    });

    test('a forced rate the device refused is a failure', () {
      final forced = defaults.copyWith(
        audioOutputSampleRate: AudioOutputSampleRate.hz96000,
      );
      final v = TrackInfoData.sampleRateConversion('44100', '48000', forced);
      expect(v!.status, ConversionStatus.forcedFailed);
      final ok = TrackInfoData.sampleRateConversion('44100', '96000', forced);
      expect(ok!.status, ConversionStatus.forcedSuccess);
    });

    test('channels', () {
      final v = TrackInfoData.channelsConversion('6', '2');
      expect(v!.source, '5.1');
      expect(v.output, 'Stereo');
    });
  });

  test('the active effects, and only those', () {
    final fx = TrackInfoData.activeEffects(
      defaults.copyWith(eqEnabled: true, playbackSemitones: -3),
    );
    expect(fx.map((e) => e.id), ['eq', 'pitch']);
    expect(fx.last.value, '-3 st');
    expect(TrackInfoData.activeEffects(defaults), isEmpty);
  });

  test('an effect says its figures as the reader writes them', () {
    final s = defaults.copyWith(playbackRate: 1.25);
    String said(String locale) =>
        TrackInfoData.activeEffects(s, locale: locale).single.value;
    expect(said('it'), '1,25×');
    expect(said('en'), '1.25×');
  });

  test('a file of 24 bits is said as 24, though the engine holds it in 32', () {
    ConversionValue said(String into, String out, int? bits) =>
        TrackInfoData.formatConversion(into, out, fileBits: bits)!;
    expect(said('s32', 's32', 24).source, 'S24');
    expect(said('s32', 's32', 24).converted, isFalse);
    expect(said('s32p', 's24', 24).converted, isFalse);
    expect(said('s32', 's16', 24).source, 'S24');
    expect(said('s32', 's16', 24).output, 'S16');
    expect(said('s32', 's16', 32).source, 'S32');
    expect(said('s32', 's16', null).source, 'S32');
  });

  group('the verdict: what happens to the sound, in one word', () {
    const clean = {
      'format': 's16',
      'outFormat': 's16',
      'samplerate': '44100',
      'outSamplerate': '44100',
      'channels': '2',
      'outChannels': '2',
    };
    TrackInfoData read(
      Map<String, String> stats, {
      PlaybackSettings? settings,
      int? requested,
      PlayableTrack? playable,
    }) => TrackInfoData.from(
      entity: _song,
      playable: playable ?? _playing(requested: requested),
      settings: settings ?? defaults,
      engineStats: stats,
    );

    test('nothing said until the engine says what it outputs', () {
      expect(read(const {}).verdict, isNull);
      expect(
        TrackInfoData.from(entity: _song, settings: defaults).verdict,
        isNull,
      );
    });

    test('untouched: bit-perfect', () {
      expect(read(clean).verdict, PlaybackVerdict.bitPerfect);
    });

    test('effects on, nothing converted', () {
      final d = read(clean, settings: defaults.copyWith(eqEnabled: true));
      expect(d.verdict, PlaybackVerdict.effects);
    });

    test('the output adapted on its own', () {
      final d = read({...clean, 'outSamplerate': '48000'});
      expect(d.verdict, PlaybackVerdict.outputConverted);
    });

    test('converted as forced', () {
      final d = read(
        {...clean, 'outSamplerate': '96000'},
        settings: defaults.copyWith(
          audioOutputSampleRate: AudioOutputSampleRate.hz96000,
        ),
      );
      expect(d.verdict, PlaybackVerdict.asSet);
    });

    test('the server converting outranks the output', () {
      final d = read({...clean, 'outSamplerate': '48000'}, requested: 128000);
      expect(d.verdict, PlaybackVerdict.serverConverted);
    });

    test('a refused setting outranks everything, and says what was asked', () {
      final d = read(
        {...clean, 'outSamplerate': '48000'},
        requested: 128000,
        settings: defaults.copyWith(
          audioOutputSampleRate: AudioOutputSampleRate.hz96000,
          eqEnabled: true,
        ),
      );
      expect(d.verdict, PlaybackVerdict.unsupported);
      expect(d.outSampleRate!.requested, '96 kHz');
      expect(d.outSampleRate!.effective, '48 kHz');
    });
  });

  group('why the server converts', () {
    test('the one network whose limit the file exceeds', () {
      expect(
        TrackInfoData.transcodeLimit(
          fileBitrate: 900000,
          wifi: AudioQuality.max,
          mobile: AudioQuality.kb320,
        ),
        (TranscodeNetwork.mobile, AudioQuality.kb320),
      );
      expect(
        TrackInfoData.transcodeLimit(
          fileBitrate: 900000,
          wifi: AudioQuality.kb256,
          mobile: AudioQuality.mb1,
        ),
        (TranscodeNetwork.wifi, AudioQuality.kb256),
      );
    });

    test('both exceeded: no network, the limit only when they agree', () {
      expect(
        TrackInfoData.transcodeLimit(
          fileBitrate: 900000,
          wifi: AudioQuality.kb320,
          mobile: AudioQuality.kb320,
        ),
        (null, AudioQuality.kb320),
      );
      expect(
        TrackInfoData.transcodeLimit(
          fileBitrate: 900000,
          wifi: AudioQuality.kb320,
          mobile: AudioQuality.kb128,
        ),
        (null, null),
      );
    });

    test('carried on the data while transcoding', () {
      final d = TrackInfoData.from(
        entity: _song.copyWith(bitRate: 900000),
        playable: _playing(requested: 128000),
        settings: defaults.copyWith(
          wifiQuality: AudioQuality.max,
          mobileQuality: AudioQuality.kb128,
        ),
      );
      expect(d.transcodeNetwork, TranscodeNetwork.mobile);
      expect(d.transcodeQuality, AudioQuality.kb128);
    });
  });
}
