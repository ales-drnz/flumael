// A page opened from a cover: the cover goes to its place in the header and
// back, and wherever it cannot the page comes and goes by itself.

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_path_provider.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/navigation/transitions/flumael_page_route.dart';
import 'package:flumael/shared/widgets/detail/cover_journey.dart';
import 'package:flumael/shared/widgets/detail/detail_page.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/image/cover_source.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../library/library_harness.dart';

const _frame = Duration(milliseconds: 16);

const _album = MediaEntity(
  id: 'al1',
  name: 'Luce di marea',
  type: MediaItemType.album,
);
const _other = MediaEntity(id: 'al2', name: 'Altro', type: MediaItemType.album);

/// What stands on the page before: a cover that can turn into another's.
final _shown = ValueNotifier<MediaEntity>(_album);

/// The cover is cut by a frame, with words over it.
bool _framed = false;

class _Shelf extends StatelessWidget {
  const _Shelf();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Align(
      alignment: Alignment.bottomRight,
      child: ValueListenableBuilder(
        valueListenable: _shown,
        builder: (context, album, _) => GestureDetector(
          onTap: () =>
              openPage(context, const _Page(), from: coverOf(context, _album)),
          child: _framed
              ? _framedCover(album)
              : SizedBox.square(
                  dimension: 160,
                  child: CommonImage(
                    artwork: album.toArtworkRef('s'),
                    placeholderIcon: Icons.album,
                    width: 160,
                    height: 160,
                  ),
                ),
        ),
      ),
    ),
  );
}

Widget _framedCover(MediaEntity album) => CoverFrame(
  alignment: Alignment.topCenter,
  corner: 28,
  child: SizedBox(
    width: 200,
    height: 100,
    child: Stack(
      fit: StackFit.expand,
      children: [
        FittedBox(
          fit: BoxFit.cover,
          clipBehavior: Clip.hardEdge,
          alignment: Alignment.topCenter,
          child: CommonImage(
            artwork: album.toArtworkRef('s'),
            placeholderIcon: Icons.album,
            width: 200,
            height: 200,
          ),
        ),
        const IgnorePointer(child: CoverOver(child: Text('Mix'))),
      ],
    ),
  ),
);

class _Page extends StatelessWidget {
  const _Page();

  @override
  Widget build(BuildContext context) => const DetailPage(
    artwork: DetailCover(_album),
    title: 'Luce di marea',
    actions: [SizedBox.square(dimension: 48)],
    slivers: [
      SliverToBoxAdapter(child: SizedBox(key: Key('sheet'), height: 3000)),
    ],
  );
}

final _nav = GlobalKey<NavigatorState>();

Future<void> _pump(WidgetTester tester, {bool reduce = false}) async {
  _shown.value = _album;
  await pumpLibrary(
    tester,
    Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
        child: PageOpener(
          open: (page) =>
              _nav.currentState!.push(FlumaelPageRoute<void>.page(page)),
          openFrom: (page, from) => _nav.currentState!.push(
            FlumaelPageRoute<void>.page(page, from: from),
          ),
          child: Navigator(
            key: _nav,
            onGenerateRoute: (_) => FlumaelPageRoute<void>.page(const _Shelf()),
          ),
        ),
      ),
    ),
    size: const Size(400, 800),
    overrides: [artworkPathProvider.overrideWith((ref, artwork) async => null)],
  );
}

CoverJourney _journey(WidgetTester tester) => tester
    .widget<TravellingCover>(find.byType(TravellingCover, skipOffstage: false))
    .journey;

RenderCoverSource _landing(WidgetTester tester) =>
    tester.renderObject(find.byType(CoverLanding));

RenderCoverSource _source(WidgetTester tester) => tester.renderObject(
  find.descendant(
    of: find.byType(_Shelf, skipOffstage: false),
    matching: find.byType(CommonImage, skipOffstage: false),
    skipOffstage: false,
  ),
);

double _sheet(WidgetTester tester) =>
    tester.getTopLeft(find.byKey(const Key('sheet'))).dy;

/// The page itself, which fades and rises only where no cover carries it.
double _opacity(WidgetTester tester) => tester
    .widget<Opacity>(
      find
          .ancestor(of: find.byType(_Page), matching: find.byType(Opacity))
          .first,
    )
    .opacity;

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.byType(CommonImage));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the cover goes to its place, and the sheet rises', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byType(CommonImage));
    await tester.pump();
    await tester.pump(_frame);

    final journey = _journey(tester);
    var last = double.infinity;
    var seen = 0;
    while (journey.progress.value < 1) {
      // One cover alone is painted, and the page does not fade.
      expect(journey.flying, isTrue);
      expect(_landing(tester).hidden, isTrue);
      expect(_source(tester).hidden, isTrue);
      expect(_opacity(tester), 1);
      final sheet = _sheet(tester);
      expect(sheet, lessThanOrEqualTo(last), reason: 'rises, never sinks');
      last = sheet;
      seen++;
      await tester.pump(_frame);
    }
    expect(
      seen * _frame.inMilliseconds,
      closeTo(CoverJourney.openDuration.inMilliseconds, 32),
    );
    await tester.pump();
    expect(_landing(tester).hidden, isFalse);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('one cut by a frame goes with it, and gives the frame back', (
    tester,
  ) async {
    _framed = true;
    addTearDown(() => _framed = false);
    await _pump(tester);
    final frame = tester.renderObject<RenderCoverFrame>(
      find.byType(CoverFrame),
    );
    final place = frame.place!;
    expect(place.size, const Size(200, 100));
    await tester.tap(find.byType(CoverFrame));
    await tester.pump();
    await tester.pump(_frame);
    final journey = _journey(tester);
    expect(frame.hidden, isTrue);

    /// The cover as it is drawn: how it is cut, and what is over it.
    ({Size cut, double scale, double? over}) drawn() {
      final travel = tester.renderObject(
        find.descendant(
          of: find.byType(TravellingCover),
          matching: find.byWidgetPredicate(
            (w) => w.runtimeType.toString() == '_Travel',
          ),
        ),
      );
      final layer = travel.debugLayer!;
      final all = layer.depthFirstIterateChildren();
      final transform = all.whereType<TransformLayer>().first.transform!;
      final over = all.whereType<OpacityLayer>().where(
        (o) => o.depthFirstIterateChildren().contains(frame.over),
      );
      // Never pulled out of shape.
      expect(transform.entry(0, 0), transform.entry(1, 1));
      return (
        cut: all.whereType<ClipRRectLayer>().first.clipRRect!.outerRect.size,
        scale: transform.entry(0, 0),
        over: over.isEmpty ? null : over.first.alpha! / 255,
      );
    }

    var lastOver = 1.0;
    while (journey.progress.value < 1) {
      final now = drawn();
      final v = journey.progress.value;
      // It fills the frame all the way.
      expect(now.scale * 200, closeTo(now.cut.longestSide, 0.01));
      expect(now.over ?? 0, lessThanOrEqualTo(lastOver));
      expect(now.over == null, v >= 0.4);
      lastOver = now.over ?? 0;
      await tester.pump(_frame);
    }
    await tester.pumpAndSettle();
    _nav.currentState!.pop();
    await tester.pump();
    await tester.pump(_frame);
    expect(journey.flying, isTrue);
    expect(frame.hidden, isTrue);
    await tester.pumpAndSettle();
    expect(frame.hidden, isFalse);
    expect(frame.over!.attached, isTrue, reason: 'its words are back');
    expect(tester.takeException(), isNull);
  });

  testWidgets('it goes back to where it was pressed', (tester) async {
    await _pump(tester);
    await _open(tester);
    final journey = _journey(tester);
    _nav.currentState!.pop();
    await tester.pump();
    await tester.pump(_frame);
    var last = _sheet(tester);
    while (journey.progress.value > 0) {
      expect(journey.flying, isTrue);
      expect(_source(tester).hidden, isTrue);
      expect(_sheet(tester), greaterThanOrEqualTo(last));
      last = _sheet(tester);
      await tester.pump(_frame);
    }
    await tester.pumpAndSettle();
    expect(find.byType(_Page), findsNothing);
    expect(_source(tester).hidden, isFalse);
  });

  testWidgets('called back on its way it turns round, with no jump', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byType(CommonImage));
    await tester.pump();
    for (var i = 0; i < 8; i++) {
      await tester.pump(_frame);
    }
    final journey = _journey(tester);
    var last = journey.progress.value;
    expect(last, inExclusiveRange(0, 1));
    _nav.currentState!.pop();
    await tester.pump();
    while (find.byType(_Page).evaluate().isNotEmpty) {
      expect(journey.progress.value, lessThanOrEqualTo(last + 1e-9));
      expect(last - journey.progress.value, lessThan(0.25));
      last = journey.progress.value;
      await tester.pump(_frame);
    }
    expect(_source(tester).hidden, isFalse);
  });

  testWidgets('read down, or with another cover there, the page leaves alone', (
    tester,
  ) async {
    Future<void> leaves() async {
      final journey = _journey(tester);
      _nav.currentState!.pop();
      await tester.pump();
      await tester.pump(_frame);
      await tester.pump(FlumaelPageMotion.popDuration * 0.8);
      expect(journey.flying, isFalse);
      expect(_source(tester).hidden, isFalse);
      expect(_opacity(tester), lessThan(1));
      await tester.pumpAndSettle();
      expect(find.byType(_Page), findsNothing);
    }

    await _pump(tester);
    await _open(tester);
    await tester.drag(find.byType(DetailPage), const Offset(0, -900));
    await tester.pumpAndSettle();
    await leaves();

    await _open(tester);
    _shown.value = _other;
    await tester.pump();
    await leaves();
  });

  testWidgets('it follows a finger, and stays if the page does', (
    tester,
  ) async {
    await _pump(tester);
    await _open(tester);
    final journey = _journey(tester);
    final g = await tester.startGesture(const Offset(5, 300));
    await g.moveBy(const Offset(20, 0));
    await tester.pump();
    await g.moveBy(const Offset(80, 0));
    await tester.pump();
    expect(journey.progress.value, closeTo(0.8, 0.02));
    expect(journey.flying, isTrue);
    // Held long enough for the release to have no speed.
    await tester.pump(const Duration(milliseconds: 300));
    await g.moveBy(const Offset(1, 0));
    await tester.pump(const Duration(milliseconds: 300));
    await g.up();
    await tester.pumpAndSettle();
    expect(find.byType(_Page), findsOneWidget);
    expect(_landing(tester).hidden, isFalse);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('under reduce motion nothing travels', (tester) async {
    await _pump(tester, reduce: true);
    await _open(tester);
    expect(find.byType(DetailPage), findsOneWidget);
    expect(find.byType(TravellingCover, skipOffstage: false), findsNothing);
  });
}
