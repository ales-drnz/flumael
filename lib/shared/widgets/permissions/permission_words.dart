import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/services/permissions/permission_backend.dart';
import 'package:flumael/shared/widgets/permissions/permission_pass.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Which device the system's question comes from: `iphone`, `ipad`, `mac` or
/// `android`, as the strings choose by it.
String deviceKind(BuildContext context) => switch (defaultTargetPlatform) {
  TargetPlatform.macOS => 'mac',
  TargetPlatform.android => 'android',
  _ => MediaQuery.sizeOf(context).shortestSide >= 600 ? 'ipad' : 'iphone',
};

/// What a page says in each [PassStage]: the same words wherever a source is
/// added.
extension PermissionPassWords on PermissionPass {
  String title(AppLocalizations l10n) {
    final refused = stage == PassStage.refused;
    if (what == SystemPermission.audio) {
      return refused
          ? l10n.permissionMusicRefusedTitle
          : l10n.permissionMusicTitle;
    }
    return refused
        ? l10n.permissionNetworkRefusedTitle
        : stage == PassStage.open
        ? l10n.permissionNetworkOpen(name)
        : name.isEmpty
        ? l10n.permissionNetworkSearchTitle
        : l10n.permissionNetworkTitle;
  }

  /// [device] is the [deviceKind].
  String? line(AppLocalizations l10n, String device) {
    if (stage == PassStage.open) return null;
    final refused = stage == PassStage.refused;
    if (what == SystemPermission.audio) {
      return !refused
          ? l10n.permissionMusicLine
          : blocked
          ? l10n.permissionMusicBlockedLine
          : l10n.permissionMusicRefusedLine;
    }
    return refused
        ? l10n.permissionNetworkRefusedLine(name)
        : name.isEmpty
        ? l10n.permissionNetworkSearchLine(device)
        : l10n.permissionNetworkLine(name, device);
  }

  String action(AppLocalizations l10n) => stage != PassStage.refused
      ? l10n.settingsAddContinue
      : blocked
      ? l10n.permissionOpenSettings
      : l10n.permissionAskAgain;
}
