import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/library/cover_card.dart';
import 'package:flumael/shared/widgets/library/cover_grid.dart';
import 'package:flumael/shared/widgets/library/loading.dart';
import 'package:flumael/shared/widgets/library/section_frame.dart';
import 'package:flumael/views/home/home_section_state.dart';
import 'package:flumael/views/home/providers/home_settings_provider.dart';
import 'package:flumael/views/library/library_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The artists the user goes back to.
class ArtistsSection extends ConsumerWidget {
  const ArtistsSection({super.key});

  static const double _side = 128;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loading = homeSectionLoading(ref, HomeSection.artists);
    final items = homeArtistItems(ref);
    return SectionFrame(
      title: AppLocalizations.of(context).homeYourArtists,
      all: const LibraryLink(tab: 'artists').location,
      rail: true,
      child: Rail(
        itemCount: loading ? 8 : items.length,
        itemExtent: _side,
        height:
            _side +
            CoverMetrics.textExtent(
              MediaQuery.textScalerOf(context),
              nameOnly: true,
            ),
        itemBuilder: (context, i) => loading
            ? const _LoadingArtist()
            : CoverCard(
                key: ValueKey(items[i].id),
                entity: items[i],
                nameOnly: true,
              ),
      ),
    );
  }
}

/// An artist and the name on their way.
class _LoadingArtist extends StatelessWidget {
  const _LoadingArtist();

  @override
  Widget build(BuildContext context) => const ExcludeSemantics(
    child: Column(
      children: [
        AspectRatio(aspectRatio: 1, child: LoadingBlock(circle: true)),
        SizedBox(height: CoverMetrics.titleGap),
        LoadingBlock(width: 72, height: 13),
      ],
    ),
  );
}
