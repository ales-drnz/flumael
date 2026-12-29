import 'dart:async';

import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/shared/providers/track_selection.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/room/own_library_scope.dart';
import 'package:flumael/shared/widgets/sheets/add_to_playlist_sheet.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// What the picked songs can do, where the list's own buttons were: Play
/// stays in its place.
class SelectionActions extends ConsumerWidget {
  /// In a playlist of the user's own: takes them out of it.
  final void Function(List<MediaEntity> tracks)? onRemove;

  /// How [onRemove] is called where the list is no server's playlist.
  final String? removeLabel;
  final IconData removeIcon;

  /// Whether the songs are all on this device already: there is nothing to
  /// download.
  final bool here;

  const SelectionActions({
    super.key,
    this.onRemove,
    this.removeLabel,
    this.removeIcon = AppIcons.playlist_remove,
    this.here = false,
  });

  static const double _wordsFrom = 720;

  /// With one more to say.
  static const double _allWordsFrom = 980;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final t = FlumaelTokens.of(context);
    final count = ref.watch(trackSelectionProvider.select((s) => s.length));
    final selection = ref.read(trackSelectionProvider.notifier);
    final own = OwnLibraryScope.isOwn(context);
    final (edits, downloads) = ref.watch(
      (own ? ownMusicServiceProvider : musicServiceProvider).select(
        (s) => (s.capabilities.playlistEdit, s.capabilities.downloads),
      ),
    );
    VoidCallback act(void Function(List<MediaEntity> tracks) run) => () {
      final tracks = ref.read(trackSelectionProvider).tracks;
      if (tracks.isEmpty) return;
      run(tracks);
      selection.clear();
    };
    final play = act(
      (tracks) => unawaited(
        ref.read(playerControllerProvider.notifier).playAlbum(tracks, own: own),
      ),
    );
    final add = act(
      (tracks) =>
          AddToPlaylistSheet.show(context, tracks.first, tracks: tracks),
    );
    final queue = act(
      (tracks) => unawaited(
        ref
            .read(playerControllerProvider.notifier)
            .addAllToQueue(tracks, own: own),
      ),
    );
    final download = act((tracks) {
      final downloader = ref.read(downloadServiceProvider.notifier);
      for (final track in tracks) {
        unawaited(downloader.downloadTrack(track));
      }
    });
    return LayoutBuilder(
      builder: (context, c) {
        // On a phone the glyphs alone.
        final words =
            c.maxWidth >= (onRemove == null ? _wordsFrom : _allWordsFrom);
        Widget soft(IconData icon, String label, VoidCallback onTap) => words
            ? Flexible(
                child: FlumaelButton(
                  icon: icon,
                  label: label,
                  style: FlumaelButtonStyle.soft,
                  onTap: onTap,
                ),
              )
            : FlumaelIconButton(
                icon: icon,
                style: FlumaelButtonStyle.soft,
                tooltip: label,
                onTap: onTap,
              );
        return Row(
          spacing: FlumaelTokens.inlineGap,
          children: [
            Expanded(
              child: Row(
                spacing: FlumaelTokens.inlineGap,
                children: [
                  if (words)
                    FlumaelButton(
                      icon: AppIcons.play_arrow,
                      label: l10n.play,
                      onTap: play,
                    )
                  else
                    FlumaelIconButton(
                      icon: AppIcons.play_arrow,
                      filled: true,
                      tooltip: l10n.play,
                      onTap: play,
                    ),
                  soft(AppIcons.queue_music, l10n.menuPlayLast, queue),
                  if (edits)
                    soft(AppIcons.playlist_add, l10n.menuAddToPlaylist, add),
                  if (downloads && !here)
                    soft(AppIcons.download, l10n.commonDownload, download),
                  if (onRemove case final remove?)
                    soft(
                      removeIcon,
                      removeLabel ?? l10n.menuRemoveFromPlaylist,
                      act(remove),
                    ),
                ],
              ),
            ),
            Text(
              words ? l10n.songCount(count) : '$count',
              semanticsLabel: l10n.songCount(count),
              style: FlumaelTokens.titleS(color: t.ink),
            ),
            FlumaelIconButton(
              icon: AppIcons.close,
              style: FlumaelButtonStyle.soft,
              tooltip: l10n.librarySelectionClear,
              onTap: selection.clear,
            ),
          ],
        );
      },
    );
  }
}
