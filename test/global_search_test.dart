// The search opens over every page (global_search.dart). These pin the
// parts that decide whether it gets in the user's way: which key presses
// start it, that opening it by typing keeps every character typed, and that
// the page under it is kept, out of reach, and given back as it was.

import 'package:flumael/navigation/widgets/shell_section.dart';
import 'package:flumael/navigation/widgets/sidebar.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/views/search/global_search.dart';
import 'package:flumael/views/search/search_field.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'search_harness.dart';

void main() {
  group('GlobalSearch state', () {
    test('opening with a seed makes it the query', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(globalSearchProvider.notifier).open(seed: 'p');
      final s = c.read(globalSearchProvider);
      expect(s.open, isTrue);
      expect(s.query, 'p');
      expect(s.searching, isTrue);
    });

    test('an empty open shows the field, not results', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(globalSearchProvider.notifier).open();
      expect(c.read(globalSearchProvider).searching, isFalse);
      c.read(globalSearchProvider.notifier).setQuery('   ');
      expect(
        c.read(globalSearchProvider).searching,
        isFalse,
        reason: 'whitespace is not a query: the page stays',
      );
    });

    test('keys typed before the field has focus are kept, in order', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(globalSearchProvider.notifier)
        ..open(seed: 'l')
        ..type('o')
        ..type('v')
        ..type('e');
      final s = c.read(globalSearchProvider);
      expect(s.query, 'love');
      expect(
        s.seed,
        'love',
        reason: 'the field is seeded again from this on every key',
      );
    });

    test('closing forgets the query', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final n = c.read(globalSearchProvider.notifier)..open(seed: 'abc');
      n.close();
      final s = c.read(globalSearchProvider);
      expect(s.open, isFalse);
      expect(s.query, isEmpty);
    });
  });

  group('startsSearch', () {
    testWidgets('a letter with nothing focused starts a search', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      expect(startsSearch(_down(LogicalKeyboardKey.keyA, 'a')), isTrue);
    });

    testWidgets('not while typing in a text field', (tester) async {
      final focus = FocusNode();
      addTearDown(focus.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: TextField(focusNode: focus)),
        ),
      );
      focus.requestFocus();
      await tester.pump();
      expect(startsSearch(_down(LogicalKeyboardKey.keyA, 'a')), isFalse);
    });

    testWidgets('not for whitespace, control keys or releases', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      expect(startsSearch(_down(LogicalKeyboardKey.space, ' ')), isFalse);
      expect(startsSearch(_down(LogicalKeyboardKey.enter, '\n')), isFalse);
      expect(
        startsSearch(
          const KeyUpEvent(
            physicalKey: PhysicalKeyboardKey.keyA,
            logicalKey: LogicalKeyboardKey.keyA,
            timeStamp: Duration.zero,
          ),
        ),
        isFalse,
      );
    });
  });

  /// Four controls and a list, whose state a search must not lose.
  final page = ListView(
    children: [
      for (var i = 0; i < 40; i++)
        Pressable(
          onTap: () {},
          child: SizedBox(height: 60, child: Text('Row $i')),
        ),
    ],
  );

  testWidgets('the field takes the bar, focused; its × closes it', (
    tester,
  ) async {
    for (final width in [390.0, 900.0]) {
      final rig = await pumpSearch(tester, width: width);
      expect(find.byType(SearchField), findsNothing);
      rig.search.open();
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.focusNode!.hasFocus, isTrue);

      await tester.tap(find.byIcon(AppIcons.close));
      await tester.pumpAndSettle();
      expect(find.byType(SearchField), findsNothing);
    }
  });

  testWidgets('the sidebar: its search opens in place, its rows go where they '
      'say', (tester) async {
    final went = <String>[];
    await pumpSearch(
      tester,
      width: 1280,
      side: Sidebar(
        branch: ShellSection.library.branch,
        canPop: false,
        item: null,
        onBack: () {},
        onBranch: (b) => went.add('branch $b'),
        onLibrary: (tab) => went.add('library $tab'),
        onPin: (p, _) => went.add('playlist ${p.id}'),
      ),
    );
    final at = tester.getRect(find.text('Search'));
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
    expect(tester.getRect(field).center.dy, closeTo(at.center.dy, 2));
    await tester.tap(find.byIcon(AppIcons.close));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Home'));
    await tester.tap(find.text('Friends'));
    await tester.tap(find.text('Artists'));
    expect(went, [
      'branch ${ShellSection.home.branch}',
      'branch ${ShellSection.friends.branch}',
      'library 1',
    ]);
  });

  testWidgets('opened by typing, the field holds every key, caret last', (
    tester,
  ) async {
    final rig = await pumpSearch(tester);
    rig.search
      ..open(seed: 'l')
      ..type('o');
    await tester.pump();
    // The field is up; one more key comes before it has the focus.
    rig.search.type('v');
    await tester.pumpAndSettle();
    final c = tester.widget<TextField>(find.byType(TextField)).controller!;
    expect(c.text, 'lov');
    expect(c.selection, const TextSelection.collapsed(offset: 3));
  });

  testWidgets('the page is kept as it was under the search', (tester) async {
    final rig = await pumpSearch(tester, page: page);
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    final before = tester.getRect(find.text('Row 20'));
    final state = tester.state(find.byType(Scrollable).first);

    rig.search.open();
    await tester.pumpAndSettle();
    expect(find.text('Row 20').hitTestable(), findsNothing);
    rig.search.close();
    await tester.pumpAndSettle();
    expect(find.text('Row 20').hitTestable(), findsOneWidget);
    expect(tester.getRect(find.text('Row 20')), before);
    expect(tester.state(find.byType(Scrollable).first), same(state));
  });

  testWidgets('Tab and Shift+Tab never leave the search for the page', (
    tester,
  ) async {
    final rig = await pumpSearch(tester, page: page);
    bool focusInPage() =>
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<ListView>() !=
        null;
    // Before, the page's controls are reachable.
    var reached = false;
    for (var i = 0; i < 10 && !reached; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      reached = focusInPage();
    }
    expect(reached, isTrue);

    rig.search.open();
    await tester.pumpAndSettle();
    for (final shift in [false, true]) {
      for (var i = 0; i < 8; i++) {
        if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pump();
        expect(focusInPage(), isFalse, reason: 'Tab #$i, shift $shift');
      }
    }
  });

  testWidgets('the page is out of the semantics tree', (tester) async {
    final handle = tester.ensureSemantics();
    final rig = await pumpSearch(tester, page: page);
    expect(find.semantics.byLabel('Row 0'), findsOne);
    rig.search.open();
    await tester.pumpAndSettle();
    expect(find.semantics.byLabel('Row 0'), findsNothing);
    handle.dispose();
  });
}

KeyDownEvent _down(LogicalKeyboardKey key, String character) => KeyDownEvent(
  physicalKey: PhysicalKeyboardKey.keyA,
  logicalKey: key,
  character: character,
  timeStamp: Duration.zero,
);
