import 'dart:typed_data';

import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/downloads/offline_songs_models.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/utils/format_bytes.dart';
import 'package:flumael/shared/widgets/dialogs/remove_download.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/on_edge.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/library/loading.dart';
import 'package:flumael/shared/widgets/library/remove_swipe.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/shared/widgets/track_info/track_info_view.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const double _coverSize = 44;

/// A downloaded album: a tap shows or hides its songs.
class OfflineAlbumRow extends StatelessWidget {
  final AlbumGroup album;
  final RowPlace place;
  final bool expanded;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  const OfflineAlbumRow({
    super.key,
    required this.album,
    required this.place,
    required this.expanded,
    required this.onToggle,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    return Padding(
      padding: EdgeInsets.only(
        top: place.isFirst ? 0 : FlumaelTokens.segmentGap,
      ),
      child: Semantics(
        expanded: expanded,
        child: HoverRow(
          place: place,
          onTap: onToggle,
          minHeight: 60,
          picture: _coverSize,
          child: Row(
            children: [
              Expanded(
                child: SettingWords(
                  leading: _OfflineCover(
                    trackId: album.tracks.first.metadata.id,
                  ),
                  title: album.name,
                  description:
                      '${l10n.trackCount(album.tracks.length)}, '
                      '${formatBytes(album.sizeBytes, locale: locale)}',
                ),
              ),
              FlumaelIconButton(
                icon: AppIcons.delete,
                tooltip: l10n.menuRemoveDownload,
                color: t.danger,
                onTap: onDelete,
              ),
              AnimatedRotation(
                turns: expanded ? 0.5 : 0,
                duration: FlumaelMotion.move(context, FlumaelMotion.state),
                child: Icon(AppIcons.expand_more, size: 22, color: t.inkMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A downloaded song under its album: a tap opens what is known of the
/// file; its button or a swipe deletes it.
class OfflineTrackRow extends ConsumerWidget {
  final OfflineTrack track;
  final String serverId;
  final RowPlace place;
  final VoidCallback onDelete;

  const OfflineTrackRow({
    super.key,
    required this.track,
    required this.serverId,
    required this.place,
    required this.onDelete,
  });

  Future<bool> _confirm(BuildContext context, WidgetRef ref) =>
      confirmRemoveDownload(
        context,
        ref,
        name: track.metadata.name,
        count: 1,
        song: true,
        serverId: serverId,
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final meta = track.metadata;
    Widget number(int? n) => Text(
      n?.toString() ?? '–',
      textAlign: TextAlign.center,
      style: FlumaelTokens.figures(color: t.inkMuted),
    );

    return RemoveSwipe(
      key: ValueKey(meta.id),
      corners: place.corners(FlumaelShape.l),
      gap: const EdgeInsets.only(top: FlumaelTokens.segmentGap),
      confirm: () => _confirm(context, ref),
      onRemoved: onDelete,
      child: HoverRow(
        place: place,
        onTap: () => showTrackInfo(context, meta, downloaded: true),
        child: Row(
          children: [
            Expanded(
              child: SettingWords(
                leading: SizedBox(
                  width: _coverSize,
                  child: meta.indexNumber != null
                      ? number(meta.indexNumber)
                      : FutureBuilder<int?>(
                          future: ref
                              .read(downloadServiceProvider.notifier)
                              .readOfflineTrackNumber(meta.id),
                          builder: (context, snap) => number(snap.data),
                        ),
                ),
                title: meta.name,
                description: _fileLine(context),
              ),
            ),
            OnEdge.glyph(
              child: FlumaelIconButton(
                icon: AppIcons.delete,
                tooltip: AppLocalizations.of(context).menuRemoveDownload,
                color: t.danger,
                onTap: () async {
                  if (await _confirm(context, ref)) onDelete();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Codecs that keep every bit, whatever quality was asked for: a server
  /// that does not transcode records none.
  static const _lossless = {
    'flac',
    'alac',
    'wav',
    'wave',
    'aiff',
    'aif',
    'ape',
    'dsd',
    'dsf',
    'dff',
    'tak',
    'tta',
    'wv',
  };

  /// "FLAC, lossless, 32 MB", "M4A, AAC, 320 kbps, 9 MB".
  String _fileLine(BuildContext context) {
    final format = track.format?.toUpperCase();
    final codec = track.metadata.codec?.toUpperCase();
    final bitrate = track.bitrate;
    final lossless =
        _lossless.contains((codec ?? format)?.toLowerCase()) ||
        // The stored label of the original quality, where nothing else is known.
        (codec ?? format) == null && track.qualityLabel == 'Maximum';
    return [
      ?format,
      if (codec != null && codec != format) codec,
      if (lossless)
        AppLocalizations.of(context).settingsStorageLossless
      else if (bitrate != null)
        '${(bitrate / 1000).round()} kbps',
      formatBytes(
        track.sizeBytes,
        locale: Localizations.localeOf(context).toString(),
      ),
    ].join(', ');
  }
}

/// The cover kept beside a downloaded song.
class _OfflineCover extends ConsumerStatefulWidget {
  final String trackId;

  const _OfflineCover({required this.trackId});

  @override
  ConsumerState<_OfflineCover> createState() => _OfflineCoverState();
}

class _OfflineCoverState extends ConsumerState<_OfflineCover> {
  late Future<Uint8List?> _bytes = _read();

  Future<Uint8List?> _read() => ref
      .read(downloadServiceProvider.notifier)
      .readOfflineArtwork(widget.trackId);

  @override
  void didUpdateWidget(_OfflineCover old) {
    super.didUpdateWidget(old);
    if (old.trackId != widget.trackId) _bytes = _read();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    future: _bytes,
    builder: (context, snap) => snap.connectionState == ConnectionState.waiting
        ? const LoadingBlock(width: _coverSize, height: _coverSize)
        : CommonImage(
            imageBytes: snap.data,
            placeholderIcon: AppIcons.album,
            width: _coverSize,
            height: _coverSize,
          ),
  );
}
