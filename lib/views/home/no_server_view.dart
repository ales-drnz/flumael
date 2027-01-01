import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/settings/pages/servers/providers/sources_provider.dart';
import 'package:flumael/views/settings/pages/servers/widgets/add_source_tiles.dart';
import 'package:flumael/views/settings/pages/servers/widgets/source_tiles.dart';
import 'package:flumael/views/settings/widgets/settings_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A page whose content is a server's, with no server in use.
class NoServerPage extends StatelessWidget {
  const NoServerPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: PageScroll(
      slivers: [
        SliverToBoxAdapter(
          child: SizedBox(height: context.isWide ? 0 : FlumaelTokens.inlineGap),
        ),
        const PageSliver(child: NoServerView()),
      ],
    ),
  );
}

/// Home with no server in use: where the music comes from. The servers
/// already added come first, to go back to one, then the kinds that can be
/// added.
class NoServerView extends ConsumerWidget {
  const NoServerView({super.key});

  static const double maxWidth = 560;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final saved =
        ref.watch(
          musicServiceControllerProvider.select((s) => s.value?.servers),
        ) ??
        const <MusicServer>[];
    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: maxWidth),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: FlumaelTokens.sectionGap),
            Semantics(
              header: true,
              child: TitleText(l10n.homeSourcesTitle, role: TitleRole.entity),
            ),
            const SizedBox(height: FlumaelTokens.controlGap),
            Text(
              saved.isEmpty ? l10n.homeSourcesFirst : l10n.homeSourcesSaved,
              style: FlumaelTokens.bodyL(color: t.inkMuted),
            ),
            const SizedBox(height: FlumaelTokens.sectionGapDense),
            if (saved.isEmpty)
              const AddSourceTiles()
            else ...[
              SettingsSection(
                title: l10n.settingsServersYourSources,
                child: SourceTiles(sources: ref.watch(musicSourcesProvider)),
              ),
              const SizedBox(height: FlumaelTokens.sectionGap),
              SettingsSection(
                title: l10n.settingsServersAddSource,
                child: const AddSourceTiles(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
