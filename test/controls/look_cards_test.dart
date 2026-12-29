// The looks chosen by their pictures: what was saved before is still chosen, and
// a keyboard and a screen reader can choose too.

import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/providers/player_field_color_provider.dart';
import 'package:flumael/shared/providers/cover_color_provider.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/providers/theme_controller.dart';
import 'package:flumael/shared/widgets/flumael/look_cards.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/theme/field_color.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<ProviderContainer> container([
    Map<String, Object> saved = const {},
    Color? playing,
  ]) async {
    SharedPreferences.setMockInitialValues(saved);
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        playingArtworkProvider.overrideWithValue(
          const ArtworkRef(serverId: 's', itemId: 'a'),
        ),
        coverColorProvider.overrideWith((ref, artwork) => playing),
      ],
    );
    addTearDown(c.dispose);
    c.listen(themeControllerProvider, (_, _) {});
    return c;
  }

  AlbumColour colour(ProviderContainer c) =>
      c.read(themeControllerProvider).albumColour;

  for (final (cover, everywhere, want) in const [
    (null, null, AlbumColour.everywhere),
    (false, false, AlbumColour.everywhere),
    (false, true, AlbumColour.player),
    (null, true, AlbumColour.player),
    (true, false, AlbumColour.off),
    (true, true, AlbumColour.off),
  ]) {
    test('saved as two switches, off: $cover and $everywhere', () async {
      final c = await container({
        'disable_dynamic_gradient': ?cover,
        'disable_album_tint': ?everywhere,
      });
      expect(colour(c), want);
    });
  }

  test('each choice is there at the next launch', () async {
    for (final want in AlbumColour.values) {
      final c = await container();
      await c.read(themeControllerProvider.notifier).setAlbumColour(want);
      c.invalidate(themeControllerProvider);
      expect(colour(c), want);
    }
  });

  Future<ProviderContainer> pump(WidgetTester tester, {Color? playing}) async {
    final c = await container(const {}, playing);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(
            body: SizedBox(
              width: 390,
              child: Column(children: [ThemeCards(), AlbumColourCards()]),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return c;
  }

  testWidgets('chosen from the keyboard', (tester) async {
    final c = await pump(tester);
    // Past the three themes, to the first colour.
    for (var i = 0; i < 4; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(colour(c), AlbumColour.off);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(colour(c), AlbumColour.player);
  });

  for (final (name, playing, want) in const [
    ('of the cover that plays', Color(0xFF1E7A4C), Color(0xFF1E7A4C)),
    ('of a grey cover too', Color(0xFF808080), Color(0xFF808080)),
    ('invented with none', null, exampleCover),
  ]) {
    testWidgets('the pictures are in the colour $name', (tester) async {
      await pump(tester, playing: playing);
      for (final picture in find.byType(CustomPaint).evaluate()) {
        final painter = (picture.widget as CustomPaint).painter;
        if ('${painter.runtimeType}' != '_MiniaturePainter') continue;
        expect(
          picture.renderObject,
          paints
            // The window's ground, then the cover.
            ..rect()
            ..rect(color: want),
        );
      }
    });
  }

  testWidgets('a screen reader hears a group and what is chosen', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);
    expect(find.bySemanticsLabel('Album colour'), findsOneWidget);
    for (final (label, chosen) in [('Off', false), ('Everywhere', true)]) {
      expect(
        tester.getSemantics(find.bySemanticsLabel(label)),
        isSemantics(
          label: label,
          isButton: true,
          isInMutuallyExclusiveGroup: true,
          hasSelectedState: true,
          isSelected: chosen,
          hasTapAction: true,
        ),
      );
    }
    const all =
        'The whole app takes on the colour of the album that is playing';
    expect(find.bySemanticsLabel(all), findsOneWidget);
    expect(
      find.bySemanticsLabel('The app and the player stay grey'),
      findsNothing,
    );
    semantics.dispose();
  });
}
