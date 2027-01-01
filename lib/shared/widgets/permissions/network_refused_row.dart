import 'dart:async';

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/permissions.dart';
import 'package:flumael/shared/services/permissions/permission_backend.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Whether the user does not let the app use the local network.
final localNetworkRefusedProvider = Provider<bool>(
  (ref) =>
      ref.watch(permissionProvider(SystemPermission.localNetwork)).isRefusal,
);

/// In the place of who is near, while the local network may not be used.
class NetworkRefusedRow extends ConsumerWidget {
  /// Servers are looked for, and not people.
  final bool servers;

  const NetworkRefusedRow({super.key, this.servers = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return SettingRow(
      leading: const IconMark(AppIcons.wifi_off),
      title: l10n.permissionNetworkOff,
      description: servers
          ? l10n.permissionNetworkOffServers
          : l10n.permissionNetworkOffPeople,
      control: FlumaelButton(
        label: l10n.permissionOpenSettings,
        style: FlumaelButtonStyle.soft,
        size: ControlSize.s,
        onTap: () =>
            unawaited(ref.read(permissionsProvider.notifier).openSettings()),
      ),
    );
  }
}
