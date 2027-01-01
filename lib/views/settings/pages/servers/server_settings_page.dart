import 'dart:async';

import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/known_libraries.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/server_ping_provider.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/flumael/equal_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/icons/server_mark.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/library/providers/downloads_providers.dart';
import 'package:flumael/views/settings/pages/servers/providers/sources_provider.dart';
import 'package:flumael/views/settings/pages/servers/server_actions.dart';
import 'package:flumael/views/settings/pages/servers/server_sign_in.dart';
import 'package:flumael/views/settings/pages/servers/widgets/add_source_tiles.dart';
import 'package:flumael/views/settings/pages/servers/widgets/server_widgets.dart';
import 'package:flumael/views/settings/pages/servers/widgets/source_tile.dart';
import 'package:flumael/views/settings/pages/servers/widgets/source_tiles.dart';
import 'package:flumael/views/settings/widgets/settings_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

/// Settings → Server: where the music comes from. A tile for each library
/// there is, and one tap to listen from it; under them the server in use, with
/// the way to its page. When that one does not answer the page says so first,
/// with what there is to do, and what can be listened to meanwhile.
class ServerSettingsPage extends ConsumerStatefulWidget {
  const ServerSettingsPage({super.key});

  @override
  ConsumerState<ServerSettingsPage> createState() => _ServerSettingsPageState();
}

class _ServerSettingsPageState extends ConsumerState<ServerSettingsPage> {
  @override
  void initState() {
    super.initState();
    // What was added on the server since it was chosen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(ref.read(knownLibrariesProvider.notifier).look());
    });
  }

  Future<void> _refresh() async {
    final servers =
        ref.read(musicServiceControllerProvider).value?.servers ??
        const <MusicServer>[];
    for (final s in servers) {
      ref.invalidate(serverPingProvider(s));
    }
    unawaited(ref.read(knownLibrariesProvider.notifier).look());
    // The checks report on their own tiles; the spinner only answers the pull.
    await Future<void>.delayed(const Duration(milliseconds: 400));
  }

  bool _away(MusicServer server) {
    if (ref.watch(folderToChooseProvider(server)).value ?? false) return false;
    final ping = ref.watch(serverPingProvider(server));
    return ping.hasError || ping.value == false;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sources = ref.watch(musicSourcesProvider);
    final active = ref.watch(
      musicServiceControllerProvider.select((s) => s.value?.currentServer),
    );
    final root = SettingsRoot.isOver(context);
    if (sources.isEmpty) {
      return SettingsPage(
        title: l10n.listenFrom,
        sections: [
          NoteBox(l10n.settingsServersNoServersYet, icon: AppIcons.dns),
          SettingsSection(
            title: l10n.settingsServersAddSource,
            child: const AddSourceTiles(),
          ),
        ],
      );
    }

    void add() => unawaited(showAddSource(context));
    if (active != null && _away(active)) {
      final (there, gone) = (
        [
          for (final s in sources)
            if (!_away(s.server)) s,
        ],
        [
          for (final s in sources)
            if (_away(s.server)) s,
        ],
      );
      return SettingsPage(
        title: l10n.settingsServersAway(active.name),
        line: root ? null : _AwayLine(active),
        onRefresh: _refresh,
        sections: [
          _AwayActions(active, titled: root),
          _Meanwhile(there),
          SettingsSection(
            title: l10n.listenAway,
            action: l10n.commonAdd,
            onAction: add,
            child: SourceTiles(sources: gone),
          ),
        ],
      );
    }

    final tiles = SourceTiles(sources: sources, fills: true);
    return SettingsPage(
      title: l10n.listenFrom,
      onRefresh: _refresh,
      actions: [
        FlumaelButton(
          label: l10n.commonAdd,
          style: FlumaelButtonStyle.soft,
          onTap: add,
        ),
      ],
      sections: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: FlumaelTokens.itemGap,
          children: [
            if (active == null) NoteBox(l10n.settingsServersNoneInUse),
            // Among the tabs the page has no title of its own.
            if (root)
              SettingsSection(
                title: l10n.listenFrom,
                action: l10n.commonAdd,
                onAction: add,
                child: tiles,
              )
            else
              tiles,
            if (active != null) _InUseRows(active),
          ],
        ),
      ],
    );
  }
}

/// The kinds of source that can be added, each opening its form.
Future<void> showAddSource(BuildContext context) => showFlumaelSheet<void>(
  context,
  builder: (sheet) => FlumaelSheetBody(
    title: AppLocalizations.of(sheet).homeSourcesTitle,
    body: AddSourceRows(
      onChosen: (type) {
        Navigator.pop(sheet);
        openAddSource(context, type);
      },
    ),
  ),
);

/// The server in use, by its name or its place, and its page behind it; of a
/// folder also when it was read, with the way to read it again.
class _InUseRows extends ConsumerWidget {
  final MusicServer server;

  const _InUseRows(this.server);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final indexed = isIndexedServer(server);
    final place = serverLocation(server);
    final (reach, wrong: _) = watchReach(l10n, ref, server);
    return RowGroup(
      children: [
        SettingRow(
          leading: ServerMark(server.type),
          title: indexed ? place : server.name,
          description: indexed || !context.isWide ? reach : '$reach, $place',
          onTap: () => openServerPage(context, server),
        ),
        if (indexed) _ReadRow(server),
      ],
    );
  }
}

class _ReadRow extends ConsumerWidget implements SegmentRow {
  final MusicServer server;

  const _ReadRow(this.server);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final reading = watchIndexing(ref, server);
    final choose = ref.watch(folderToChooseProvider(server)).value ?? false;
    final (read, total, at) = ref.watch(
      localIndexingProvider.select(
        (s) => (s.scanned, s.total, s.lastIndexedAt[server.id]),
      ),
    );
    return SettingRow(
      short: true,
      leading: const IconMark(AppIcons.schedule),
      title: !reading
          ? _day(l10n, at)
          : read == 0
          ? l10n.settingsServersScanning
          : l10n.settingsServersUpdating,
      description: reading
          ? readingWords(l10n, read: read, of: total)
          : at == null
          ? null
          : l10n.settingsServersReadAt(
              DateFormat.Hm(l10n.localeName).format(at),
            ),
      control: FlumaelButton(
        label: reading
            ? l10n.commonStop
            : choose
            ? l10n.settingsAddChooseFolder
            : l10n.settingsServersUpdate,
        style: FlumaelButtonStyle.soft,
        onTap: reading
            ? () => confirmStopIndexing(context, ref)
            : choose
            ? () => ServerSignIn.chooseAgain(context, ref, server)
            : () => reindexServer(context, ref, server),
      ),
    );
  }

  static String _day(AppLocalizations l10n, DateTime? at) {
    if (at == null) return l10n.settingsServersReadInPart;
    return switch (daysAgo(at)) {
      0 => l10n.settingsServersReadToday,
      1 => l10n.settingsServersReadYesterday,
      _ => l10n.settingsServersIndexedOn(
        DateFormat.yMMMd(l10n.localeName).format(at),
      ),
    };
  }
}

/// Why it may be that [server] does not answer.
class _AwayLine extends StatelessWidget {
  final MusicServer server;

  const _AwayLine(this.server);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Text(
      server.type == 'local'
          ? l10n.settingsServersAwayFolder
          : l10n.settingsServersAwayBody,
      style: FlumaelTokens.bodyL(color: FlumaelTokens.of(context).inkMuted),
    );
  }
}

/// What to do about the server in use that does not answer.
class _AwayActions extends ConsumerWidget {
  final MusicServer server;

  /// The page has no title that says it.
  final bool titled;

  const _AwayActions(this.server, {required this.titled});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final remote = !isIndexedServer(server);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (titled) ...[
          PageTitle(l10n.settingsServersAway(server.name)),
          _AwayLine(server),
          const SizedBox(height: FlumaelTokens.titleGap),
        ],
        EqualButtons(
          start: true,
          children: [
            FlumaelButton(
              label: l10n.commonTryAgain,
              loading: ref.watch(serverPingProvider(server)).isLoading,
              onTap: () => ref.invalidate(serverPingProvider(server)),
            ),
            FlumaelButton(
              label: remote
                  ? l10n.settingsServersNewAddress
                  : l10n.listenSettingsOf(server.name),
              style: FlumaelButtonStyle.soft,
              // A share's or a folder's is on its page.
              onTap: remote
                  ? () => addServerAddress(context, ref, server)
                  : () => openServerPage(context, server),
            ),
          ],
        ),
      ],
    );
  }
}

/// What there is to listen to while the server in use is away: what of it is
/// on this device, and the sources that answer.
class _Meanwhile extends ConsumerWidget {
  final List<MusicSource> there;

  const _Meanwhile(this.there);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final songs = ref.watch(downloadedTracksProvider);
    if (songs.isEmpty && there.isEmpty) return const SizedBox.shrink();
    return SettingsSection(
      title: l10n.listenMeanwhile,
      child: SourceTiles(
        sources: there,
        first: songs.isEmpty
            ? null
            : SourceTile(
                key: const ValueKey('downloads'),
                artwork: songs.first.toArtworkRef(
                  ref.watch(ownServerIdProvider),
                ),
                icon: AppIcons.download,
                title: l10n.navDownloads,
                subtitle: l10n.listenDownloaded(l10n.songCount(songs.length)),
                onTap: () => context.go('/downloads'),
              ),
      ),
    );
  }
}
