import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Asks before songs are taken off this device, the same way wherever it is
/// done: how many go, and where they stay.
///
/// [name] is the album or the playlist they are of, or the [song] itself; null
/// where they were picked. [serverId] is the server they came from, the user's
/// own unless said. [removal] says what else has its songs.
Future<bool> confirmRemoveDownload(
  BuildContext context,
  WidgetRef ref, {
  String? name,
  required int count,
  bool song = false,
  String? serverId,
  DownloadRemoval? removal,
}) {
  final l10n = AppLocalizations.of(context);
  final id = serverId ?? ref.read(ownServerIdProvider);
  final server = ref
      .read(musicServiceControllerProvider)
      .value
      ?.servers
      .where((s) => s.id == id)
      .firstOrNull;
  final going = name == null
      ? l10n.removeDownloadSongs(count)
      : song
      ? l10n.removeDownloadSong(name)
      : count == 0
      ? l10n.removeDownloadNoneGoes(name)
      : l10n.removeDownloadOf(count, name);
  final staying = server?.type == 'samba'
      ? l10n.removeDownloadOnShare(count)
      : l10n.removeDownloadOnServer(count);
  final others = removal?.others ?? const [];
  final kept = removal?.staying.length ?? 0;
  return showDestructiveConfirm(
    context,
    title: l10n.menuRemoveDownloadTitle,
    message: count == 0 ? going : '$going $staying',
    note: others.isEmpty
        ? null
        : (
            kept > 0
                ? l10n.removeDownloadKept(kept)
                : l10n.removeDownloadMissing(count),
            l10n.removeDownloadAlsoIn(others.length - 1, others.first.name),
          ),
    confirmLabel: l10n.commonRemove,
  );
}
