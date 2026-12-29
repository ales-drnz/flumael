import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/flumael_chips.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/shared/widgets/rows/single_choice.dart';
import 'package:material_ui/material_ui.dart';

/// The three shapes of permission a guest is usually given.
enum RoomPermissionPreset {
  listen(RoomPermissions.listenOnly),
  add(RoomPermissions.canAdd),
  all(RoomPermissions.all);

  final RoomPermissions permissions;
  const RoomPermissionPreset(this.permissions);

  String label(AppLocalizations l10n) => switch (this) {
    listen => l10n.roomPresetListen,
    add => l10n.roomPresetAdd,
    all => l10n.roomPresetAll,
  };
}

RoomPermissionPreset? roomPermissionPreset(RoomPermissions p) {
  for (final v in RoomPermissionPreset.values) {
    if (v.permissions == p) return v;
  }
  return null;
}

/// What a set of permissions is called: its preset, or "custom".
String roomPermissionLabel(AppLocalizations l10n, RoomPermissions p) =>
    roomPermissionPreset(p)?.label(l10n) ?? l10n.roomPresetCustom;

/// The most someone in a room may do, in words: the player over the queue,
/// the queue over adding.
String roomMayWords(AppLocalizations l10n, RoomPermissions p) => p.control
    ? l10n.roomMayControl
    : p.queue
    ? l10n.roomMayQueue
    : p.add
    ? l10n.roomMayAdd
    : l10n.roomPresetListen;

/// The three things a person may be let do besides listening, a switch
/// each: rows for a [RowGroup].
List<Widget> roomPermissionSwitches(
  AppLocalizations l10n,
  RoomPermissions value,
  ValueChanged<RoomPermissions> onChanged,
) => [
  SwitchRow(
    key: const ValueKey('room_grant_add'),
    title: l10n.roomMayAdd,
    description: l10n.roomGrantAddHelp,
    value: value.add,
    onChanged: (v) => onChanged(value.copyWith(add: v)),
  ),
  SwitchRow(
    key: const ValueKey('room_grant_queue'),
    title: l10n.roomMayQueue,
    description: l10n.roomGrantQueueHelp,
    value: value.queue,
    onChanged: (v) => onChanged(value.copyWith(queue: v)),
  ),
  SwitchRow(
    key: const ValueKey('room_grant_control'),
    title: l10n.roomMayControl,
    description: l10n.roomGrantControlHelp,
    value: value.control,
    onChanged: (v) => onChanged(value.copyWith(control: v)),
  ),
];

/// Listen only, Add tracks, Everything.
class RoomPermissionChoice extends StatelessWidget implements OneLineControl {
  final RoomPermissionPreset? selected;
  final ValueChanged<RoomPermissionPreset> onSelected;

  const RoomPermissionChoice({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  @override
  double lineWidth(BuildContext context) => _choice(context).lineWidth(context);

  @override
  Widget build(BuildContext context) => _choice(context);

  SingleChoice<RoomPermissionPreset> _choice(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SingleChoice<RoomPermissionPreset>(
      options: [
        for (final p in RoomPermissionPreset.values) (p, p.label(l10n)),
      ],
      selected: selected,
      onSelected: onSelected,
    );
  }
}

/// Visible on the network, or found with its code only.
class RoomVisibilityChoice extends StatelessWidget implements OneLineControl {
  final RoomVisibility selected;
  final ValueChanged<RoomVisibility> onSelected;

  const RoomVisibilityChoice({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  @override
  double lineWidth(BuildContext context) => _choice(context).lineWidth(context);

  @override
  Widget build(BuildContext context) => _choice(context);

  FlumaelSegmented<RoomVisibility> _choice(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FlumaelSegmented<RoomVisibility>(
      segments: [
        (RoomVisibility.visible, l10n.roomVisibleOnNetwork),
        (RoomVisibility.codeOnly, l10n.roomCodeOnly),
      ],
      selected: selected,
      onSelected: onSelected,
    );
  }
}
