import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'room_settings.g.dart';

/// A device the user said to remember when it asked to join: next time
/// it comes in without asking, with these permissions (as long as
/// [RoomSettings.rememberedComeIn] is on).
@immutable
class RememberedDevice {
  final String id;
  final String name;
  final int color;
  final RoomPermissions permissions;

  const RememberedDevice({
    required this.id,
    required this.name,
    required this.color,
    required this.permissions,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'n': name,
    'col': color,
    'p': permissions.toJson(),
  };

  static RememberedDevice? fromJson(Object? j) {
    if (j is! Map || j['id'] is! String) return null;
    return RememberedDevice(
      id: j['id'] as String,
      name: j['n'] as String? ?? '',
      color: (j['col'] as num?)?.toInt() ?? 0,
      permissions: RoomPermissions.fromJson(j['p']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is RememberedDevice &&
      other.id == id &&
      other.name == name &&
      other.color == color &&
      other.permissions == permissions;

  @override
  int get hashCode => Object.hash(id, name, color, permissions);
}

/// Everything "Listen together" remembers between runs.
@immutable
class RoomSettings {
  /// What others see: the name and the avatar colour.
  final String displayName;

  /// The name, or the device's while there is none.
  String get shownName =>
      displayName.trim().isEmpty ? roomDeviceLabel() : displayName.trim();

  final int color;

  /// What a guest may do when the host has not said otherwise. Out of the
  /// box: listen only.
  final RoomPermissions defaultPermissions;

  /// How the last room was left, and so how a new one starts.
  final RoomVisibility visibility;
  final bool askBeforeJoin;
  final bool rememberedComeIn;

  /// Whether what you hear in someone else's room goes into your own
  /// listening history (and so into For You). Off by default: their taste
  /// is not yours.
  final bool countListens;

  /// The guest's own audio delay, for Bluetooth headphones and the like.
  /// Positive: play later than the room.
  final int latencyMs;

  /// Room mode, as a host: guests browse this device's library as if it
  /// were theirs (on by default — they still add only with the add
  /// permission) …
  final bool shareLibrary;

  /// … playlists included (off by default: a playlist is more personal
  /// than an album).
  final bool sharePlaylists;

  final List<RememberedDevice> remembered;

  const RoomSettings({
    required this.displayName,
    this.color = 0,
    this.defaultPermissions = RoomPermissions.listenOnly,
    this.visibility = RoomVisibility.visible,
    this.askBeforeJoin = true,
    this.rememberedComeIn = true,
    this.countListens = false,
    this.latencyMs = 0,
    this.shareLibrary = true,
    this.sharePlaylists = false,
    this.remembered = const [],
  });

  /// What a room this device hosts tells its guests.
  RoomLibraryShare get libraryShare =>
      RoomLibraryShare(browse: shareLibrary, playlists: sharePlaylists);

  RememberedDevice? rememberedDevice(String id) {
    for (final d in remembered) {
      if (d.id == id) return d;
    }
    return null;
  }

  RoomSettings copyWith({
    String? displayName,
    int? color,
    RoomPermissions? defaultPermissions,
    RoomVisibility? visibility,
    bool? askBeforeJoin,
    bool? rememberedComeIn,
    bool? countListens,
    int? latencyMs,
    bool? shareLibrary,
    bool? sharePlaylists,
    List<RememberedDevice>? remembered,
  }) => RoomSettings(
    displayName: displayName ?? this.displayName,
    color: color ?? this.color,
    defaultPermissions: defaultPermissions ?? this.defaultPermissions,
    visibility: visibility ?? this.visibility,
    askBeforeJoin: askBeforeJoin ?? this.askBeforeJoin,
    rememberedComeIn: rememberedComeIn ?? this.rememberedComeIn,
    countListens: countListens ?? this.countListens,
    latencyMs: latencyMs ?? this.latencyMs,
    shareLibrary: shareLibrary ?? this.shareLibrary,
    sharePlaylists: sharePlaylists ?? this.sharePlaylists,
    remembered: remembered ?? this.remembered,
  );

  @override
  bool operator ==(Object other) =>
      other is RoomSettings &&
      other.displayName == displayName &&
      other.color == color &&
      other.defaultPermissions == defaultPermissions &&
      other.visibility == visibility &&
      other.askBeforeJoin == askBeforeJoin &&
      other.rememberedComeIn == rememberedComeIn &&
      other.countListens == countListens &&
      other.latencyMs == latencyMs &&
      other.shareLibrary == shareLibrary &&
      other.sharePlaylists == sharePlaylists &&
      listEquals(other.remembered, remembered);

  @override
  int get hashCode => Object.hash(
    displayName,
    color,
    defaultPermissions,
    visibility,
    askBeforeJoin,
    rememberedComeIn,
    countListens,
    latencyMs,
    shareLibrary,
    sharePlaylists,
    Object.hashAll(remembered),
  );
}

/// The name a device starts with: the account's user name, capitalised,
/// else the machine's. Editable in the settings.
String defaultRoomDisplayName() {
  final env = Platform.environment;
  final user = env['USER'] ?? env['USERNAME'];
  if (user != null && user.isNotEmpty && user != 'root') {
    final clean = user.replaceAll(RegExp(r'[0-9_.\-]+$'), '');
    final base = clean.isEmpty ? user : clean;
    return base[0].toUpperCase() + base.substring(1);
  }
  try {
    return Platform.localHostname;
  } catch (_) {
    return 'Flumael';
  }
}

/// What the device calls itself to the others ("Laptop", "Phone").
/// The host name says it on desktops; phones get the platform's name.
String roomDeviceLabel() {
  if (Platform.isAndroid) return 'Android';
  if (Platform.isIOS) return 'iPhone';
  try {
    final h = Platform.localHostname;
    return h.endsWith('.local') ? h.substring(0, h.length - 6) : h;
  } catch (_) {
    return Platform.operatingSystem;
  }
}

@Riverpod(keepAlive: true)
class RoomSettingsController extends _$RoomSettingsController {
  static const _key = 'room_settings';
  static const _colorKey = 'room_avatar_color';

  @override
  RoomSettings build() {
    final prefs = ref.read(sharedPreferencesProvider);
    final raw = prefs.getString(_key);
    final color = _ownColor(prefs);
    final fallback = RoomSettings(
      displayName: defaultRoomDisplayName(),
      color: color,
    );
    if (raw == null) return fallback;
    try {
      final j = jsonDecode(raw);
      if (j is! Map) return fallback;
      final name = (j['name'] as String?)?.trim();
      return RoomSettings(
        displayName: name == null || name.isEmpty ? fallback.displayName : name,
        color: color,
        defaultPermissions: RoomPermissions.fromJson(j['perm']),
        visibility: RoomVisibility.parse(j['vis']),
        askBeforeJoin: j['ask'] != false,
        rememberedComeIn: j['rem'] != false,
        countListens: j['count'] == true,
        latencyMs: ((j['lat'] as num?)?.toInt() ?? 0).clamp(-1000, 1000),
        shareLibrary: j['shareLib'] != false,
        sharePlaylists: j['sharePl'] == true,
        remembered: [
          for (final d in (j['devices'] as List? ?? const []))
            ?RememberedDevice.fromJson(d),
        ],
      );
    } catch (_) {
      return fallback;
    }
  }

  /// This device's colour: drawn the first time, then always the same.
  static int _ownColor(SharedPreferences prefs) {
    final kept = prefs.getInt(_colorKey);
    if (kept != null) return kept % roomAvatarPaletteSize;
    final drawn = math.Random().nextInt(roomAvatarPaletteSize);
    unawaited(prefs.setInt(_colorKey, drawn));
    return drawn;
  }

  Future<void> _save(RoomSettings s) async {
    state = s;
    await ref
        .read(sharedPreferencesProvider)
        .setString(
          _key,
          jsonEncode({
            'name': s.displayName,
            'perm': s.defaultPermissions.toJson(),
            'vis': s.visibility.wire,
            'ask': s.askBeforeJoin,
            'rem': s.rememberedComeIn,
            'count': s.countListens,
            'lat': s.latencyMs,
            'shareLib': s.shareLibrary,
            'sharePl': s.sharePlaylists,
            'devices': [for (final d in s.remembered) d.toJson()],
          }),
        );
  }

  Future<void> setDisplayName(String name) {
    final clean = name.trim();
    if (clean.isEmpty) return Future.value();
    return _save(
      state.copyWith(
        displayName: clean.length > 40 ? clean.substring(0, 40) : clean,
      ),
    );
  }

  Future<void> setDefaultPermissions(RoomPermissions p) =>
      _save(state.copyWith(defaultPermissions: p));

  Future<void> setVisibility(RoomVisibility v) =>
      _save(state.copyWith(visibility: v));

  Future<void> setAskBeforeJoin(bool v) =>
      _save(state.copyWith(askBeforeJoin: v));

  Future<void> setRememberedComeIn(bool v) =>
      _save(state.copyWith(rememberedComeIn: v));

  Future<void> setCountListens(bool v) =>
      _save(state.copyWith(countListens: v));

  Future<void> setLatency(int ms) =>
      _save(state.copyWith(latencyMs: ms.clamp(-1000, 1000)));

  Future<void> setShareLibrary(bool v) =>
      _save(state.copyWith(shareLibrary: v));

  Future<void> setSharePlaylists(bool v) =>
      _save(state.copyWith(sharePlaylists: v));

  /// Remembers [device], in the place of an earlier entry for the same id.
  Future<void> remember(RememberedDevice device) => _save(
    state.copyWith(
      remembered: [
        for (final d in state.remembered)
          if (d.id != device.id) d,
        device,
      ],
    ),
  );

  Future<void> forget(String id) => _save(
    state.copyWith(
      remembered: [
        for (final d in state.remembered)
          if (d.id != id) d,
      ],
    ),
  );
}
