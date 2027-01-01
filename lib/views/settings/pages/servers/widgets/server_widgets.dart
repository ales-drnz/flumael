import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/server_ping_provider.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/settings/pages/servers/providers/server_settings_providers.dart';
import 'package:flumael/views/settings/pages/servers/server_actions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

/// Opens a server's own page.
void openServerPage(BuildContext context, MusicServer server) => context
    .pushNamed('settings_server_detail', pathParameters: {'id': server.id});

/// Whether [server] is being indexed now.
bool watchIndexing(WidgetRef ref, MusicServer server) => ref.watch(
  localIndexingProvider.select(
    (s) => s.isIndexing && s.activeServerId == server.id,
  ),
);

/// Whether [server] answered its last check, in a word, and whether something
/// is to be done about it.
(String, {bool wrong}) watchReach(
  AppLocalizations l10n,
  WidgetRef ref,
  MusicServer server,
) {
  if (ref.watch(folderToChooseProvider(server)).value ?? false) {
    return (l10n.settingsServersChooseAgain, wrong: true);
  }
  final ping = ref.watch(serverPingProvider(server));
  if (ping.isLoading) return (l10n.settingsServersChecking, wrong: false);
  return !ping.hasError && (ping.value ?? false)
      ? (l10n.settingsServersReachable, wrong: false)
      : (l10n.settingsServersUnreachable, wrong: true);
}

/// Whether the server answered its last check, in a word; before it, where it
/// is asked, whether it is the one [inUse].
class ServerReachability extends ConsumerWidget {
  final MusicServer server;
  final String? suffix;
  final bool? inUse;

  const ServerReachability({
    super.key,
    required this.server,
    this.suffix,
    this.inUse,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final (word, :wrong) = watchReach(l10n, ref, server);
    final t = FlumaelTokens.of(context);
    return Text.rich(
      TextSpan(
        children: [
          if (inUse case final inUse?)
            TextSpan(
              text:
                  '${inUse ? l10n.settingsServersInUse : l10n.settingsServersNotInUse}, ',
            ),
          TextSpan(
            text: inUse == null ? word : word.toLowerCase(),
            style: TextStyle(color: wrong ? t.danger : null),
          ),
          if (suffix != null)
            TextSpan(
              text: ', $suffix',
              style: TextStyle(color: t.inkMuted),
            ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: FlumaelTokens.meta(color: t.inkMuted),
    );
  }
}

/// When a Samba/local library was last indexed and how, or which library
/// of a Plex/Jellyfin server is played.
String? serverDetailLine(
  AppLocalizations l10n,
  WidgetRef ref,
  MusicServer server,
) {
  if (isIndexedServer(server)) {
    final at = ref.watch(
      localIndexingProvider.select((s) => s.lastIndexedAt[server.id]),
    );
    return indexedAtLabel(l10n, at);
  }
  final name = activeLibraryName(ref, server);
  return name == null ? null : l10n.settingsServersLibraryNamed(name);
}

/// The name of the library played on the server in use: the chosen one,
/// or the first music library when none was chosen.
String? activeLibraryName(WidgetRef ref, MusicServer server) {
  final libs = ref.watch(activeLibrariesProvider).value;
  if (libs == null || libs.isEmpty) return null;
  final chosen = libs.where((l) => l.id == server.libraryId);
  if (chosen.isNotEmpty) return chosen.first.name;
  final music = libs.where((l) => l.type.name == 'music');
  return music.isEmpty ? null : music.first.name;
}

/// How far the reading of the files is, in words.
String readingWords(
  AppLocalizations l10n, {
  required int read,
  required int of,
}) {
  final nf = NumberFormat.decimalPattern(l10n.localeName);
  // While the folders are walked the total grows and nothing is read yet.
  return read == 0
      ? l10n.settingsServersFilesFound(of)
      : l10n.settingsServersSongsRead(nf.format(read), nf.format(of));
}
