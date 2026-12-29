import 'dart:io';

import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/player/providers/album_tint_provider.dart';
import 'package:flumael/player/widgets/album_tint_scope.dart';
import 'package:flumael/shared/providers/cover_color_provider.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/widgets/flumael/cover_scope.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/rebuilds.dart';

const _teal = Color(0xFF39B8B0);
const _red = Color(0xFFD21F26);
const _navy = Color(0xFF1D3557);

class _Tint extends AlbumTint {
  @override
  Color? build() => _teal;

  void turn(Color? color) => state = color;
}

void main() {
  group('two sets', () {
    test('worked out from one colour are one', () {
      final a = FlumaelTokens.onField(_navy);
      final b = FlumaelTokens.onField(_navy);
      expect(identical(a, b), isFalse);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      final page = AlbumTones.of(_teal, Brightness.light).$1;
      expect(page.accentedBy(_red), page.accentedBy(_red));
      expect(page.onPhone, isNot(page));
      expect(FlumaelTokens.light, isNot(FlumaelTokens.dark));
      expect(a, isNot(FlumaelTokens.onField(_red)));
    });

    test('are compared by every colour they have', () {
      final source = File('lib/theme/flumael_tokens.dart').readAsStringSync();
      final body = source.substring(
        source.indexOf('class FlumaelTokens {'),
        source.indexOf('FlumaelTokens._({'),
      );
      final fields = [
        for (final m in RegExp(
          r'^  final (\w+) ([^;=]+);',
          multiLine: true,
        ).allMatches(body))
          for (final name in m.group(2)!.split(',')) (m.group(1)!, name.trim()),
      ];
      expect(fields.where((f) => f.$1 != 'Color'), [
        ('Brightness', 'brightness'),
      ]);
      final list = RegExp(
        r'_colors => \[([^\]]+)\]',
      ).firstMatch(source)!.group(1)!;
      expect([for (final n in list.split(',')) n.trim()]..remove(''), [
        for (final (type, name) in fields)
          if (type == 'Color') name,
      ]);
    });
  });

  testWidgets('a set worked out again starts no fade', (tester) async {
    late StateSetter again;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          again = setState;
          return TokenFade(
            tokens: FlumaelTokens.onField(_navy),
            child: const SizedBox(),
          );
        },
      ),
    );
    again(() {});
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  group('a cover on a tinted page', () {
    late _Tint tint;
    late FlumaelTokens page;
    late FlumaelTokens set;
    late int builds;
    final cover = ValueNotifier<Color?>(_navy);

    Future<void> pump(WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      tint = _Tint();
      cover.value = _navy;
      builds = 0;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            albumTintProvider.overrideWith(() => tint),
            coverColorProvider.overrideWith((ref, artwork) {
              void changed() => ref.invalidateSelf();
              cover.addListener(changed);
              ref.onDispose(() => cover.removeListener(changed));
              return cover.value;
            }),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            builder: (context, child) => AlbumTintScope(child: child!),
            home: CoverScope(
              artwork: const ArtworkRef(serverId: 's', itemId: 'a'),
              child: Builder(
                builder: (context) {
                  builds++;
                  page = FlumaelTokens.page(context);
                  set = FlumaelTokens.of(context);
                  return const SizedBox();
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      builds = 0;
    }

    testWidgets('goes with the page, step by step', (tester) async {
      await pump(tester);
      tint.turn(_red);
      await tester.pump();
      await tester.pump(AlbumTintScope.rest);
      final frames = await rebuildsDuring(() async {
        for (var i = 0; i < 90; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          expect(set, page.accentedBy(_navy));
        }
      });
      expect(builds, inInclusiveRange(8, AlbumTintScope.steps));
      expect(frames[TokenFade], lessThanOrEqualTo(AlbumTintScope.steps));
    });

    testWidgets('fades when its own colour changes', (tester) async {
      await pump(tester);
      final from = set;
      cover.value = _red;
      await tester.pump();
      await tester.pump();
      await tester.pump(FlumaelMotion.field ~/ 4);
      final to = page.accentedBy(_red);
      expect(set, isNot(from));
      expect(set, isNot(to));
      await tester.pump(FlumaelMotion.field);
      expect(set, to);
      await tester.pumpAndSettle();
    });
  });
}
