// The ring of a download: the share of a collection worked out in one place
// (`DownloadState.collectionProgress`), and drawn on its cover and in the
// button of its page.

import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/shared/widgets/detail/detail_actions.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/cover_card.dart';
import 'package:flumael/shared/widgets/library/download_ring.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_music_service.dart';
import '../library/library_harness.dart';

const _album = MediaEntity(id: 'al', name: 'Blue', type: MediaItemType.album);
const _tracks = [
  MediaEntity(id: 'a', name: 'A', type: MediaItemType.song),
  MediaEntity(id: 'b', name: 'B', type: MediaItemType.song),
];
const _ms = Duration(milliseconds: 1);

class _Downloads extends FakeDownloads {
  void set({
    Map<String, double> progress = const {},
    Map<String, Set<String>> batches = const {},
    Set<String> here = const {},
  }) => state = DownloadState(
    progress: progress,
    batches: batches,
    fullyDownloadedIds: here,
  );

  /// The album on its way, its first track at [a].
  void album(double a, {Set<String> here = const {}}) => set(
    progress: {'a': a, 'b': 0},
    batches: {
      'al': {'a', 'b'},
    },
    here: here,
  );
}

void main() {
  group('the share of a collection', () {
    DownloadState state(Map<String, double> progress, Set<String> here) =>
        DownloadState(
          progress: progress,
          batches: {
            'al': {'a', 'b', 'c', 'd'},
          },
          fullyDownloadedIds: here,
        );

    test('counts its tracks, and the one on the wire by its own share', () {
      expect(
        state({'b': 0.5, 'c': 0, 'd': 0}, {'a'}).collectionProgress('al'),
        (done: 1, total: 4, percent: 37),
      );
      expect(state({'b': -1}, {'a'}).percentOf('al'), 25);
      expect(state(const {}, const {}).percentOf('al'), 0);
      expect(state(const {}, const {}).percentOf('other'), isNull);
    });

    test('of one song is its own', () {
      final s = state({'x': 0.42, 'y': -1}, const {});
      expect(s.percentOf('x'), 42);
      expect(s.percentOf('y'), -1);
    });
  });

  late _Downloads downloads;

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    bool reduced = false,
  }) async {
    downloads = _Downloads();
    await pumpLibrary(
      tester,
      Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
          child: Center(child: child),
        ),
      ),
      downloads: downloads,
      overrides: [
        ownMusicServiceProvider.overrideWithValue(FakeMusicService()),
      ],
    );
  }

  final ring = find.byType(CircularProgressIndicator);
  double? value(WidgetTester tester) =>
      tester.widget<CircularProgressIndicator>(ring).value;
  double shown(WidgetTester tester) => tester
      .widget<FadeTransition>(
        find.ancestor(of: ring, matching: find.byType(FadeTransition)).first,
      )
      .opacity
      .value;

  const cover = SizedBox.square(
    dimension: 160,
    child: CoverDownload(id: 'al', shape: ControlShape.rounded(20)),
  );
  const button = DetailDownloadButton(collection: _album, tracks: _tracks);

  for (final (name, child) in [('cover', cover), ('button', button)]) {
    group('on the $name', () {
      testWidgets('it waits empty and still, and a step glides', (
        tester,
      ) async {
        await pump(tester, child);
        expect(ring, findsNothing);
        downloads.album(0);
        await tester.pump();
        await tester.pump();
        expect(value(tester), 0);
        expect(tester.widget<CircularProgressIndicator>(ring).strokeWidth, 3);
        await tester.pump(_ms * 300);
        expect(value(tester), 0);

        downloads.album(0.8);
        await tester.pump();
        await tester.pump(_ms * 60);
        final halfway = value(tester)!;
        expect(halfway, inExclusiveRange(0, 0.4));
        // Another step on the way goes on from there.
        downloads.album(1);
        await tester.pump();
        expect(value(tester), closeTo(halfway, 0.001));
        await tester.pump(FlumaelMotion.state);
        expect(value(tester), 0.5);
      });

      testWidgets('at the end it closes and fades', (tester) async {
        await pump(tester, child);
        downloads.album(0.5, here: {'b'});
        await tester.pump();
        await tester.pump();
        expect(value(tester), 0.75);
        downloads.set(here: {'a', 'b'});
        await tester.pump();
        await tester.pump(_ms * 100);
        expect(value(tester), greaterThan(0.95));
        expect(shown(tester), inExclusiveRange(0, 1));
        await tester.pump(FlumaelMotion.micro + _ms * 20);
        await tester.pump();
        expect(ring, findsNothing);
      });

      testWidgets('stopped, it fades where it is', (tester) async {
        await pump(tester, child);
        downloads.album(0.2);
        await tester.pump();
        await tester.pump();
        downloads.album(0.8);
        await tester.pump();
        await tester.pump(_ms * 60);
        final here = value(tester)!;
        downloads.set();
        await tester.pump();
        await tester.pump(_ms * 75);
        expect(value(tester), closeTo(here, 0.001));
        expect(shown(tester), inExclusiveRange(0, 1));

        // Started again before it is gone.
        downloads.album(0);
        await tester.pump();
        await tester.pump(FlumaelMotion.state);
        expect(shown(tester), 1);
        expect(value(tester), 0);

        downloads.set();
        await tester.pump();
        await tester.pump(FlumaelMotion.micro + _ms * 20);
        await tester.pump();
        expect(ring, findsNothing);
      });

      testWidgets('with reduced motion a step is there at once', (
        tester,
      ) async {
        await pump(tester, child, reduced: true);
        downloads.album(0);
        await tester.pump();
        await tester.pump();
        downloads.album(0.8);
        await tester.pump();
        await tester.pump();
        expect(value(tester), 0.4);
        downloads.set(here: {'a', 'b'});
        await tester.pump();
        await tester.pump();
        expect(value(tester), 1);
        await tester.pump(FlumaelMotion.micro + _ms * 20);
        await tester.pump();
        expect(ring, findsNothing);
      });
    });
  }

  testWidgets("the button's ring is concentric, round its glyph", (
    tester,
  ) async {
    await pump(tester, button);
    expect(find.byIcon(AppIcons.download), findsOneWidget);
    downloads.album(0.5);
    await tester.pump();
    await tester.pump(_ms * 300);
    expect(find.byIcon(AppIcons.stop), findsOneWidget);
    final box = tester.getRect(find.byType(DetailIconButton));
    expect(box.size, const Size.square(56));
    expect(tester.getRect(ring), box.deflate(4));
    expect(
      tester.getCenter(find.byIcon(AppIcons.stop)),
      within(distance: 0.01, from: box.center),
    );

    downloads.set(here: {'a', 'b'});
    await tester.pump();
    await tester.pump(_ms * 75);
    // The two glyphs cross over while the ring goes.
    expect(find.byIcon(AppIcons.stop), findsOneWidget);
    expect(find.byIcon(AppIcons.download_done), findsOneWidget);
    expect(ring, findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byIcon(AppIcons.stop), findsNothing);
    expect(ring, findsNothing);
  });

  testWidgets('a press goes through the ring', (tester) async {
    await pump(tester, button);
    downloads.album(0.5);
    await tester.pump();
    await tester.pump();
    final hit = tester.hitTestOnBinding(tester.getCenter(ring));
    final inside = tester.renderObject(find.byIcon(AppIcons.stop));
    expect(hit.path.map((e) => e.target), contains(inside));
  });

  testWidgets("one song's own download fills its cover", (tester) async {
    await pump(
      tester,
      const SizedBox.square(
        dimension: 160,
        child: CoverDownload(id: 'a', shape: ControlShape.rounded(20)),
      ),
    );
    downloads.set(progress: {'a': -1});
    await tester.pump();
    await tester.pump();
    expect(value(tester), isNull);
    downloads.set(progress: {'a': 0.6});
    await tester.pump();
    await tester.pump(FlumaelMotion.state);
    expect(value(tester), closeTo(0.6, 0.001));
    downloads.set(here: {'a'});
    await tester.pump();
    await tester.pump(FlumaelMotion.micro - _ms);
    expect(value(tester), greaterThan(0.99));
    await tester.pumpAndSettle();
    expect(ring, findsNothing);
  });

  testWidgets('a step of another download rebuilds nothing', (tester) async {
    await pump(tester, cover);
    downloads.album(0.5);
    await tester.pump();
    await tester.pump(FlumaelMotion.state);
    var builds = 0;
    debugOnRebuildDirtyWidget = (e, _) {
      if (e.widget is DownloadRing) builds++;
    };
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    downloads.set(
      progress: {'a': 0.501, 'b': 0, 'z': 0.7},
      batches: {
        'al': {'a', 'b'},
      },
    );
    await tester.pump();
    debugOnRebuildDirtyWidget = null;
    expect(builds, 0);
  });
}
