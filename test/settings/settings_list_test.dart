// Settings on a phone: the server in use, then a row for each page in groups,
// with how it is set now. A link into a section opens its page over the list.

import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/infrastructure/storage/storage_usage.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/shared/providers/theme_controller.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/shared/widgets/flumael/section_tabs.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/views/home/providers/home_settings_provider.dart';
import 'package:flumael/views/settings/settings_list.dart';
import 'package:flumael/views/settings/settings_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../library/library_harness.dart';

class _NoPlayback implements PlaybackService {
  @override
  Future<void> updateSettings(Map<String, dynamic> extras) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  late GoRouter router;

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(393, 1400),
    double textScale = 1,
  }) async {
    router = GoRouter(
      initialLocation: '/settings',
      routes: [
        GoRoute(
          path: '/settings',
          builder: (_, state) =>
              SettingsScreen(initialTab: state.uri.queryParameters['tab']),
          routes: [
            for (final (path, name) in const [
              ('server', 'settings_server'),
              ('playback', 'settings_playback'),
              ('sound', 'settings_audio_effects'),
              ('cache', 'settings_cache'),
              ('sharing', 'settings_sharing'),
              ('appearance', 'settings_appearance'),
              ('home', 'settings_home'),
              ('notifications', 'settings_notifications'),
              ('permissions', 'settings_permissions'),
              ('about', 'settings_about'),
            ])
              GoRoute(path: path, name: name, builder: (_, _) => Text(name)),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await pumpLibrary(
      tester,
      Router.withConfig(config: router),
      service: NullMusicService(),
      size: size,
      textScale: textScale,
      overrides: [
        playbackServiceProvider.overrideWithValue(_NoPlayback()),
        storageUsageProvider.overrideWith((_) async => const StorageUsage()),
      ],
    );
    await settle(tester);
  }

  ProviderContainer container(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(SettingsScreen)));

  testWidgets('has every page in its group, and says how it is set', (
    tester,
  ) async {
    await pump(tester);
    expect(
      tester.widgetList<SectionHeader>(find.byType(SectionHeader)).map((h) {
        return h.title;
      }),
      ['Listening', 'Storage and friends', 'App'],
    );
    expect(find.text('System theme, English'), findsOneWidget);
    expect(find.text('6 sections'), findsOneWidget);

    await container(
      tester,
    ).read(themeControllerProvider.notifier).setThemeMode(ThemeMode.dark);
    final home = container(tester).read(homeSettingsControllerProvider);
    await container(tester)
        .read(homeSettingsControllerProvider.notifier)
        .toggleSection(home.sections.first);
    await settle(tester);
    expect(find.text('Dark theme, English'), findsOneWidget);
    expect(find.text('5 sections'), findsOneWidget);
  });

  testWidgets('every row opens its page, and back is the list', (tester) async {
    await pump(tester);
    final rows = find.byType(SettingRow);
    expect(rows, findsNWidgets(10));
    final opened = <String>{};
    for (var i = 0; i < 10; i++) {
      await tester.tap(rows.at(i));
      await settle(tester);
      opened.add(tester.widget<Text>(find.textContaining('settings_')).data!);
      router.pop();
      await settle(tester);
      expect(find.byType(SettingsList), findsOneWidget);
    }
    expect(opened, hasLength(10));
  });

  testWidgets('a link opens the page over the list, each time', (tester) async {
    await pump(tester);
    for (var i = 0; i < 2; i++) {
      router.go('/settings?tab=storage');
      await settle(tester);
      expect(find.text('settings_cache'), findsOneWidget);
      router.pop();
      await settle(tester);
      expect(router.state.uri.toString(), '/settings');
      expect(find.byType(SettingsList), findsOneWidget);
    }
  });

  testWidgets('a wide page keeps the tabs', (tester) async {
    await pump(tester, size: const Size(1280, 800));
    expect(find.byType(SettingsList), findsNothing);
    expect(find.byType(SectionTabs), findsOneWidget);
  });

  testWidgets('holds large text on a small phone', (tester) async {
    await pump(tester, size: const Size(360, 640), textScale: 2);
    expect(tester.takeException(), isNull);
  });
}
