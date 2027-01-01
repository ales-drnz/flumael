// A link into a section of the Library or of the settings, followed twice:
// between the two one went to another section, and the link still counts.

import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/shared/widgets/flumael/section_tabs.dart';
import 'package:flumael/views/library/library_screen.dart';
import 'package:flumael/views/library/providers/library_place.dart';
import 'package:flumael/views/settings/settings_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../library/library_harness.dart';

void main() {
  late GoRouter router;

  Future<void> pump(WidgetTester tester) async {
    router = GoRouter(
      initialLocation: '/library',
      routes: [
        GoRoute(
          path: '/library',
          builder: (_, state) => LibraryScreen(
            link: LibraryLink.fromQuery(state.uri.queryParameters),
          ),
        ),
        GoRoute(
          path: '/settings',
          builder: (_, state) =>
              SettingsScreen(initialTab: state.uri.queryParameters['tab']),
        ),
      ],
    );
    addTearDown(router.dispose);
    await pumpLibrary(
      tester,
      Router.withConfig(config: router),
      service: NullMusicService(),
    );
  }

  int shown(WidgetTester tester) =>
      tester.widget<SectionTabs>(find.byType(SectionTabs).first).selected;

  testWidgets('the Library', (tester) async {
    await pump(tester);
    final place = ProviderScope.containerOf(
      tester.element(find.byType(LibraryScreen)),
    ).read(libraryTabProvider.notifier);
    for (var i = 0; i < 2; i++) {
      router.go('/library?tab=albums');
      await settle(tester);
      expect(shown(tester), libraryTabIndex('albums'), reason: 'time ${i + 1}');
      expect(router.state.uri.toString(), '/library');
      place.show(libraryTabIndex('artists')!);
      await settle(tester);
      expect(shown(tester), libraryTabIndex('artists'));
    }
  });

  testWidgets('the settings', (tester) async {
    await pump(tester);
    for (var i = 0; i < 2; i++) {
      router.go('/settings?tab=about');
      await settle(tester);
      final tabs = tester.widget<SectionTabs>(find.byType(SectionTabs).first);
      expect(tabs.selected, tabs.labels.length - 1, reason: 'time ${i + 1}');
      tabs.onSelected(tabs.labels.length - 2);
      await settle(tester);
      expect(shown(tester), tabs.labels.length - 2);
    }
  });
}
