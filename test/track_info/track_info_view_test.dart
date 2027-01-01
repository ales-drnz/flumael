// The track Info page: the server by its name, the file, what happens to its
// sound, and what it promises about layout (nothing moves while the server's
// details and the engine's stats arrive, the two parts stand side by side only
// when the view, not the window, has room, values never break inside "96 kHz")
// and how it reads to a screen reader.

import 'dart:async';

import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/track_details.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/providers/player_view_requests.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/utils/playback_labels.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/shared/widgets/track_info/track_info_view.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/real_fonts.dart';
import '../settings/server_fakes.dart';

final l10n = lookupAppLocalizations(const Locale('en'));

const _short = MediaEntity(
  id: 's1',
  name: 'Grow Up',
  type: MediaItemType.song,
  artist: 'Paramore',
  artistId: 'ar1',
  album: 'Paramore',
  albumId: 'al1',
);

const _long = MediaEntity(
  id: 's2',
  name: 'The Dead Flag Blues',
  type: MediaItemType.song,
  artist: 'Godspeed You! Black Emperor feat. Thee Silver Mt. Zion',
  artistId: 'ar2',
  album: 'Lift Your Skinny Fists Like Antennas to Heaven (Remastered)',
  albumId: 'al2',
);

TrackDetails _details([MediaEntity track = _short]) => TrackDetails(
  container: 'flac',
  codec: 'flac',
  bitrate: 2304000,
  sampleRate: 96000,
  bitDepth: 24,
  channels: 2,
  fileSize: 64000000,
  artist: track.artist,
  albumArtist: 'Paramore',
  album: track.album,
  genre: 'Alternative',
  year: 2013,
  releaseDate: '2013-04-05',
  composer: 'Hayley Williams, Taylor York',
  trackNumber: 3,
  discNumber: 1,
);

/// Stats with nothing converted: what the output row says fits one line.
const _plainStats = {
  'codec': 'flac',
  'container': 'flac',
  'bitrate': '2304000',
  'format': 's32',
  'outFormat': 's32',
  'samplerate': '96000',
  'outSamplerate': '96000',
  'channels': '2',
  'outChannels': '2',
};

class _Playback implements PlaybackService {
  @override
  Future<void> updateSettings(Map<String, dynamic> extras) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Music implements MusicService {
  final Completer<TrackDetails> details;
  _Music(this.details);
  @override
  Future<TrackDetails> fetchTrackDetails(String id) => details.future;
  @override
  ServiceCapabilities get capabilities => const ServiceCapabilities();
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Downloads extends DownloadService {
  @override
  DownloadState build() => DownloadState(progress: {});
  @override
  Map<String, dynamic>? getDownloadInfo(String itemId) => null;
}

/// The engine's stats, set by the test.
class _Stats extends EngineStats {
  final Map<String, String> initial;
  _Stats(this.initial);
  @override
  Map<String, String> build() => initial;
  void set(Map<String, String> stats) => state = stats;
}

class _Harness {
  final Completer<TrackDetails> details;
  final ProviderContainer container;
  _Harness(this.details, this.container);

  void setStats(Map<String, String> stats) =>
      (container.read(engineStatsProvider.notifier) as _Stats).set(stats);
}

Future<_Harness> _pump(
  WidgetTester tester, {
  double width = 390,
  double height = 2400,
  double textScale = 1,
  MediaEntity? track = _short,
  bool playing = true,
  bool sheet = false,
  Map<String, String> stats = _plainStats,
  Map<String, Object> prefs = const {},
  double? boxWidth,
  bool completeDetails = true,
  MusicServer? server,
  Locale? locale,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  final details = Completer<TrackDetails>();
  if (completeDetails) details.complete(_details(track ?? _short));
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(sp),
      musicServiceControllerProvider.overrideWith(() => FakeServers([?server])),
      playbackServiceProvider.overrideWithValue(_Playback()),
      musicServiceProvider.overrideWithValue(_Music(details)),
      catalogueServiceProvider.overrideWithValue(_Music(details)),
      ownMusicServiceProvider.overrideWithValue(_Music(details)),
      downloadServiceProvider.overrideWith(_Downloads.new),
      currentServerIdProvider.overrideWithValue(server?.id),
      ownServerIdProvider.overrideWithValue(null),
      currentTrackProvider.overrideWith(
        (ref) => Stream.value(
          playing && track != null
              ? PlayableTrack(
                  track: track,
                  mediaId: 'm',
                  playSessionId: 'p',
                  playbackSource: 'Streaming',
                )
              : null,
        ),
      ),
      engineStatsProvider.overrideWith(() => _Stats(stats)),
    ],
  );
  addTearDown(container.dispose);
  Widget page = sheet
      ? Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () => showTrackInfo(context, track!),
              child: const Text('OPEN'),
            ),
          ),
        )
      : const TrackInfoView.player();
  if (boxWidth != null) {
    page = Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: boxWidth, child: page),
    );
  }
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: page),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  if (sheet) {
    await tester.tap(find.text('OPEN'));
    await tester.pumpAndSettle();
  }
  return _Harness(details, container);
}

/// The words every playing page shows.
List<String> get _labels => [
  l10n.trackInfoFileGroup,
  l10n.trackInfoServer,
  l10n.trackInfoFormat,
  l10n.trackInfoResolution,
  l10n.trackInfoBitrate,
  l10n.trackInfoPlaybackGroup,
  l10n.trackInfoEffects,
  l10n.trackInfoOutput,
  l10n.trackInfoTrackSection,
  l10n.trackInfoChannels,
  l10n.trackInfoSize,
  l10n.commonComposer,
  l10n.commonGenre,
  l10n.trackInfoReleased,
  l10n.trackInfoPosition,
];

/// Where each stands, and how tall it is (its box gives way to the value
/// beside it, which moves nothing).
Map<String, (Offset, double)> _places(WidgetTester tester) => {
  for (final label in _labels) label: _place(tester, label),
};

(Offset, double) _place(WidgetTester tester, String text) {
  final rect = tester.getRect(find.text(text));
  return (rect.topLeft, rect.height);
}

Rect _title(WidgetTester tester, String title) =>
    tester.getRect(find.text(title));

void main() {
  setUpAll(loadRealFonts);

  group('nothing moves while the page fills in', () {
    for (final width in [390.0, 1280.0]) {
      testWidgets('the server details landing, at $width', (tester) async {
        final h = await _pump(tester, width: width, completeDetails: false);
        // Every row is there while the details are on their way.
        final before = _places(tester);
        expect(find.text('FLAC'), findsNothing);
        h.details.complete(_details());
        await tester.pump();
        await tester.pump();
        expect(find.text('FLAC'), findsWidgets);
        final after = _places(tester);
        for (final k in before.keys) {
          expect(after[k], before[k], reason: '$k moved at $width');
        }
      });

      testWidgets('the engine stats landing, at $width', (tester) async {
        final h = await _pump(tester, width: width, stats: const {});
        final before = _places(tester);
        expect(find.text(l10n.trackInfoVerdictBitPerfect), findsNothing);
        h.setStats(_plainStats);
        await tester.pump();
        expect(find.text(l10n.trackInfoVerdictBitPerfect), findsOneWidget);
        final after = _places(tester);
        for (final k in before.keys) {
          expect(after[k], before[k], reason: '$k moved at $width');
        }
      });
    }
  });

  group('columns', () {
    testWidgets('side by side at 900, aligned at the top', (tester) async {
      await _pump(tester, width: 900);
      final road = _title(tester, l10n.trackInfoFileGroup);
      final song = _title(tester, l10n.trackInfoTrackSection);
      expect(song.top, road.top);
      expect(song.left, greaterThan(road.left));
      // What happens to the song is under it: two columns, as wide.
      final heard = _title(tester, l10n.trackInfoPlaybackGroup);
      expect(heard.left, song.left);
      expect(heard.top, greaterThan(song.bottom));
      final widths = {
        for (final e in find.byType(RowGroup).evaluate()) e.size!.width.round(),
      };
      expect(widths, hasLength(1));
    });

    testWidgets('stacked on a phone', (tester) async {
      await _pump(tester);
      final road = _title(tester, l10n.trackInfoFileGroup);
      final song = _title(tester, l10n.trackInfoTrackSection);
      expect(song.left, road.left);
      expect(song.top, greaterThan(road.bottom));
    });

    testWidgets('measured on the view, not the window', (tester) async {
      // A 1280 window, a 600 pt view: they stack.
      await _pump(tester, width: 1280, boxWidth: 600);
      expect(
        _title(tester, l10n.trackInfoTrackSection).top,
        greaterThan(_title(tester, l10n.trackInfoFileGroup).bottom),
      );
    });
  });

  group('the sound', () {
    testWidgets('names the server', (tester) async {
      await _pump(
        tester,
        server: const MusicServer(
          id: 'attic',
          name: 'Attic',
          url: 'http://plex.lan:32400',
          type: 'plex',
        ),
      );
      expect(
        tester.getCenter(find.text('Attic')).dy,
        closeTo(tester.getCenter(find.text(l10n.trackInfoServer)).dy, 1),
      );
    });

    testWidgets('says one bitrate, the file\'s', (tester) async {
      await _pump(tester, stats: {..._plainStats, 'bitrate': '1999000'});
      expect(find.textContaining('bps'), findsOneWidget);
      expect(find.textContaining('2.3'), findsOneWidget);
    });

    testWidgets('of a song that does not play it says the file alone', (
      tester,
    ) async {
      await _pump(tester, playing: false, sheet: true);
      expect(find.text(l10n.trackInfoWhereStreaming), findsOneWidget);
      expect(find.text('FLAC'), findsOneWidget);
      expect(find.text(l10n.trackInfoEffects), findsNothing);
      expect(find.text(l10n.trackInfoOutput), findsNothing);
    });

    testWidgets('the player\'s page is about the song asked for', (
      tester,
    ) async {
      addTearDown(() => infoTrack.value = null);
      await _pump(tester);
      expect(find.text(_long.name), findsNothing);
      infoTrack.value = const InfoTrack(_long);
      await tester.pumpAndSettle();
      expect(find.text(_long.name), findsOneWidget);
      expect(find.text(l10n.trackInfoEffects), findsNothing);
      infoTrack.value = null;
      await tester.pumpAndSettle();
      expect(find.text(_long.name), findsNothing);
    });
  });

  testWidgets('a value breaks between its parts, never inside one', (
    tester,
  ) async {
    await _pump(tester);
    // Non-breaking inside "24 bit" and "96 kHz".
    expect(find.text('24 bit, 96 kHz'), findsOneWidget);
    // The localized position and date too: "track / 3" would break at 2×.
    expect(find.text('Disc\u00A01, track\u00A03'), findsOneWidget);
    expect(find.text('April\u00A05,\u00A02013'), findsOneWidget);
  });

  testWidgets('labels wrap between words at large text', (tester) async {
    await _pump(tester, textScale: 2);
    // "Size" is short enough for one line at any scale: a one-word label
    // is as tall as it — one line, not two halves of a word.
    final line = tester.getSize(find.text(l10n.trackInfoSize)).height;
    for (final label in [l10n.trackInfoChannels, l10n.commonComposer]) {
      expect(
        tester.getSize(find.text(label)).height,
        line,
        reason: '$label broke inside a word',
      );
    }
  });

  testWidgets('the effects are all named, none cut, at 2× on a phone', (
    tester,
  ) async {
    await _pump(
      tester,
      textScale: 2,
      prefs: const {
        'playback_eq_enabled': true,
        'playback_rate': 1.25,
        'playback_loudnorm_enabled': true,
        'playback_extrastereo_enabled': true,
      },
    );
    final value = find.textContaining(l10n.trackInfoEffectSpeed);
    expect(value, findsOneWidget);
    expect(
      tester.widget<Text>(value).data!.split(', '),
      hasLength(greaterThanOrEqualTo(4)),
    );
    expect(
      tester.renderObject<RenderParagraph>(value).didExceedMaxLines,
      isFalse,
    );
  });

  group('the output row', () {
    testWidgets('a conversion: "A to B", its explanation at the heading', (
      tester,
    ) async {
      await _pump(tester, stats: {..._plainStats, 'outSamplerate': '48000'});
      expect(find.textContaining(l10n.trackInfoVerdictOutput), findsOneWidget);
      // In words: the font has no arrow.
      expect(find.textContaining('96\u00A0kHz to 48\u00A0kHz'), findsOneWidget);
      final help = find.byTooltip(l10n.trackInfoAboutConversions);
      expect(help, findsOneWidget);
      final heading = _title(tester, l10n.trackInfoPlaybackGroup);
      expect(tester.getCenter(help).dy, closeTo(heading.center.dy, 1));
    });

    testWidgets('it is explained on the song itself, in the figures of who '
        'reads', (tester) async {
      await _pump(
        tester,
        stats: {..._plainStats, 'outSamplerate': '44100'},
        locale: const Locale('it'),
      );
      final it = lookupAppLocalizations(const Locale('it'));
      await tester.tap(find.byTooltip(it.trackInfoAboutConversions));
      await tester.pumpAndSettle();
      final sheet = find.byType(FlumaelSheetBody);
      Finder inSheet(String text) =>
          find.descendant(of: sheet, matching: find.text(text));
      expect(inSheet('96 kHz'), findsOneWidget);
      expect(inSheet('44,1 kHz'), findsOneWidget);
      expect(inSheet(it.trackInfoVerdictOutput), findsOneWidget);
      expect(inSheet(it.conversionOutputWhy), findsOneWidget);
      expect(find.textContaining('44.1'), findsNothing);
      expect(
        find.descendant(of: sheet, matching: find.textContaining('?')),
        findsNothing,
      );
    });

    testWidgets('it says what the device refused', (tester) async {
      await _pump(
        tester,
        stats: {..._plainStats, 'outSamplerate': '48000'},
        prefs: const {'playback_audio_output_samplerate': 'hz192000'},
      );
      await tester.tap(find.byTooltip(l10n.trackInfoAboutConversions));
      await tester.pumpAndSettle();
      expect(find.textContaining('192'), findsWidgets);
      expect(
        find.descendant(
          of: find.byType(FlumaelSheetBody),
          matching: find.textContaining('is not supported'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('nothing converted: no explanation', (tester) async {
      await _pump(tester);
      expect(find.byTooltip(l10n.trackInfoAboutConversions), findsNothing);
    });

    testWidgets('a refused forced rate says what was asked for', (
      tester,
    ) async {
      await _pump(
        tester,
        stats: {..._plainStats, 'outSamplerate': '48000'},
        prefs: const {'playback_audio_output_samplerate': 'hz192000'},
      );
      expect(
        find.textContaining(l10n.trackInfoVerdictUnsupported),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          l10n.trackInfoReasonUnsupported('192\u00A0kHz', '48\u00A0kHz'),
        ),
        findsOneWidget,
      );
    });
  });

  group('semantics', () {
    testWidgets('a row a setting decides can be pressed', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester);
      final node = tester.getSemantics(
        find.bySemanticsLabel(
          '${l10n.trackInfoEffects}\n${l10n.trackInfoNoEffects}',
        ),
      );
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      handle.dispose();
    });

    testWidgets('a row is read as its label and value together', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester);
      expect(
        find.bySemanticsLabel('${l10n.trackInfoChannels}\nStereo'),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('nothing playing reads as one sentence', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, playing: false);
      expect(find.bySemanticsLabel(l10n.trackInfoNothingPlaying), findsOne);
      // The rows are drawn, but not read one by one.
      expect(find.text(l10n.trackInfoSize), findsOneWidget);
      expect(find.bySemanticsLabel(l10n.trackInfoSize), findsNothing);
      handle.dispose();
    });
  });

  group('as a sheet', () {
    for (final scale in [1.0, 2.0]) {
      testWidgets('names the track, and says the file alone (×$scale)', (
        tester,
      ) async {
        await _pump(
          tester,
          track: _long,
          playing: false,
          sheet: true,
          textScale: scale,
        );
        final title = tester.getRect(find.text(_long.name));
        final artist = tester.getRect(find.text(_long.artist!));
        final album = tester.getRect(find.text(_long.album!));
        expect(artist.top, greaterThanOrEqualTo(title.bottom));
        expect(album.top, greaterThanOrEqualTo(artist.bottom));
        expect(find.text(l10n.trackInfoPlaybackGroup), findsNothing);
        expect(find.text(l10n.trackInfoFileGroup), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  test('output formats read as bits, not mpv names', () {
    expect(sampleFormatLabel(l10n, 'floatp'), '32-bit float');
    expect(sampleFormatLabel(l10n, 'FLOAT'), '32-bit float');
    expect(sampleFormatLabel(l10n, 's16'), '16-bit');
    expect(sampleFormatLabel(l10n, 's32p'), '32-bit');
    expect(sampleFormatLabel(l10n, 'weird'), 'WEIRD');
  });
}
