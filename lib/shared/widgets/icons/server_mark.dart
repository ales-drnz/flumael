import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/custom_icons.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:material_ui/material_ui.dart';

/// The mark of a kind of server, in the app's greys like every other icon:
/// a service's own sign, or what the source is.
class ServerMark extends StatelessWidget {
  final String type;
  final double size;

  const ServerMark(this.type, {super.key, this.size = 40});

  /// The sign of a [type], and the share of its circle it takes: the services'
  /// stand smaller in their font than Material's icons.
  static (IconData, double) signOf(String type) => switch (type) {
    'jellyfin' => (CustomIcons.jellyfin, 0.72),
    'plex' => (CustomIcons.plex, 0.72),
    'samba' => (CustomIcons.samba, 0.72),
    _ => (AppIcons.folder, 0.55),
  };

  @override
  Widget build(BuildContext context) {
    final (icon, part) = signOf(type);
    return IconMark(icon, size: size, part: part);
  }
}
