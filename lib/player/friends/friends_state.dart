part of 'friends_controller.dart';

/// What the friends feature does with this device.
@immutable
class FriendsSettings {
  /// The node runs (friends can see and reach this device).
  final bool enabled;

  /// People on the network can find this device to send a request.
  final bool discoverable;

  /// Nothing is shared or recorded until it is turned off again.
  final bool privateSession;

  const FriendsSettings({
    this.enabled = false,
    this.discoverable = true,
    this.privateSession = false,
  });

  FriendsSettings copyWith({
    bool? enabled,
    bool? discoverable,
    bool? privateSession,
  }) => FriendsSettings(
    enabled: enabled ?? this.enabled,
    discoverable: discoverable ?? this.discoverable,
    privateSession: privateSession ?? this.privateSession,
  );

  Map<String, dynamic> toJson() => {
    'on': enabled,
    'disc': discoverable,
    'private': privateSession,
  };

  factory FriendsSettings.fromJson(Map<String, dynamic> j) => FriendsSettings(
    enabled: j['on'] != false,
    discoverable: j['disc'] != false,
    privateSession: j['private'] == true,
  );

  @override
  bool operator ==(Object other) =>
      other is FriendsSettings &&
      other.enabled == enabled &&
      other.discoverable == discoverable &&
      other.privateSession == privateSession;

  @override
  int get hashCode => Object.hash(enabled, discoverable, privateSession);
}

/// A friend asking to listen with this device.
@immutable
class FriendJoinAsk {
  final String friendId;
  final String name;
  final int color;
  const FriendJoinAsk(this.friendId, this.name, this.color);
}

@immutable
class FriendsState {
  final bool loaded;
  final FriendsSettings settings;
  final FriendData data;

  /// Friends connected right now, with what they say they are doing.
  final Map<String, FriendStatus> online;
  final List<NearbyPerson> nearby;
  final List<FriendJoinAsk> joinAsks;

  /// Discovery could start (mDNS available).
  final bool discoveryAvailable;

  const FriendsState({
    this.loaded = false,
    this.settings = const FriendsSettings(),
    this.data = const FriendData(),
    this.online = const {},
    this.nearby = const [],
    this.joinAsks = const [],
    this.discoveryAvailable = true,
  });

  List<Friend> get friends => data.friends;

  FriendsState copyWith({
    bool? loaded,
    FriendsSettings? settings,
    FriendData? data,
    Map<String, FriendStatus>? online,
    List<NearbyPerson>? nearby,
    List<FriendJoinAsk>? joinAsks,
    bool? discoveryAvailable,
  }) => FriendsState(
    loaded: loaded ?? this.loaded,
    settings: settings ?? this.settings,
    data: data ?? this.data,
    online: online ?? this.online,
    nearby: nearby ?? this.nearby,
    joinAsks: joinAsks ?? this.joinAsks,
    discoveryAvailable: discoveryAvailable ?? this.discoveryAvailable,
  );
}

/// How a "listen with" request ended.
enum FriendJoinResult {
  joined,
  declined,
  unreachable,
  failed,
  cancelled,

  /// They are a guest in someone's room: they will not leave it on an ask
  /// (the way in is that room's host).
  inRoom,
}
