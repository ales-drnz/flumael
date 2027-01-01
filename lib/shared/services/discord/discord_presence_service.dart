import 'dart:async';
import 'dart:io';

import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/shared/services/discord/discord_account.dart';
import 'package:flumael/shared/services/discord/discord_activity.dart';
import 'package:flumael/shared/services/discord/discord_client.dart';
import 'package:flumael/shared/services/discord/discord_sdk_client.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/services/project_links.dart';
import 'package:flutter/foundation.dart';

/// What the presence follows: the playing track, whether it plays, and
/// where it is. [PlaybackService] in the app, plain streams in the tests.
class DiscordPlayerSource {
  final ValueStream<PlayableTrack?> current;
  final ValueStream<PlaybackSnapshot> snapshot;
  final Duration Function() position;

  const DiscordPlayerSource({
    required this.current,
    required this.snapshot,
    required this.position,
  });

  factory DiscordPlayerSource.of(PlaybackService service) =>
      DiscordPlayerSource(
        current: service.current,
        snapshot: service.snapshot,
        position: () => service.player.state.playback.position,
      );
}

/// What the app adds to the presence, from outside the player: whether the
/// user is in a private session (nothing shown), the line saying who they are
/// listening with in a room (already localized), and the theme it is in.
@immutable
class DiscordPresenceExtras {
  final bool hidden;
  final String? roomLine;

  /// The badge: an art asset key of the application (see
  /// [DiscordPresenceService.assetKeys]) and its hover text.
  final String? badge;
  final String? badgeText;

  /// The label of the button to the project's page (localized).
  final String? repoButton;

  /// Whether the app is in its dark theme: the pictures follow it.
  final bool dark;

  const DiscordPresenceExtras({
    this.hidden = false,
    this.roomLine,
    this.badge,
    this.badgeText,
    this.repoButton,
    this.dark = false,
  });

  static const none = DiscordPresenceExtras();

  @override
  bool operator ==(Object other) =>
      other is DiscordPresenceExtras &&
      other.hidden == hidden &&
      other.roomLine == roomLine &&
      other.badge == badge &&
      other.badgeText == badgeText &&
      other.repoButton == repoButton &&
      other.dark == dark;

  @override
  int get hashCode =>
      Object.hash(hidden, roomLine, badge, badgeText, repoButton, dark);
}

typedef DiscordOpen = Future<DiscordClient> Function(int applicationId);

/// Shows on Discord what is playing, once the user turned it on.
///
/// It goes to the Discord open on this device, or through the linked [account]
/// when there is one. On an iPhone, an iPad or a Mac only the account can: the
/// sandbox does not let the app reach Discord's own.
class DiscordPresenceService {
  DiscordPresenceService({
    required this.account,
    DiscordOpen? open,
    bool? supported,
    bool? needsAccount,
    this.retryDelays = const [
      Duration(seconds: 1),
      Duration(seconds: 3),
      Duration(seconds: 15),
      Duration(minutes: 2),
    ],
    this.renewEvery = const Duration(minutes: 1),
    this.debounce = const Duration(milliseconds: 300),
  }) : _open = open ?? DiscordSdkClient.open,
       _supported = supported,
       needsAccount = needsAccount ?? (Platform.isIOS || Platform.isMacOS);

  /// SharedPreferences key for the user's opt-in.
  ///
  /// Owned here rather than repeated at the two call sites — startup reads it
  /// to decide whether to connect, and the settings tile reads and writes it.
  /// A literal in both places is a typo away from a setting that appears to
  /// save and silently does nothing.
  static const String enabledPrefKey = 'discord_rpc_enabled';

  /// Default when the user has never touched the setting.
  static const bool enabledByDefault = false;

  /// Whether the user is old enough for Discord (`AgeSignal.minimum`). Without
  /// it the presence never starts. The date they gave is not kept.
  static const String agePrefKey = 'discord_old_enough';

  /// When the date they gave said they are not, in milliseconds: it is not
  /// asked again at once, or anyone would try another one.
  static const String ageRefusedPrefKey = 'discord_age_refused_at';

  /// SharedPreferences key: name the people in the room on Discord, instead
  /// of only counting them. Off by default: the names are visible to anyone
  /// who looks at the user's Discord profile.
  static const String roomNamesPrefKey = 'discord_rpc_room_names';

  final DiscordAccount account;

  /// Whether nothing shows without a linked account.
  final bool needsAccount;

  /// How long to wait after each attempt that found no Discord, the last one
  /// again and again: it may be opened at any time.
  final List<Duration> retryDelays;

  /// Discord does not say when it was closed and opened again, which forgets
  /// the activity: it is sent again this often.
  final Duration renewEvery;

  final Duration debounce;

  final DiscordOpen _open;
  final bool? _supported;

  /// Whether this build carries Discord's SDK. The first answer loads it.
  bool get supported => _supported ?? DiscordSdkClient.available;

  DiscordPlayerSource? _source;
  StreamSubscription<dynamic>? _trackSub;
  StreamSubscription<dynamic>? _snapshotSub;
  DiscordPresenceExtras _extras = DiscordPresenceExtras.none;
  bool _enabled = false;
  Future<DiscordClient>? _client;

  /// What Discord shows now, as far as is known.
  DiscordActivity? _shown;
  int _failures = 0;
  Timer? _debounceTimer;
  Timer? _laterTimer;
  Future<void>? _updating;

  /// An update asked for while another was under way: it runs right after,
  /// with whatever is current then.
  bool _dirty = false;

  static const int _applicationId = 1487869479999508520;

  /// The art assets uploaded to the application in the developer portal
  /// (Rich Presence → Art Assets), by key: the source of the music and the
  /// listening room. `tool/app_icon/discord.py` draws them.
  static const Set<String> assetKeys = {
    'plex',
    'jellyfin',
    'samba',
    'local',
    'room',
  };

  /// The project's page, behind the activity's button.
  static const String repoUrl = ProjectLinks.code;

  /// Flumael's own icon, an art asset like the badges: with no image the card
  /// is an empty frame.
  static const String iconKey = 'flumael';

  /// What the key of every picture ends with in the dark theme.
  static const String darkSuffix = '_dark';

  /// Binds the player, whether [enabled] or not: with nothing bound, switching
  /// the presence on later in Settings would have nothing to follow until the
  /// app is restarted.
  void attach(DiscordPlayerSource source, {required bool enabled}) {
    _source = source;
    _trackSub ??= source.current.stream.listen((_) => _schedule());
    _snapshotSub ??= source.snapshot.stream.listen((_) => _schedule());
    if (enabled) enable();
  }

  void enable() {
    if (_enabled || !supported) return;
    _enabled = true;
    _failures = 0;
    _schedule();
  }

  Future<void> disable() async {
    _enabled = false;
    _debounceTimer?.cancel();
    _laterTimer?.cancel();
    _shown = null;
    final opening = _client;
    _client = null;
    if (opening == null) return;
    try {
      final client = await opening;
      client
        ..cancelLink()
        ..clear();
      // A refresh of the account under way must land first.
      await _updating;
      await account.idle;
      client.close();
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'discord', context: 'disable');
    }
  }

  /// Sets what the app adds to the presence (private session, the room).
  void setExtras(DiscordPresenceExtras extras) {
    if (extras == _extras) return;
    _extras = extras;
    _schedule();
  }

  /// Asks the user to link their account. Only while the presence is on.
  Future<void> link() async {
    if (!_enabled) return;
    await account.link(await _opened());
    _schedule();
  }

  Future<void> cancelLink() async => (await _client)?.cancelLink();

  /// Works with the presence off too: a linked account can always be taken
  /// away.
  Future<void> unlink() async {
    if (!_enabled) {
      if (account.state.value != DiscordLink.linked) return;
      final client = await _open(_applicationId);
      try {
        await account.unlink(client);
      } finally {
        client.close();
      }
      return;
    }
    await account.unlink(await _opened());
    _shown = null;
    _schedule();
  }

  Future<DiscordClient> _opened() {
    final opening = _client ??= _open(_applicationId);
    return opening.onError((Object error, StackTrace stack) {
      if (identical(_client, opening)) _client = null;
      Error.throwWithStackTrace(error, stack);
    });
  }

  void _schedule() {
    if (!_enabled) return;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounce, _update);
  }

  /// Another update in a while, unless something changes first.
  void _later(Duration delay) {
    _laterTimer?.cancel();
    if (_enabled) _laterTimer = Timer(delay, _renew);
  }

  void _renew() {
    _shown = null;
    unawaited(_update());
  }

  Future<void> _update() async {
    if (_updating != null) {
      _dirty = true;
      return;
    }
    do {
      _dirty = false;
      final update = _updating = _send();
      await update;
      _updating = null;
    } while (_dirty && _enabled);
  }

  /// The activity for [item], or null when nothing should show.
  @visibleForTesting
  static DiscordActivity? activityFor({
    required PlayableTrack? item,
    required bool playing,
    required Duration position,
    required DiscordPresenceExtras extras,
    DateTime? now,
  }) {
    // Nothing while paused or stopped, and nothing in a private session:
    // it promises that nothing about the listening leaves the device.
    if (item == null || !playing || extras.hidden) return null;
    final start = (now ?? DateTime.now()).subtract(position);
    final duration = item.duration;
    final end = duration != null && duration > Duration.zero
        ? start.add(duration)
        : null;
    // The state is the artist alone: it is what the short status shows
    // ("Listening to …"). The room goes after the title.
    final room = extras.roomLine;
    final look = extras.dark ? darkSuffix : '';
    return DiscordActivity(
      details: room == null ? item.title : '${item.title}, $room',
      state: item.artist ?? 'Unknown artist',
      largeImage: '$iconKey$look',
      // On hover: the album, which the two lines do not show.
      largeText: (item.album ?? '').isNotEmpty ? item.album : 'Flumael',
      smallImage: assetKeys.contains(extras.badge)
          ? '${extras.badge}$look'
          : null,
      smallText: extras.badgeText,
      buttons: [
        if (extras.repoButton != null)
          (label: extras.repoButton!, url: repoUrl),
      ],
      start: start,
      end: end,
    );
  }

  Future<void> _send() async {
    final source = _source;
    if (!_enabled || source == null) return;
    _laterTimer?.cancel();
    try {
      final activity = activityFor(
        item: source.current.value,
        playing: source.snapshot.value.playing,
        position: source.position(),
        extras: _extras,
      );
      if (activity == null) {
        _shown = null;
        // Nothing to take away when nothing was ever sent.
        if (_client case final opening?) (await opening).clear();
        return;
      }
      if (_shown?.showsSameAs(activity) ?? false) {
        _later(renewEvery);
        return;
      }
      if (needsAccount && account.state.value != DiscordLink.linked) return;
      final client = await _opened();
      final open = _client;
      final signedIn = await account.signIn(client);
      if (!_enabled) return;
      if (needsAccount && !signedIn) {
        throw const DiscordUnreachableException('not signed in');
      }
      await _show(client, activity);
      // Turned off meanwhile, and maybe on again: nothing is shown any more.
      if (!_enabled || !identical(_client, open)) return;
      _shown = activity;
      _failures = 0;
      _later(renewEvery);
    } on DiscordUnreachableException {
      // Not an error: Discord may be opened later. Keep looking, quietly.
      _shown = null;
      _later(retryDelays[_failures.clamp(0, retryDelays.length - 1)]);
      _failures++;
    } catch (e, s) {
      if (!_enabled) return;
      ErrorReporter.reportOnce(e, s, source: 'discord', key: 'discord-show');
      _later(renewEvery);
    }
  }

  /// Through a linked account Discord refuses the whole activity when it does
  /// not find one of its pictures: the track shows without them, and the next
  /// renewal tries them again.
  Future<void> _show(DiscordClient client, DiscordActivity activity) async {
    try {
      await client.show(activity);
    } on DiscordUnreachableException {
      rethrow;
    } on DiscordException catch (e, s) {
      if (!_enabled) return;
      ErrorReporter.reportOnce(e, s, source: 'discord', key: 'discord-show');
      await client.show(activity.withoutImages());
    }
  }

  Future<void> dispose() async {
    await _trackSub?.cancel();
    await _snapshotSub?.cancel();
    await disable();
  }
}
