import 'dart:async';

import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/shared/providers/track_selection.dart';
import 'package:flumael/shared/widgets/flumael/dock_pill.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/room/own_library_scope.dart';
import 'package:flumael/shared/widgets/sheets/add_to_playlist_sheet.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// What the picked songs can do, at the foot of the window while there are
/// any: over a phone's dock, as wide as it, or in the middle of a wide
/// window's page, only as long as what it holds ([hug]). It comes and goes
/// with a fade.
class SelectionBar extends ConsumerWidget {
  final bool hug;

  const SelectionBar({super.key, this.hug = false});

  /// As every dock.
  static const double height = DockPill.height;

  /// How far it stands from the edge of a wide window's page, and what it
  /// takes of it.
  static const double edge = FlumaelTokens.itemGap;
  static const double room = height + edge;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(trackSelectionProvider.select((s) => s.length));
    final list = ref.read(trackSelectionProvider.notifier).onScreen();
    return AnimatedSwitcher(
      duration: FlumaelMotion.swap(context, FlumaelMotion.state),
      reverseDuration: FlumaelMotion.micro,
      switchInCurve: FlumaelMotion.fadeCurve,
      // What goes is only looked at, with the number it had.
      layoutBuilder: (child, old) => Stack(
        alignment: Alignment.center,
        children: [
          for (final o in old)
            IgnorePointer(
              key: o.key,
              child: ExcludeFocus(child: ExcludeSemantics(child: o)),
            ),
          ?child,
        ],
      ),
      child: count == 0 || list == null
          ? null
          : _Bar(count: count, list: list, hug: hug),
    );
  }
}

typedef _Action = ({IconData icon, String label, VoidCallback run});

class _Bar extends ConsumerWidget {
  final int count;
  final PickedList list;
  final bool hug;

  const _Bar({required this.count, required this.list, required this.hug});

  List<_Action> _actions(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final own = OwnLibraryScope.isOwn(list.context);
    final (edits, downloads) = ref.watch(
      (own ? ownMusicServiceProvider : musicServiceProvider).select(
        (s) => (s.capabilities.playlistEdit, s.capabilities.downloads),
      ),
    );
    _Action action(
      IconData icon,
      String label,
      void Function(List<MediaEntity> tracks) run,
    ) => (
      icon: icon,
      label: label,
      run: () {
        final tracks = ref.read(trackSelectionProvider).tracks;
        if (tracks.isEmpty) return;
        run(tracks);
        ref.read(trackSelectionProvider.notifier).clear();
      },
    );
    final player = ref.read(playerControllerProvider.notifier);
    final removal = list.removal;
    return [
      action(
        AppIcons.play_arrow,
        l10n.play,
        (tracks) => unawaited(player.playAlbum(tracks, own: own)),
      ),
      action(
        AppIcons.queue_music,
        l10n.menuPlayLast,
        (tracks) => unawaited(player.addAllToQueue(tracks, own: own)),
      ),
      if (edits)
        action(
          AppIcons.playlist_add,
          l10n.menuAddToPlaylist,
          (tracks) => AddToPlaylistSheet.show(
            list.context,
            tracks.first,
            tracks: tracks,
          ),
        ),
      if (downloads && !list.onDevice)
        action(AppIcons.download, l10n.commonDownload, (tracks) {
          final downloader = ref.read(downloadServiceProvider.notifier);
          // Together they come one at a time, however many they are.
          unawaited(
            tracks.length == 1
                ? downloader.downloadTrack(tracks.single)
                : downloader.downloadAlbum(
                    'picked-${DateTime.now().microsecondsSinceEpoch}',
                    tracks,
                  ),
          );
        }),
      if (removal != null) action(removal.icon, removal.label, removal.run),
    ];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final actions = _actions(context, ref);
    final style = FlumaelTokens.titleS(color: t.onInverseSurface);
    final words = l10n.songCount(count);
    return LayoutBuilder(
      builder: (context, c) {
        const ends = 2 * DockPill.ring;
        final said = TitleText.widthOf(context, words, style).ceilToDouble();
        // A word is whole or it is not there: the glyphs alone say less, and
        // never half of it.
        final named =
            hug &&
            c.maxWidth >=
                actions.fold<double>(
                  ends + DockPill.place + said + _Place.gap * 2,
                  (sum, a) => sum + _Place.widthOf(context, a.label),
                );
        final left = c.maxWidth - ends - DockPill.place * (actions.length + 1);
        final number = Padding(
          padding: const EdgeInsetsDirectional.only(
            start: DockPill.ring,
            end: _Place.gap,
          ),
          child: Semantics(
            liveRegion: true,
            label: words,
            excludeSemantics: true,
            child: Text(
              said + DockPill.ring + _Place.gap <= left ? words : '$count',
              maxLines: 1,
              softWrap: false,
              style: style,
            ),
          ),
        );
        return DecoratedBox(
          decoration: ShapeDecoration(
            color: t.inverseSurface,
            shape: const StadiumBorder(),
          ),
          child: SizedBox(
            height: SelectionBar.height,
            child: Padding(
              padding: const EdgeInsets.all(DockPill.ring),
              child: Row(
                mainAxisSize: hug ? MainAxisSize.min : MainAxisSize.max,
                children: [
                  _Place(
                    icon: AppIcons.close,
                    label: l10n.librarySelectionClear,
                    onTap: ref.read(trackSelectionProvider.notifier).clear,
                  ),
                  if (hug) number else Expanded(child: number),
                  for (final a in actions)
                    _Place(
                      icon: a.icon,
                      label: a.label,
                      named: named,
                      onTap: a.run,
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// One of the bar's places: a glyph as in a dock, with its word beside it
/// where all of them have the room.
class _Place extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool named;
  final VoidCallback onTap;

  const _Place({
    required this.icon,
    required this.label,
    this.named = false,
    required this.onTap,
  });

  static const double _glyph = 24;
  static const double gap = FlumaelTokens.controlGap;
  static const double _between = FlumaelTokens.inlineGap;

  static double widthOf(BuildContext context, String label) =>
      2 * gap +
      _glyph +
      _between +
      TitleText.widthOf(context, label, FlumaelTokens.labelM()).ceilToDouble();

  @override
  Widget build(BuildContext context) {
    final ink = FlumaelTokens.of(context).onInverseSurface;
    final glyph = Icon(icon, size: _glyph, color: ink);
    final place = Pressable(
      onTap: onTap,
      semanticLabel: label,
      shape: const ControlShape.pill(),
      pressedShape: const ControlShape.rounded(FlumaelShape.l),
      overlayColor: ink,
      child: SizedBox(
        width: named ? null : DockPill.place,
        height: DockPill.place,
        child: named
            ? Padding(
                padding: const EdgeInsets.symmetric(horizontal: gap),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: _between,
                  children: [
                    glyph,
                    Text(
                      label,
                      maxLines: 1,
                      softWrap: false,
                      style: FlumaelTokens.labelM(color: ink),
                    ),
                  ],
                ),
              )
            : Center(child: glyph),
      ),
    );
    return named ? place : Tooltip(message: label, child: place);
  }
}
