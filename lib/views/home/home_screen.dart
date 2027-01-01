import 'dart:math' as math;

import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/room/room_library.dart';
import 'package:flumael/shared/providers/library_playlists.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/feature_data_caches.dart';
import 'package:flumael/views/home/arrivals_section.dart';
import 'package:flumael/views/home/artists_section.dart';
import 'package:flumael/views/home/because_section.dart';
import 'package:flumael/views/home/first_reading.dart';
import 'package:flumael/views/home/for_you/for_you_providers.dart';
import 'package:flumael/views/home/for_you/stage_section.dart';
import 'package:flumael/views/home/friends_section.dart';
import 'package:flumael/views/home/home_section_state.dart';
import 'package:flumael/views/home/no_server_view.dart';
import 'package:flumael/views/home/providers/home_providers.dart';
import 'package:flumael/views/home/providers/home_settings_provider.dart';
import 'package:flumael/views/home/providers/home_taste.dart';
import 'package:flumael/views/home/room_home_sections.dart';
import 'package:flumael/views/home/shortcuts_section.dart';
import 'package:flumael/views/home/stage_and_shortcuts.dart';
import 'package:flumael/views/library/widgets/nothing_chosen.dart';
import 'package:flumael/views/settings/pages/servers/server_actions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Home: the sections the user enabled, in the order they chose
/// (Settings → Home).
///
/// Each section shows its own shape while it loads and disappears when it has
/// nothing to show. When every section has nothing because the server
/// failed, Home says so once, with a Retry.
///
/// While the first library is read there is only its wall ([FirstReading]).
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  /// Home's sections in room mode, in this order whatever the user's own
  /// layout says.
  static const roomHomeSections = [
    HomeSection.recentlyAdded,
    HomeSection.genres,
    HomeSection.mostPlayed,
  ];

  @override
  Widget build(BuildContext context) =>
      const FirstReading(home: _HomeSections());
}

class _HomeSections extends ConsumerWidget {
  const _HomeSections();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAuthenticated = ref.watch(isAuthenticatedProvider);
    // Room mode: Home is the host's library — what was added lately, its
    // genres, what the host plays most. Nothing of the user's own (For You,
    // friends, favourites, history): it would describe the other library.
    final roomHost = ref.watch(
      activeRoomLibraryProvider.select((b) => b?.hostName),
    );
    final userSections = ref.watch(
      homeSettingsControllerProvider.select((s) => s.enabledSections),
    );
    final sections = roomHost != null
        ? HomeScreen.roomHomeSections
        : userSections;
    final gap = context.isWide
        ? FlumaelTokens.sectionGap
        : FlumaelTokens.sectionGapDense;
    final l10n = AppLocalizations.of(context);

    final states = {
      if (isAuthenticated)
        for (final s in sections) s: homeSectionState(ref, s),
    };
    final visible = [
      for (final s in sections)
        if (states[s]?.status
            case HomeSectionStatus.loading || HomeSectionStatus.shown)
          s,
    ];
    // Where the stage and what to go back to follow each other, a wide page
    // has them side by side.
    final stageAt = visible.indexOf(HomeSection.forYou);
    final shortcutsAt = visible.indexOf(HomeSection.shortcuts);
    final pair =
        PageBar.bareOf(context) &&
            MediaQuery.sizeOf(context).width >= StageAndShortcuts.from &&
            stageAt >= 0 &&
            shortcutsAt >= 0 &&
            (stageAt - shortcutsAt).abs() == 1
        ? math.min(stageAt, shortcutsAt)
        : null;
    final failure = visible.isEmpty
        ? states.values
              .where((s) => s.status == HomeSectionStatus.failed)
              .map((s) => s.error)
              .firstOrNull
        : null;

    return Scaffold(
      body: PageScroll(
        // The stage follows the pane's corners.
        air: visible.firstOrNull == HomeSection.forYou || pair == 0
            ? StageMetrics.edge
            : null,
        onRefresh: () => _refresh(ref, isAuthenticated),
        slivers: [
          SliverToBoxAdapter(
            child: SizedBox(
              height: context.isWide ? 0 : FlumaelTokens.inlineGap,
            ),
          ),
          if (roomHost != null && isAuthenticated)
            PageSliver(
              child: Padding(
                padding: const EdgeInsets.only(bottom: FlumaelTokens.itemGap),
                child: Text(
                  l10n.roomBrowsingLibraryOf(roomHost),
                  style: FlumaelTokens.meta(
                    color: FlumaelTokens.of(context).inkMuted,
                  ),
                ),
              ),
            ),
          if (!isAuthenticated)
            const PageSliver(child: NoServerView())
          else if (failure != null)
            SliverPageMessage(
              child: PageMessage(
                icon: AppIcons.cloud_off,
                title: l10n.homeLoadFailedTitle,
                message: l10n.homeLoadFailedMessage,
                error: failure,
                onAction: () => _refresh(ref, isAuthenticated),
              ),
            )
          else if (visible.isEmpty)
            SliverPageMessage(
              child: _nothing(context, ref, l10n, sections: sections),
            )
          else
            SliverList.list(
              children: [
                for (final (i, section) in visible.indexed)
                  if (pair == null || i != pair + 1)
                    Padding(
                      padding: EdgeInsets.only(top: i == 0 ? 0 : gap),
                      child: i == pair
                          ? StageAndShortcuts(
                              stageFirst: section == HomeSection.forYou,
                            )
                          : _buildSection(ref, l10n, section, roomHost),
                    ),
                // The second one is met further down, never two in a row.
                if (visible.contains(HomeSection.because) &&
                    (ref.watch(becauseProvider).value?.length ?? 0) > 1)
                  Padding(
                    padding: EdgeInsets.only(top: gap),
                    child: const BecauseSection(at: 1),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  /// Nothing of [sections] has anything to show: the one thing that changes it.
  PageMessage _nothing(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n, {
    required List<HomeSection> sections,
  }) {
    // Of what was added last alone it is known that there is no music at all.
    if (!sections.contains(HomeSection.recentlyAdded)) {
      return PageMessage(
        icon: sections.isEmpty
            ? AppIcons.visibility_off
            : AppIcons.library_music,
        title: sections.isEmpty
            ? l10n.homeAllHiddenTitle
            : l10n.homeNothingTitle,
        actionLabel: l10n.homeChooseSections,
        onAction: () => context.go('/settings/appearance/home_layout'),
      );
    }
    if (ref.watch(collectingProvider)) return nothingChosen(context, ref);
    final server = ref.watch(activeRoomLibraryProvider) != null
        ? null
        : ref.watch(musicServiceControllerProvider).value?.currentServer;
    // Of files, the music is found by reading them again.
    final files = server != null && isIndexedServer(server);
    return PageMessage(
      icon: AppIcons.library_music,
      title: l10n.homeNoMusicTitle,
      message: l10n.homeNoMusicMessage,
      actionLabel: l10n.refresh,
      onAction: files
          ? () => reindexServer(context, ref, server)
          : () => _refresh(ref, true),
      second: server == null || files
          ? null
          : (l10n.homeChangeLibrary, () => chooseLibrary(context, ref, server)),
    );
  }

  Future<void> _refresh(WidgetRef ref, bool isAuthenticated) async {
    if (!isAuthenticated) return;
    final inRoomMode = ref.read(activeRoomLibraryProvider) != null;
    invalidateAllMusicDataCaches(ref.invalidate);
    ref.invalidate(homeSettingsControllerProvider);
    // The family arguments are the ones the sections watch (21, 24, 10, 12);
    // a different number would be a separate cache entry.
    //
    // One failing section must neither stop the others being waited for
    // nor skip For You below: every future settles, and a failure is the
    // section's to show (or Home's, if they all failed).
    try {
      await Future.wait([
        ref.read(recentlyAddedAlbumsProvider(limit: 21).future),
        ref.read(favoriteAlbumsProvider(limit: 24).future),
        ref.read(favoriteArtistsProvider(limit: 10).future),
        if (inRoomMode) ref.read(mostPlayedSongsProvider(limit: 12).future),
        ref.read(recentlyPlayedSongsProvider(limit: 12).future),
        if (inRoomMode) ref.read(genreListProvider().future),
        if (!inRoomMode) ref.refresh(libraryPlaylistsProvider.future),
      ]);
    } catch (_) {
      // Shown by the sections (or Home's error state) from their own state.
    }
    // Room mode shows no For You: nothing to rebuild for it.
    if (inRoomMode) return;
    try {
      await ref.read(forYouFeedProvider.future);
    } catch (_) {
      // As above: the For You section hides, or Home shows the failure.
    }
  }

  Widget _buildSection(
    WidgetRef ref,
    AppLocalizations l10n,
    HomeSection section,
    String? roomHost,
  ) {
    return switch (section) {
      HomeSection.shortcuts => const ShortcutsSection(),
      HomeSection.friends => const FriendsSection(),
      HomeSection.forYou => const StageSection(),
      HomeSection.because => const BecauseSection(at: 0),
      HomeSection.recentlyAdded => const ArrivalsSection(),
      HomeSection.artists => const ArtistsSection(),
      HomeSection.genres => const GenresSection(),
      HomeSection.mostPlayed => TracksSection(
        section: section,
        title: roomHost == null
            ? l10n.homeMostPlayed
            : l10n.homeMostPlayedBy(roomHost),
        tracks: ref.watch(mostPlayedSongsProvider(limit: 12)).value ?? const [],
      ),
    };
  }
}
