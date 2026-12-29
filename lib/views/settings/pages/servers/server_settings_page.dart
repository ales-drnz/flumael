import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/server_ping_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/settings/pages/servers/widgets/add_source_tiles.dart';
import 'package:flumael/views/settings/pages/servers/widgets/server_swap.dart';
import 'package:flumael/views/settings/pages/servers/widgets/server_widgets.dart';
import 'package:flumael/views/settings/widgets/settings_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Settings → Server: the one in use with what it holds, the others with
/// one button to switch, and the kinds that can be added. Everything else
/// about a server, leaving it included, is on its own page, one tap away.
class ServerSettingsPage extends ConsumerWidget {
  const ServerSettingsPage({super.key});

  static void _recheck(WidgetRef ref, List<MusicServer> servers) {
    for (final s in servers) {
      ref.invalidate(serverPingProvider(s));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(musicServiceControllerProvider).value;
    final servers = state?.servers ?? const <MusicServer>[];
    final active = state?.currentServer;
    final others = [
      for (final s in servers)
        if (s.id != active?.id) s,
    ];

    return ServerSwap(
      active: active,
      child: SettingsPage(
        title: l10n.commonServer,
        onRefresh: () async {
          _recheck(ref, servers);
          // The checks report on their own rows; the spinner only answers
          // the pull.
          await Future<void>.delayed(const Duration(milliseconds: 400));
        },
        sections: [
          if (servers.isEmpty)
            NoteBox(l10n.settingsServersNoServersYet, icon: AppIcons.dns)
          else if (active == null)
            NoteBox(l10n.settingsServersNoneInUse, icon: AppIcons.link_off)
          else
            ActiveServerSection(
              server: active,
              onRecheck: () => _recheck(ref, servers),
            ),
          SettingsColumns(
            start: [
              if (others.isNotEmpty)
                SettingsSection(
                  title: active == null
                      ? l10n.settingsServersYourSources
                      : l10n.settingsServersOtherSources,
                  rows: [
                    for (final (i, s) in others.indexed)
                      ServerSpot(
                        server: s,
                        corners: RowPlace.of(
                          i,
                          others.length,
                        ).corners(FlumaelShape.pane),
                        // Its slice is drawn round it.
                        outset: const EdgeInsets.symmetric(
                          horizontal: FlumaelTokens.rowInset,
                        ),
                        child: ServerRow(server: s),
                      ),
                  ],
                ),
            ],
            end: [
              SettingsSection(
                title: l10n.settingsServersAddSource,
                child: const AddSourceTiles(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
