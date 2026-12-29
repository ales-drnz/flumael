import 'dart:async';

import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/providers/theme_controller.dart';
import 'package:flumael/shared/services/discord/discord_account.dart';
import 'package:flumael/shared/services/discord/discord_presence_service.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'discord_presence.g.dart';

/// The one presence of the app.
@Riverpod(keepAlive: true)
DiscordPresenceService discordPresenceService(Ref ref) {
  final service = DiscordPresenceService(
    account: DiscordAccount(ref.watch(sharedPreferencesProvider)),
  );
  ref.onDispose(service.dispose);
  return service;
}

/// Whether an account is linked, for the settings.
@Riverpod(keepAlive: true)
class DiscordLinkState extends _$DiscordLinkState {
  @override
  DiscordLink build() {
    final link = ref.watch(discordPresenceServiceProvider).account.state;
    void changed() => state = link.value;
    link.addListener(changed);
    ref.onDispose(() => link.removeListener(changed));
    return link.value;
  }
}

@immutable
class DiscordSettings {
  final bool enabled;

  /// Name the people in the room instead of counting them.
  final bool roomNames;

  const DiscordSettings({required this.enabled, required this.roomNames});

  @override
  bool operator ==(Object other) =>
      other is DiscordSettings &&
      other.enabled == enabled &&
      other.roomNames == roomNames;

  @override
  int get hashCode => Object.hash(enabled, roomNames);
}

/// The two Discord switches in Settings → Sharing, over SharedPreferences.
@Riverpod(keepAlive: true)
class DiscordSettingsController extends _$DiscordSettingsController {
  @override
  DiscordSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return DiscordSettings(
      enabled:
          prefs.getBool(DiscordPresenceService.enabledPrefKey) ??
          DiscordPresenceService.enabledByDefault,
      roomNames:
          prefs.getBool(DiscordPresenceService.roomNamesPrefKey) ?? false,
    );
  }

  Future<void> setEnabled(bool value) async {
    await ref
        .read(sharedPreferencesProvider)
        .setBool(DiscordPresenceService.enabledPrefKey, value);
    state = DiscordSettings(enabled: value, roomNames: state.roomNames);
    final service = ref.read(discordPresenceServiceProvider);
    value ? service.enable() : unawaited(service.disable());
  }

  Future<void> setRoomNames(bool value) async {
    await ref
        .read(sharedPreferencesProvider)
        .setBool(DiscordPresenceService.roomNamesPrefKey, value);
    state = DiscordSettings(enabled: state.enabled, roomNames: value);
  }
}

/// The people in the room this device is in, others first-to-come order,
/// and how many there are with this device. Null outside a room.
@visibleForTesting
({List<String> others, int count})? discordRoomPeople({
  required List<RoomMember>? hostMembers,
  required List<RoomMember>? guestMembers,
  required String? guestMemberId,
}) {
  if (hostMembers != null) {
    return (
      others: [
        for (final m in hostMembers)
          if (!m.isHost) m.name,
      ],
      count: hostMembers.length,
    );
  }
  if (guestMembers != null) {
    return (
      others: [
        for (final m in guestMembers)
          if (m.id != guestMemberId) m.name,
      ],
      count: guestMembers.length,
    );
  }
  return null;
}

/// The line added after the artist while in a room with someone: how many
/// are listening, or — with [names] — who. Null alone or outside a room.
String? discordRoomLine(
  AppLocalizations l10n,
  ({List<String> others, int count})? people, {
  required bool names,
}) {
  if (people == null || people.others.isEmpty) return null;
  if (!names) return l10n.discordRoomCount(people.count);
  final o = people.others;
  return switch (o.length) {
    1 => l10n.discordRoomWithOne(o[0]),
    2 => l10n.discordRoomWithTwo(o[0], o[1]),
    _ => l10n.discordRoomWithMany(o[0], o[1], o.length - 2),
  };
}

/// The badge for the own server's [type] (`MusicServer.type`): its asset
/// key and hover text. None for a type with no asset.
(String?, String?) discordSourceBadge(AppLocalizations l10n, String? type) =>
    switch (type) {
      'plex' => ('plex', 'Plex'),
      'jellyfin' => ('jellyfin', 'Jellyfin'),
      'samba' => ('samba', 'Samba'),
      'local' => ('local', l10n.discordBadgeLocal),
      _ => (null, null),
    };

String? _key(({List<String> others, int count})? p) =>
    p == null ? null : '${p.count}\u0001${p.others.join('\u0000')}';

({List<String> others, int count})? _unkey(String? key) {
  if (key == null) return null;
  final [count, others] = key.split('\u0001');
  return (
    others: others.isEmpty ? const <String>[] : others.split('\u0000'),
    count: int.parse(count),
  );
}

/// The [discordRoomLine] of the room this device is in now.
String? watchDiscordRoomLine(
  WidgetRef ref,
  AppLocalizations l10n, {
  required bool names,
}) {
  // Who is in the room, as one string: the room states change on every
  // sync beat, the people in them rarely.
  final hostKey = ref.watch(
    roomHostProvider.select(
      (s) => s == null
          ? null
          : _key(
              discordRoomPeople(
                hostMembers: s.members,
                guestMembers: null,
                guestMemberId: null,
              ),
            ),
    ),
  );
  final guestKey = ref.watch(
    roomGuestProvider.select(
      (s) => s?.room == null
          ? null
          : _key(
              discordRoomPeople(
                hostMembers: null,
                guestMembers: s!.room!.members,
                guestMemberId: s.memberId,
              ),
            ),
    ),
  );
  return discordRoomLine(l10n, _unkey(hostKey ?? guestKey), names: names);
}

/// Keeps the Discord presence in step with what the app knows outside the
/// player: the private session (nothing is shown), the room and the theme.
/// Returns its child; it only listens.
class DiscordPresenceSync extends ConsumerWidget {
  final Widget child;

  const DiscordPresenceSync({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final presence = ref.watch(discordPresenceServiceProvider);
    final names = ref.watch(
      discordSettingsControllerProvider.select((s) => s.roomNames),
    );
    final hidden = ref.watch(
      friendsControllerProvider.select((s) => s.settings.privateSession),
    );
    final line = watchDiscordRoomLine(ref, l10n, names: names);
    // The badge: the room while listening with someone, else where the
    // music comes from (the own server's type).
    final serverType = ref.watch(
      musicServiceControllerProvider.select(
        (s) => s.value?.currentServer?.type,
      ),
    );
    final (badge, badgeText) = line != null
        ? ('room', l10n.discordBadgeRoom)
        : discordSourceBadge(l10n, serverType);
    // Not the theme itself, which changes with the playing album too.
    final dark = switch (ref.watch(
      themeControllerProvider.select((s) => s.mode),
    )) {
      ThemeMode.light => false,
      ThemeMode.dark => true,
      ThemeMode.system =>
        MediaQuery.platformBrightnessOf(context) == Brightness.dark,
    };
    presence.setExtras(
      DiscordPresenceExtras(
        hidden: hidden,
        roomLine: line,
        badge: badge,
        badgeText: badgeText,
        repoButton: l10n.discordRepoButton,
        dark: dark,
      ),
    );
    return child;
  }
}
