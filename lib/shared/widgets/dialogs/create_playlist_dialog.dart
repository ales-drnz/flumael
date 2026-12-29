import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/library_local_state.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/widgets/app_menu/entity_tracks.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Asks for a name and creates the playlist; resolves to it once the server
/// has it, or null. A failure is shown under the field and the sheet
/// stays open.
abstract final class CreatePlaylistDialog {
  static Future<MediaEntity?> show(
    BuildContext context,
    WidgetRef ref, {

    /// What the new playlist starts with: a track, or every track of it.
    MediaEntity? from,
  }) async {
    final l10n = AppLocalizations.of(context);
    MediaEntity? made;
    final name = await showTextInputSheet(
      context,
      title: l10n.libraryCreatePlaylist,
      label: l10n.libraryPlaylistNameHint,
      confirmLabel: l10n.commonCreate,
      // An empty name marks the field (with no words: the label says it).
      validate: (name) => name.isEmpty ? '' : null,
      submit: (name) async {
        try {
          final service = ref.read(musicServiceProvider);
          final tracks = from == null
              ? null
              : await entityTracks(service, from);
          made = await service.createPlaylist(
            name,
            itemIds: tracks == null ? null : [for (final t in tracks) t.id],
          );
          ref.read(libraryMutationSignalProvider.notifier).notify();
          return null;
        } catch (e, s) {
          ErrorReporter.report(
            e,
            s,
            source: 'server',
            context: 'create playlist',
          );
          return l10n.libraryCreatePlaylistFailed;
        }
      },
    );
    return name == null ? null : made;
  }
}
