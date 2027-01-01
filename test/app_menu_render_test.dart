import 'dart:io';

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu_region.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The pictures are drawn on Linux, as CI does: another system smooths the edges
/// of a letter its own way.
final bool _notHere = !Platform.isLinux;

/// The two menus, opened for real: a tap on a menu button, a
/// right-click on a row — and the whole screen shot. The panel stands apart
/// by its tone ([FlumaelTokens.raised]) and the one shadow of what floats;
/// these pin that it reaches the screen whole through its `MenuAnchor`
/// overlay (`clipBehavior: Clip.none`), in its tone, in both themes.
///
///     flutter test test/app_menu_render_test.dart --update-goldens
void main() {
  Future<void> pump(
    WidgetTester tester,
    Brightness brightness,
    Widget home,
  ) async {
    tester.view.physicalSize = const Size(640, 460);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        key: ValueKey(brightness),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        debugShowCheckedModeBanner: false,
        theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
        home: home,
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final brightness in Brightness.values) {
    final name = brightness == Brightness.dark ? 'dark' : 'light';

    testWidgets('a button\'s menu renders whole ($name)', skip: _notHere, (
      tester,
    ) async {
      await pump(tester, brightness, const _ButtonScene());
      await tester.tap(find.byType(MenuButton));
      await tester.pumpAndSettle();

      // Sanity: the menu is genuinely open, so a green golden cannot mean
      // "nothing rendered".
      expect(find.text('Sort by title'), findsOneWidget);

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/menu_button_$name.png'),
      );
    });

    testWidgets('right-click menu renders whole ($name)', skip: _notHere, (
      tester,
    ) async {
      await pump(tester, brightness, const _ContextScene());

      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('row-1'))),
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await gesture.up();
      await tester.pumpAndSettle();

      expect(find.text('Play next'), findsOneWidget);

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/menu_context_$name.png'),
      );
    });
  }
}

List<Widget> _items(BuildContext context) => [
  const AppMenuLabel('Playback'),
  AppMenuItem(icon: AppIcons.play_arrow, label: 'Play next', onPressed: () {}),
  AppMenuItem(
    icon: AppIcons.queue_music,
    label: 'Add to queue',
    selected: true,
    onPressed: () {},
  ),
  const AppMenuDivider(),
  AppMenuItem(
    icon: AppIcons.delete,
    label: 'Remove from playlist',
    isDestructive: true,
    onPressed: () {},
  ),
];

/// Stand-in for what a menu actually opens over in this app: rows of content,
/// not a flat page: the panel has to stand apart from a busy list by its tone
/// alone.
class _Rows extends StatelessWidget {
  const _Rows();

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return Column(
      children: [
        for (int i = 0; i < 9; i++)
          Container(
            height: 44,
            color: i.isEven ? t.soft : t.ground,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            alignment: Alignment.centerLeft,
            child: Row(
              children: [
                Container(width: 28, height: 28, color: t.softStrong),
                const SizedBox(width: 12),
                Text('Track ${i + 1}'),
              ],
            ),
          ),
      ],
    );
  }
}

class _ButtonScene extends StatelessWidget {
  const _ButtonScene();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: _Rows()),
          // The production widget, not a hand-built `MenuAnchor`: its own
          // `clipBehavior` is the thing under test, so a local copy here
          // would keep passing while the app's was cut.
          Positioned(
            right: 16,
            top: 16,
            child: MenuButton(
              icon: AppIcons.more_horiz,
              menuBuilder: (context) => [
                const AppMenuLabel('Sort'),
                AppMenuItem(
                  icon: AppIcons.sort_by_alpha,
                  label: 'Sort by title',
                  selected: true,
                  onPressed: () {},
                ),
                AppMenuItem(
                  icon: AppIcons.schedule,
                  label: 'Recently added',
                  onPressed: () {},
                ),
                const AppMenuDivider(),
                AppMenuItem(
                  icon: AppIcons.grid_view,
                  label: 'Grid view',
                  onPressed: () {},
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ContextScene extends StatelessWidget {
  const _ContextScene();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          for (int i = 0; i < 6; i++)
            AppMenuRegion(
              contextMenuBuilder: (context) => _items(context),
              child: Container(
                key: ValueKey('row-$i'),
                height: 52,
                color: i.isEven
                    ? FlumaelTokens.of(context).soft
                    : FlumaelTokens.of(context).ground,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                alignment: Alignment.centerLeft,
                child: Text(
                  'Track ${i + 1}',
                  style: TextStyle(color: FlumaelTokens.of(context).ink),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
