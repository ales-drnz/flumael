import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu_region.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Where a menu opens, and how it is reached.
///
/// Material keeps a menu inside the screen minus `MediaQuery.padding`, not
/// minus its `reservedPadding`, which only caps the size: near an edge a menu
/// would sit flush against the window. It has the whole window, not only its
/// page: a submenu needs the room. And a context menu opens from the keyboard
/// too.
void main() {
  const screen = Size(600, 700);
  // Tall enough that a menu opened just above it would fit over it.
  const covered = 260.0;

  List<Widget> items(BuildContext context) => [
    const AppMenuLabel('Playback'),
    for (final label in [
      'Play',
      'Play next',
      'Add to queue',
      'Add to playlist',
    ])
      AppMenuItem(label: label, onPressed: () {}),
  ];

  Future<void> pump(WidgetTester tester, Widget body) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        // A section's navigator under a MediaQuery with a bottom padding.
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(padding: const EdgeInsets.only(bottom: covered)),
            child: Navigator(
              onGenerateRoute: (_) => PageRouteBuilder<void>(
                pageBuilder: (_, _, _) => Scaffold(body: body),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// The visible panel: the raised card [AppMenu.buildChildren] builds.
  Rect panelRect(WidgetTester tester) {
    final panel = find.byWidgetPredicate(
      (w) =>
          w is Container &&
          w.decoration is BoxDecoration &&
          (w.decoration! as BoxDecoration).borderRadius ==
              BorderRadius.circular(FlumaelTokens.radiusMenu),
    );
    expect(panel, findsOneWidget);
    return tester.getRect(panel);
  }

  Widget region() => Align(
    alignment: Alignment.bottomRight,
    child: Padding(
      padding: const EdgeInsets.only(bottom: covered),
      child: AppMenuRegion(
        contextMenuBuilder: (context) => items(context),
        child: const SizedBox(
          key: ValueKey('row'),
          width: 600,
          height: 56,
          child: Focus(autofocus: true, child: SizedBox.expand()),
        ),
      ),
    ),
  );

  testWidgets('a context menu near the corner stays 8 pt inside the '
      'window', (tester) async {
    await pump(tester, region());
    final row = tester.getRect(find.byKey(const ValueKey('row')));
    final gesture = await tester.startGesture(
      Offset(row.right - 4, row.bottom - 4),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await gesture.up();
    await tester.pumpAndSettle();

    final rect = panelRect(tester);
    expect(rect.right, lessThanOrEqualTo(screen.width - AppMenu.edgeMargin));
    expect(rect.bottom, lessThanOrEqualTo(screen.height - AppMenu.edgeMargin));
    expect(rect.top, greaterThanOrEqualTo(AppMenu.edgeMargin));
  });

  testWidgets('the ⋯ menu in a corner stays 8 pt inside the window', (
    tester,
  ) async {
    await pump(
      tester,
      Align(
        alignment: Alignment.topRight,
        child: MenuButton(icon: AppIcons.more_horiz, menuBuilder: items),
      ),
    );
    await tester.tap(find.byType(MenuButton));
    await tester.pumpAndSettle();
    final rect = panelRect(tester);
    expect(rect.right, lessThanOrEqualTo(screen.width - AppMenu.edgeMargin));
  });

  group('on a phone', () {
    /// A page with a menu, opened over another one.
    Future<int Function()> openPage(WidgetTester tester) async {
      var under = 0;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Text('First page'),
        ),
      );
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            body: Column(
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: MenuButton(
                    icon: AppIcons.more_horiz,
                    menuBuilder: items,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => under++,
                  child: const Text('Under'),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(MenuButton));
      await tester.pumpAndSettle();
      return () => under;
    }

    testWidgets('it is the same card, inside the window', (tester) async {
      await openPage(tester);
      final rect = panelRect(tester);
      expect(rect.left, greaterThanOrEqualTo(AppMenu.edgeMargin));
      expect(rect.right, lessThanOrEqualTo(390 - AppMenu.edgeMargin));
      expect(rect.width, lessThanOrEqualTo(AppMenu.maxWidth));
    });

    testWidgets('the way back closes it, and then the page', (tester) async {
      await openPage(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Play next'), findsNothing);
      expect(find.byType(MenuButton), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('First page'), findsOneWidget);
    });

    testWidgets('a tap outside only closes it', (tester) async {
      final under = await openPage(tester);
      await tester.tap(find.text('Under'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('Play next'), findsNothing);
      expect(under(), 0);
      await tester.tap(find.text('Under'));
      expect(under(), 1);
    });
  });

  group('a submenu', () {
    /// The first panel and the one beside it, for a right click at [at] in a
    /// page that is only the left [page] of a window [window] wide.
    Future<(Rect, Rect)> open(
      WidgetTester tester, {
      required double window,
      required double page,
      required double at,
    }) async {
      tester.view.physicalSize = Size(window, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: page,
              child: Navigator(
                onGenerateRoute: (_) => PageRouteBuilder<void>(
                  pageBuilder: (_, _, _) => Scaffold(
                    body: AppMenuRegion(
                      contextMenuBuilder: (_) => [
                        AppMenuItem(
                          label: 'First',
                          more: true,
                          onPressed: () {},
                          submenu: (_) =>
                              AppMenuItem(label: 'Second', onPressed: () {}),
                        ),
                      ],
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await mouse.addPointer(location: Offset(at, 200));
      addTearDown(mouse.removePointer);
      await mouse.down(Offset(at, 200));
      await mouse.up();
      await tester.pumpAndSettle();
      await mouse.moveTo(tester.getCenter(find.text('First')));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      Rect panel(String label) => tester.getRect(
        find
            .ancestor(
              of: find.text(label),
              matching: find.byWidgetPredicate(
                (w) =>
                    w is Container &&
                    w.decoration is BoxDecoration &&
                    (w.decoration! as BoxDecoration).borderRadius ==
                        BorderRadius.circular(FlumaelTokens.radiusMenu),
              ),
            )
            .first,
      );
      return (panel('First'), panel('Second'));
    }

    testWidgets('stands beside the menu, even past its page', (tester) async {
      final (first, second) = await open(
        tester,
        window: 1200,
        page: 500,
        at: 200,
      );
      expect(second.left - first.right, FlumaelTokens.segmentGap);
      expect(second.top, first.top);
    });

    testWidgets('on the other side where the window ends', (tester) async {
      final (first, second) = await open(
        tester,
        window: 800,
        page: 800,
        at: 500,
      );
      expect(first.left - second.right, FlumaelTokens.segmentGap);
    });

    /// On a phone: a menu with one submenu, under its button.
    Future<void> openNarrow(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Align(
            alignment: Alignment.topRight,
            child: MenuButton(
              icon: AppIcons.more_horiz,
              menuBuilder: (_) => [
                AppMenuItem(label: 'Play', onPressed: () {}),
                AppMenuItem.choice(
                  icon: AppIcons.speed,
                  label: 'Speed',
                  submenu: (_) => AppMenuItem(label: 'Fast', onPressed: () {}),
                ),
              ],
            ),
          ),
        ),
      );
    }

    /// The row that has the keyboard.
    String? focused() {
      final at = FocusManager.instance.primaryFocus?.context;
      String? label;
      at?.visitAncestorElements((e) {
        if (e.widget case AppMenuItem(label: final l)) label = l;
        return label == null;
      });
      return label;
    }

    testWidgets('has no room beside on a phone: the card turns to it, and back '
        'closes it before the menu', (tester) async {
      await openNarrow(tester);
      await tester.tap(find.byType(MenuButton));
      await tester.pumpAndSettle();
      final before = panelRect(tester);
      await tester.tap(find.text('Speed'));
      await tester.pumpAndSettle();
      expect(find.text('Play'), findsNothing);
      expect(find.text('Fast'), findsOneWidget);
      final after = panelRect(tester);
      expect(after.width, before.width);
      expect(after.topRight, before.topRight);
      // Its words are under those of the way back.
      expect(
        tester.getTopLeft(find.text('Fast')).dx,
        tester.getTopLeft(find.text('Speed')).dx,
      );

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Play'), findsOneWidget);
      await tester.tap(find.text('Speed'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Speed'));
      await tester.pumpAndSettle();
      expect(find.text('Play'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Speed'), findsNothing);
    });

    testWidgets('a choice in it closes the menu', (tester) async {
      await openNarrow(tester);
      await tester.tap(find.byType(MenuButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Speed'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fast'));
      await tester.pumpAndSettle();
      expect(find.text('Fast'), findsNothing);
      expect(find.text('Play'), findsNothing);
    });

    testWidgets('turned to from the keyboard has the focus in it, and gives it '
        'back', (tester) async {
      await openNarrow(tester);
      Focus.of(
        tester.element(
          find.descendant(
            of: find.byType(MenuButton),
            matching: find.byIcon(AppIcons.more_horiz),
          ),
        ),
      ).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(focused(), 'Play');
      for (final back in [
        LogicalKeyboardKey.arrowLeft,
        LogicalKeyboardKey.escape,
      ]) {
        while (focused() != 'Speed') {
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.pump();
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(focused(), 'Fast');
        await tester.sendKeyEvent(back);
        await tester.pumpAndSettle();
        expect(focused(), 'Speed');
        expect(find.text('Play'), findsOneWidget);
      }
    });
  });

  // Every row and card carries a menu: building ~15 items in each of their
  // builds would subscribe all of them to what the menu reads.
  testWidgets('menus are built only while open', (tester) async {
    var built = 0;
    List<Widget> counted(BuildContext context) {
      built++;
      return items(context);
    }

    await pump(
      tester,
      AppMenuRegion(
        contextMenuBuilder: (context) => counted(context),
        child: MenuButton(icon: AppIcons.more_horiz, menuBuilder: counted),
      ),
    );
    expect(built, 0);
    await tester.tap(find.byType(MenuButton));
    await tester.pumpAndSettle();
    expect(built, greaterThan(0));
    await tester.tapAt(const Offset(550, 650));
    await tester.pumpAndSettle();
    expect(find.text('Play next'), findsNothing);
  });

  for (final (name, keys) in [
    ('the Menu key', [LogicalKeyboardKey.contextMenu]),
    ('Shift+F10', [LogicalKeyboardKey.shiftLeft, LogicalKeyboardKey.f10]),
  ]) {
    testWidgets('$name opens the context menu of the focused row', (
      tester,
    ) async {
      await pump(tester, region());
      expect(find.text('Play next'), findsNothing);
      for (final k in keys) {
        await tester.sendKeyDownEvent(k);
      }
      for (final k in keys.reversed) {
        await tester.sendKeyUpEvent(k);
      }
      await tester.pumpAndSettle();
      expect(find.text('Play next'), findsOneWidget);
      // Opened from the keyboard, the focus is on the first row, so ↓ and
      // Enter work at once.
      final focused = FocusManager.instance.primaryFocus?.context;
      expect(
        focused == null
            ? null
            : find.descendant(
                of: find.byWidget(focused.widget),
                matching: find.text('Play'),
              ),
        findsOneWidget,
      );
    });
  }

  testWidgets('screen readers get a "More options" action', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(
      tester,
      AppMenuRegion(
        contextMenuBuilder: (context) => items(context),
        child: Pressable(onTap: () {}, child: const Text('Miraggi')),
      ),
    );
    // On the control's own node: round it, it would be a stop with no words.
    final node = tester.getSemantics(find.text('Miraggi'));
    expect(node.label, 'Miraggi');
    final data = node.getSemanticsData();
    final labels = data.customSemanticsActionIds!
        .map((id) => CustomSemanticsAction.getAction(id)!.label)
        .toList();
    expect(labels, contains('More options'));

    node.owner!.performAction(
      node.id,
      SemanticsAction.customAction,
      data.customSemanticsActionIds!.first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Play next'), findsOneWidget);
    handle.dispose();
  });
}
