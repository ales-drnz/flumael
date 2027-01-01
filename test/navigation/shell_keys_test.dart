// The shell's keys and the mouse's back button (ShellKeys): Esc closes the
// search, the player, a sheet or a pushed page, `/` reaches a text field
// ("OK/KO", "http://"), and Alt+←, ⌘[ and the mouse's back button go back.

import 'package:flumael/navigation/shell_keys.dart';
import 'package:flumael/navigation/transitions/flumael_page_route.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Shell {
  final nav = GlobalKey<NavigatorState>();
  bool playerOpen = false;
  final log = <String>[];

  bool back() {
    if (playerOpen) {
      playerOpen = false;
      log.add('player closed');
      return true;
    }
    final n = nav.currentState!;
    if (!n.canPop()) return false;
    n.maybePop();
    return true;
  }

  Widget build() => MaterialApp(
    home: ShellKeys(
      searchOpen: () => false,
      playerOpen: () => playerOpen,
      onBack: back,
      onSearch: (seed) => log.add('search:$seed'),
      onType: (c) => log.add('type:$c'),
      onPlayPause: () => log.add('playpause'),
      onSeekBy: (d) => log.add('seek ${d.inSeconds}'),
      onTrack: (by) => log.add('track $by'),
      onVolume: (by) => log.add('volume $by'),
      onShortcuts: () => log.add('shortcuts'),
      onPane: (by) => log.add('pane $by'),
      onRefresh: () => log.add('refresh'),
      onSettings: () => log.add('settings'),
      onSection: (s) => log.add(s.name),
      child: Navigator(
        key: nav,
        onGenerateRoute: (_) =>
            FlumaelPageRoute<void>.page(const Scaffold(body: Text('root'))),
      ),
    ),
  );

  Future<void> pushPage(
    WidgetTester tester, {
    bool withField = false,
    bool withButton = false,
  }) async {
    nav.currentState!.push(
      FlumaelPageRoute<void>.page(
        Scaffold(
          body: Column(
            children: [
              const Text('page'),
              if (withField) const TextField(key: Key('field')),
              if (withButton)
                Pressable(
                  key: const Key('button'),
                  onTap: () => log.add('button'),
                  child: const Text('button'),
                ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets('Esc pops a page, and is left alone at the root', (tester) async {
    final shell = _Shell();
    await tester.pumpWidget(shell.build());
    await shell.pushPage(tester);

    expect(await tester.sendKeyEvent(LogicalKeyboardKey.escape), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('page'), findsNothing);
    expect(find.text('root'), findsOneWidget);

    // Nothing to go back to: the key goes on up the tree.
    expect(await tester.sendKeyEvent(LogicalKeyboardKey.escape), isFalse);
  });

  testWidgets('Esc and / in a text field are the field\'s', (tester) async {
    final shell = _Shell();
    await tester.pumpWidget(shell.build());
    await shell.pushPage(tester, withField: true);
    await tester.tap(find.byKey(const Key('field')));
    await tester.pump();

    // Unhandled by the framework, so the platform delivers the character.
    expect(await tester.sendKeyEvent(LogicalKeyboardKey.slash), isFalse);
    // The field may use Esc itself (it does, to unfocus); the shell must
    // not pop the page under it.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('page'), findsOneWidget);
    expect(shell.log, isEmpty);
  });

  testWidgets('/ with nothing focused opens an empty search', (tester) async {
    final shell = _Shell();
    await tester.pumpWidget(shell.build());
    expect(await tester.sendKeyEvent(LogicalKeyboardKey.slash), isTrue);
    expect(shell.log, ['search:null']);
  });

  testWidgets('with the player open, Esc closes it — even from a field', (
    tester,
  ) async {
    final shell = _Shell();
    await tester.pumpWidget(shell.build());
    await shell.pushPage(tester, withField: true);
    await tester.tap(find.byKey(const Key('field')));
    await tester.pump();
    shell.playerOpen = true;

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(shell.log, ['player closed']);
    expect(find.text('page'), findsOneWidget);
  });

  testWidgets('a sheet on the section navigator gets its own Esc', (
    tester,
  ) async {
    final shell = _Shell();
    await tester.pumpWidget(shell.build());
    await shell.pushPage(tester);
    showModalBottomSheet<void>(
      context: shell.nav.currentContext!,
      builder: (_) => const SizedBox(height: 200, child: Text('sheet')),
    );
    await tester.pumpAndSettle();
    expect(find.text('sheet'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('sheet'), findsNothing);
    expect(find.text('page'), findsOneWidget);
  });

  testWidgets('Alt+← pops on Linux; ⌘[ and ⌘← on macOS', (tester) async {
    final shell = _Shell();
    await tester.pumpWidget(shell.build());

    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    await shell.pushPage(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    expect(find.text('page'), findsNothing);

    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    for (final key in [
      LogicalKeyboardKey.bracketLeft,
      LogicalKeyboardKey.arrowLeft,
    ]) {
      await shell.pushPage(tester);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pumpAndSettle();
      expect(find.text('page'), findsNothing, reason: '$key');
    }
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('the mouse back button pops', (tester) async {
    final shell = _Shell();
    await tester.pumpWidget(shell.build());
    await shell.pushPage(tester);

    final mouse = await tester.createGesture(
      kind: PointerDeviceKind.mouse,
      buttons: kBackMouseButton,
    );
    await mouse.down(tester.getCenter(find.text('page')));
    await mouse.up();
    await tester.pumpAndSettle();
    expect(find.text('page'), findsNothing);
  });

  group('playback keys', () {
    testWidgets('Space plays or pauses, Shift+←/→ seek ten seconds', (
      tester,
    ) async {
      final shell = _Shell();
      await tester.pumpWidget(shell.build());
      await shell.pushPage(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      expect(shell.log, ['playpause', 'seek 10', 'seek -10']);
      // A bare arrow is not a seek.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      expect(shell.log, hasLength(3));
    });

    testWidgets('with the player open too', (tester) async {
      final shell = _Shell()..playerOpen = true;
      await tester.pumpWidget(shell.build());
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(shell.log, ['playpause']);
    });

    for (final (platform, main) in [
      (TargetPlatform.linux, LogicalKeyboardKey.controlLeft),
      (TargetPlatform.macOS, LogicalKeyboardKey.metaLeft),
    ]) {
      final mac = platform == TargetPlatform.macOS;
      testWidgets('tracks, volume and the list of keys on ${platform.name}', (
        tester,
      ) async {
        final shell = _Shell();
        await tester.pumpWidget(shell.build());
        Future<void> press(LogicalKeyboardKey key, {bool shift = false}) async {
          await tester.sendKeyDownEvent(main);
          if (shift) {
            await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          }
          await tester.sendKeyEvent(key);
          if (shift) {
            await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          }
          await tester.sendKeyUpEvent(main);
        }

        await press(LogicalKeyboardKey.arrowRight, shift: mac);
        await press(LogicalKeyboardKey.arrowLeft, shift: mac);
        await press(LogicalKeyboardKey.arrowUp);
        await press(LogicalKeyboardKey.arrowDown);
        await press(LogicalKeyboardKey.slash);
        expect(shell.log, [
          'track 1',
          'track -1',
          'volume 1',
          'volume -1',
          'shortcuts',
        ]);
        // The other way round is neither a track nor a seek.
        await press(LogicalKeyboardKey.arrowRight, shift: !mac);
        expect(shell.log, hasLength(5));
      }, variant: TargetPlatformVariant.only(platform));
    }

    for (final (platform, main, other) in [
      (
        TargetPlatform.linux,
        LogicalKeyboardKey.controlLeft,
        LogicalKeyboardKey.metaLeft,
      ),
      (
        TargetPlatform.macOS,
        LogicalKeyboardKey.metaLeft,
        LogicalKeyboardKey.controlLeft,
      ),
    ]) {
      testWidgets('the settings and the sections, from a field and the player '
          'too, on ${platform.name}', (tester) async {
        final shell = _Shell();
        await tester.pumpWidget(shell.build());
        await shell.pushPage(tester, withField: true);
        await tester.tap(find.byKey(const Key('field')));
        await tester.pump();
        shell.playerOpen = true;
        await tester.sendKeyDownEvent(main);
        for (final key in [
          LogicalKeyboardKey.comma,
          LogicalKeyboardKey.digit1,
          LogicalKeyboardKey.digit4,
          LogicalKeyboardKey.keyF,
        ]) {
          await tester.sendKeyEvent(key);
        }
        await tester.sendKeyUpEvent(main);
        expect(shell.log, ['settings', 'home', 'friends', 'search:null']);
        await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
        expect(shell.log, hasLength(4));
      }, variant: TargetPlatformVariant.only(platform));

      testWidgets('the parts of the window, and the page read again, on '
          '${platform.name}', (tester) async {
        final shell = _Shell();
        await tester.pumpWidget(shell.build());
        Future<void> press(
          LogicalKeyboardKey key, [
          LogicalKeyboardKey? held,
        ]) async {
          if (held != null) await tester.sendKeyDownEvent(held);
          await tester.sendKeyEvent(key);
          if (held != null) await tester.sendKeyUpEvent(held);
        }

        Future<void> all() async {
          await press(LogicalKeyboardKey.f6);
          await press(LogicalKeyboardKey.f6, LogicalKeyboardKey.shiftLeft);
          await press(LogicalKeyboardKey.f5);
          await press(LogicalKeyboardKey.keyR, main);
        }

        const said = ['pane 1', 'pane -1', 'refresh', 'refresh'];
        await all();
        expect(shell.log, said);
        await press(LogicalKeyboardKey.keyR, other);
        expect(shell.log, said);
        // A field writes nothing with them.
        await shell.pushPage(tester, withField: true);
        await tester.tap(find.byKey(const Key('field')));
        await tester.pump();
        await all();
        expect(shell.log, [...said, ...said]);
        // The open player covers them all.
        shell.playerOpen = true;
        await all();
        expect(shell.log, hasLength(8));
      }, variant: TargetPlatformVariant.only(platform));
    }

    testWidgets('a sheet keeps the keyboard', (tester) async {
      final shell = _Shell();
      await tester.pumpWidget(shell.build());
      showDialog<void>(
        context: shell.nav.currentContext!,
        useRootNavigator: false,
        builder: (_) => const Dialog(child: TextField(autofocus: true)),
      ).ignore();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.f6);
      await tester.sendKeyEvent(LogicalKeyboardKey.f5);
      expect(shell.log, isEmpty);
    });

    testWidgets('a text field keeps Ctrl+arrows', (tester) async {
      final shell = _Shell();
      await tester.pumpWidget(shell.build());
      await shell.pushPage(tester, withField: true);
      await tester.tap(find.byKey(const Key('field')));
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      expect(shell.log, isEmpty);
    });

    testWidgets('Space on a focused control presses the control', (
      tester,
    ) async {
      final shell = _Shell();
      await tester.pumpWidget(shell.build());
      await shell.pushPage(tester, withButton: true);
      Focus.of(tester.element(find.text('button'))).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump(const Duration(milliseconds: 200));
      expect(shell.log, ['button']);
    });

    testWidgets('a text field keeps Space and Shift+arrows', (tester) async {
      final shell = _Shell();
      await tester.pumpWidget(shell.build());
      await shell.pushPage(tester, withField: true);
      await tester.tap(find.byKey(const Key('field')));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      expect(shell.log, isEmpty);
    });
  });
}
