// A section nobody sees sits out what moves the panes, and is right in the
// first frame it is back.

import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/navigation/widgets/animated_branch_container.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Section extends StatefulWidget {
  const _Section({super.key});

  @override
  State<_Section> createState() => _SectionState();
}

class _SectionState extends State<_Section> {
  int builds = 0;
  int layouts = 0;
  late Size window;
  late Size room;

  @override
  Widget build(BuildContext context) {
    builds++;
    window = MediaQuery.sizeOf(context);
    return LayoutBuilder(
      builder: (context, c) {
        layouts++;
        room = c.biggest;
        return const SizedBox.expand();
      },
    );
  }
}

void main() {
  testWidgets('a hidden section keeps its size until it is back', (
    tester,
  ) async {
    final keys = [for (var i = 0; i < 2; i++) GlobalKey<_SectionState>()];
    final sections = [for (final key in keys) _Section(key: key)];
    late StateSetter change;
    var at = 0;
    var size = const Size(600, 500);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: StatefulBuilder(
            builder: (context, setState) {
              change = setState;
              return SizedBox.fromSize(
                size: size,
                child: MediaQuery(
                  data: MediaQueryData(size: size),
                  child: AnimatedBranchContainer(
                    currentIndex: at,
                    children: sections,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final shown = keys[0].currentState!;
    final hidden = keys[1].currentState!;
    final (builds, layouts) = (hidden.builds, hidden.layouts);

    for (final width in [580.0, 560.0, 540.0]) {
      change(() => size = Size(width, 500));
      await tester.pump();
      expect((shown.window, shown.room), (size, size));
    }
    expect((hidden.builds, hidden.layouts), (builds, layouts));

    // It starts to fade in as large as the window is now.
    change(() => at = 1);
    await tester.pump();
    expect(keys[1].currentState, same(hidden));
    expect((hidden.window, hidden.room), (size, size));

    // The one that goes follows the window until it is out of sight.
    change(() => size = const Size(520, 500));
    await tester.pump(const Duration(milliseconds: 16));
    expect((shown.window, shown.room), (size, size));
    await tester.pumpAndSettle();
    final gone = shown.builds;
    change(() => size = const Size(500, 500));
    await tester.pump();
    expect(shown.builds, gone);
    expect((hidden.window, hidden.room), (size, size));
  });

  for (final sidebar in [false, true]) {
    testWidgets('a section comes from its side, or only fades beside a '
        'sidebar, sidebar $sidebar', (tester) async {
      final all = GlobalKey();
      const size = Size(300, 100);
      late StateSetter change;
      var at = 0;
      Widget section(String name) => Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.only(left: 100),
          child: ColoredBox(
            key: ValueKey(name),
            color: Colors.black,
            child: const SizedBox.square(dimension: 50),
          ),
        ),
      );
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: RepaintBoundary(
              key: all,
              child: SizedBox.fromSize(
                size: size,
                child: ColoredBox(
                  color: Colors.white,
                  child: PageOpener(
                    open: (_) {},
                    sidebar: sidebar,
                    child: StatefulBuilder(
                      builder: (context, setState) {
                        change = setState;
                        return AnimatedBranchContainer(
                          currentIndex: at,
                          children: [section('home'), section('library')],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      /// Where the square is drawn.
      Future<int> left() async {
        final box =
            all.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final data = await tester.runAsync(() async {
          final image = await box.toImage();
          final data = await image.toByteData();
          image.dispose();
          return data;
        });
        for (var x = 0; x < 300; x++) {
          if (data!.getUint8((50 * 300 + x) * 4) < 250) return x;
        }
        return -1;
      }

      expect(await left(), 100);
      change(() => at = 1);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      final on = await left();
      // It is laid out where it will stand.
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('library'))).dx,
        tester.getTopLeft(find.byKey(all)).dx + 100,
      );
      expect(find.byKey(const ValueKey('home')), findsNothing);
      expect(on, sidebar ? 100 : inExclusiveRange(100, 124));
      await tester.pumpAndSettle();
      expect(await left(), 100);

      change(() => at = 0);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(await left(), sidebar ? 100 : inExclusiveRange(76, 100));
      await tester.pumpAndSettle();
      expect(await left(), 100);
      expect(tester.hasRunningAnimations, isFalse);
    });
  }
}
