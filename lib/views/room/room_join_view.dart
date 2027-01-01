import 'dart:async';

import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/room/room_discovery.dart';
import 'package:flumael/infrastructure/room/room_identity.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/player/room/room_notices.dart';
import 'package:flumael/player/room/room_settings.dart';
import 'package:flumael/shared/providers/permissions.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/services/permissions/permission_backend.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_text_field.dart';
import 'package:flumael/shared/widgets/flumael/height_follow.dart';
import 'package:flumael/shared/widgets/flumael/section_change.dart';
import 'package:flumael/shared/widgets/people/fingerprint.dart';
import 'package:flumael/shared/widgets/people/room_widgets.dart';
import 'package:flumael/shared/widgets/permissions/network_refused_row.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/room/room_page.dart';
import 'package:flumael/views/settings/pages/sharing/sharing_rules_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Looks for rooms on the network, given this device's own id.
final roomBrowserProvider = Provider<RoomBrowser Function(String selfId)>(
  (ref) =>
      (id) => RoomBrowser(selfId: id),
);

/// Where a failed attempt was made, and so where it is said.
enum _Place { rooms, field, create }

/// A room to try: one picked from the list, or the ones an address, an
/// invite link names.
typedef _Target = ({String name, List<RoomAddress> addresses, String? hostId});

/// "Listen together" outside a room: making one, the rooms on the network,
/// and one field for a code or an invite link. In a room, the room's own page
/// takes its place. Knocking at one is a step of its own.
class RoomJoinView extends ConsumerStatefulWidget {
  const RoomJoinView({super.key});

  @override
  ConsumerState<RoomJoinView> createState() => _RoomJoinViewState();
}

class _RoomJoinViewState extends ConsumerState<RoomJoinView> {
  /// How long nothing found still reads as looking.
  static const Duration searchTime = Duration(seconds: 5);

  RoomBrowser? _browser;
  List<DiscoveredRoom> _rooms = const [];
  bool _discoveryAvailable = true;
  bool _searching = true;
  Timer? _searchTimer;
  StreamSubscription<List<DiscoveredRoom>>? _sub;

  final _input = TextEditingController();
  final _inputFocus = FocusNode();

  ({_Place at, String text})? _error;

  /// The room the field waits a code for, tried first with it.
  _Target? _codeFor;

  bool _creating = false;

  /// The attempt under way was given up with Cancel.
  bool _cancelled = false;

  /// It looks only while it can be seen: the open player covers the column,
  /// which may have the same page.
  bool _looking = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final seen = TickerMode.valuesOf(context).enabled;
    if (seen == _looking) return;
    _looking = seen;
    seen ? unawaited(_startDiscovery()) : _stopDiscovery();
    if (seen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _fillLink();
        unawaited(_goBack());
      });
    }
  }

  /// Puts the invite link the app was opened with in the field, for the user
  /// to join with ([roomLinkProvider]).
  void _fillLink() {
    if (!mounted || !_looking) return;
    final link = ref.read(roomLinkProvider.notifier).take();
    if (link == null) return;
    _input.text = link;
    setState(() {
      _codeFor = null;
      _error = null;
    });
  }

  /// Knocks at the room whose connection was lost, when the user asked to go
  /// back in ([roomRejoinProvider]).
  Future<void> _goBack() async {
    if (!mounted || !_looking) return;
    final way = ref.read(roomRejoinProvider.notifier).take();
    if (way == null) return;
    final target = (
      name: way.roomName,
      addresses: way.addresses,
      hostId: way.hostId,
    );
    setState(() => _error = null);
    final l10n = AppLocalizations.of(context);
    final outcome = await _knock(target, code: way.code);
    if (outcome == null) return;
    if (_wantsCode(outcome)) return _askCode(target);
    if (outcome is RoomUnreachable) {
      // Said where it can be tried once more.
      return ref
          .read(roomNoticesProvider.notifier)
          .show(
            RoomNotice(
              RoomNoticeKind.unreachable,
              roomName: way.roomName,
              back: way,
            ),
          );
    }
    _fail(_Place.rooms, _refusal(l10n, outcome));
  }

  Future<void> _startDiscovery() async {
    final may = await ref
        .read(permissionsProvider.notifier)
        .ask(SystemPermission.localNetwork);
    // Given later, it begins then.
    if (!mounted || !_looking || _browser != null || !may.allowed) return;
    _searching = true;
    _searchTimer = Timer(searchTime, () => setState(() => _searching = false));
    final identity = await ref.read(roomIdentityProvider.future);
    if (!mounted || !_looking || _browser != null) return;
    final b = ref.read(roomBrowserProvider)(identity.id);
    _browser = b;
    _sub = b.rooms.listen((rooms) {
      if (!mounted) return;
      setState(() {
        _rooms = rooms;
        _discoveryAvailable = b.available;
      });
    });
    await b.start();
    if (mounted && _browser == b) {
      setState(() => _discoveryAvailable = b.available);
    }
  }

  /// Those of who is blocked are not offered.
  List<DiscoveredRoom> _offered(FriendData friends) => [
    for (final r in _rooms)
      if (!friends.isBlocked(r.info.hostId)) r,
  ];

  void _stopDiscovery() {
    _searchTimer?.cancel();
    unawaited(_sub?.cancel());
    unawaited(_browser?.dispose());
    _sub = null;
    _browser = null;
  }

  @override
  void dispose() {
    _stopDiscovery();
    _input.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  String _refusal(AppLocalizations l10n, RoomJoinOutcome o) => switch (o) {
    RoomRefused(reason: RoomRejection.code) => l10n.roomRefusedCode,
    RoomRefused(reason: RoomRejection.tooMany) => l10n.roomRefusedTooMany,
    RoomRefused(reason: RoomRejection.version) => l10n.roomRefusedVersion,
    RoomRefused(reason: RoomRejection.ended) => l10n.roomNoticeEndedTitle,
    RoomRefused(reason: RoomRejection.identity) => l10n.roomRefusedIdentity,
    RoomRefused() => l10n.roomRefusedDeclined,
    RoomUnreachable() => l10n.roomUnreachable,
    RoomJoined() => '',
  };

  void _fail(_Place at, String text) {
    setState(() => _error = (at: at, text: text));
    // The field went away while knocking, and the keyboard with it.
    if (at == _Place.field) _inputFocus.requestFocus();
  }

  /// Knocks at [target]. In, the room's page takes the place of this one; null
  /// then, or when the user gave up: nothing is left to say.
  Future<RoomJoinOutcome?> _knock(_Target target, {String? code}) async {
    // A knock already says who one is.
    if (!await acceptSharingRules(context, ref) || !mounted) return null;
    _cancelled = false;
    final outcome = await ref
        .read(roomGuestProvider.notifier)
        .join(target.addresses, code: code, hostId: target.hostId);
    if (!mounted || _cancelled) return null;
    return outcome is RoomJoined ? null : outcome;
  }

  /// The field now waits for [target]'s code.
  void _askCode(_Target target) {
    setState(() {
      _codeFor = target;
      _error = null;
    });
    _input.clear();
    _inputFocus.requestFocus();
  }

  Future<void> _joinRoom(DiscoveredRoom room) async {
    final target = _targetOf(room);
    if (room.info.visibility == RoomVisibility.codeOnly) {
      return _askCode(target);
    }
    setState(() => _error = null);
    final l10n = AppLocalizations.of(context);
    final outcome = await _knock(target);
    if (outcome == null) return;
    // Locked since it was listed.
    if (_wantsCode(outcome)) return _askCode(target);
    _fail(
      _Place.rooms,
      outcome is RoomUnreachable
          ? l10n.roomNotAnswering
          : _refusal(l10n, outcome),
    );
  }

  /// Six characters of the codes' alphabet (see [newRoomCode]).
  static final RegExp _code = RegExp(r'^[2-9A-HJKMNP-Z]{6}$');

  static _Target _targetOf(DiscoveredRoom r) =>
      (name: r.info.name, addresses: [r.address], hostId: null);

  static bool _wantsCode(RoomJoinOutcome o) =>
      o is RoomRefused && o.reason == RoomRejection.code;

  /// What was typed or pasted: a code, an invite link or an address.
  Future<void> _joinTyped() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _error = null);
    final text = _input.text.trim();
    final code = normalizeRoomCode(text);
    if (_code.hasMatch(code)) return _joinWithCode(code);

    final parsed = RoomAddress.parse(text);
    // Only a link and an address have these; a word may be a device's
    // name, unless a room is waiting for its code.
    final word = !text.contains(RegExp('[.:]'));
    if (parsed == null || (word && _codeFor != null)) {
      return _fail(
        _Place.field,
        _codeFor != null ? l10n.roomCodeInvalid : l10n.roomCodeOrLinkInvalid,
      );
    }
    final target = (
      name: parsed.addresses.first.host,
      addresses: parsed.addresses,
      hostId: parsed.hostId,
    );
    final outcome = await _knock(target, code: parsed.code);
    if (outcome == null) return;
    if (_wantsCode(outcome) && parsed.code == null) return _askCode(target);
    _fail(
      _Place.field,
      word && outcome is RoomUnreachable
          ? l10n.roomWordUnreachable
          : _refusal(l10n, outcome),
    );
  }

  Future<void> _joinWithCode(String code) async {
    final l10n = AppLocalizations.of(context);
    final picked = _codeFor;
    final rooms = _offered(ref.read(friendsControllerProvider).data);
    final candidates = [
      ?picked,
      for (final r in rooms)
        if (r.info.visibility == RoomVisibility.codeOnly &&
            !(picked?.addresses.contains(r.address) ?? false))
          _targetOf(r),
    ];
    if (candidates.isEmpty) return _fail(_Place.field, l10n.roomCodeNoRooms);
    // A wrong code is answered at once; try each locked room in turn.
    for (final target in candidates) {
      final outcome = await _knock(target, code: code);
      if (outcome == null) return;
      if (!_wantsCode(outcome)) {
        return _fail(_Place.field, _refusal(l10n, outcome));
      }
    }
    _fail(_Place.field, l10n.roomRefusedCode);
  }

  Future<void> _create() async {
    final l10n = AppLocalizations.of(context);
    if (!await acceptSharingRules(context, ref) || !mounted) return;
    setState(() {
      _creating = true;
      _error = null;
    });
    try {
      if (ref.read(roomGuestProvider) != null) {
        await ref.read(roomGuestProvider.notifier).leave();
      }
      final name = ref.read(roomSettingsControllerProvider).displayName;
      await ref
          .read(roomHostProvider.notifier)
          .start(name: l10n.roomDefaultName(name));
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'room', context: 'open a room');
      if (!mounted) return;
      _creating = false;
      _fail(_Place.create, l10n.roomCreateFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    ref.listen(roomRejoinProvider, (_, way) {
      if (way != null) unawaited(_goBack());
    });
    ref.listen(permissionProvider(SystemPermission.localNetwork), (was, now) {
      if (now.allowed && !(was ?? now).allowed && _looking) {
        unawaited(_startDiscovery());
      }
    });
    ref.listen(roomLinkProvider, (_, link) {
      if (link != null) _fillLink();
    });
    final guest = ref.watch(roomGuestProvider);
    final waiting =
        guest != null &&
        (guest.phase == RoomGuestPhase.connecting ||
            guest.phase == RoomGuestPhase.waiting);

    return SectionChange(
      of: waiting,
      place: waiting ? 1 : 0,
      child: RoomPage(
        child: waiting
            ? _Waiting(
                phase: guest.phase,
                onCancel: () {
                  _cancelled = true;
                  ref.read(roomGuestProvider.notifier).cancel();
                },
              )
            : _ways(l10n),
      ),
    );
  }

  Widget _ways(AppLocalizations l10n) {
    final t = FlumaelTokens.of(context);
    final codeFor = _codeFor;
    final refused = ref.watch(localNetworkRefusedProvider);
    final rooms = _offered(
      ref.watch(friendsControllerProvider.select((s) => s.data)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Title(l10n.roomListenTogether),
        const SizedBox(height: FlumaelTokens.titleGap),
        RowGroup(
          children: [
            HoverRow(
              minHeight: 72,
              child: Row(
                children: [
                  Expanded(
                    child: SettingWords(
                      title: l10n.roomYourRoom,
                      description: l10n.roomCreateHint,
                    ),
                  ),
                  const SizedBox(width: FlumaelTokens.controlGap),
                  FlumaelButton(
                    label: l10n.roomCreate,
                    loading: _creating,
                    onTap: _creating ? null : _create,
                  ),
                ],
              ),
            ),
          ],
        ),
        _errorLine(_Place.create),
        const SizedBox(height: FlumaelTokens.sectionGapDense),
        Semantics(
          header: true,
          child: Text(
            l10n.roomOnYourNetwork,
            style: FlumaelTokens.titleM(color: t.ink),
          ),
        ),
        const SizedBox(height: FlumaelTokens.controlGap),
        HeightFollow(
          child: RowGroup(
            children: [
              if (refused)
                const NetworkRefusedRow()
              else if (rooms.isEmpty)
                // As tall as a room, which takes its place.
                HoverRow(
                  minHeight: 64,
                  child: Text(
                    !_discoveryAvailable
                        ? l10n.roomDiscoveryUnavailable
                        : _searching
                        ? l10n.roomSearching
                        : l10n.roomNoneNearby,
                    style: FlumaelTokens.meta(color: t.inkMuted),
                  ),
                )
              else
                for (final room in rooms)
                  _NearbyRow(
                    key: ValueKey(room.address),
                    room: room,
                    onJoin: () => _joinRoom(room),
                  ),
            ],
          ),
        ),
        _errorLine(_Place.rooms),
        const SizedBox(height: FlumaelTokens.sectionGapDense),
        FlumaelTextField(
          label: codeFor == null
              ? l10n.roomCodeOrLink
              : l10n.roomCodeFor(codeFor.name),
          controller: _input,
          focusNode: _inputFocus,
          help: codeFor == null ? l10n.roomCodeOrLinkHelp : l10n.roomCodeHelp,
          error: _error?.at == _Place.field ? _error?.text : null,
          textInputAction: TextInputAction.go,
          onSubmitted: (_) => _joinTyped(),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          trailing: FlumaelButton(
            label: l10n.roomJoin,
            style: FlumaelButtonStyle.soft,
            size: ControlSize.l,
            onTap: _joinTyped,
          ),
        ),
      ],
    );
  }

  /// What went wrong at [at], under it.
  Widget _errorLine(_Place at) => HeightFollow(
    child: _error?.at != at
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: FlumaelTokens.controlGap),
            child: Semantics(
              liveRegion: true,
              child: Text(
                _error!.text,
                style: FlumaelTokens.body(
                  color: FlumaelTokens.of(context).danger,
                ),
              ),
            ),
          ),
  );
}

class _Title extends StatelessWidget {
  final String text;

  const _Title(this.text);

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: TitleText(text, role: TitleRole.headline, maxLines: 2),
  );
}

class _NearbyRow extends StatelessWidget {
  final DiscoveredRoom room;
  final VoidCallback onJoin;

  const _NearbyRow({super.key, required this.room, required this.onJoin});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final info = room.info;
    return PersonRow(
      // A friend's picture already on this device; nothing is fetched
      // before joining (no token yet).
      avatar: RoomAvatar(
        name: info.hostName,
        color: info.hostColor,
        pictureKey: info.hostAvatarKey,
      ),
      title: info.name,
      subtitle: [
        l10n.roomPeople(info.count),
        if (info.visibility == RoomVisibility.codeOnly)
          l10n.roomAsksCode
        else if (info.track case final track?)
          l10n.roomPlays(track),
      ].join(', '),
      end: [
        FlumaelButton(
          label: l10n.roomJoin,
          style: FlumaelButtonStyle.soft,
          onTap: onJoin,
        ),
      ],
    );
  }
}

/// Knocking: reaching the host, then waiting for it to decide. One page, in
/// which the words change.
class _Waiting extends ConsumerWidget {
  final RoomGuestPhase phase;
  final VoidCallback onCancel;

  const _Waiting({required this.phase, required this.onCancel});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final identity = ref.watch(roomIdentityProvider).value;
    final waiting = phase == RoomGuestPhase.waiting;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HeightFollow(
          child: SectionChange(
            of: waiting,
            child: Semantics(
              liveRegion: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Title(waiting ? l10n.roomWaitingTitle : l10n.roomConnecting),
                  const SizedBox(height: FlumaelTokens.subtitleGap),
                  Text(
                    waiting ? l10n.roomWaitingBody : l10n.roomConnectingBody,
                    style: FlumaelTokens.body(color: t.inkMuted),
                  ),
                ],
              ),
            ),
          ),
        ),
        HeightFollow(
          child: waiting && identity != null
              ? Padding(
                  padding: const EdgeInsets.only(top: FlumaelTokens.titleGap),
                  child: FingerprintNote(
                    title: l10n.roomYourFingerprint,
                    publicKey: identity.publicKey,
                    help: l10n.roomYourFingerprintHelp,
                  ),
                )
              : null,
        ),
        const SizedBox(height: FlumaelTokens.titleGap),
        Row(
          children: [
            FlumaelButton(
              label: l10n.commonCancel,
              style: FlumaelButtonStyle.soft,
              autofocus: true,
              onTap: onCancel,
            ),
            const SizedBox(width: FlumaelTokens.controlGap),
            ControlSpinner(size: 20, color: t.inkMuted),
          ],
        ),
      ],
    );
  }
}
