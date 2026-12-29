import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/library_local_state.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Asks for a new name and renames the playlist on the server; resolves to
/// the name, or null. An unchanged or empty name just closes.
abstract final class RenamePlaylistDialog {
  static Future<String?> show(
    BuildContext context,
    WidgetRef ref,
    MediaEntity entity,
  ) {
    final l10n = AppLocalizations.of(context);
    return showTextInputSheet(
      context,
      title: l10n.commonRenamePlaylist,
      label: l10n.libraryPlaylistNameHint,
      initial: entity.name,
      confirmLabel: l10n.commonRename,
      submit: (name) async {
        if (name.isEmpty || name == entity.name) return null;
        try {
          await ref.read(musicServiceProvider).renamePlaylist(entity.id, name);
          // The list and the detail header both read nameOverridesProvider:
          // without this the new name would show nowhere.
          ref.read(nameOverridesProvider.notifier).set(entity.id, name);
          return null;
        } catch (e, s) {
          ErrorReporter.report(
            e,
            s,
            source: 'server',
            context: 'rename playlist',
          );
          return l10n.libraryRenamePlaylistFailed;
        }
      },
    );
  }
}
