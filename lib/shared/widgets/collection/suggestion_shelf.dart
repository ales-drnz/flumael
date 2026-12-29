import 'dart:async';

import 'package:flumael/infrastructure/collection/collection.dart';
import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/suggestions.dart';
import 'package:flumael/shared/widgets/collection/collection_sign.dart';
import 'package:flumael/shared/widgets/collection/moving_rail.dart';
import 'package:flumael/shared/widgets/flumael/app_message.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/shelf.dart';
import 'package:flumael/shared/widgets/library/cover_card.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Albums and artists of the same server that are not in the collection,
/// under the reason they are here. One added stays, with a check, until the
/// shelf is made again; one set aside leaves.
class SuggestionShelf extends ConsumerWidget {
  final String title;
  final List<MediaEntity> items;

  const SuggestionShelf({super.key, required this.title, required this.items});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(collectionProvider.select((c) => c.setAside));
    final now = ref.read(collectionProvider);
    return ShelfScope(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: PageInset.of(context)),
            child: ShelfHeader(title),
          ),
          const SizedBox(height: FlumaelTokens.titleGap),
          MovingRail(
            items: [
              for (final e in items)
                if (!now.isSetAside(e)) e,
            ],
            itemBuilder: (context, e) => CoverCard(
              key: ValueKey(e.id),
              entity: e,
              sign: SignShow.adding,
              onSetAside: () => setAside(context, ref, e),
            ),
          ),
        ],
      ),
    );
  }
}

/// Takes [e] away from what is suggested, and offers it back.
void setAside(BuildContext context, WidgetRef ref, MediaEntity e) {
  final controller = ref.read(collectionProvider.notifier);
  unawaited(controller.setAside(e));
  showAppMessage(
    ScaffoldMessenger.maybeOf(context),
    AppLocalizations.of(context).collectionNotSuggested(e.name),
    onUndo: () => controller.suggestAgain(e),
  );
}

/// The last shelf of an album's or an artist's page: nothing with fewer than
/// three to show.
class SliverSimilar extends ConsumerStatefulWidget {
  final MediaEntity entity;

  const SliverSimilar({super.key, required this.entity});

  @override
  ConsumerState<SliverSimilar> createState() => _SliverSimilarState();
}

class _SliverSimilarState extends ConsumerState<SliverSimilar> {
  /// What was in when the page opened: one added here stays.
  late final Collection _before = ref.read(collectionProvider);

  @override
  Widget build(BuildContext context) {
    final entity = widget.entity;
    if (entity.name.isEmpty || !ref.watch(collectingProvider)) {
      return const SliverToBoxAdapter();
    }
    final items = [
      for (final e
          in ref.watch(similarProvider(entity)).value ?? const <MediaEntity>[])
        if (!_before.holds(e) && !_before.isSetAside(e)) e,
    ];
    return SliverToBoxAdapter(
      child: items.length < 3
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: FlumaelTokens.sectionGap),
              child: SuggestionShelf(
                title: AppLocalizations.of(
                  context,
                ).collectionSimilarTo(entity.name),
                items: items,
              ),
            ),
    );
  }
}
