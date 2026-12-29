// The player's own controls: the strip, the heart, the seek bar, the volume
// and the open player's pages.

import 'dart:ui' show Tristate;

import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/providers/player_volume_provider.dart';
import 'package:flumael/player/providers/player_view_requests.dart';
import 'package:flumael/player/room/room_controls.dart';
import 'package:flumael/player/widgets/lyrics/lyrics_view.dart';
import 'package:flumael/player/widgets/player/open_player.dart';
import 'package:flumael/player/widgets/player/player_column.dart';
import 'package:flumael/player/widgets/player/player_controls.dart';
import 'package:flumael/player/widgets/player/player_dock.dart';
import 'package:flumael/player/widgets/player/player_progress.dart';
import 'package:flumael/player/widgets/player/player_queue.dart';
import 'package:flumael/player/widgets/player/player_strip.dart';
import 'package:flumael/player/widgets/player/player_volume.dart';
import 'package:flumael/player/widgets/player/track_deck.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/widgets/flumael/dock_pill.dart';
import 'package:flumael/shared/widgets/flumael/dock_place.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'player_harness.dart';

/// The open player as the shell holds it: it keeps the page asked for.
class _Open extends StatefulWidget {
  final bool wide;
  final PlayerView initial;

  const _Open({required this.wide, this.initial = PlayerView.cover});

  @override
  State<_Open> createState() => _OpenState();
}

class _OpenState extends State<_Open> {
  late PlayerView view = widget.initial;

  @override
  Widget build(BuildContext context) => OpenPlayer(
    view: view,
    wide: widget.wide,
    onView: (v) => setState(() => view = v),
    onClose: () {},
  );
}

bool _focusIsIn(Finder within) {
  final focused = FocusManager.instance.primaryFocus!.context!.widget;
  return find
      .descendant(of: within, matching: find.byWidget(focused), matchRoot: true)
      .evaluate()
      .isNotEmpty;
}

void main() {
  group('a guest who may only listen', () {
    Future<PlayerHarness> pump(
      WidgetTester tester,
      PlaybackSnapshot snapshot, {
      bool held = false,
    }) => pumpPlayer(
      tester,
      const PlayerTransport.wide(),
      current: track('1'),
      snapshot: snapshot,
      overrides: [
        roomControlsProvider.overrideWithValue(
          RoomControls(
            guest: true,
            permissions: RoomPermissions.listenOnly,
            held: held,
          ),
        ),
      ],
    );

    testWidgets('has one button, the pause of their device', (tester) async {
      final h = await pump(tester, playing);
      expect(find.byType(FlumaelIconButton), findsNothing);
      final button = find.byType(HereButton);
      expect(tester.getSize(button), const Size(390, 64));
      await tester.tap(find.text('Pause here'));
      expect(h.player.calls, ['pause']);
      await unmount(tester);
    });

    testWidgets('and play again', (tester) async {
      final h = await pump(tester, paused, held: true);
      await tester.tap(find.text('Resume here'));
      expect(h.player.calls, ['play']);
      await unmount(tester);
    });

    testWidgets('but not start a room its host paused', (tester) async {
      final h = await pump(tester, paused);
      await tester.tap(find.text('The room is paused'));
      expect(h.player.calls, isEmpty);
      await unmount(tester);
    });
  });

  group('the transport of a phone', () {
    for (final (width, tall, height) in const [
      (480.0, true, 80.0),
      (430.0, true, 80.0),
      (372.0, true, 64.0),
      (342.0, true, 56.0),
      (312.0, true, 56.0),
      (272.0, true, 48.0),
      (480.0, false, 64.0),
    ]) {
      testWidgets('$width wide has every control, and Play the widest', (
        tester,
      ) async {
        await pumpPlayer(
          tester,
          Center(
            child: SizedBox(
              width: width,
              child: PlayerTransport.phone(width: width, tall: tall),
            ),
          ),
          current: track('1'),
          size: const Size(900, 700),
        );
        final all = tester.getRect(find.byType(PlayerTransport));
        expect(all.height, height);
        expect(tester.getRect(find.byType(ShuffleButton)).left, all.left);
        expect(tester.getRect(find.byType(RepeatButton)).right, all.right);
        final skip = tester.getSize(find.byType(SkipButton).first);
        expect(skip, Size.square(height));
        // A size less than the circles beside them, never half of one.
        final mode = tester.getSize(find.byType(ShuffleButton));
        expect(mode.width, mode.height);
        expect(mode.width, inInclusiveRange(height * 0.7, height * 0.85));
        final play = tester.getSize(find.byType(PlayButton));
        expect(play.width, greaterThanOrEqualTo(1.5 * height));
        expect(tester.takeException(), isNull);
        await unmount(tester);
      });
    }
  });

  group('the docked transport', () {
    // The column at its narrowest, at its usual width and at its widest.
    for (final width in [PlayerColumn.least - 32, 320.0, PlayerColumn.most]) {
      testWidgets('has shuffle and repeat at its ends, $width wide', (
        tester,
      ) async {
        await pumpPlayer(
          tester,
          Center(
            child: SizedBox(
              width: width,
              child: PlayerTransport.docked(width: width),
            ),
          ),
          current: track('1'),
          size: const Size(900, 700),
        );
        final all = tester.getRect(find.byType(PlayerTransport));
        final shuffle = tester.getRect(find.byType(ShuffleButton));
        final repeat = tester.getRect(find.byType(RepeatButton));
        final play = tester.getRect(find.byType(PlayButton));
        final skip = tester.getRect(find.byType(SkipButton).first);
        expect(shuffle.left, all.left);
        expect(repeat.right, all.right);
        expect(play.center.dx, closeTo(all.center.dx, 0.01));
        // Play is the one that stands out, and never an upright oval.
        expect(play.width, greaterThan(skip.width));
        await unmount(tester);
      });
    }
  });

  group('the strip', () {
    testWidgets('is reached with Tab and opens on Enter; its buttons do not', (
      tester,
    ) async {
      var opened = 0;
      final h = await pumpPlayer(
        tester,
        PlayerStrip(onOpen: () => opened++),
        current: track('1'),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(opened, 1);

      await tester.tap(find.byTooltip('Play'));
      await tester.tap(find.byTooltip('Next song'));
      expect(h.player.calls, ['play', 'next']);
      expect(opened, 1);
      await unmount(tester);
    });

    testWidgets('is one button, read as the track', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpPlayer(tester, PlayerStrip(onOpen: () {}), current: track('1'));
      final node = tester.getSemantics(find.text('Song 1'));
      expect(node.label, contains('Song 1\nArtist'));
      expect(node.flagsCollection.isButton, isTrue);
      handle.dispose();
      await unmount(tester);
    });

    testWidgets('with nothing playing its buttons do nothing', (tester) async {
      final h = await pumpPlayer(tester, PlayerStrip(onOpen: () {}));
      await tester.tap(find.byTooltip('Play'), warnIfMissed: false);
      await tester.tap(find.byTooltip('Next song'), warnIfMissed: false);
      expect(h.player.calls, isEmpty);
      await unmount(tester);
    });
  });

  group('the heart goes through the favourites repository', () {
    const heart = Center(child: PlayingHeart());
    final off = find.byIcon(AppIcons.favorite_line);
    final on = find.byIcon(AppIcons.favorite);

    testWidgets('it shows a favourite set elsewhere', (tester) async {
      final t = track('1', favorite: false);
      final h = await pumpPlayer(tester, heart, current: t);
      expect(off, findsOneWidget);
      h.container
          .read(favoritesRepositoryProvider.notifier)
          .setFavorite(t.track, true);
      await tester.pump();
      expect(on, findsOneWidget);
    });

    testWidgets('it flips at once and rolls back when the server refuses', (
      tester,
    ) async {
      final library = PlayerLibrary(fail: true);
      await pumpPlayer(
        tester,
        heart,
        current: track('1', favorite: false),
        library: library,
      );
      await tester.tap(off);
      await tester.pump();
      expect(on, findsOneWidget, reason: 'before the server answered');
      expect(library.favorites, [('1', true)]);
      library.answer.complete();
      await tester.pumpAndSettle();
      expect(off, findsOneWidget);
      final l10n = AppLocalizations.of(tester.element(off));
      expect(find.text(l10n.menuFavoriteFailed), findsOneWidget);
      expect(find.textContaining('server down'), findsNothing);
    });
  });

  group('the seek bar', () {
    testWidgets('seeks once, where the finger lets go', (tester) async {
      final h = await pumpPlayer(
        tester,
        const Center(child: SizedBox(width: 300, child: PlayerProgress())),
        current: track('1'),
        position: Duration.zero,
      );
      final bar = tester.getRect(find.byType(PlayerProgress));
      final g = await tester.startGesture(Offset(bar.left + 30, bar.top + 12));
      await g.moveBy(const Offset(40, 0));
      await tester.pump();
      await g.moveTo(Offset(bar.center.dx, bar.top + 12));
      await tester.pump();
      expect(h.player.calls, isEmpty);
      expect(find.text('1:40'), findsOneWidget, reason: 'under the finger');
      await g.up();
      await tester.pump();
      expect(h.player.calls, ['seek 100']);
      await unmount(tester);
    });

    testWidgets('a screen reader hears where it is and moves it', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final h = await pumpPlayer(
        tester,
        const Center(child: SizedBox(width: 300, child: PlayerProgress())),
        current: track('1'),
      );
      final node = tester.getSemantics(find.bySemanticsLabel('Position'));
      expect(node.value, '0:50');
      expect(node.flagsCollection.isSlider, isTrue);
      tester.semantics.performAction(
        find.semantics.byLabel('Position'),
        SemanticsAction.increase,
      );
      await tester.pump();
      expect(h.player.calls.single, startsWith('seek '));
      handle.dispose();
      await unmount(tester);
    });

    testWidgets('a new track starts at zero, not where the last one was', (
      tester,
    ) async {
      final h = await pumpPlayer(
        tester,
        const Center(child: SizedBox(width: 300, child: PlayerProgress())),
        current: track('1'),
      );
      expect(find.text('0:50'), findsOneWidget);
      h.current.value = track('2');
      await tester.pump();
      await tester.pump();
      expect(find.text('0:00'), findsOneWidget);
      h.position.value = const Duration(seconds: 1);
      await tester.pump();
      await tester.pump();
      expect(find.text('0:01'), findsOneWidget);
      await unmount(tester);
    });
  });

  group('the volume, a circle that grows into its slider', () {
    final button = find.byType(PlayerVolumeButton);
    double level(PlayerHarness h) => h.container.read(playerVolumeProvider);
    Future<PlayerHarness> pump(WidgetTester tester) =>
        pumpPlayer(tester, const Center(child: PlayerVolumeButton()));

    testWidgets('a press opens it in its place, a press on it sets the level', (
      tester,
    ) async {
      final h = await pump(tester);
      expect(tester.getSize(button), const Size.square(40));
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(tester.getSize(button), const Size(200, 40));
      expect(level(h), 0.5);
      await tester.tapAt(tester.getTopLeft(button) + const Offset(150, 20));
      await tester.pump();
      expect(level(h), closeTo(110 / 160, 1e-9));
      await unmount(tester);
    });

    testWidgets('pressed and dragged it goes on from where the level is', (
      tester,
    ) async {
      final h = await pump(tester);
      await tester.drag(button, const Offset(40, 0));
      await tester.pumpAndSettle();
      expect(level(h), closeTo(0.75, 0.01));
      expect(tester.getSize(button).width, 200);
      await unmount(tester);
    });

    testWidgets('its level ends round, and closing it is the whole circle', (
      tester,
    ) async {
      final h = await pump(tester);
      RRect filled() {
        final clip = find.descendant(
          of: button,
          matching: find.byWidgetPredicate(
            (w) => w is ClipRRect && w.clipper != null,
          ),
        );
        return tester
            .widget<ClipRRect>(clip)
            .clipper!
            .getClip(tester.getSize(clip));
      }

      for (final (at, wide) in [(0.0, 40.0), (0.5, 120.0), (1.0, 200.0)]) {
        h.container.read(playerVolumeProvider.notifier).setVolume(at);
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(filled().width, closeTo(wide, 0.01), reason: 'at $at');
        await tester.tapAt(const Offset(10, 10));
        // All the way back it never is less than the speaker's circle.
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          if (tester.getSize(button).width == 40) break;
          expect(filled().width, greaterThanOrEqualTo(40));
          expect(filled().trRadiusX, 20);
        }
        await tester.pumpAndSettle();
      }
      await unmount(tester);
    });

    testWidgets('open, its speaker mutes and brings the level back', (
      tester,
    ) async {
      final h = await pump(tester);
      await tester.tap(button);
      await tester.pumpAndSettle();
      final speaker = tester.getTopLeft(button) + const Offset(20, 20);
      await tester.tapAt(speaker);
      await tester.pump();
      expect(level(h), 0);
      await tester.tapAt(speaker);
      await tester.pump();
      expect(level(h), 0.5);
      await unmount(tester);
    });

    testWidgets('closes by itself, and for a press elsewhere', (tester) async {
      await pump(tester);
      await tester.tap(button);
      await tester.pumpAndSettle();
      await tester.pump(VolumeMorph.rest);
      await tester.pumpAndSettle();
      expect(tester.getSize(button).width, 40);

      await tester.tap(button);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(tester.getSize(button).width, 40);
      await unmount(tester);
    });

    testWidgets('from the keyboard it stays open until Esc', (tester) async {
      final h = await pump(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump(const Duration(seconds: 5));
      expect(level(h), closeTo(0.55, 1e-9));
      expect(tester.getSize(button).width, 200);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(tester.getSize(button).width, 40);
      expect(_focusIsIn(button), isTrue);
      await unmount(tester);
    });

    testWidgets('a screen reader hears a slider', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(tester);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Volume')),
        matchesSemantics(
          label: 'Volume',
          value: '50%',
          increasedValue: '55%',
          decreasedValue: '45%',
          isSlider: true,
          hasTapAction: true,
          hasIncreaseAction: true,
          hasDecreaseAction: true,
        ),
      );
      semantics.dispose();
      await unmount(tester);
    });

    for (final axis in Axis.values) {
      testWidgets('the pages draw in to one circle for it, $axis', (
        tester,
      ) async {
        await pumpPlayer(
          tester,
          Center(
            child: SizedBox(
              width: axis == Axis.horizontal ? 340 : null,
              child: PlayerDock(
                axis: axis,
                pages: [
                  for (final name in ['a', 'b', 'c'])
                    (
                      icon: AppIcons.lyrics,
                      place: DockPlace(
                        name: name,
                        onTap: () {},
                        glyph: (ink) => const SizedBox(),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
        final pill = tester.getRect(find.byType(DockPill));
        final whole = tester.getRect(find.byType(PlayerDock));
        final volume = find.byKey(const ValueKey('player_volume_button'));
        await tester.tap(volume);
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          expect(tester.takeException(), isNull);
        }
        await tester.pumpAndSettle();
        expect(tester.getRect(find.byType(PlayerDock)), whole);
        expect(
          tester.getSize(find.byType(DockAlone)),
          const Size.square(DockPill.height),
        );
        final slider = tester.getSize(volume);
        expect(
          axis == Axis.horizontal ? slider.width : slider.height,
          whole.longestSide - DockPill.height - 8,
        );
        await tester.tap(find.byType(DockAlone));
        await tester.pumpAndSettle();
        expect(find.byType(DockAlone), findsNothing);
        expect(tester.getRect(find.byType(DockPill)), pill);
        await unmount(tester);
      });
    }
  });

  group('the volume by key or wheel', () {
    Finder level(String text) => find.descendant(
      of: find.byType(PlayerVolumeButton),
      matching: find.text(text),
    );

    testWidgets('its level stands for a moment in the speaker\'s place', (
      tester,
    ) async {
      final h = await pumpPlayer(
        tester,
        const Center(child: PlayerVolumeButton()),
      );
      final place = tester.getRect(find.byType(PlayerVolumeButton));
      h.container.read(playerVolumeProvider.notifier).turn(1);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(level('55%'), findsOneWidget);
      expect(tester.getRect(find.byType(PlayerVolumeButton)), place);
      await tester.pump(const Duration(milliseconds: 1000));
      await tester.pumpAndSettle();
      expect(level('55%'), findsNothing);
      await unmount(tester);
    });

    testWidgets('not while the slider says it', (tester) async {
      final h = await pumpPlayer(
        tester,
        const Center(child: PlayerVolumeButton()),
      );
      await tester.tap(find.byType(PlayerVolumeButton));
      await tester.pump();
      h.container.read(playerVolumeProvider.notifier).turn(1);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(level('55%'), findsNothing);
      await unmount(tester);
    });

    testWidgets('the wheel over the button turns it a step', (tester) async {
      final h = await pumpPlayer(
        tester,
        const Center(child: PlayerVolumeButton()),
      );
      final mouse = TestPointer(9, PointerDeviceKind.mouse);
      final at = tester.getCenter(find.byType(PlayerVolumeButton));
      await tester.sendEventToBinding(mouse.hover(at));
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, -53)));
      await tester.pump();
      expect(h.container.read(playerVolumeProvider), closeTo(0.55, 1e-9));
      await unmount(tester);
    });
  });

  group('the open player', () {
    final queue = [track('1'), track('2')];

    testWidgets('narrow: a page comes up over the cover, and gives it back', (
      tester,
    ) async {
      await pumpPlayer(
        tester,
        const _Open(wide: false),
        current: queue[0],
        queue: queue,
      );
      // The sheet's edge says what plays next, and opens the queue.
      expect(find.text('Song 2'), findsNothing);
      await tester.tap(find.text('Next: Song 2'));
      await tester.pumpAndSettle();
      expect(find.text('Song 2').hitTestable(), findsOneWidget);
      // Play and next are on every page.
      expect(find.byTooltip('Play').hitTestable(), findsOneWidget);
      expect(find.byTooltip('Next song').hitTestable(), findsOneWidget);
      // The page's name again, or the track over it.
      await tester.tap(find.text('Queue'));
      await tester.pumpAndSettle();
      expect(find.text('Song 2'), findsNothing);
      await tester.tap(find.text('Next: Song 2'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lyrics'));
      await tester.pumpAndSettle();
      expect(find.text('Lyrics not available'), findsOneWidget);
      await tester.tap(find.text('Song 1').hitTestable());
      await tester.pumpAndSettle();
      expect(find.text('Lyrics not available'), findsNothing);
      await unmount(tester);
    });

    testWidgets('narrow: the sheet follows the finger both ways', (
      tester,
    ) async {
      await pumpPlayer(
        tester,
        const _Open(wide: false),
        current: queue[0],
        queue: queue,
      );
      final edge = find.text('Next: Song 2');
      final cover = find.byType(TrackDeck);
      final open = tester.getRect(cover);
      final g = await tester.startGesture(tester.getCenter(edge));
      for (var i = 0; i < 10; i++) {
        await g.moveBy(const Offset(0, -20));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.getSize(cover).width, lessThan(open.width));
      await g.up();
      await tester.pumpAndSettle();
      expect(tester.getSize(cover), const Size.square(56));
      expect(find.byType(PlayerQueue), findsOneWidget);
      // Down by its list, which is at its top: the sheet goes, not the player.
      await tester.drag(
        find.text('Song 2').hitTestable(),
        const Offset(0, 200),
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(cover), open);
      expect(find.byType(PlayerQueue), findsNothing);
      await unmount(tester);
    });

    testWidgets('narrow: the edge of the sheet sings the line', (tester) async {
      final sung = track(
        '1',
        lyrics: '[00:10.00]First line\n[00:40.00]Second line\n[00:55.00]\n',
      );
      final h = await pumpPlayer(
        tester,
        const _Open(wide: false),
        current: sung,
        queue: [sung, queue[1]],
        position: const Duration(seconds: 2),
      );
      expect(find.text('Next: Song 2'), findsOneWidget);
      h.position.value = const Duration(seconds: 41);
      await tester.pumpAndSettle();
      expect(find.text('Second line'), findsOneWidget);
      await tester.tap(find.text('Second line'));
      await tester.pumpAndSettle();
      expect(find.byType(LyricsView), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('wide: the cover stays beside the page', (tester) async {
      await pumpPlayer(
        tester,
        const _Open(wide: true, initial: PlayerView.lyrics),
        current: queue[0],
        queue: queue,
        size: const Size(1280, 800),
      );
      final cover = find.bySemanticsLabel('Album cover: Song 1');
      expect(find.text('Lyrics not available'), findsOneWidget);
      // Paused, the cover draws in first.
      await tester.pumpAndSettle();
      final before = tester.getRect(cover.first);
      await tester.tap(find.text('Queue'));
      await tester.pumpAndSettle();
      expect(tester.getRect(cover.first), before);
      expect(
        tester.getRect(find.text('Song 2')).left,
        greaterThan(before.right),
      );
      await unmount(tester);
    });

    testWidgets('the page shown is announced as chosen', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpPlayer(
        tester,
        const _Open(wide: false, initial: PlayerView.queue),
        current: queue[0],
        queue: queue,
      );
      Tristate selected(String page) => tester
          .getSemantics(find.text(page))
          .getSemanticsData()
          .flagsCollection
          .isSelected;
      expect(selected('Queue'), Tristate.isTrue);
      expect(selected('Lyrics'), isNot(Tristate.isTrue));
      handle.dispose();
      await unmount(tester);
    });

    testWidgets('the track has its menu', (tester) async {
      await pumpPlayer(
        tester,
        const _Open(wide: false),
        current: queue[0],
        queue: queue,
      );
      expect(find.byTooltip('More options for Song 1'), findsOneWidget);
      await unmount(tester);
    });
  });
}
