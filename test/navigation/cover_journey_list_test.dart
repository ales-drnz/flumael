// The cover of a page goes back to the item it is of, wherever its list has
// put it meanwhile: never onto another one, and never with a jump.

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

MediaEntity _item(int i) =>
    MediaEntity(id: 'al$i', name: 'Album $i', type: MediaItemType.album);

final _start = [for (var i = 0; i < 20; i++) _item(i)];
final _opened = _start[2];
final _ref = _opened.toArtworkRef('s');

final _list = ValueNotifier<List<MediaEntity>>(_start);

List<MediaEntity> get _first => [_opened, ..._without];
List<MediaEntity> get _last => [..._without, _opened];
List<MediaEntity> get _without => [
  for (final e in _start)
    if (e != _opened) e,
];

class _Shelf extends StatelessWidget {
  const _Shelf({required this.keyed});

  final bool keyed;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Align(
      alignment: const Alignment(0, 0.6),
      child: SizedBox(
        height: 110,
        child: ValueListenableBuilder(
          valueListenable: _list,
          builder: (context, list, _) => ListView.builder(
            scrollDirection: Axis.horizontal,
            itemExtent: 120,
            itemCount: list.length,
            itemBuilder: (context, i) => GestureDetector(
              key: keyed ? ValueKey(list[i].id) : null,
              onTap: () => openPage(
                context,
                const _Page(),
                from: coverOf(context, list[i]),
              ),
              child: Align(
                child: CommonImage(
                  artwork: list[i].toArtworkRef('s'),
                  placeholderIcon: Icons.album,
                  width: 100,
                  height: 100,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _Page extends StatelessWidget {
  const _Page();

  @override
  Widget build(BuildContext context) => DetailPage(
    artwork: DetailCover(_opened),
    title: _opened.name,
    actions: const [SizedBox.square(dimension: 48)],
    slivers: const [SliverToBoxAdapter(child: SizedBox(height: 3000))],
  );
}

final _nav = GlobalKey<NavigatorState>();

Future<void> _pump(WidgetTester tester, {required bool keyed}) async {
  _list.value = _start;
  await pumpLibrary(
    tester,
    PageOpener(
      open: (page) =>
          _nav.currentState!.push(FlumaelPageRoute<void>.page(page)),
      openFrom: (page, from) => _nav.currentState!.push(
        FlumaelPageRoute<void>.page(page, from: from),
      ),
      child: Navigator(
        key: _nav,
        onGenerateRoute: (_) =>
            FlumaelPageRoute<void>.page(_Shelf(keyed: keyed)),
      ),
    ),
    size: const Size(400, 800),
    overrides: [artworkPathProvider.overrideWith((ref, artwork) async => null)],
  );
}

Finder _covers() => find.descendant(
  of: find.byType(_Shelf, skipOffstage: false),
  matching: find.byType(CommonImage, skipOffstage: false),
  skipOffstage: false,
);

/// Where the list has the opened one; null when it is not there.
Rect? _place(WidgetTester tester) {
  for (final e in _covers().evaluate()) {
    if ((e.widget as CommonImage).artwork == _ref) {
      return (e.findRenderObject()! as RenderCoverSource).place;
    }
  }
  return null;
}

/// The covers of the list that are not seen in their places.
Set<Object?> _away(WidgetTester tester) => {
  for (final e in _covers().evaluate())
    if ((e.findRenderObject()! as RenderCoverSource).hidden)
      (e.widget as CommonImage).artwork,
};

/// The travelling cover as it was painted.
({Rect rect, double opacity})? _drawn(WidgetTester tester) {
  final found = find.byWidgetPredicate(
    (w) => w.runtimeType.toString() == '_Travel',
  );
  if (found.evaluate().isEmpty) return null;
  final layers = tester
      .renderObject(found)
      .debugLayer!
      .depthFirstIterateChildren();
  final clip = layers.whereType<ClipRRectLayer>().firstOrNull;
  if (clip == null) return null;
  return (
    rect: clip.clipRRect!.outerRect,
    opacity: (layers.whereType<OpacityLayer>().firstOrNull?.alpha ?? 255) / 255,
  );
}

CoverJourney _journey(WidgetTester tester) => tester
    .widget<TravellingCover>(find.byType(TravellingCover, skipOffstage: false))
    .journey;

/// Follows the cover until the page is gone, frame by frame; answers where it
/// was last seen and how much of it.
Future<({Rect rect, double opacity})?> _follow(
  WidgetTester tester, {
  void Function(double progress)? at,
}) async {
  ({Rect rect, double opacity})? last;
  while (find.byType(_Page).evaluate().isNotEmpty) {
    final now = _drawn(tester);
    if (now != null) {
      if (last != null) {
        expect(
          (now.rect.center - last.rect.center).distance,
          lessThan(95),
          reason: 'it never jumps',
        );
        expect(now.opacity, lessThanOrEqualTo(last.opacity + 0.01));
      }
      last = now;
      expect(
        _away(tester).difference({_ref}),
        isEmpty,
        reason: 'no other cover gives way to it',
      );
      if (_place(tester) != null && now.opacity == 1) {
        expect(_away(tester), {_ref}, reason: 'it is never seen twice');
      }
      at?.call(_journey(tester).progress.value);
    }
    await tester.pump(_frame);
  }
  return last;
}

Future<void> _open(WidgetTester tester) async {
  await tester.tap(_covers().at(2));
  await tester.pumpAndSettle();
}

Future<void> _close(WidgetTester tester) async {
  _nav.currentState!.pop();
  await tester.pump();
  await tester.pump(_frame);
}

void main() {
  for (final keyed in [true, false]) {
    group(keyed ? 'rows that move' : 'rows that change what they hold', () {
      testWidgets('moved while the page was open', (tester) async {
        await _pump(tester, keyed: keyed);
        await _open(tester);
        _list.value = _first;
        await tester.pump();
        await _close(tester);
        final last = await _follow(tester);
        await tester.pumpAndSettle();
        expect(last, isNotNull, reason: 'it goes back with its cover');
        expect(
          (last!.rect.center - _place(tester)!.center).distance,
          lessThan(12),
        );
        expect(_away(tester), isEmpty);
      });

      testWidgets('moved while it goes back', (tester) async {
        await _pump(tester, keyed: keyed);
        await _open(tester);
        await _close(tester);
        final last = await _follow(
          tester,
          at: (v) {
            if (v < 0.6) _list.value = _first;
          },
        );
        await tester.pumpAndSettle();
        expect(
          (last!.rect.center - _place(tester)!.center).distance,
          lessThan(12),
        );
        expect(last.opacity, 1);
        expect(_away(tester), isEmpty);
      });

      testWidgets('moved as the page opens', (tester) async {
        await _pump(tester, keyed: keyed);
        await tester.tap(_covers().at(2));
        await tester.pump();
        await tester.pump(_frame);
        ({Rect rect, double opacity})? last;
        while (_journey(tester).progress.value < 1) {
          final now = _drawn(tester)!;
          if (last != null) {
            expect((now.rect.center - last.rect.center).distance, lessThan(95));
          }
          expect(now.opacity, 1);
          expect(_away(tester).difference({_ref}), isEmpty);
          last = now;
          if (_journey(tester).progress.value > 0.3) _list.value = _first;
          await tester.pump(_frame);
        }
        expect(
          (last!.rect.center - tester.getRect(find.byType(CoverLanding)).center)
              .distance,
          lessThan(12),
        );
        await tester.pumpAndSettle();
        expect(_away(tester), isEmpty);
      });

      for (final (name, list) in [
        ('out of the list', () => _without),
        ('out of sight', () => _last),
      ]) {
        testWidgets('$name while the page was open: the page goes alone', (
          tester,
        ) async {
          await _pump(tester, keyed: keyed);
          await _open(tester);
          _list.value = list();
          await tester.pump();
          await _close(tester);
          await tester.pump(FlumaelPageMotion.popDuration * 0.5);
          expect(_journey(tester).flying, isFalse);
          expect(_away(tester), isEmpty);
          await tester.pump(FlumaelPageMotion.popDuration * 0.6);
          await tester.pump(_frame);
          expect(find.byType(_Page), findsNothing);
        });

        testWidgets('$name while it goes back: it fades on its way', (
          tester,
        ) async {
          await _pump(tester, keyed: keyed);
          await _open(tester);
          await _close(tester);
          final last = await _follow(
            tester,
            at: (v) {
              if (v < 0.6) _list.value = list();
            },
          );
          expect(last!.opacity, lessThan(0.15));
          await tester.pumpAndSettle();
          expect(_away(tester), isEmpty);
        });
      }
    });
  }
}
