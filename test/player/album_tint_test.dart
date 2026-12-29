import 'package:flumael/player/providers/album_tint_provider.dart';
import 'package:flumael/player/widgets/album_tint_scope.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _teal = Color(0xFF39B8B0);
const _red = Color(0xFFD21F26);
const _navy = Color(0xFF1D3557);

class _Tint extends AlbumTint {
  @override
  Color? build() => _teal;

  void turn(Color? color) => state = color;
}

/// The whole app follows the album: when, how, and at what cost.
void main() {
  late _Tint tint;
  late int builds;
  late FlumaelTokens page;

  Future<void> pump(WidgetTester tester, {bool dark = false}) async {
    tint = _Tint();
    builds = 0;
    final probe = Builder(
      builder: (context) {
        builds++;
        page = FlumaelTokens.of(context);
        return const SizedBox();
      },
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [albumTintProvider.overrideWith(() => tint)],
        child: MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          builder: (context, child) => AlbumTintScope(child: child!),
          home: probe,
        ),
      ),
    );
  }

  Color ground(Color? c) => AlbumTones.of(c, Brightness.light).$1.ground;

  testWidgets('it opens in its colour, with no grey first', (tester) async {
    await pump(tester);
    expect(page.ground, ground(_teal));
    expect(builds, 1);
  });

  testWidgets('a new album turns it in steps, once the colour has stayed', (
    tester,
  ) async {
    await pump(tester);
    tint.turn(_navy);
    await tester.pump();
    // Skipped past.
    await tester.pump(const Duration(milliseconds: 150));
    tint.turn(_red);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(page.ground, ground(_teal));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pumpAndSettle(const Duration(milliseconds: 8));
    expect(page.ground, ground(_red));
    expect(builds, lessThanOrEqualTo(1 + AlbumTintScope.steps));
  });

  testWidgets('nothing playing gives the greys back', (tester) async {
    await pump(tester);
    tint.turn(null);
    await tester.pump();
    await tester.pump(AlbumTintScope.rest);
    await tester.pumpAndSettle();
    expect(page, same(FlumaelTokens.light));
  });
}
