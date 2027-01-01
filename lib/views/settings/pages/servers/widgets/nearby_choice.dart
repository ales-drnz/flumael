import 'package:flumael/infrastructure/servers/nearby_servers.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/permissions.dart';
import 'package:flumael/shared/services/permissions/permission_backend.dart';
import 'package:flumael/shared/widgets/flumael/height_follow.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/icons/server_mark.dart';
import 'package:flumael/shared/widgets/permissions/network_refused_row.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/settings/widgets/settings_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The servers found on the network, over the fields for one that is not.
/// Pressing one writes its address into [address], where it can be changed.
class NearbyChoice extends ConsumerWidget {
  final String type;
  final TextEditingController address;
  final ValueChanged<NearbyServer> onChosen;
  final bool enabled;

  /// The fields.
  final Widget child;

  const NearbyChoice({
    super.key,
    required this.type,
    required this.address,
    required this.onChosen,
    this.enabled = true,
    required this.child,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final network = ref.watch(
      permissionProvider(SystemPermission.localNetwork),
    );
    final found = network.allowed
        ? ref.watch(nearbyServersProvider(type)).value ?? const <NearbyServer>[]
        : const <NearbyServer>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (network.isRefusal && searchesNearby(type))
          const Padding(
            padding: EdgeInsets.only(bottom: FlumaelTokens.sectionGapDense),
            child: RowGroup(children: [NetworkRefusedRow(servers: true)]),
          ),
        HeightFollow(
          child: found.isEmpty
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(
                    bottom: FlumaelTokens.sectionGapDense,
                  ),
                  child: ListenableBuilder(
                    listenable: address,
                    builder: (context, _) => SettingsSection(
                      title: l10n.settingsAddFound,
                      rows: [
                        for (final s in found)
                          ChoiceRow(
                            title: s.name,
                            description: s.address,
                            leading: type == 'samba'
                                ? const IconMark(AppIcons.dns)
                                : ServerMark(type),
                            selected: address.text.trim() == s.address,
                            onTap: enabled ? () => onChosen(s) : null,
                          ),
                      ],
                    ),
                  ),
                ),
        ),
        SettingsSection(
          title: found.isEmpty
              ? l10n.settingsAddWhichServer
              : l10n.settingsAddOrAddress,
          child: child,
        ),
      ],
    );
  }
}
