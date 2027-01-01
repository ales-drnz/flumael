import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/people/room_widgets.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/friends/friend_widgets.dart';
import 'package:flumael/views/settings/widgets/settings_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The way to the blocked people.
class BlockedPeopleRow extends ConsumerWidget implements SegmentRow {
  const BlockedPeopleRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SettingRow(
    leading: const IconMark(AppIcons.person_off),
    title: AppLocalizations.of(context).blockedPeople,
    value:
        '${ref.watch(friendsControllerProvider.select((s) => s.data.blocked.length))}',
    onTap: () => openPage(context, const BlockedPeoplePage()),
  );
}

/// Settings → Sharing → Blocked people: who they are, since when, and the way
/// to let them ask again.
class BlockedPeoplePage extends ConsumerStatefulWidget {
  const BlockedPeoplePage({super.key});

  @override
  ConsumerState<BlockedPeoplePage> createState() => _BlockedPeoplePageState();
}

class _BlockedPeoplePageState extends ConsumerState<BlockedPeoplePage> {
  /// Everybody seen since the page was opened: who is unblocked stays in
  /// sight, since a slip could not be put right anywhere else.
  final List<BlockedPerson> _all = [];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final now = ref.watch(
      friendsControllerProvider.select((s) => s.data.blocked),
    );
    _all.addAll([
      for (final p in now)
        if (!_all.any((x) => x.id == p.id)) p,
    ]);
    // Beside a button a name this large would be cut.
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    return SettingsPage(
      title: l10n.blockedPeople,
      message: _all.isNotEmpty
          ? null
          : PageMessage(
              icon: AppIcons.person_off,
              title: l10n.blockedNobody,
              message: l10n.rulesBlockBody,
            ),
      sections: [
        if (_all.isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: FlumaelTokens.controlGap,
            children: [
              RowGroup(
                children: [
                  for (final p in _all)
                    _row(
                      l10n,
                      p,
                      blocked: now.any((x) => x.id == p.id),
                      large: large,
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: FlumaelTokens.rowInset,
                ),
                child: Text(
                  l10n.blockedPeopleHelp,
                  style: FlumaelTokens.meta(
                    color: FlumaelTokens.of(context).inkMuted,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _row(
    AppLocalizations l10n,
    BlockedPerson p, {
    required bool blocked,
    required bool large,
  }) {
    final c = ref.read(friendsControllerProvider.notifier);
    final key = ValueKey('blocked_${p.id}');
    final avatar = RoomAvatar(name: p.name, color: p.color);
    final words = blocked
        ? [
            if (p.device.isNotEmpty) p.device,
            friendAgo(l10n, p.atMs).toLowerCase(),
          ].join(', ')
        : l10n.blockedNoLonger;
    final button = FlumaelButton(
      label: blocked ? l10n.blockUndo : l10n.blockPerson,
      style: FlumaelButtonStyle.soft,
      size: ControlSize.s,
      onTap: () => blocked ? c.unblock(p.id) : c.block(p),
    );
    return large
        ? SettingRow(
            key: key,
            leading: avatar,
            title: p.name,
            description: words,
            control: button,
          )
        : PersonRow(
            key: key,
            avatar: avatar,
            title: p.name,
            subtitle: words,
            end: [button],
          );
  }
}
