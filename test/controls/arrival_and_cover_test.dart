import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/detail/detail_page.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/flumael/panel_arrival.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/flumael/section_tabs.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/room/own_library_scope.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final (where, up) in [
    (Alignment.topLeft, false),
    (Alignment.bottomRight, true),
  ]) {
    testWidgets('a menu opened at $where grows out of the pointer', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Align(
              alignment: where,
              child: MenuDrop(
                menuBuilder: (_) => [
                  for (var i = 0; i < 8; i++)
                    AppMenuItem(label: 'Item $i', onPressed: () {}),
                ],
                builder: (_, toggle) => GestureDetector(
                  onTap: toggle,
                  child: const SizedBox.square(
                    dimension: 48,
                    child: ColoredBox(color: Colors.black),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final at = tester.getCenter(find.byType(MenuDrop));
      await tester.tapAt(at);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      final arrival = find.byType(PanelArrival);
      final panel = tester.getRect(arrival);
      expect(panel.bottom <= at.dy, up);
      final still =
          tester
                  .widget<Transform>(
                    find
                        .descendant(
                          of: arrival,
                          matching: find.byType(Transform),
                        )
                        .first,
                  )
                  .alignment!
              as Alignment;
      expect(still.y, up ? 1 : -1);
      final x = panel.left + (still.x + 1) / 2 * panel.width;
      expect(x, closeTo(at.dx.clamp(panel.left, panel.right), 1));
      await tester.pumpAndSettle();
    });
  }

  for (final title in ['LP1', 'The long winter that never ends (Deluxe)']) {
    testWidgets('"$title": the cover is as far from the pane as from the '
        'sheet under it, and so is the list in that', (tester) async {
      tester.view.physicalSize = const Size(700, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      const cover = ValueKey('cover');
      const list = ValueKey('list');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: MaterialApp(
            theme: AppTheme.light,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: OwnLibraryScope(
              child: PageBar(
                builder: (_) => const SizedBox(),
                bare: true,
                child: DetailPage(
                  artwork: const ColoredBox(key: cover, color: Colors.black),
                  title: title,
                  meta: '2019, 18 songs',
                  actions: const [
                    SizedBox(width: 150, height: 56),
                    SizedBox.square(dimension: 56),
                    SizedBox.square(dimension: 56),
                  ],
                  slivers: const [
                    PageSliver(child: SizedBox(key: list, height: 50)),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final art = tester.getRect(find.byKey(cover));
      final rows = tester.getRect(find.byKey(list));
      expect(art.width, art.height);
      expect(art.top, closeTo(art.left, 0.5));
      // The colour's room under the cover, then the sheet's over the list.
      expect(rows.left, art.left);
      expect(rows.top - art.bottom, closeTo(2 * art.left, 0.5));
    });
  }

  testWidgets('a name in a narrow room is smaller, never broken', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: SizedBox(
            width: 200,
            child: TitleText(
              'Marta Ferrante',
              role: TitleRole.page,
              maxLines: 2,
              wholeWords: true,
            ),
          ),
        ),
      ),
    );
    final text = tester.renderObject<RenderParagraph>(find.byType(RichText));
    expect(text.didExceedMaxLines, isFalse);
    for (final (from, to) in [(0, 5), (6, 14)]) {
      final boxes = text.getBoxesForSelection(
        TextSelection(baseOffset: from, extentOffset: to),
      );
      expect(boxes.map((b) => b.top).toSet(), hasLength(1));
    }
  });

  testWidgets('the sections of the settings are written in one size', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(700, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const names = ['Home', 'Riproduzione', 'Archiviazione', 'Server'];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SectionTabs(
            labels: names,
            selected: 1,
            onSelected: (_) {},
            icons: const [
              AppIcons.home,
              AppIcons.graphic_eq,
              AppIcons.download,
              AppIcons.dns,
            ],
          ),
        ),
      ),
    );
    final heights = {
      for (final n in names) tester.getRect(find.text(n)).height,
    };
    expect(heights, hasLength(1));
  });

  testWidgets('the row of a picture is lit as far out at both ends', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: HoverRow(
            onTap: () {},
            minHeight: 60,
            picture: 44,
            child: const Text('Row'),
          ),
        ),
      ),
    );
    final outset = tester.widget<Pressable>(find.byType(Pressable)).outset;
    expect(outset, const EdgeInsets.symmetric(horizontal: 8));
  });
}
