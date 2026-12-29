import 'dart:async';

import 'package:flumael/infrastructure/friends/friend_discovery.dart';
import 'package:flumael/infrastructure/friends/friend_node.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/shared/widgets/flumael/copy_button.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/flumael/flumael_text_field.dart';
import 'package:flumael/shared/widgets/flumael/height_follow.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/shared/widgets/people/fingerprint.dart';
import 'package:flumael/shared/widgets/people/room_widgets.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The ways to add a friend ([FriendWays]) in a sheet. [link] is somebody's,
/// already in its field.
Future<void> showAddFriendSheet(BuildContext context, {String? link}) =>
    showFlumaelSheet<void>(context, builder: (_) => AddFriendSheet(link: link));

/// Friends see this device, and it them, from now on.
void turnFriendsOn(WidgetRef ref) {
  final settings = ref.read(friendsControllerProvider).settings;
  unawaited(
    ref
        .read(friendsControllerProvider.notifier)
        .updateSettings(settings.copyWith(enabled: true)),
  );
}

/// Who was asked: the name, and whether they were a friend already.
typedef FriendAsked = ({String name, bool already});

/// After a request went out: this device's symbols, which the other side
/// compares before accepting.
Future<void> showFriendAsked(BuildContext context, FriendAsked asked) =>
    showFlumaelSheet<void>(context, builder: (_) => _Sent(asked));

@visibleForTesting
class AddFriendSheet extends ConsumerStatefulWidget {
  final String? link;

  const AddFriendSheet({super.key, this.link});

  @override
  ConsumerState<AddFriendSheet> createState() => _AddFriendSheetState();
}

class _AddFriendSheetState extends ConsumerState<AddFriendSheet> {
  FriendAsked? _asked;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_asked case final asked?) return _Sent(asked);
    // Friends are off: what turning them on shares, and doing it.
    if (!ref.watch(
      friendsControllerProvider.select((s) => s.settings.enabled),
    )) {
      return FlumaelSheetBody(
        title: l10n.friendsOffTitle,
        message: l10n.friendsOffBody,
        actions: [
          FlumaelButton(
            label: l10n.commonCancel,
            style: FlumaelButtonStyle.soft,
            onTap: () => Navigator.pop(context),
          ),
          FlumaelButton(
            label: l10n.friendsTurnOn,
            onTap: () => turnFriendsOn(ref),
          ),
        ],
      );
    }
    return FlumaelSheetBody(
      title: l10n.friendsAddTitle,
      body: FriendWays(
        link: widget.link,
        onAsked: (asked) => setState(() => _asked = asked),
      ),
    );
  }
}

/// The ways to add a friend, one under the other: the people Flumael finds on
/// the network, a field for a friend's link or address, and this device's own
/// link to send. The Friends page itself while there is nobody, a sheet
/// afterwards. The network is searched only while it can be seen.
class FriendWays extends ConsumerStatefulWidget {
  /// Somebody's link, already in the field.
  final String? link;

  /// A request went out.
  final ValueChanged<FriendAsked> onAsked;

  const FriendWays({super.key, this.link, required this.onAsked});

  @override
  ConsumerState<FriendWays> createState() => _FriendWaysState();
}

class _FriendWaysState extends ConsumerState<FriendWays> {
  late final _input = TextEditingController(text: widget.link);

  /// Who is being asked right now: a nearby person's id, or what is typed.
  String? _sending;
  static const _typed = 'typed';

  /// What went wrong, and whether it is about the field.
  ({String text, bool typed})? _error;
  bool _noLink = false;

  /// Ends the search on the network; null while out of sight.
  void Function()? _rest;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final seen = TickerMode.valuesOf(context).enabled;
    if (seen == (_rest != null)) return;
    _rest?.call();
    _rest = seen
        ? ref.read(friendsControllerProvider.notifier).lookAround()
        : null;
  }

  @override
  void dispose() {
    _rest?.call();
    _input.dispose();
    super.dispose();
  }

  Future<void> _send(
    List<RoomAddress> addresses, {
    required String busy,
    String? name,
    String? expectedId,
  }) async {
    final l10n = AppLocalizations.of(context);
    final c = ref.read(friendsControllerProvider.notifier);
    setState(() {
      _sending = busy;
      _error = null;
    });
    FriendLink? link;
    for (final a in addresses) {
      link = await c.sendRequest(a, name: name, expectedId: expectedId);
      if (link != null) break;
    }
    if (!mounted) return;
    setState(() {
      _sending = null;
      if (link == null) {
        _error = (text: l10n.friendsAddNoAnswer, typed: busy == _typed);
      }
    });
    if (link == null) return;
    if (busy == _typed) _input.clear();
    final known = ref.read(friendsControllerProvider).data.friend(link.peerId);
    widget.onAsked((
      name: known?.name ?? name ?? addresses.first.host,
      already: known != null,
    ));
  }

  void _sendTyped() {
    if (_sending != null) return;
    final text = _input.text;
    final addresses = parseFriendAddress(text);
    if (addresses == null || addresses.isEmpty) {
      final l10n = AppLocalizations.of(context);
      setState(() => _error = (text: l10n.friendsAddInvalid, typed: true));
      return;
    }
    unawaited(_send(addresses, busy: _typed, expectedId: friendLinkId(text)));
  }

  Future<String?> _myLink() async {
    // Read now: this device's addresses change with the network.
    final link = await ref.read(friendsControllerProvider.notifier).myLink();
    if (mounted) setState(() => _noLink = link == null);
    return link;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (nearby, available) = ref.watch(
      friendsControllerProvider.select((s) => (s.nearby, s.discoveryAvailable)),
    );
    final data = ref.watch(friendsControllerProvider.select((s) => s.data));
    final error = _error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(l10n.friendsNearYou),
        const SizedBox(height: FlumaelTokens.controlGap),
        HeightFollow(
          child: RowGroup(
            children: [
              if (nearby.isEmpty)
                // As tall as a person, who takes its place.
                HoverRow(
                  minHeight: 64,
                  child: Text(
                    available
                        ? l10n.friendsAddNobodyNearby
                        : l10n.roomDiscoveryUnavailable,
                    style: FlumaelTokens.meta(
                      color: FlumaelTokens.of(context).inkMuted,
                    ),
                  ),
                )
              else
                for (final p in nearby)
                  _NearbyRow(
                    key: ValueKey(p.id),
                    person: p,
                    friend: data.friend(p.id) != null,
                    pending: data.outgoing.any((r) => r.id == p.id),
                    busy: _sending == p.id,
                    onAsk: _sending != null
                        ? null
                        : () => unawaited(
                            _send([p.address], busy: p.id, name: p.name),
                          ),
                  ),
            ],
          ),
        ),
        _errorLine(error == null || error.typed ? null : error.text),
        const SizedBox(height: FlumaelTokens.sectionGapDense),
        SectionHeader(l10n.friendsLinkOrAddress),
        const SizedBox(height: FlumaelTokens.controlGap),
        FlumaelTextField(
          label: l10n.friendsLinkOrAddress,
          labelled: false,
          controller: _input,
          placeholder: 'flumael://friend…',
          keyboardType: TextInputType.url,
          textInputAction: TextInputAction.go,
          error: error != null && error.typed ? error.text : null,
          onSubmitted: (_) => _sendTyped(),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          trailing: FlumaelButton(
            label: l10n.friendsAddAsk,
            size: ControlSize.l,
            loading: _sending == _typed,
            onTap: _sending != null ? null : _sendTyped,
          ),
        ),
        const SizedBox(height: FlumaelTokens.sectionGapDense),
        CopyButton(
          label: l10n.friendsCopyMyLink,
          style: FlumaelButtonStyle.soft,
          size: ControlSize.l,
          expand: true,
          text: _myLink,
        ),
        _errorLine(_noLink ? l10n.friendsAddNoLink : null),
      ],
    );
  }

  Widget _errorLine(String? text) => HeightFollow(
    child: text == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: FlumaelTokens.controlGap),
            child: Semantics(
              liveRegion: true,
              child: Text(
                text,
                style: FlumaelTokens.body(
                  color: FlumaelTokens.of(context).danger,
                ),
              ),
            ),
          ),
  );
}

class _NearbyRow extends StatelessWidget {
  final NearbyPerson person;
  final bool friend;
  final bool pending;
  final bool busy;
  final VoidCallback? onAsk;

  const _NearbyRow({
    super.key,
    required this.person,
    required this.friend,
    required this.pending,
    required this.busy,
    required this.onAsk,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PersonRow(
      avatar: RoomAvatar(name: person.name, color: person.color),
      title: person.name,
      subtitle: friend
          ? l10n.friendsAlreadyFriend
          : pending
          ? l10n.friendsWaitingAnswer
          : null,
      end: [
        if (!friend && !pending)
          FlumaelButton(
            label: l10n.friendsAddAsk,
            style: FlumaelButtonStyle.soft,
            loading: busy,
            onTap: onAsk,
          ),
      ],
    );
  }
}

/// After the request: this device's symbols, for the other side to compare.
class _Sent extends ConsumerWidget {
  final FriendAsked asked;
  const _Sent(this.asked);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final identity = ref.watch(roomIdentityProvider).value;
    final (:name, :already) = asked;
    return FlumaelSheetBody(
      title: already ? l10n.friendsAlreadyTitle(name) : l10n.friendsSentTitle,
      message: already
          ? l10n.friendsAlreadyBody(name)
          : l10n.friendsSentBody(name),
      body: !already && identity != null
          ? FingerprintNote(
              title: l10n.roomYourFingerprint,
              publicKey: identity.publicKey,
              help: l10n.friendsSentFingerprintHelp(name),
            )
          : null,
      actions: [
        FlumaelButton(
          label: l10n.commonDone,
          autofocus: true,
          onTap: () => Navigator.pop(context),
        ),
      ],
    );
  }
}
