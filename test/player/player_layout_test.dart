// The player's geometry, with the app's real font: nothing the listener
// aims at moves when the track, its title or the state changes, nothing
// overflows, and the next tracks are shown only whole.

import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_bytes_provider.dart';
import 'package:flumael/navigation/widgets/player_frame.dart';
import 'package:flumael/player/providers/player_field_color_provider.dart';
import 'package:flumael/player/providers/player_view_requests.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/player/widgets/player/open_player.dart';
import 'package:flumael/player/widgets/player/player_column.dart';
import 'package:flumael/player/widgets/player/player_controls.dart';
import 'package:flumael/player/widgets/player/player_pages.dart';
import 'package:flumael/player/widgets/player/player_progress.dart';
import 'package:flumael/player/widgets/player/player_queue.dart';
import 'package:flumael/player/widgets/player/player_strip.dart';
import 'package:flumael/player/widgets/player/player_surface.dart';
import 'package:flumael/player/widgets/player/player_track.dart';
import 'package:flumael/player/widgets/player/player_volume.dart';
import 'package:flumael/player/widgets/player/queue_row.dart';
import 'package:flumael/player/widgets/player/room_line.dart';
import 'package:flumael/player/widgets/player/track_deck.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_slider.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/people/room_widgets.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/real_fonts.dart';
import '../helpers/turned_round.dart';
import '../room/room_fakes.dart';
import 'player_harness.dart';

final _short = track('1', title: 'Salt');
final _long = track(
  '2',
  title: 'Un posto al sole che nessuno conosce ancora (Live at the Velvet)',
  artist: 'Aurora Borealis Symphony Orchestra & Choir',
  album: 'Il lungo inverno che non finisce mai (Deluxe Edition)',
  seconds: 3700,
);

/// The player as the shell places it in a window of the test's size: the
/// pill or the column at rest, or open.
Widget _docked(Size window) => window.width >= 1040
    ? Align(
        alignment: Alignment.topRight,
        child: Padding(
          padding: const EdgeInsets.all(FlumaelTokens.paneGap),
          child: SizedBox(
            width: PlayerColumn.widthFor(window.width),
            child: PlayerColumn(onOpen: (_) {}),
          ),
        ),
      )
    : Align(
        alignment: Alignment.bottomCenter,
        child: Builder(
          builder: (context) => SizedBox.fromSize(
            size: PhoneDock.playerRect(context, window).size,
            child: PlayerStrip(onOpen: () {}),
          ),
        ),
      );

Widget _open(Size window, PlayerView view) => OpenPlayer(
  view: view,
  onView: (_) {},
  onClose: () {},
  wide: window.width >= 1040,
);

/// The open player as the shell holds it: it keeps the view asked for.
class _Held extends StatefulWidget {
  final PlayerView initial;

  const _Held([this.initial = PlayerView.cover]);

  @override
  State<_Held> createState() => _HeldState();
}

class _HeldState extends State<_Held> {
  late PlayerView view = widget.initial;

  void show(PlayerView v) => setState(() => view = v);

  @override
  Widget build(BuildContext context) => OpenPlayer(
    view: view,
    onView: show,
    onClose: () {},
    wide: MediaQuery.sizeOf(context).width >= 1040,
  );
}

/// The playing cover: a phone's is a deck that a finger moves.
final _cover = find.byWidgetPredicate(
  (w) => w is PlayingCover || w is TrackDeck,
);

/// Where everything that can be pressed or dragged stands.
Map<String, Rect> _controls(WidgetTester tester) => {
  for (final type in [PlayButton, SkipButton, FlumaelIconButton, FlumaelSlider])
    for (final (i, e) in find.byType(type).evaluate().indexed)
      '$type $i': tester.getRect(find.byWidget(e.widget)),
  for (final (i, e) in _cover.evaluate().indexed)
    'cover $i': tester.getRect(find.byWidget(e.widget)),
};

class _Hosting extends RoomHost {
  @override
  RoomHostState? build() => const RoomHostState(
    name: 'Friday',
    visibility: RoomVisibility.visible,
    code: '',
    port: 1,
    addresses: [],
    askBeforeJoin: true,
    rememberedComeIn: true,
    joinPermissions: RoomPermissions.all,
    members: [],
  );
}

class _Field extends Notifier<Color> {
  @override
  Color build() => const Color(0xFF39B8B0);
  void turn(Color to) => state = to;
}

class _FieldOf extends PlayerFieldColor {
  _FieldOf(this.color);
  final NotifierProvider<_Field, Color> color;
  @override
  Color build() => ref.watch(color);
}

void main() {
  setUpAll(loadRealFonts);

  for (final (size, scale) in [
    (const Size(390, 844), 1.0),
    (const Size(390, 844), 1.3),
    (const Size(900, 800), 1.0),
    (const Size(1280, 800), 1.0),
    (const Size(1280, 800), 1.3),
    (const Size(1280, 800), 1.6),
  ]) {
    group('${size.width.round()} × ${size.height.round()}, text ×$scale', () {
      for (final (name, build) in <(String, Widget Function())>[
        ('at rest', () => _docked(size)),
        ('open', () => _open(size, PlayerView.cover)),
        ('open on the queue', () => _open(size, PlayerView.queue)),
        ('open on the info', () => _open(size, PlayerView.info)),
      ]) {
        testWidgets('$name: no control moves, nothing overflows', (
          tester,
        ) async {
          final h = await pumpPlayer(
            tester,
            build(),
            current: _short,
            queue: [_short, _long, for (var i = 3; i < 12; i++) track('$i')],
            snapshot: playing,
            size: size,
            textScale: scale,
          );
          await tester.pump(const Duration(milliseconds: 400));
          expect(tester.takeException(), isNull);
          final before = _controls(tester);
          expect(before.keys, contains('PlayButton 0'));

          h.player.publish(paused);
          await tester.pump(const Duration(milliseconds: 400));
          expect(_controls(tester), before, reason: 'paused');

          h.current.value = _long;
          h.position.value = const Duration(seconds: 3661);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(_controls(tester), before, reason: 'half way to the next');
          await tester.pump(const Duration(seconds: 3));
          expect(_controls(tester), before, reason: 'a long title');
          expect(tester.takeException(), isNull);
          await unmount(tester);
        });
      }

      testWidgets('open: everything stands inside the window', (tester) async {
        await pumpPlayer(
          tester,
          _open(size, PlayerView.cover),
          current: _long,
          size: size,
          textScale: scale,
        );
        final window = Offset.zero & size;
        for (final MapEntry(:key, :value) in _controls(tester).entries) {
          // A phone's cover is cut by the edges.
          if (key == 'cover 0' && size.width < 600) continue;
          expect(window.expandToInclude(value), window, reason: key);
        }
        // The names do not run under the controls.
        final names = tester.getRect(find.byType(PlayingTitle));
        final heart = tester.getRect(find.byType(PlayingHeart));
        final bar = tester.getRect(find.byType(PlayerProgress));
        expect(names.overlaps(heart), isFalse);
        expect(names.overlaps(bar), isFalse);
        await unmount(tester);
      });
    });
  }

  for (final size in const [Size(390, 844), Size(900, 800), Size(1280, 800)]) {
    testWidgets('${size.width.round()}: the first track moves no control', (
      tester,
    ) async {
      for (final build in [
        () => _docked(size),
        () => _open(size, PlayerView.cover),
        () => _open(size, PlayerView.queue),
      ]) {
        final h = await pumpPlayer(tester, build(), size: size);
        final before = _controls(tester);
        h.current.value = _short;
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(_controls(tester), before);
        await unmount(tester);
      }
    });
  }

  for (final size in const [Size(390, 844), Size(900, 800), Size(900, 1200)]) {
    testWidgets('$size open: cover, names, heart and bar share one column', (
      tester,
    ) async {
      await pumpPlayer(
        tester,
        _open(size, PlayerView.cover),
        current: _short,
        size: size,
      );
      final bar = tester.getRect(find.byType(PlayerProgress));
      final cover = tester.getRect(_cover);
      expect(bar.width, lessThanOrEqualTo(480));
      expect(bar.center.dx, size.width / 2);
      if (size.width < 600) {
        // A phone's cover goes to the edges and the top, and the names
        // stand where it has melted.
        expect(cover.top, 0);
        expect(cover.left, lessThanOrEqualTo(0));
        expect(cover.right, greaterThanOrEqualTo(size.width));
        expect(cover.width, lessThan(size.width * 1.36));
        expect(cover.center.dx, closeTo(size.width / 2, 0.01));
      } else {
        expect(cover.left, closeTo(bar.left, 24));
        expect(cover.right, closeTo(bar.right, 24));
        expect(cover.center.dx, closeTo(size.width / 2, 0.01));
      }
      expect(tester.getRect(find.text(_short.title)).left, bar.left);
      // The way out is as far from the top as from the side.
      final close = tester.getRect(
        find.widgetWithIcon(FlumaelIconButton, AppIcons.keyboard_arrow_down),
      );
      expect(close.top, close.left);
      // The glyph, not its box, stands on the edge.
      final heart = find.byIcon(AppIcons.favorite_line);
      expect(tester.getRect(heart).right, bar.right);
      await unmount(tester);
    });
  }

  testWidgets('the column: the last glyph beside the names is on the edge', (
    tester,
  ) async {
    const size = Size(1280, 800);
    await pumpPlayer(tester, _docked(size), current: _short, size: size);
    final bar = tester.getRect(find.byType(PlayerProgress));
    expect(tester.getRect(find.byIcon(AppIcons.more_horiz)).right, bar.right);
    await unmount(tester);
  });

  testWidgets('from one colour to the next the player is built in few steps', (
    tester,
  ) async {
    final color = NotifierProvider<_Field, Color>(_Field.new);
    final seen = <Color>[];
    final h = await pumpPlayer(
      tester,
      PlayerSurface(
        child: Builder(
          builder: (context) {
            seen.add(FlumaelTokens.of(context).ground);
            return const SizedBox();
          },
        ),
      ),
      overrides: [playerFieldColorProvider.overrideWith(() => _FieldOf(color))],
    );
    seen.clear();
    h.container.read(color.notifier).turn(const Color(0xFFD21F26));
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(seen, hasLength(PlayerSurface.steps));
    expect(
      seen.last,
      FlumaelTokens.field(const Color(0xFFD21F26), Brightness.light).ground,
    );
    await unmount(tester);
  });

  testWidgets('paused, the cover is as it was', (tester) async {
    const size = Size(1280, 800);
    final h = await pumpPlayer(
      tester,
      _open(size, PlayerView.cover),
      current: _short,
      snapshot: playing,
      size: size,
    );
    final cut = find
        .descendant(of: _cover, matching: find.byType(ClipRRect))
        .first;
    final place = tester.getRect(cut);
    void same() {
      expect(tester.getRect(cut), place);
      expect(
        tester.widget<ClipRRect>(cut).borderRadius,
        BorderRadius.circular(FlumaelShape.cover),
      );
    }

    same();
    h.player.publish(paused);
    await tester.pumpAndSettle();
    same();
    await unmount(tester);
  });

  testWidgets('the strip: a round cover, and a circle to play and to pause', (
    tester,
  ) async {
    const size = Size(390, 844);
    final h = await pumpPlayer(
      tester,
      _docked(size),
      current: _long,
      snapshot: playing,
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
    final strip = tester.getRect(find.byType(PlayerStrip));
    for (final state in [playing, paused]) {
      h.player.publish(state);
      await tester.pumpAndSettle();
      final play = tester.widget<FlumaelIconButton>(
        find.descendant(
          of: find.byType(PlayButton),
          matching: find.byType(FlumaelIconButton),
        ),
      );
      expect(play.round, isTrue);
      final rect = tester.getRect(find.byType(PlayButton));
      expect(rect.size, const Size.square(48));
      expect(strip.right - rect.right, 8);
      expect(rect.center.dy, strip.center.dy);
    }
    // The names stand over the line, both inside the pill.
    final line = tester.getRect(find.byType(PlayerLine));
    expect(line.height, 3);
    expect(
      tester.getRect(find.text(_long.artist!)).bottom,
      lessThanOrEqualTo(line.top),
    );
    expect(tester.getRect(find.text(_long.title)).top, greaterThan(strip.top));
    await unmount(tester);
  });

  testWidgets('a phone with nothing playing says it whole', (tester) async {
    const size = Size(390, 844);
    await pumpPlayer(tester, _docked(size));
    final text = tester.renderObject<RenderParagraph>(find.text('No song'));
    expect(text.didExceedMaxLines, isFalse);
    await unmount(tester);
  });

  testWidgets('the strip of a host says its room, and fits at ×1.3', (
    tester,
  ) async {
    const size = Size(390, 844);
    await pumpPlayer(
      tester,
      _docked(size),
      current: _short,
      textScale: 1.3,
      overrides: [roomHostProvider.overrideWith(_Hosting.new)],
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Friday'), findsOneWidget);
    expect(find.text(_short.artist!), findsNothing);
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('a line sung too long for one takes two, whole', (tester) async {
    Future<void> pump(String line, double scale) => pumpPlayer(
      tester,
      _open(const Size(390, 844), PlayerView.cover),
      current: track('1', lyrics: '[00:10.00]$line'),
      textScale: scale,
    );
    const long = 'E tornerò da te quando il mare avrà smesso di gridare forte';
    for (final scale in [1.0, 1.5]) {
      await pump(long, scale);
      final words = tester.renderObject<RenderParagraph>(find.text(long));
      final style = words.text.style!;
      expect(style.fontSize, 14);
      expect(words.didExceedMaxLines, isFalse);
      expect(words.size.height, greaterThan(30));
      expect(tester.takeException(), isNull);
      await unmount(tester);
    }
    await pump('Breve', 1);
    expect(tester.widget<Text>(find.text('Breve')).style!.fontSize, 16);
    await unmount(tester);
  });

  testWidgets('the artist is whole before the album is', (tester) async {
    for (final (width, album) in [
      (300.0, true),
      (165.0, true),
      (120.0, false),
    ]) {
      await pumpPlayer(
        tester,
        Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: const PlayingTitle(album: true, centred: true),
          ),
        ),
        current: track('1', artist: 'Luca Brandi', album: 'Sale e catrame'),
      );
      final artist = find.text('Luca Brandi');
      final words = tester.renderObject<RenderParagraph>(artist);
      expect(words.didExceedMaxLines, isFalse);
      expect(
        find.text('Sale e catrame'),
        album ? findsOneWidget : findsNothing,
      );
      if (album) {
        // The comma is beside the name.
        expect(
          tester.getRect(find.text(', ')).left,
          closeTo(tester.getRect(artist).right, 0.5),
        );
        expect(
          tester.getSize(find.text('Sale e catrame')).width,
          greaterThan(50),
        );
      }
      await unmount(tester);
    }
  });

  group('in a room', () {
    RoomGuestState guest(RoomPermissions may) => RoomGuestState(
      phase: RoomGuestPhase.joined,
      address: const RoomAddress('10.0.0.2'),
      memberId: 'me',
      room: RoomState(
        name: 'Friday',
        members: [
          for (final (id, name) in [
            ('a', 'Filip'),
            ('me', 'Marta'),
            ('b', 'Ada'),
          ])
            RoomMember(
              id: id,
              name: name,
              color: 1,
              device: 'PC',
              isHost: id == 'a',
              permissions: may,
            ),
        ],
      ),
    );

    for (final (name, size, build) in <(String, Size, Widget Function(Size))>[
      ('phone', const Size(390, 844), (s) => _open(s, PlayerView.cover)),
      ('low phone', const Size(360, 640), (s) => _open(s, PlayerView.cover)),
      ('wide', const Size(1280, 800), (s) => _open(s, PlayerView.cover)),
      ('low window', const Size(1280, 600), (s) => _open(s, PlayerView.cover)),
      ('column', const Size(1280, 800), _docked),
    ]) {
      for (final scale in [1.0, 1.5]) {
        testWidgets('the $name says who is there, ×$scale', (tester) async {
          await pumpPlayer(
            tester,
            build(size),
            current: _long,
            snapshot: playing,
            size: size,
            textScale: scale,
            overrides: [
              roomGuestProvider.overrideWith(
                () => RoomModeGuest(guest(RoomPermissions.listenOnly)),
              ),
            ],
          );
          expect(tester.takeException(), isNull);
          final line = find.text('Friday, 3 people');
          final artist = tester.getRect(find.text(_long.artist!).first);
          expect(tester.getRect(line).top, greaterThan(artist.bottom - 4));
          expect(find.byType(RoomAvatar), findsNWidgets(2));
          playerViewRequests.value = null;
          await tester.tap(line);
          expect(playerViewRequests.value, PlayerView.room);
          playerViewRequests.value = null;

          // One button has the whole place of the five, and says it.
          final here = tester.getRect(find.byType(HereButton));
          final bar = tester.getRect(find.byType(WavySeekBar));
          expect(find.text('Pause here'), findsOneWidget);
          expect(find.byType(SkipButton), findsNothing);
          expect(here.height.round(), anyOf(56, 64));
          if (name != 'low window') {
            expect(here.left, closeTo(bar.left, 0.01));
            expect(here.right, closeTo(bar.right, 0.01));
          }
          await unmount(tester);
        });
      }
    }

    testWidgets('a guest who has the controls has them all', (tester) async {
      await pumpPlayer(
        tester,
        _open(const Size(390, 844), PlayerView.cover),
        current: _short,
        overrides: [
          roomGuestProvider.overrideWith(
            () => RoomModeGuest(guest(RoomPermissions.all)),
          ),
        ],
      );
      expect(find.byType(HereButton), findsNothing);
      expect(find.byType(SkipButton), findsNWidgets(2));
      await unmount(tester);
    });

    testWidgets('outside one there is no line', (tester) async {
      await pumpPlayer(
        tester,
        _open(const Size(390, 844), PlayerView.cover),
        current: _short,
      );
      expect(tester.getSize(find.byType(RoomLine)).height, 0);
      await unmount(tester);
    });
  });

  testWidgets('a long title takes two lines, a short one stands on the last', (
    tester,
  ) async {
    final h = await pumpPlayer(
      tester,
      _open(const Size(390, 844), PlayerView.cover),
      current: _short,
    );
    final short = tester.getRect(find.text(_short.title));
    h.current.value = _long;
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final long = tester.getRect(find.text(_long.title));
    expect(long.height, greaterThan(short.height * 1.3));
    expect(long.bottom, closeTo(short.bottom, 1));
    await unmount(tester);
  });

  group('the column in any window', () {
    for (final height in [600.0, 700.0, 800.0, 1100.0]) {
      testWidgets('$height high: whole rows of what plays next', (
        tester,
      ) async {
        final size = Size(1280, height);
        await pumpPlayer(
          tester,
          _docked(size),
          current: _short,
          queue: [_short, for (var i = 3; i < 12; i++) track('$i')],
          size: size,
        );
        expect(tester.takeException(), isNull);
        final foot = tester.getRect(find.byTooltip('Queue')).top;
        for (final row in find.byType(QueueRow).evaluate()) {
          expect(
            tester.getRect(find.byWidget(row.widget)).bottom,
            lessThanOrEqualTo(foot),
          );
        }
        await unmount(tester);
      });
    }

    testWidgets('a tall one shows them, and a tap plays from one', (
      tester,
    ) async {
      const size = Size(1280, 1100);
      final h = await pumpPlayer(
        tester,
        _docked(size),
        current: _short,
        queue: [_short, _long, track('3')],
        size: size,
      );
      expect(find.byType(QueueRow), findsNWidgets(2));
      await tester.tap(find.text('Song 3'));
      expect(h.player.calls, ['skip 2']);
      await unmount(tester);
    });
  });

  for (final (size, scale) in const [
    (Size(390, 844), 1.5),
    (Size(390, 844), 2.0),
    (Size(348, 800), 2.0),
  ]) {
    testWidgets('$size, text ×$scale: in the queue the length goes before the '
        'name does', (tester) async {
      final long = track(
        '1',
        title: 'Un posto al sole che nessuno conosce',
        artist: 'Aurora Borealis Symphony Orchestra',
      );
      final short = track('2', title: 'Miraggi', artist: 'Sale');
      await pumpPlayer(
        tester,
        const PlayerQueue(),
        current: _short,
        queue: [_short, long, short],
        size: size,
        textScale: scale,
      );
      expect(tester.takeException(), isNull);
      final rows = [
        for (final e in find.byType(QueueRow).evaluate()) e.size!.height,
      ];
      expect(rows.first, rows.last);
      expect(find.text('Sale, 3:20'), findsOneWidget);
      expect(find.text('3:20'), findsNothing);
      expect(find.text('Aurora Borealis Symphony Orchestra'), findsOneWidget);
      for (final name in [long.title, short.title]) {
        final text = tester.renderObject<RenderParagraph>(find.text(name));
        // No line ends inside a word.
        final lines = text.getBoxesForSelection(
          TextSelection(baseOffset: 0, extentOffset: name.length),
        );
        for (final line in lines.skip(1)) {
          final at = text.getPositionForOffset(line.toRect().centerLeft).offset;
          expect(name[at - 1], ' ', reason: '$name at $at');
        }
      }
      // The heading's two lines stand one under the other, whole.
      final title = tester.getRect(find.text('Up next'));
      final note = tester.renderObject<RenderParagraph>(
        find.textContaining('2 songs'),
      );
      expect(note.didExceedMaxLines, isFalse);
      expect(note.localToGlobal(Offset.zero).dy, closeTo(title.bottom, 1));
      await unmount(tester);
    });
  }

  testWidgets('the wide player fits the narrowest window that has it', (
    tester,
  ) async {
    const size = Size(1040, 700);
    await pumpPlayer(
      tester,
      _open(size, PlayerView.queue),
      current: _long,
      size: size,
    );
    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byType(FlumaelSlider)).width,
      greaterThan(60),
      reason: 'a bar one can aim at',
    );
    await unmount(tester);
  });

  for (final size in const [
    Size(1040, 700),
    Size(1280, 800),
    Size(1920, 1080),
    // One row.
    Size(1040, 600),
    Size(1280, 600),
  ]) {
    testWidgets('$size: the volume opens in its own room', (tester) async {
      await pumpPlayer(
        tester,
        _open(size, PlayerView.cover),
        current: _long,
        size: size,
      );
      final row = size.height < 640;
      final volume = find.byKey(const ValueKey('player_volume_button'));
      expect(tester.getSize(volume).width, FlumaelTokens.controlL);
      Map<String, Rect> others() => {
        for (final (name, at) in [
          ('close', find.byIcon(AppIcons.close_fullscreen)),
          ('menu', find.byType(PlayingMenu)),
          ('play', find.byType(PlayButton)),
          if (!row) ('heart', find.byType(PlayingHeart)),
          if (!row) ('bar', find.byType(PlayerProgress)),
          if (!row) ('names', find.byType(PlayingTitle)),
        ])
          name: tester.getRect(at),
      };
      final before = others();
      await tester.tap(volume);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      final open = tester.getRect(volume);
      expect(open.width, inInclusiveRange(120, PlayerVolumeButton.most));
      expect(others(), before);
      expect(
        tester.getSize(find.byType(PlayerProgress)).width,
        greaterThanOrEqualTo(119.5),
      );
      expect(open.overlaps(tester.getRect(find.byType(PlayingTitle))), isFalse);
      expect(
        open.overlaps(tester.getRect(find.byType(PlayerTransport))),
        isFalse,
      );
      if (!row) {
        // It lies over the heart, which does not answer meanwhile.
        expect(open.contains(before['heart']!.center), isTrue);
        expect(find.byIcon(AppIcons.favorite_line).hitTestable(), findsNothing);
      }
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });
  }

  testWidgets('a low window: the bar has a third of the one row', (
    tester,
  ) async {
    const size = Size(1280, 600);
    await pumpPlayer(
      tester,
      _open(size, PlayerView.cover),
      current: _long,
      size: size,
    );
    final bar = tester.getRect(find.byType(PlayerProgress));
    final row = tester
        .getRect(find.byType(PlayingTitle))
        .expandToInclude(
          tester.getRect(find.byIcon(AppIcons.close_fullscreen)),
        );
    expect(bar.width, greaterThanOrEqualTo(row.width / 3));
    expect(
      tester.getSize(find.byType(PlayerTransport)).width,
      greaterThanOrEqualTo(220 + PlayerTransport.modesWidth),
    );
    // The line is level with the buttons at its two sides.
    expect(
      tester.getRect(find.byType(WavySeekBar)).center.dy,
      closeTo(tester.getRect(find.byType(PlayButton)).center.dy, 0.01),
    );
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  for (final width in [390.0, 600.0, 768.0, 1024.0]) {
    testWidgets('$width wide: what is over the raised sheet is on its line', (
      tester,
    ) async {
      final size = Size(width, 1100);
      await pumpPlayer(
        tester,
        OpenPlayer(
          view: PlayerView.queue,
          onView: (_) {},
          onClose: () {},
          wide: false,
        ),
        current: _short,
        size: size,
      );
      expect(
        tester.getRect(find.byType(TrackDeck)).left,
        closeTo(tester.getRect(find.byType(PlayerPages)).left, 0.5),
      );
      await unmount(tester);
    });
  }

  for (final size in const [
    Size(1040, 700),
    Size(1180, 820),
    Size(1440, 900),
    Size(1920, 1080),
    Size(2560, 1440),
  ]) {
    testWidgets('$size: Play is on the window\'s axis, under the cover', (
      tester,
    ) async {
      final h = await pumpPlayer(
        tester,
        _open(size, PlayerView.cover),
        current: _short,
        size: size,
      );
      final cover = tester.getRect(find.byType(PlayingCover));
      final bar = tester.getRect(find.byType(PlayerProgress));
      final all = tester.getRect(find.byType(PlayerTransport));
      final play = tester.getRect(find.byType(PlayButton));
      expect(play.center.dx, closeTo(size.width / 2, 0.01));
      for (final part in [bar, all]) {
        expect(part.left, closeTo(cover.left, 0.01));
        expect(part.right, closeTo(cover.right, 0.01));
      }
      expect(bar.bottom, lessThan(all.top));
      // Shuffle and repeat are the transport's ends, as in the column.
      expect(tester.getRect(find.byType(ShuffleButton)).left, all.left);
      expect(tester.getRect(find.byType(RepeatButton)).right, all.right);
      // The bar's line is as far from the cover as Play from the window's edge.
      final over =
          tester.getRect(find.byType(WavySeekBar)).center.dy - cover.bottom;
      final under = size.height - play.bottom;
      // The largest cover has room to spare.
      expect(
        over,
        cover.width < 1080 ? closeTo(under, 0.01) : greaterThan(under),
      );
      // The names and the tools stand at its sides, on its line.
      final names = tester
          .getRect(
            find.descendant(
              of: find.byType(PlayingTitle),
              matching: find.text(_short.title),
            ),
          )
          .expandToInclude(tester.getRect(find.byType(TrackByline)));
      expect(names.center.dy, closeTo(play.center.dy, 1));
      expect(names.right, lessThan(all.left));
      final glyphs = [
        AppIcons.favorite_line,
        AppIcons.volume_up,
        AppIcons.more_horiz,
        AppIcons.close_fullscreen,
      ].map((icon) => tester.getRect(find.byIcon(icon))).toList();
      for (final glyph in glyphs) {
        expect(glyph.center.dy, closeTo(play.center.dy, 0.01));
        expect(glyph.left, greaterThan(all.right));
      }
      for (var i = 1; i < glyphs.length; i++) {
        expect(
          glyphs[i].center.dx - glyphs[i - 1].center.dx,
          closeTo(52, 0.01),
        );
      }
      expect(size.width - glyphs.last.right, closeTo(40, 0.01));
      h.current.value = _long;
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(tester.getRect(find.byType(PlayButton)), play);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });
  }

  group('a wide window: the cover alone, or beside a page', () {
    const size = Size(1280, 800);
    final cover = _cover;
    final page = find.byType(PlayerQueue);
    final midMove = FlumaelMotion.surfaceIn ~/ 4;

    Future<void> pump(
      WidgetTester tester, {
      PlayerView initial = PlayerView.cover,
      bool reduceMotion = false,
    }) => pumpPlayer(
      tester,
      _Held(initial),
      current: _short,
      queue: [_short, _long],
      size: size,
      reduceMotion: reduceMotion,
    );

    void show(WidgetTester tester, PlayerView view) =>
        tester.state<_HeldState>(find.byType(_Held)).show(view);

    testWidgets('alone it is large, in the middle, and no page is built', (
      tester,
    ) async {
      await pump(tester);
      final rect = tester.getRect(cover);
      expect(rect.center.dx, size.width / 2);
      expect(rect.width, rect.height);
      expect(rect.width, inInclusiveRange(520, 640));
      expect(page, findsNothing);
      await unmount(tester);
    });

    testWidgets('never past 1080', (tester) async {
      await pumpPlayer(
        tester,
        const _Held(),
        current: _short,
        size: const Size(2560, 1700),
      );
      expect(tester.getSize(cover), const Size.square(1080));
      await unmount(tester);
    });

    testWidgets('a very wide window: the pair stands in its middle', (
      tester,
    ) async {
      await pumpPlayer(
        tester,
        const _Held(PlayerView.queue),
        current: _short,
        queue: [_short, _long],
        size: const Size(2560, 1200),
      );
      final left = tester.getRect(cover);
      // The page's rows hang 24 outside its words.
      final right = tester.getRect(page).deflate(24);
      expect(left.left, closeTo(2560 - right.right, 0.6));
      expect(left.width, closeTo(right.width, 0.6));
      await unmount(tester);
    });

    testWidgets('it opens on the page asked for, at rest', (tester) async {
      await pump(tester, initial: PlayerView.queue);
      final rect = tester.getRect(cover);
      expect(rect.left, lessThan(100));
      expect(page, findsOneWidget);
      await tester.pumpAndSettle();
      expect(tester.getRect(cover), rect);
      await unmount(tester);
    });

    testWidgets('a word brings its page, the same word the cover back', (
      tester,
    ) async {
      await pump(tester);
      final alone = tester.getRect(cover);
      final below = tester.getRect(find.byType(PlayerProgress));

      await tester.tap(find.text('Queue'));
      await tester.pump();
      await tester.pump(midMove);
      final midway = tester.getRect(cover);
      final arriving = tester.getRect(page);
      await tester.pumpAndSettle();
      final beside = tester.getRect(cover);
      expect(midway.left, inExclusiveRange(beside.left, alone.left));
      expect(midway.width, inExclusiveRange(beside.width, alone.width));
      expect(midway.center.dy, closeTo(alone.center.dy, 0.01));
      expect(tester.getRect(page), arriving, reason: 'its final place');
      expect(arriving.left, greaterThan(beside.right));

      await tester.tap(find.text('Queue'));
      await tester.pump();
      await tester.pump(midMove);
      expect(
        tester.getRect(cover).left,
        inExclusiveRange(beside.left, alone.left),
      );
      expect(tester.getRect(page), arriving, reason: 'it leaves in place');
      await tester.pumpAndSettle();
      expect(tester.getRect(cover), alone);
      expect(page, findsNothing);
      expect(tester.getRect(find.byType(PlayerProgress)), below);
      await unmount(tester);
    });

    testWidgets('turned round half way, it goes back from where it is', (
      tester,
    ) async {
      await pump(tester);
      final alone = tester.getRect(cover);
      await tester.tap(find.text('Queue'));
      await tester.pump();
      await tester.pump(midMove);
      final midway = tester.getRect(cover);
      await tester.tap(find.text('Queue'));
      await tester.pump();
      expect(tester.getRect(cover).left, closeTo(midway.left, 0.01));
      // It has a speed: it slows down, turns once, and never goes there.
      final least = midway.left - alone.width / 10;
      var last = midway.left;
      var back = false;
      while (tester.hasRunningAnimations) {
        await tester.pump(const Duration(milliseconds: 4));
        final left = tester.getRect(cover).left;
        expect(left, greaterThan(least));
        if (back) expect(left, greaterThanOrEqualTo(last));
        back = left > last;
        last = left;
      }
      expect(tester.getRect(cover), alone);
      expect(page, findsNothing);
      await unmount(tester);
    });

    testWidgets('a leaving page has no focus, no pointer, no semantics', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pump(tester, initial: PlayerView.queue);
      await tester.pumpAndSettle();
      final row = find.descendant(of: page, matching: find.text(_long.title));
      expect(find.semantics.byLabel(RegExp('Un posto')), findsWidgets);
      final inPage = Focus.of(tester.element(row))..requestFocus();
      await tester.pump();
      expect(inPage.hasFocus, isTrue);

      show(tester, PlayerView.cover);
      await tester.pump();
      await tester.pump(midMove);
      expect(row, findsOneWidget);
      expect(row.hitTestable(), findsNothing);
      expect(inPage.hasFocus, isFalse);
      expect(find.semantics.byLabel(RegExp('Un posto')), findsNothing);
      handle.dispose();
      await unmount(tester);
    });

    testWidgets('reduced motion: the cover is there at once', (tester) async {
      await pump(tester, reduceMotion: true);
      final alone = tester.getRect(cover);
      await tester.tap(find.text('Queue'));
      await tester.pump();
      final swapped = tester.getRect(cover);
      expect(swapped.left, lessThan(100));
      await tester.pump(FlumaelMotion.micro);
      expect(tester.getRect(cover), swapped);
      await tester.tap(find.text('Queue'));
      await tester.pump();
      expect(tester.getRect(cover), alone);
      await tester.pumpAndSettle();
      expect(page, findsNothing);
      await unmount(tester);
    });

    testWidgets('the keyboard chooses a word, and chooses it again', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pump(tester);
      Tristate chosen() => tester
          .getSemantics(find.text('Queue'))
          .getSemanticsData()
          .flagsCollection
          .isSelected;
      expect(chosen(), isNot(Tristate.isTrue));
      Focus.of(tester.element(find.text('Queue'))).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(page, findsOneWidget);
      expect(chosen(), Tristate.isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(page, findsNothing);
      expect(chosen(), isNot(Tristate.isTrue));
      handle.dispose();
      await unmount(tester);
    });

    testWidgets('a narrower window keeps the view', (tester) async {
      await pump(tester, initial: PlayerView.queue);
      tester.view.physicalSize = const Size(900, 800);
      await tester.pumpAndSettle();
      expect(page, findsOneWidget);
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(page, findsOneWidget);
      show(tester, PlayerView.cover);
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(900, 800);
      await tester.pumpAndSettle();
      expect(cover, findsOneWidget);
      expect(page, findsNothing);
      await unmount(tester);
    });

    testWidgets('growing asks for no other bitmap', (tester) async {
      final bytes = File('test/fixtures/audio/cover.jpg').readAsBytesSync();
      await pumpPlayer(
        tester,
        const _Held(),
        current: _short.copyWith(serverId: 's1'),
        size: size,
        overrides: [
          artworkBytesProvider.overrideWith((ref, artwork) async => bytes),
        ],
      );
      await tester.pump();
      ImageProvider image() => tester
          .widget<Image>(
            find.descendant(of: cover, matching: find.byType(Image)),
          )
          .image;
      final first = image();
      await tester.tap(find.text('Info'));
      for (var i = 0; i < 25; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(image(), first);
      }
      await unmount(tester);
    });
  });

  for (final reduce in [false, true]) {
    testWidgets('the open player called back to its cover half way '
        '${reduce ? 'is there at once' : 'keeps its speed'}', (tester) async {
      await pumpPlayer(
        tester,
        const _Held(),
        current: track('1'),
        queue: [track('1'), track('2')],
        size: const Size(1280, 800),
        reduceMotion: reduce,
      );
      final held = tester.state<_HeldState>(find.byType(_Held));
      double width() => tester.getRect(_cover).width;
      final alone = width();
      held.show(PlayerView.queue);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(width(), lessThan(alone));
      Future<void> back() async => held.show(PlayerView.cover);
      if (reduce) {
        await back();
        await tester.pump();
        expect(width(), alone);
      } else {
        await expectKeepsItsSpeed(tester, width, back);
      }
      await tester.pumpAndSettle();
      expect(width(), alone);
      await unmount(tester);
    });
  }
}
