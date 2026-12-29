import 'dart:math' as math;

import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/suggestions.dart';
import 'package:flumael/shared/widgets/collection/collection_sign.dart';
import 'package:flumael/shared/widgets/collection/suggestion_shelf.dart';
import 'package:flumael/shared/widgets/flumael/cover_scope.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/library/cover_card.dart';
import 'package:flumael/shared/widgets/library/cover_grid.dart';
import 'package:flumael/shared/widgets/library/entity_words.dart';
import 'package:flumael/shared/widgets/library/section_frame.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Side by side where there is room for two, else a row that scrolls; one
/// alone has the whole width.
class SuggestionCards extends StatelessWidget {
  final List<Suggestions> cards;

  const SuggestionCards(this.cards, {super.key});

  /// The least a card is wide beside another.
  static const double _least = 300;

  /// In a row a card leaves this much to the next.
  static const double _share = 0.82;
  static const double _most = 336;

  static bool inRow(double width, int cards) =>
      cards > 1 && width < 2 * _least + FlumaelTokens.itemGap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      if (inRow(c.maxWidth, cards.length)) {
        final width = math.min(_most, c.maxWidth * _share);
        return Rail(
          itemCount: cards.length,
          itemExtent: width,
          height: SuggestionCard.heightFor(context, width),
          gap: FlumaelTokens.controlGap,
          fit: false,
          itemBuilder: (context, i) => SuggestionCard(cards[i]),
        );
      }
      const gap = FlumaelTokens.itemGap;
      final n = ((c.maxWidth + gap) / (_least + gap)).floor().clamp(
        1,
        cards.length,
      );
      return EvenColumns(
        count: n,
        gap: gap,
        children: [for (final s in cards.take(n)) SuggestionCard(s)],
      );
    },
  );
}

/// Four covers and, over them, why they are here: the piece they start from,
/// whose colour the card has.
class SuggestionCard extends ConsumerWidget {
  final Suggestions suggestion;

  const SuggestionCard(this.suggestion, {super.key});

  static const int _shown = 4;
  static const double _pad = FlumaelTokens.boxPad;
  static const double _picture = 48;
  static const double _gap = FlumaelTokens.controlGap;
  static const double _rowGap = FlumaelTokens.itemGap;

  /// From here the four stand side by side.
  static const double _line = 560;

  static double _head(BuildContext context) => math.max(
    _picture,
    2 * MediaQuery.textScalerOf(context).scale(18) * 24 / 18,
  );

  static double heightFor(BuildContext context, double width) {
    final side = (width - 2 * _pad - _gap) / 2;
    final text = CoverMetrics.textExtent(MediaQuery.textScalerOf(context));
    return 2 * _pad +
        _head(context) +
        _rowGap +
        2 * (side + text) +
        _rowGap +
        2;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final piece = suggestion.because;
    final artwork = piece.toArtworkRef(ref.watch(currentServerIdProvider));
    ref.watch(collectionProvider.select((c) => c.setAside));
    final now = ref.read(collectionProvider);
    final collecting = ref.watch(collectingProvider);
    final items = [
      for (final e in suggestion.items)
        if (!now.isSetAside(e)) e,
    ].take(_shown).toList();
    final artist = piece.type == MediaItemType.artist;
    return CoverScope.surface(
      artwork: artwork,
      child: Builder(
        builder: (context) {
          final t = FlumaelTokens.of(context);
          return DecoratedBox(
            decoration: BoxDecoration(
              color: t.ground,
              borderRadius: BorderRadius.circular(FlumaelShape.pane),
            ),
            child: Padding(
              padding: const EdgeInsets.all(_pad),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                spacing: _rowGap,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(minHeight: _head(context)),
                    child: Row(
                      children: [
                        CommonImage(
                          artwork: artwork,
                          placeholderIcon: entityIcon(piece),
                          width: _picture,
                          height: _picture,
                          shape: artist ? BoxShape.circle : BoxShape.rectangle,
                        ),
                        const SizedBox(width: FlumaelTokens.controlGap),
                        Expanded(
                          child: Semantics(
                            header: true,
                            child: Text(
                              collecting
                                  ? AppLocalizations.of(
                                      context,
                                    ).collectionBecause(piece.name)
                                  : AppLocalizations.of(
                                      context,
                                    ).collectionBecausePlayed(piece.name),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: FlumaelTokens.titleL(color: t.ink),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  LayoutBuilder(
                    builder: (context, c) => EvenColumns(
                      count: c.maxWidth >= _line ? _shown : 2,
                      gap: _gap,
                      rowGap: _rowGap,
                      children: [
                        for (final e in items)
                          CoverCard(
                            key: ValueKey(e.id),
                            entity: e,
                            sign: SignShow.adding,
                            onSetAside: collecting
                                ? () => setAside(context, ref, e)
                                : null,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
