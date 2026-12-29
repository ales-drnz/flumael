// The colour of a page's header: what is playing, and the page's own cover
// once that is what plays.
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/player/providers/album_tint_provider.dart';
import 'package:flumael/player/providers/player_field_color_provider.dart';
import 'package:flumael/player/widgets/album_tint_scope.dart';
import 'package:flumael/shared/providers/cover_color_provider.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/providers/theme_controller.dart';
import 'package:flumael/shared/widgets/flumael/cover_scope.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

ArtworkRef _cover(String id) => ArtworkRef(serverId: 's', itemId: id);

const _colours = <String, Color?>{
  'navy': Color(0xFF1D3557),
  'red': Color(0xFFD21F26),
  'grey': null,
};

final _playing = NotifierProvider<_Playing, String?>(_Playing.new);

class _Playing extends Notifier<String?> {
  @override
  String? build() => null;

  void play(String? id) => state = id;
}

void main() {
  late ProviderContainer container;
  late FlumaelTokens header;

  /// A page of the navy album, while [playing] plays.
  Future<void> pump(WidgetTester tester, {String? playing}) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        playingArtworkProvider.overrideWith((ref) {
          final id = ref.watch(_playing);
          return id == null ? null : _cover(id);
        }),
        coverColorProvider.overrideWith(
          (ref, artwork) => _colours[(artwork! as SingleArtworkRef).itemId],
        ),
      ],
    );
    addTearDown(container.dispose);
    container.read(_playing.notifier).play(playing);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (_, child) => AlbumTintScope(child: child!),
          home: CoverScope.header(
            artwork: _cover('navy'),
            child: Builder(
              builder: (context) {
                header = FlumaelTokens.of(context);
                return const SizedBox();
              },
            ),
          ),
        ),
      ),
    );
    // Past the wait for the queue of the last launch.
    await tester.pump(AlbumTint.restoring);
    await tester.pumpAndSettle();
  }

  Future<void> play(WidgetTester tester, String? id) async {
    container.read(_playing.notifier).play(id);
    await tester.pump();
    await tester.pump(AlbumTintScope.rest);
    await tester.pumpAndSettle();
  }

  Color groundOf(String id) => AlbumTones.of(
    _colours[id],
    Brightness.light,
  ).$1.accentedBy(_colours[id]).onHeader.ground;
  final quiet = FlumaelTokens.light.onSheet.ground;
  final own = FlumaelTokens.light.accentedBy(_colours['navy']).onHeader.ground;

  testWidgets('it is what is playing, then its own once played', (
    tester,
  ) async {
    await pump(tester, playing: 'red');
    expect(header.ground, groundOf('red'));

    await play(tester, 'navy');
    expect(header.ground, groundOf('navy'));

    await play(tester, 'red');
    expect(header.ground, groundOf('red'));
  });

  testWidgets('a grey cover playing leaves it grey', (tester) async {
    await pump(tester, playing: 'grey');
    expect(header.ground, quiet);
  });

  testWidgets('with nothing playing it is its own', (tester) async {
    await pump(tester);
    expect(header.ground, own);
  });

  testWidgets('with the app in greys it is its own', (tester) async {
    await pump(tester, playing: 'red');
    await container
        .read(themeControllerProvider.notifier)
        .setAlbumColour(AlbumColour.player);
    await tester.pump(AlbumTintScope.rest);
    await tester.pumpAndSettle();
    expect(header.ground, own);
  });

  testWidgets('its own album starting changes nothing', (tester) async {
    await pump(tester);
    container.read(_playing.notifier).play('navy');
    final starting = header.ground;
    for (var i = 0; i < 80; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(header.ground, starting);
    }
    await tester.pumpAndSettle();
    expect(header.ground, groundOf('navy'));
  });
}
