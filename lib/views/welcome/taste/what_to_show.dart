import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/library/entity_row.dart';
import 'package:flumael/shared/widgets/library/entity_words.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The last step of the first run: whether the Library has all of it, or what
/// was picked alone. The two choices are drawn with what they have:
/// the server's covers, and the very ones just picked.
class WhatToShow extends StatelessWidget {
  final String server;
  final List<MediaEntity> covers;

  /// What was picked, in the order it stands.
  final List<MediaEntity> picked;
  final bool chosen;
  final ValueChanged<bool> onChanged;

  /// Takes a Library from a file instead.
  final VoidCallback onFile;

  const WhatToShow({
    super.key,
    required this.server,
    required this.covers,
    required this.picked,
    required this.chosen,
    required this.onChanged,
    required this.onFile,
  });

  static const double _sideBySide = 720;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final l10n = AppLocalizations.of(context);
      final wide = c.maxWidth >= _sideBySide;
      Widget choice(
        bool value,
        String label,
        String body, {
        required List<MediaEntity> shown,
      }) => _ChoiceCard(
        label: label,
        body: body,
        shown: shown,
        wide: wide,
        selected: chosen == value,
        onTap: () => onChanged(value),
      );
      final cards = [
        choice(
          false,
          l10n.collectionEverything,
          l10n.collectionEverythingOn(server),
          shown: covers,
        ),
        choice(
          true,
          l10n.collectionOnlyChosen,
          l10n.collectionOnlyChosenBody,
          shown: picked,
        ),
      ];
      final gap = wide ? FlumaelTokens.itemGap : FlumaelTokens.controlGap;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: gap,
        children: [
          if (wide)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: gap,
                children: [for (final c in cards) Expanded(child: c)],
              ),
            )
          else
            ...cards,
          _FileCard(onTap: onFile),
        ],
      );
    },
  );
}

/// A choice as its picture and its words. The picture's corners are the
/// card's less the room between them.
class _ChoiceCard extends StatelessWidget {
  final String label;
  final String body;
  final List<MediaEntity> shown;
  final bool wide;
  final bool selected;
  final VoidCallback onTap;

  const _ChoiceCard({
    required this.label,
    required this.body,
    required this.shown,
    required this.wide,
    required this.selected,
    required this.onTap,
  });

  static const double corner = FlumaelShape.pane;

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final pad = wide ? FlumaelTokens.itemGap : FlumaelTokens.controlGap;
    return Pressable(
      onTap: onTap,
      semanticLabel: '$label. $body',
      selected: selected,
      side: selected ? BorderSide(color: t.primary, width: 2) : BorderSide.none,
      shape: const ControlShape.rounded(corner),
      pressedShape: const ControlShape.rounded(FlumaelShape.xl),
      fill: selected ? t.secondaryContainer : t.surfaceContainerHigh,
      overlayColor: t.ink,
      pressedScale: FlumaelTokens.pressLarge,
      child: Padding(
        padding: EdgeInsets.all(pad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Wall(
              shown: shown,
              columns: wide ? 5 : 6,
              rows: wide ? 3 : 2,
              corner: corner - pad,
            ),
            SizedBox(height: pad),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text(
                    label,
                    style: FlumaelTokens.text(
                      wide ? 24 : 20,
                      color: t.ink,
                      weight: FontWeight.w600,
                      height: 1.3,
                    ),
                  ),
                  Text(body, style: FlumaelTokens.body(color: t.inkMuted)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Covers in a grid; the places nothing was picked for are empty.
class _Wall extends ConsumerWidget {
  final List<MediaEntity> shown;

  final int columns;
  final int rows;

  /// Round the whole of it; inside, a cover's own.
  final double corner;

  const _Wall({
    required this.shown,
    required this.columns,
    required this.rows,
    required this.corner,
  });

  static const double _gap = 6;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final serverId = ref.watch(currentServerIdProvider);
    BorderRadius at(int x, int y) {
      Radius r(bool outer) => Radius.circular(outer ? corner : FlumaelShape.s);
      final (left, right) = (x == 0, x == columns - 1);
      final (top, bottom) = (y == 0, y == rows - 1);
      return BorderRadius.only(
        topLeft: r(left && top),
        topRight: r(right && top),
        bottomLeft: r(left && bottom),
        bottomRight: r(right && bottom),
      );
    }

    return Column(
      spacing: _gap,
      children: [
        for (var y = 0; y < rows; y++)
          Row(
            spacing: _gap,
            children: [
              for (var x = 0; x < columns; x++)
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (y * columns + x >= shown.length)
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: t.ink.withValues(alpha: 0.06),
                              borderRadius: at(x, y),
                            ),
                          ),
                        if (y * columns + x case final i when i < shown.length)
                          _cover(shown[i], at(x, y), serverId),
                      ],
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _cover(MediaEntity e, BorderRadius corners, String? serverId) {
    final round = e.type == MediaItemType.artist;
    return ClipRRect(
      borderRadius: round ? BorderRadius.circular(1000) : corners,
      child: CommonImage(
        artwork: e.toArtworkRef(serverId),
        placeholderIcon: entityIcon(e),
        width: double.infinity,
        height: double.infinity,
        borderRadius: 0,
      ),
    );
  }
}

/// What was taken out of another device: no picture, since it is not known.
class _FileCard extends StatelessWidget {
  final VoidCallback onTap;

  const _FileCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    return Pressable(
      onTap: onTap,
      semanticLabel:
          '${l10n.collectionFromFile}. ${l10n.collectionFromFileBody}',
      shape: const ControlShape.rounded(_ChoiceCard.corner),
      pressedShape: const ControlShape.rounded(FlumaelShape.xl),
      fill: t.surfaceContainerHigh,
      overlayColor: t.ink,
      pressedScale: FlumaelTokens.pressLarge,
      child: Padding(
        padding: const EdgeInsets.all(FlumaelTokens.itemGap),
        child: Row(
          spacing: FlumaelTokens.itemGap,
          children: [
            const IconMark(AppIcons.file_open),
            Expanded(
              child: RowWords(
                l10n.collectionFromFile,
                subtitle: l10n.collectionFromFileBody,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
