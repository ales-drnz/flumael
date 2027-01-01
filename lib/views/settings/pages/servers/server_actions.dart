import 'dart:async';

import 'package:flumael/infrastructure/domain/library_results.dart';
import 'package:flumael/infrastructure/domain/music_library.dart';
import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/music_service_controller/address_refused.dart';
import 'package:flumael/infrastructure/music_service_controller/kept_here.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_options.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flumael/infrastructure/storage/cache_controller.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/permissions.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/services/permissions/permission_backend.dart';
import 'package:flumael/shared/utils/format_bytes.dart';
import 'package:flumael/shared/widgets/dialogs/error_dialog.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/views/settings/pages/servers/providers/server_settings_providers.dart';
import 'package:flumael/views/settings/pages/servers/server_errors.dart';
import 'package:flumael/views/settings/pages/storage/providers/storage_picker_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

bool isIndexedServer(MusicServer s) => s.type == 'samba' || s.type == 'local';

/// Where a server is, the way a person would say it: the host for Plex and
/// Jellyfin (the address itself behind a `plex.direct` name), `host/share/folder` for Samba, the path for a local folder.
String serverLocation(MusicServer s) {
  final raw = s.url.trim();
  return s.type == 'local' || s.type == 'samba' ? raw : addressLabel(raw);
}

/// An address of Plex or Jellyfin without what every one of them has.
String addressLabel(String address) {
  final uri = Uri.tryParse(address);
  if (uri != null && uri.host.isNotEmpty) {
    final direct = _plexDirect.firstMatch(uri.host)?.group(1);
    final host = direct?.replaceAll('-', '.') ?? uri.host;
    return uri.hasPort ? '$host:${uri.port}' : host;
  }
  return address;
}

/// The names Plex gives to a home server's address, so that it can have a
/// certificate: the address is written in it.
final RegExp _plexDirect = RegExp(r'^(\d+-\d+-\d+-\d+)\.[^.]+\.plex\.direct$');

/// "Plex", "Jellyfin", "Samba" — brand names — or the word for a folder.
String serverTypeName(AppLocalizations l10n, String type) => switch (type) {
  'plex' => 'Plex',
  'jellyfin' => 'Jellyfin',
  'samba' => 'Samba',
  _ => l10n.settingsAddLocalTitle,
};

/// A kind of source among the ones that can be added, by what it is to a
/// person rather than by its protocol.
String sourceTitle(AppLocalizations l10n, String type) => switch (type) {
  'samba' => l10n.settingsAddSambaTitle,
  'local' => l10n.settingsAddDeviceTitle,
  _ => serverTypeName(l10n, type),
};

/// How many days before today [at] is, by the calendar.
int daysAgo(DateTime at) {
  final now = DateTime.now();
  // In UTC every day is as long as the others.
  return DateTime.utc(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime.utc(at.year, at.month, at.day)).inDays;
}

/// When a Samba/local library was last indexed, relative to today.
String indexedAtLabel(AppLocalizations l10n, DateTime? at) {
  if (at == null) return l10n.settingsServersReadInPart;
  final locale = l10n.localeName;
  final ago = daysAgo(at);
  final time = DateFormat.Hm(locale).format(at);
  if (ago == 0) return l10n.settingsServersIndexedToday(time);
  if (ago == 1) {
    return l10n.settingsServersIndexedYesterday(time);
  }
  return l10n.settingsServersIndexedOn(DateFormat.yMMMd(locale).format(at));
}

/// Makes [server] the one in use, and its [library] the one played, where it
/// has several. Errors (wrong password, server down) are
/// shown, not thrown: this runs from a button.
Future<bool> useServer(
  BuildContext context,
  WidgetRef ref,
  MusicServer server, {
  String? library,
}) async {
  final l10n = AppLocalizations.of(context);
  final controller = ref.read(musicServiceControllerProvider.notifier);
  try {
    await (library == null
        ? controller.connectToServer(server)
        : controller.useLibrary(server, library));
    return true;
  } catch (e, s) {
    final message = serverErrorText(
      l10n,
      e,
      s,
      type: server.type,
      context: 'useServer',
    );
    if (context.mounted) {
      unawaited(
        ErrorDialog.show(
          context,
          l10n.settingsServersUseFailed(server.name),
          message,
        ),
      );
    }
    return false;
  }
}

/// Re-reads a Samba/local library — only what changed, or everything when
/// [rebuild]. Indexing always runs on the server in use (the service is the
/// connected one), so a server that is not in use is switched to first. It
/// goes on when the page is left meanwhile.
Future<void> reindexServer(
  BuildContext context,
  WidgetRef ref,
  MusicServer server, {
  bool rebuild = false,
}) async {
  // It outlives the page, as its `ref` does not.
  final container = ProviderScope.containerOf(context, listen: false);
  final controller = container.read(musicServiceControllerProvider.notifier);
  String? currentId() =>
      container.read(musicServiceControllerProvider).value?.currentServer?.id;
  if (currentId() != server.id) {
    if (!await useServer(context, ref, server)) return;
  }
  // Connecting to an empty local library starts its first run by itself.
  if (container.read(localIndexingProvider).isIndexing) return;
  if (controller.service case final IndexedLibrary indexed
      when currentId() == server.id) {
    if (server.type == 'local' &&
        (await container
                .read(permissionsProvider.notifier)
                .ask(SystemPermission.audio))
            .isRefusal) {
      if (!context.mounted) return;
      final l10n = AppLocalizations.of(context);
      unawaited(
        ErrorDialog.show(
          context,
          l10n.settingsServersIndexFailed,
          l10n.settingsServersAudioAccess,
        ),
      );
      return;
    }
    unawaited(indexed.startIndexing(force: true, override: rebuild));
  }
}

Future<void> confirmRebuild(
  BuildContext context,
  WidgetRef ref,
  MusicServer server,
) async {
  final l10n = AppLocalizations.of(context);
  final ok = await showDestructiveConfirm(
    context,
    title: l10n.settingsServersRebuildConfirmTitle,
    message: l10n.settingsServersRebuildConfirmMessage(server.name),
    confirmLabel: l10n.settingsServersRebuild,
  );
  if (ok && context.mounted) {
    await reindexServer(context, ref, server, rebuild: true);
  }
}

Future<void> confirmStopIndexing(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final ok = await showDestructiveConfirm(
    context,
    title: l10n.settingsServersStopIndexingConfirmTitle,
    message: l10n.settingsServersStopIndexingConfirmMessage,
    confirmLabel: l10n.commonStop,
  );
  if (!ok) return;
  final service = ref.read(musicServiceControllerProvider.notifier).service;
  if (service case final IndexedLibrary indexed) indexed.cancelIndexing();
}

/// Saves a Samba/local server's indexing options. They apply to the next
/// run; the server in use picks them up at once.
Future<void> saveIndexingOptions(
  WidgetRef ref,
  String serverId,
  IndexingOptions options,
) async {
  final before = ref.read(indexingOptionsProvider(serverId));
  final cache = ref.read(cacheControllerProvider.notifier);
  await writeIndexingOptions(
    ref.read(sharedPreferencesProvider),
    serverId,
    options,
  );
  ref.invalidate(indexingOptionsProvider(serverId));
  final controller = ref.read(musicServiceControllerProvider.notifier);
  final service = controller.service;
  final currentId = ref
      .read(musicServiceControllerProvider)
      .value
      ?.currentServer
      ?.id;
  if (service case final IndexedLibrary indexed when currentId == serverId) {
    indexed.updateIndexingOptions(options);
  }
  // Each cover may come from the other place now.
  if (before.preferFolderImages != options.preferFolderImages) {
    await cache.clearImagesForServer(serverId);
  }
}

/// Chooses which library of the server in use is played.
Future<void> chooseLibrary(
  BuildContext context,
  WidgetRef ref,
  MusicServer server,
) async {
  final l10n = AppLocalizations.of(context);
  final List<MusicLibrary> libraries;
  try {
    libraries = await ref.read(activeLibrariesProvider.future);
  } catch (e, s) {
    final message = serverErrorText(
      l10n,
      e,
      s,
      type: server.type,
      context: 'chooseLibrary',
    );
    if (context.mounted) {
      unawaited(
        ErrorDialog.show(context, l10n.settingsServersLibrariesFailed, message),
      );
    }
    return;
  }
  if (!context.mounted) return;
  if (libraries.isEmpty) {
    unawaited(
      ErrorDialog.show(
        context,
        l10n.settingsServersNoLibrariesOnServer,
        l10n.settingsServersNoLibrariesWhy,
      ),
    );
    return;
  }
  final music = libraries.where((l) => l.type.name == 'music').toList();
  final selected = server.libraryId ?? (music.isEmpty ? null : music.first.id);
  final picked = await showChoiceSheet<String>(
    context,
    title: l10n.settingsServersChooseLibraryTitle,
    message: l10n.settingsServersChooseLibraryMessage(server.name),
    selected: selected,
    options: [
      for (final lib in libraries)
        SheetChoice(
          value: lib.id,
          label: lib.name,
          icon: libraryTypeIcon(lib.type.name),
          enabled: lib.type.name == 'music',
          subtitle: lib.type.name == 'music'
              ? null
              : l10n.settingsServersNotMusicLibrary(
                  libraryTypeLabel(l10n, lib.type.name),
                ),
        ),
    ],
  );
  if (picked == null || picked == selected) return;
  await ref
      .read(musicServiceControllerProvider.notifier)
      .setServerLibraryId(server.id, picked);
}

String libraryTypeLabel(AppLocalizations l10n, String type) => switch (type) {
  'music' => l10n.settingsServersLibraryTypeMusic,
  'movies' => l10n.settingsServersLibraryTypeMovies,
  'tvShows' => l10n.settingsServersLibraryTypeTvShows,
  'photos' => l10n.settingsServersLibraryTypePhotos,
  'books' => l10n.settingsServersLibraryTypeBooks,
  _ => l10n.settingsServersLibraryTypeOther,
};

IconData libraryTypeIcon(String type) => switch (type) {
  'music' => AppIcons.music_note,
  'movies' => AppIcons.movie,
  'tvShows' => AppIcons.tv,
  'photos' => AppIcons.image,
  'books' => AppIcons.menu_book,
  _ => AppIcons.folder,
};

/// What removing [server] deletes here, in MB: its downloads and its
/// cached covers (0 while the sizes are not known). The confirmation and
/// the server page's note say the same figures.
(double downloads, double covers) removalSizes(
  AsyncValue<List<ServerStorageUsage>> offline,
  AsyncValue<List<ServerStorageUsage>> images,
  MusicServer server,
) {
  double mbOf(AsyncValue<List<ServerStorageUsage>> v) {
    for (final u in v.value ?? const <ServerStorageUsage>[]) {
      if (u.serverId == server.id) return u.sizeMb;
    }
    return 0;
  }

  return (mbOf(offline), mbOf(images));
}

/// What of the server [id] is on this device alone; nothing where it cannot be
/// counted, which stops nobody from removing it.
Future<KeptHere> keptHereOf(WidgetRef ref, String id) async {
  try {
    return await readKeptHere(ref.read(localMusicDatabaseProvider), id);
  } catch (e, s) {
    ErrorReporter.report(
      e,
      s,
      source: 'server-removal',
      context: 'counting what is kept here',
    );
    return (favourites: 0, playlists: 0, chosen: 0, pinned: 0);
  }
}

/// What the server in use holds; null where it cannot be counted.
Future<LibraryCounts?> _countsInUse(WidgetRef ref) async {
  try {
    return await ref.read(ownMusicServiceProvider).getCounts();
  } catch (e, s) {
    ErrorReporter.report(
      e,
      s,
      source: 'server-removal',
      context: 'counting the library',
    );
    return null;
  }
}

/// Removes [server] after saying, in figures, what goes with it. Returns
/// whether it was removed.
Future<bool> confirmRemoveServer(
  BuildContext context,
  WidgetRef ref,
  MusicServer server,
) async {
  final l10n = AppLocalizations.of(context);
  final (downloads, covers) = removalSizes(
    ref.read(offlineSizesByServerProvider),
    ref.read(imageSizesByServerProvider),
    server,
  );
  final counts =
      isIndexedServer(server) &&
          ref.read(musicServiceControllerProvider).value?.currentServer?.id ==
              server.id
      ? await _countsInUse(ref)
      : null;
  final kept = await keptHereOf(ref, server.id);
  if (!context.mounted) return false;

  final ok = await showDestructiveConfirm(
    context,
    title: l10n.settingsServerRemoveConfirmTitle(server.name),
    message: l10n.settingsServerRemoveConfirmMessage,
    consequences: [
      (
        l10n.settingsServerRemoveDownloads,
        formatMegabytes(
          downloads,
          locale: Localizations.localeOf(context).toString(),
        ),
      ),
      (
        l10n.settingsServerRemoveCovers,
        formatMegabytes(
          covers,
          locale: Localizations.localeOf(context).toString(),
        ),
      ),
      (l10n.settingsServerRemoveHistory, l10n.settingsServerRemoveDeleted),
      if (kept.favourites > 0)
        (l10n.settingsServerRemoveFavourites, '${kept.favourites}'),
      if (kept.playlists > 0)
        (l10n.settingsServerRemovePlaylists, '${kept.playlists}'),
      if (kept.chosen > 0) (l10n.settingsServerRemoveChosen, '${kept.chosen}'),
      if (kept.pinned > 0) (l10n.pinned, '${kept.pinned}'),
      if (counts != null)
        (l10n.settingsServerRemoveIndexed, l10n.songCount(counts.songs)),
    ],
    footnote: l10n.settingsServerRemoveFootnote,
    confirmLabel: l10n.commonRemove,
  );
  if (!ok) return false;
  await ref
      .read(musicServiceControllerProvider.notifier)
      .logoutServer(server.id);
  return true;
}

/// Asks for another address of [server], and gives it to it.
Future<void> addServerAddress(
  BuildContext context,
  WidgetRef ref,
  MusicServer server,
) async {
  final l10n = AppLocalizations.of(context);
  final controller = ref.read(musicServiceControllerProvider.notifier);
  await showTextInputSheet(
    context,
    title: l10n.settingsServerAddAddress,
    label: l10n.settingsServerAddressField,
    confirmLabel: l10n.commonAdd,
    validate: (address) =>
        address.trim().isEmpty ? l10n.settingsServersHostRequired : null,
    submit: (address) async {
      try {
        await controller.addAddress(server.id, address);
        return null;
      } on AddressRefused catch (e) {
        return switch (e.problem) {
          AddressProblem.noAnswer => l10n.settingsServersSmbUnreachable,
          AddressProblem.otherServer => l10n.settingsServerAddressOther(
            server.name,
          ),
          AddressProblem.notCompared => l10n.settingsServerAddressNotCompared(
            server.name,
          ),
        };
      } catch (e, s) {
        return serverErrorText(
          l10n,
          e,
          s,
          type: server.type,
          context: 'addAddress',
        );
      }
    },
  );
}
