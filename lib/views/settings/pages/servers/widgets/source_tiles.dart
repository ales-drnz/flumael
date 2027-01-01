import 'package:flumael/infrastructure/music_service_controller/known_libraries.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/server_ping_provider.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/app_menu/menu_items.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/server_mark.dart';
import 'package:flumael/views/settings/pages/servers/providers/sources_provider.dart';
import 'package:flumael/views/settings/pages/servers/server_actions.dart';
import 'package:flumael/views/settings/pages/servers/server_sign_in.dart';
import 'package:flumael/views/settings/pages/servers/widgets/server_widgets.dart';
import 'package:flumael/views/settings/pages/servers/widgets/source_tile.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// [sources] as tiles, after [first]: one tap and the music comes from there.
class SourceTiles extends StatelessWidget {
  final List<MusicSource> sources;
  final Widget? first;

  /// There is no other: it takes the whole width.
  final bool fills;

  const SourceTiles({
    super.key,
    required this.sources,
    this.first,
    this.fills = false,
  });

  @override
  Widget build(BuildContext context) => SourceGrid(
    fills: fills,
    tiles: [
      ?first,
      for (final source in sources)
        MusicSourceTile(key: ValueKey(source.key), source: source),
    ],
  );
}

/// One of the sources. A tap listens from it, or asks one that did not answer
/// again; the rest is in its menu.
class MusicSourceTile extends ConsumerStatefulWidget {
  final MusicSource source;

  const MusicSourceTile({super.key, required this.source});

  @override
  ConsumerState<MusicSourceTile> createState() => _MusicSourceTileState();
}

class _MusicSourceTileState extends ConsumerState<MusicSourceTile> {
  bool _connecting = false;

  Future<void> _use() async {
    setState(() => _connecting = true);
    await useServer(
      context,
      ref,
      widget.source.server,
      library: widget.source.libraryId,
    );
    if (mounted) setState(() => _connecting = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final MusicSource(:server, :library, :inUse, :artwork) = widget.source;
    final indexed = isIndexedServer(server);
    final ping = ref.watch(serverPingProvider(server));
    final choose = ref.watch(folderToChooseProvider(server)).value ?? false;
    // Kept while it is asked again.
    final away = !choose && (ping.hasError || ping.value == false);
    final reading = watchIndexing(ref, server);
    final read = ref.watch(
      localIndexingProvider.select(
        (s) => reading && s.scanned > 0 ? s.progress : null,
      ),
    );
    // Of a server that is away and has one, the server is what is looked for.
    final named =
        !indexed &&
        library != null &&
        (!away ||
            ref.watch(
              knownLibrariesProvider.select(
                (k) => (k[server.id]?.length ?? 0) > 1,
              ),
            ));

    void retry() => ref.invalidate(serverPingProvider(server));
    void again() => ServerSignIn.chooseAgain(context, ref, server);

    return SourceTile(
      artwork: artwork,
      icon: ServerMark.signOf(server.type).$1,
      title: named ? library.name : server.name,
      subtitle: _connecting
          ? l10n.roomConnecting
          : choose
          ? l10n.settingsServersChooseAgain
          : away
          ? (ping.isLoading
                ? l10n.settingsServersChecking
                : l10n.settingsServersUnreachable)
          : named
          ? server.name
          : sourceTitle(l10n, server.type),
      wrong: !_connecting && (choose || away && !ping.isLoading),
      // The page's title says it of the one in use that is away.
      inUse: inUse && !away,
      away: away,
      busy: _connecting,
      read: inUse ? read : null,
      onTap: choose
          ? again
          : away
          ? retry
          : inUse
          ? null
          : _use,
      menu: (menu) => [
        if (choose)
          AppMenuItem(
            icon: AppIcons.folder_open,
            label: l10n.settingsAddChooseFolder,
            onPressed: again,
          )
        else if (away)
          AppMenuItem(
            icon: AppIcons.refresh,
            label: l10n.commonTryAgain,
            onPressed: retry,
          )
        else if (indexed)
          AppMenuItem(
            icon: AppIcons.refresh,
            label: inUse
                ? l10n.settingsServersUpdate
                : l10n.settingsServersUseAndUpdate,
            onPressed: reading
                ? null
                : () => reindexServer(context, ref, server),
          ),
        AppMenuItem(
          icon: AppIcons.tune,
          label: l10n.listenSettingsOf(server.name),
          onPressed: () => openServerPage(context, server),
        ),
      ],
    );
  }
}
