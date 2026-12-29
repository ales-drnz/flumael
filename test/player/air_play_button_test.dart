// The button for the system's outputs: only on iPhone and iPad, among the
// player's tools, saying where the sound goes.

import 'package:flumael/player/audio/providers/air_play_provider.dart';
import 'package:flumael/player/providers/player_view_requests.dart';
import 'package:flumael/player/widgets/player/air_play_button.dart';
import 'package:flumael/player/widgets/player/open_player.dart';
import 'package:flumael/player/widgets/player/player_progress.dart';
import 'package:flumael/player/widgets/player/player_track.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/real_fonts.dart';
import 'player_harness.dart';

const _name = 'Living room and kitchen, the large speakers';
final _ios = TargetPlatformVariant.only(TargetPlatform.iOS);
final _button = find.byType(AirPlayButton);

void main() {
  setUpAll(loadRealFonts);
  setUp(() => OpenPlayer.showsVolume = false);
  tearDown(() => OpenPlayer.showsVolume = true);

  Widget open(Size size) => OpenPlayer(
    view: PlayerView.cover,
    onView: (_) {},
    onClose: () {},
    wide: size.width >= 1040,
  );

  void answer(WidgetTester tester, String? output) {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      AirPlayOutput.channel,
      (call) async => call.method == 'output' ? output : null,
    );
    addTearDown(
      () => messenger.setMockMethodCallHandler(AirPlayOutput.channel, null),
    );
  }

  /// The system says that the sound goes to [output].
  Future<void> turn(WidgetTester tester, String? output) async {
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      AirPlayOutput.channel.name,
      const StandardMethodCodec().encodeMethodCall(
        MethodCall('output', output),
      ),
      (_) {},
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  for (final size in const [Size(390, 844), Size(1280, 800)]) {
    testWidgets('${size.width.round()}: nowhere but on iPhone and iPad', (
      tester,
    ) async {
      await pumpPlayer(tester, open(size), current: track('1'), size: size);
      expect(_button, findsNothing);
      expect(find.byIcon(AppIcons.airplay), findsNothing);
      await unmount(tester);
    }, variant: TargetPlatformVariant.all(excluding: {TargetPlatform.iOS}));
  }

  for (final (size, scale) in const [
    (Size(320, 568), 1.0),
    (Size(320, 693), 2.0),
    (Size(390, 844), 1.0),
    (Size(390, 844), 2.0),
    (Size(768, 1024), 1.0),
    (Size(1024, 768), 1.0),
    (Size(1024, 1366), 2.0),
    (Size(1040, 800), 1.0),
    (Size(1080, 810), 1.6),
    (Size(1180, 820), 1.0),
    (Size(1376, 1032), 1.0),
    (Size(1920, 1080), 1.0),
    (Size(1180, 600), 1.0),
  ]) {
    testWidgets('$size, text ×$scale: beside the other tools, no overflow', (
      tester,
    ) async {
      await pumpPlayer(
        tester,
        open(size),
        current: track('1'),
        size: size,
        textScale: scale,
      );
      final wide = size.width >= 1040;
      final menu = find.byType(PlayingMenu);
      final gap = wide ? 4.0 : FlumaelTokens.inlineGap;
      void stands() {
        expect(tester.takeException(), isNull);
        final at = tester.getRect(_button);
        final next = tester.getRect(menu);
        expect(at.height, next.height);
        expect(at.center.dy, next.center.dy);
        expect(next.left - at.right, closeTo(gap, 0.01));
        if (wide) {
          final before = tester.getRect(
            find.byKey(const ValueKey('player_volume_button')),
          );
          expect(at.left - before.right, closeTo(gap, 0.01));
          expect(
            tester.getRect(find.byType(PlayerProgress)).width,
            greaterThanOrEqualTo(120),
          );
        } else {
          final close = tester.getRect(
            find.widgetWithIcon(
              FlumaelIconButton,
              AppIcons.keyboard_arrow_down,
            ),
          );
          expect(at.left - close.right, greaterThanOrEqualTo(gap));
        }
      }

      stands();
      expect(tester.getSize(_button), const Size.square(48));
      final glyph = tester.getCenter(find.byIcon(AppIcons.airplay));
      expect(glyph, tester.getCenter(_button));

      await turn(tester, _name);
      stands();
      final named = tester.getSize(_button);
      final at = tester.getRect(_button);
      expect(
        tester.getCenter(find.byIcon(AppIcons.airplay)),
        at.topLeft + const Offset(24, 24),
      );
      // Whether there is room for the name is the window's to say.
      if (!wide || size.width >= 1440 || size.height < 640) {
        expect(tester.getCenter(find.text(_name)).dy, at.center.dy);
        expect(named.width, greaterThan(48 + AirPlayButton.leastName));
      } else {
        expect(find.text(_name), findsNothing);
        expect(named, const Size.square(48));
      }

      if (wide) {
        await tester.tap(find.byKey(const ValueKey('player_volume_button')));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        stands();
      }

      await turn(tester, null);
      expect(tester.getSize(_button), const Size.square(48));
      expect(find.text(_name), findsNothing);
      await unmount(tester);
    }, variant: _ios);
  }

  testWidgets('says where the sound goes already, and what changes', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    answer(tester, 'Kitchen');
    await pumpPlayer(
      tester,
      open(const Size(390, 844)),
      current: track('1'),
      locale: const Locale('it'),
    );
    await tester.pump(const Duration(seconds: 1));
    Matcher says(String value) => isSemantics(
      label: 'Ascolta altrove con AirPlay',
      value: value,
      isButton: true,
    );
    final node = find.bySemanticsLabel('Ascolta altrove con AirPlay');
    expect(tester.getSemantics(node), says('Kitchen'));
    expect(find.text('Kitchen'), findsOneWidget);
    await turn(tester, 'Bedroom');
    expect(tester.getSemantics(node), says('Bedroom'));
    await turn(tester, null);
    expect(tester.getSemantics(node), says(''));
    await unmount(tester);
    semantics.dispose();
  }, variant: _ios);
}
