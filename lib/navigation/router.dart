import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/favourites/favourite_songs.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/app_navigation.dart';
import 'package:flumael/navigation/transitions/flumael_page_route.dart';
import 'package:flumael/navigation/widgets/animated_branch_container.dart';
import 'package:flumael/navigation/widgets/shell_section.dart';
import 'package:flumael/shared/widgets/room/own_library_scope.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/views/friends/friends_screen.dart';
import 'package:flumael/views/home/home_screen.dart';
import 'package:flumael/views/library/library_screen.dart';
import 'package:flumael/views/library/pages/album_page.dart';
import 'package:flumael/views/library/pages/artist_page.dart';
import 'package:flumael/views/library/pages/downloaded_album_page.dart';
import 'package:flumael/views/library/pages/downloads_page.dart';
import 'package:flumael/views/library/pages/favourite_songs_page.dart';
import 'package:flumael/views/library/pages/genre_page.dart';
import 'package:flumael/views/library/pages/playlist_page.dart';
import 'package:flumael/views/library/providers/library_filters.dart';
import 'package:flumael/views/library/providers/library_place.dart';
import 'package:flumael/views/profile/profile_screen.dart';
import 'package:flumael/views/search/search_category_page.dart';
import 'package:flumael/views/search/search_over.dart';
import 'package:flumael/views/settings/pages/appearance/appearance_settings_page.dart';
import 'package:flumael/views/settings/pages/home/home_settings_page.dart';
import 'package:flumael/views/settings/pages/info/about_page.dart';
import 'package:flumael/views/settings/pages/info/licenses_page.dart';
import 'package:flumael/views/settings/pages/notifications/notifications_settings.dart';
import 'package:flumael/views/settings/pages/permissions/permissions_page.dart';
import 'package:flumael/views/settings/pages/playback/advanced_page.dart';
import 'package:flumael/views/settings/pages/playback/audio_effects_page.dart';
import 'package:flumael/views/settings/pages/playback/playback_page.dart';
import 'package:flumael/views/settings/pages/servers/add_server_page.dart';
import 'package:flumael/views/settings/pages/servers/server_detail_page.dart';
import 'package:flumael/views/settings/pages/servers/server_settings_page.dart';
import 'package:flumael/views/settings/pages/sharing/sharing_page.dart';
import 'package:flumael/views/settings/pages/storage/offline_tracks_page.dart';
import 'package:flumael/views/settings/pages/storage/storage_page.dart';
import 'package:flumael/views/settings/settings_screen.dart';
import 'package:flumael/views/welcome/welcome_gate.dart';
import 'package:flumael/views/welcome/welcome_page.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'router.g.dart';

/// Every route is a [FlumaelPage], so a go_router push opens exactly like
/// an imperative [FlumaelPageRoute] — same transition, same back gestures.
GoRouterPageBuilder _page(
  Widget Function(BuildContext context, GoRouterState state) build,
) =>
    (context, state) => FlumaelPage<void>(
      key: state.pageKey,
      name: state.name ?? state.matchedLocation,
      child: build(context, state),
    );

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>(
  debugLabel: 'root',
);
final GlobalKey<NavigatorState> _homeNavigatorKey = GlobalKey<NavigatorState>(
  debugLabel: 'home',
);
final GlobalKey<NavigatorState> _libraryNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'library');
final GlobalKey<NavigatorState> _searchNavigatorKey = GlobalKey<NavigatorState>(
  debugLabel: 'search',
);
final GlobalKey<NavigatorState> _settingsNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'settings');
final GlobalKey<NavigatorState> _downloadsNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'downloads');
final GlobalKey<NavigatorState> _friendsNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'friends');
final GlobalKey<NavigatorState> _profileNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'profile');

/// Branch navigator keys in branch order: home, library, search, settings,
/// downloads, friends, profile. Each new branch goes last, so the others
/// keep their indices.
final List<GlobalKey<NavigatorState>> branchNavigatorKeys = [
  _homeNavigatorKey,
  _libraryNavigatorKey,
  _searchNavigatorKey,
  _settingsNavigatorKey,
  _downloadsNavigatorKey,
  _friendsNavigatorKey,
  _profileNavigatorKey,
];

/// Pings on every push, pop, removal or replacement in any branch
/// navigator — including the imperative pushes the search layer makes,
/// which the router delegate never hears about. The shell's top bar shows
/// its back button from it.
final branchNavigationChanges = _Changes();

class _Changes extends ChangeNotifier {
  void ping() => notifyListeners();
}

/// One per branch: a `NavigatorObserver` can watch a single navigator.
class BranchObserver extends NavigatorObserver {
  /// The page on top of each branch's navigator, under any menu or sheet.
  static final Expando<Route<dynamic>> _tops = Expando();

  void _top(Route<dynamic>? route) {
    if (navigator case final branch? when route is PageRoute || route == null) {
      _tops[branch] = route;
    }
  }

  void _ping() => WidgetsBinding.instance.addPostFrameCallback((_) {
    branchNavigationChanges.ping();
  });

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _top(route);
    _ping();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _top(previousRoute);
    _ping();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (navigator case final n? when identical(_tops[n], route)) {
      _top(previousRoute);
    }
    _ping();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (navigator case final n? when identical(_tops[n], oldRoute)) {
      _top(newRoute);
    }
    _ping();
  }
}

/// The widget of the page on top of [branch], whichever way it was opened:
/// by the router, or pushed with itself as its arguments.
Widget? pageOnTopOf(NavigatorState? branch) {
  final settings = branch == null
      ? null
      : BranchObserver._tops[branch]?.settings;
  return switch (settings) {
    FlumaelPage(:final child) => child,
    RouteSettings(arguments: final Widget page) => page,
    _ => null,
  };
}

@Riverpod(keepAlive: true)
GoRouter router(Ref ref) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: ref.read(welcomeGateProvider) ? WelcomePage.location : '/',
    debugLogDiagnostics: kDebugMode,
    routes: [
      GoRoute(
        path: WelcomePage.location,
        builder: (context, state) => const WelcomePage(),
      ),
      StatefulShellRoute(
        // It arrives only after the first run: the app opens where that was.
        pageBuilder: (context, state, navigationShell) => CustomTransitionPage(
          key: state.pageKey,
          transitionsBuilder: (context, animation, _, child) => FadeTransition(
            opacity: animation.drive(
              CurveTween(curve: FlumaelMotion.fadeCurve),
            ),
            child: ScaleTransition(
              scale: FlumaelMotion.reduced(context)
                  ? kAlwaysCompleteAnimation
                  : animation.drive(
                      Tween(
                        begin: FlumaelMotion.settleFrom,
                        end: 1.0,
                      ).chain(CurveTween(curve: FlumaelMotion.curve)),
                    ),
              child: child,
            ),
          ),
          child: AppNavigation(navigationShell: navigationShell),
        ),
        // Same state preservation as `.indexedStack`, but branches
        // crossfade (fade-through) instead of hard-swapping.
        navigatorContainerBuilder: (context, navigationShell, children) {
          return AnimatedBranchContainer(
            currentIndex: navigationShell.currentIndex,
            children: [
              for (var i = 0; i < children.length; i++)
                // Always the user's own things, even while a room guest
                // browses the host's library.
                i == settingsBranch ||
                        i == ShellSection.downloads.branch ||
                        i == profileBranch
                    ? OwnLibraryScope(child: children[i])
                    : children[i],
            ],
          );
        },
        branches: [
          StatefulShellBranch(
            observers: [BranchObserver()],
            navigatorKey: _homeNavigatorKey,
            routes: [
              GoRoute(
                path: '/',
                pageBuilder: _page((context, state) => const HomeScreen()),
                routes: [
                  GoRoute(
                    path: 'album/:id',
                    pageBuilder: _page(
                      (context, state) => AlbumPage(
                        id: state.pathParameters['id']!,
                        album: mediaEntityFromExtra(
                          state.extra,
                          mapKey: 'album',
                        ),
                      ),
                    ),
                  ),
                  GoRoute(
                    path: 'artist/:id',
                    pageBuilder: _page(
                      (context, state) => ArtistPage(
                        id: state.pathParameters['id']!,
                        artist: mediaEntityFromExtra(
                          state.extra,
                          mapKey: 'artist',
                        ),
                      ),
                    ),
                  ),
                  GoRoute(
                    path: 'genre/:id',
                    pageBuilder: _page(
                      (context, state) => GenrePage(
                        id: state.pathParameters['id']!,
                        genre: mediaEntityFromExtra(state.extra),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            observers: [BranchObserver()],
            navigatorKey: _libraryNavigatorKey,
            routes: [
              GoRoute(
                path: '/library',
                pageBuilder: _page(
                  (context, state) => LibraryScreen(
                    link: LibraryLink.fromQuery(state.uri.queryParameters),
                  ),
                ),
                routes: [
                  // The standalone lists redirect to the Library on their
                  // section; only their detail pages build here.
                  GoRoute(
                    path: 'artists',
                    redirect: _libraryRedirect,
                    routes: [
                      GoRoute(
                        path: 'detail/:id',
                        pageBuilder: _page(
                          (context, state) => ArtistPage(
                            id: state.pathParameters['id']!,
                            artist: mediaEntityFromExtra(
                              state.extra,
                              mapKey: 'artist',
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'albums',
                    redirect: _libraryRedirect,
                    routes: [
                      GoRoute(
                        path: 'detail/:id',
                        pageBuilder: _page(
                          (context, state) => AlbumPage(
                            id: state.pathParameters['id']!,
                            album: mediaEntityFromExtra(
                              state.extra,
                              mapKey: 'album',
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  GoRoute(path: 'songs', redirect: _libraryRedirect),
                  GoRoute(
                    path: 'genres',
                    redirect: _libraryRedirect,
                    routes: [
                      GoRoute(
                        path: 'detail/:id',
                        pageBuilder: _page(
                          (context, state) => GenrePage(
                            id: state.pathParameters['id']!,
                            genre: mediaEntityFromExtra(state.extra),
                          ),
                        ),
                      ),
                    ],
                  ),
                  // The favourites are a filter of the Library's albums and
                  // artists; the songs are a playlist.
                  GoRoute(
                    path: 'favorites',
                    redirect: _libraryRedirect,
                    routes: [
                      for (final kind in const [
                        'albums',
                        'artists',
                        'songs',
                        'playlists',
                      ])
                        GoRoute(path: kind, redirect: (context, state) => null),
                    ],
                  ),
                  // The downloads have their own branch.
                  GoRoute(
                    path: 'downloads',
                    redirect: (context, state) =>
                        state.uri.path.replaceFirst('/library', ''),
                  ),
                  GoRoute(
                    path: 'playlists',
                    redirect: _libraryRedirect,
                    routes: [
                      GoRoute(
                        path: 'detail/:id',
                        pageBuilder: _page(
                          (context, state) =>
                              state.pathParameters['id'] == favouriteSongsId
                              ? const FavouriteSongsPage()
                              : PlaylistPage(
                                  id: state.pathParameters['id']!,
                                  playlist: mediaEntityFromExtra(
                                    state.extra,
                                    mapKey: 'playlist',
                                    allowBareMap: true,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            observers: [BranchObserver()],
            navigatorKey: _searchNavigatorKey,
            routes: [
              GoRoute(
                path: '/search',
                // Search is a layer, not a place (global_search.dart): this
                // branch only serves the /search links.
                pageBuilder: _page((context, state) => const SearchEntryPage()),
                routes: [
                  GoRoute(
                    path: 'album/:id',
                    name: 'search_album',
                    pageBuilder: _page(
                      (context, state) => AlbumPage(
                        id: state.pathParameters['id']!,
                        album: mediaEntityFromExtra(
                          state.extra,
                          mapKey: 'album',
                        ),
                      ),
                    ),
                  ),
                  GoRoute(
                    path: 'artist/:id',
                    name: 'search_artist',
                    pageBuilder: _page(
                      (context, state) => ArtistPage(
                        id: state.pathParameters['id']!,
                        artist: mediaEntityFromExtra(
                          state.extra,
                          mapKey: 'artist',
                        ),
                      ),
                    ),
                  ),
                  GoRoute(
                    path: 'results',
                    name: 'search_results',
                    pageBuilder: _page((context, state) {
                      final extra = state.extra as Map<String, dynamic>;
                      return SearchCategoryPage(
                        query: extra['query'] as String,
                        type: extra['type'] as String,
                      );
                    }),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            observers: [BranchObserver()],
            navigatorKey: _settingsNavigatorKey,
            routes: [
              GoRoute(
                path: '/settings',
                name: 'settings',
                // Discord had a section of its own.
                redirect: (_, state) =>
                    state.uri.queryParameters['tab'] == 'integrations'
                    ? SharingPage.location
                    : null,
                pageBuilder: _page(
                  (context, state) => SettingsScreen(
                    initialTab: state.uri.queryParameters['tab'],
                  ),
                ),
                routes: [
                  GoRoute(
                    path: 'appearance',
                    name: 'settings_appearance',
                    pageBuilder: _page(
                      (context, state) => const AppearanceSettingsPage(),
                    ),
                    routes: [
                      // Both links lead to the Home tab.
                      GoRoute(
                        path: 'home_layout',
                        name: 'settings_appearance_home_layout',
                        pageBuilder: _page(
                          (context, state) => const HomeSettingsPage(),
                        ),
                      ),
                      GoRoute(
                        path: 'for_you',
                        name: 'settings_appearance_for_you',
                        pageBuilder: _page(
                          (context, state) => const HomeSettingsPage(),
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'sharing',
                    name: 'settings_sharing',
                    pageBuilder: _page((context, state) => const SharingPage()),
                  ),
                  GoRoute(
                    path: 'notifications',
                    name: 'settings_notifications',
                    pageBuilder: _page(
                      (context, state) => const NotificationsPage(),
                    ),
                  ),
                  GoRoute(
                    path: 'permissions',
                    name: 'settings_permissions',
                    pageBuilder: _page(
                      (context, state) => const PermissionsPage(),
                    ),
                  ),
                  // Listening together is in the sharing.
                  GoRoute(
                    path: 'listen-together',
                    redirect: (context, state) => SharingPage.location,
                  ),
                  GoRoute(
                    path: 'home',
                    name: 'settings_home',
                    pageBuilder: _page(
                      (context, state) => const HomeSettingsPage(),
                    ),
                  ),
                  GoRoute(
                    path: 'server',
                    name: 'settings_server',
                    pageBuilder: _page(
                      (context, state) => const ServerSettingsPage(),
                    ),
                    routes: [
                      GoRoute(
                        path: 'add/:type',
                        name: 'settings_server_add',
                        pageBuilder: _page(
                          (context, state) => AddServerPage(
                            type: state.pathParameters['type']!,
                          ),
                        ),
                      ),
                      GoRoute(
                        path: ':id',
                        name: 'settings_server_detail',
                        pageBuilder: _page(
                          (context, state) => ServerDetailPage(
                            serverId: state.pathParameters['id']!,
                          ),
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'playback',
                    name: 'settings_playback',
                    pageBuilder: _page(
                      (context, state) => PlaybackPage(
                        section: state.uri.queryParameters['section'],
                      ),
                    ),
                    routes: [
                      GoRoute(
                        path: 'advanced',
                        name: 'settings_advanced',
                        pageBuilder: _page(
                          (context, state) => const AdvancedPage(),
                        ),
                      ),
                      GoRoute(
                        path: 'audio_effects',
                        name: 'settings_audio_effects',
                        pageBuilder: _page(
                          (context, state) => AudioEffectsPage(
                            section: state.uri.queryParameters['section'],
                          ),
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'cache',
                    name: 'settings_cache',
                    pageBuilder: _page((context, state) => const StoragePage()),
                    routes: [
                      GoRoute(
                        path: 'offline/:serverId',
                        name: 'settings_cache_offline_songs_for_server',
                        pageBuilder: _page((context, state) {
                          // `extra` is the MusicServer, for its name. Checked
                          // with `is`, not cast: DevTools route restoration
                          // round-trips `extra` through JSON as a Map.
                          final extra = state.extra;
                          return OfflineTracksPage(
                            serverId: state.pathParameters['serverId']!,
                            serverName: extra is MusicServer
                                ? extra.name
                                : AppLocalizations.of(
                                    context,
                                  ).settingsStorageOfflineSongsTitle,
                          );
                        }),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'about',
                    name: 'settings_about',
                    pageBuilder: _page((context, state) => const AboutPage()),
                    routes: [
                      GoRoute(
                        path: 'licenses',
                        name: 'settings_licenses',
                        pageBuilder: _page(
                          (context, state) => const LicensesPage(),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            observers: [BranchObserver()],
            navigatorKey: _downloadsNavigatorKey,
            routes: [
              GoRoute(
                path: '/downloads',
                pageBuilder: _page((context, state) => const DownloadsPage()),
                routes: [
                  GoRoute(
                    path: 'detail/:id',
                    pageBuilder: _page((context, state) {
                      final id = state.pathParameters['id']!;
                      return DownloadedAlbumPage(albumId: id);
                    }),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            observers: [BranchObserver()],
            navigatorKey: _friendsNavigatorKey,
            routes: [
              GoRoute(
                path: '/friends',
                redirect: (_, state) =>
                    state.uri.queryParameters['tab'] == 'profile'
                    ? SharingPage.location
                    : null,
                pageBuilder: _page(
                  (context, state) => FriendsScreen(
                    tab: state.uri.queryParameters['tab'],
                    friendId: state.uri.queryParameters['friend'],
                  ),
                ),
                // Beside the list where there is room, over it elsewhere:
                // the section decides, so both are asked of it.
                routes: [
                  GoRoute(
                    path: 'profile',
                    redirect: (_, _) => SharingPage.location,
                  ),
                  GoRoute(
                    path: ':id',
                    redirect: (_, state) => Uri(
                      path: '/friends',
                      queryParameters: {'friend': state.pathParameters['id']},
                    ).toString(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            observers: [BranchObserver()],
            navigatorKey: _profileNavigatorKey,
            routes: [
              GoRoute(
                path: ProfileScreen.location,
                redirect: (_, state) =>
                    state.uri.queryParameters['tab'] == 'sharing'
                    ? SharingPage.location
                    : null,
                pageBuilder: _page(
                  (context, state) =>
                      ProfileScreen(tab: state.uri.queryParameters['tab']),
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

/// Decodes the optional [MediaEntity] a detail route was pushed with.
///
/// `state.extra` is untyped and may take three shapes:
///
/// * a bare [MediaEntity];
/// * a `Map<String, dynamic>` wrapper keyed by [mapKey] (`extra: {'album':
///   entity}`), where the value may itself be either a [MediaEntity] or its
///   JSON;
/// * a bare JSON map: what a bare [MediaEntity] degrades into when Flutter
///   DevTools restores route state and `extra` round-trips through JSON.
///   Decoded only when [mapKey] is null or [allowBareMap] is set, because
///   `MediaEntity.fromJson` throws on a wrapper map (it has none of the
///   required fields).
MediaEntity? mediaEntityFromExtra(
  Object? extra, {
  String? mapKey,
  bool allowBareMap = false,
}) {
  if (extra is MediaEntity) {
    return extra;
  }
  if (extra is! Map<String, dynamic>) {
    return null;
  }
  if (mapKey != null) {
    final keyed = extra[mapKey];
    if (keyed is MediaEntity) {
      return keyed;
    }
    if (keyed is Map<String, dynamic>) {
      return MediaEntity.fromJson(keyed);
    }
    if (!allowBareMap) {
      return null;
    }
  }
  return MediaEntity.fromJson(extra);
}

String? _libraryRedirect(BuildContext context, GoRouterState state) =>
    libraryRedirectFor(state.uri);

/// Where a Library link that names no page of its own leads, or null to leave
/// it alone.
///
/// The standalone lists (`/library/albums`, `/library/songs`, …) open the
/// Library on that section, with the link's sort, order and filter. The
/// favourites' (`/library/favorites/<kind>`) open it with the Favourites filter
/// on, and the songs' their playlist. The detail pages under them (`/library/albums/detail/:id`) are left
/// alone.
String? libraryRedirectFor(Uri uri) {
  final parts = uri.pathSegments;
  if (parts.isEmpty || parts.first != 'library') return null;
  final q = uri.queryParameters;
  if (parts.length == 2 && libraryTabIndex(parts[1]) != null) {
    return LibraryLink(
      tab: parts[1],
      sort: q['sort'],
      order: q['order'],
      filter: q['filter'],
    ).location;
  }
  if (parts.length >= 2 && parts[1] == 'favorites' && parts.length <= 3) {
    final kind = parts.length == 3 ? parts[2] : 'albums';
    if (kind == 'songs') return '/library/playlists/detail/$favouriteSongsId';
    return LibraryLink(
      tab: libraryTabIndex(kind) != null ? kind : 'albums',
      filter: LibraryFilter.favorites.id,
    ).location;
  }
  return null;
}
