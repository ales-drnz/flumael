import 'dart:async';
import 'dart:io';

import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/music_service_controller/server_purge_hooks.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_bytes_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/services/home_widget_mixes.dart';
import 'package:flumael/player/audio/services/outside_player.dart';
import 'package:flumael/player/audio/services/queue_persistence.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/shared/providers/cover_color_provider.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/providers/theme_controller.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/theme/field_color.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Keeps the home screen's widgets at what plays and at the day's mixes
/// (Android and iOS).
void initHomeWidget(Ref ref, PlayerController controller) {
  if (!HomeWidget.supported) return;
  final widget = HomeWidget._(ref, controller);
  ref.onDispose(widget._dispose);
}

/// What the home screen's widgets are told, and what their buttons ask for.
///
/// They hear of a song, of play and pause, of its heart, of a colour and of
/// what is up next, each once: never of the position but where a pause left it.
/// The mixes are [HomeWidgetMixes]'s. The platform's side keeps it all, for
/// when the app is gone (`HomeWidget.kt`, `ios/Shared/NowPlaying.swift`).
class HomeWidget {
  HomeWidget._(this._ref, this._controller) {
    _channel.setMethodCallHandler(_pressed);
    _subs
      ..add(_service.current.stream.listen((_) => _changed()))
      ..add(
        _service.snapshot.stream
            .map((s) => s.playWhenReady)
            .distinct()
            .listen((_) => _changed()),
      )
      ..add(_service.queue.stream.listen((_) => _changed()));
    _hearts = _ref.container.listen(
      favoritesRepositoryProvider,
      (_, _) => _changed(),
    );
    _ref
      ..listen(
        themeControllerProvider.select((s) => s.coverField),
        (_, _) => _changed(),
      )
      ..onDispose(_ref.read(serverPurgeHooksProvider).register(_purge));
    _changed();
    // A press that started the app waits for this.
    unawaited(_send('hello'));
    _mixes = HomeWidgetMixes(_ref, _send);
  }

  static const _channel = MethodChannel('flumael/home_widget');

  @visibleForTesting
  static bool? debugSupported;

  static bool get supported =>
      debugSupported ?? (Platform.isAndroid || Platform.isIOS);

  /// A cover that is slower than this is told of by itself, after the song.
  @visibleForTesting
  static Duration patience = const Duration(milliseconds: 1500);

  /// What changes together is told once.
  static const Duration _together = Duration(milliseconds: 100);

  final Ref _ref;
  final PlayerController _controller;
  late final _outside = OutsidePlayer(_ref);
  final _subs = <StreamSubscription<Object?>>[];

  /// Servers removed: their songs may outlive them in the queue.
  final _removed = <String>{};

  late final HomeWidgetMixes _mixes;
  late final ProviderSubscription<FavoritesState> _hearts;

  Timer? _timer;
  int _turn = 0;
  _Told? _told;

  /// What is up next as it was told, and whether each has its cover.
  List<(_Next, bool)>? _toldNext;

  /// The most songs that are up next: what the tallest widget has room for.
  static const _upNext = 5;

  /// The playing song's cover and its colour, listened to while it plays: one
  /// that did not come is asked for again, and is told of when it does.
  (ArtworkRef, bool)? _followed;
  ProviderSubscription<AsyncValue<Uint8List?>>? _cover;
  ProviderSubscription<AsyncValue<Color?>>? _color;

  PlaybackService get _service => _ref.read(playbackServiceProvider);

  void _dispose() {
    _turn++;
    _timer?.cancel();
    for (final sub in _subs) {
      unawaited(sub.cancel());
    }
    _follow(null);
    _hearts.close();
    _mixes.dispose();
    _channel.setMethodCallHandler(null);
  }

  /// A button of a widget: a name, and after a colon what it is of. False when
  /// there is nothing to play: the app is opened instead.
  Future<bool> _pressed(MethodCall call) async {
    final colon = call.method.indexOf(':');
    final name = colon < 0 ? call.method : call.method.substring(0, colon);
    final of = colon < 0 ? '' : call.method.substring(colon + 1);
    final queue = _service.current.value != null || await _outside.hasQueue();
    if (name == 'mix') {
      if (!await _playMix(of)) return false;
      await _heard();
      return true;
    }
    if (!queue) {
      if (name != 'play' || !await _playMix()) return false;
      await _heard();
      return true;
    }
    switch (name) {
      case 'play':
        _controller.play();
        await _heard();
      case 'pause':
        _controller.pause();
      case 'next':
        _controller.skipToNext();
      case 'previous':
        _controller.skipToPrevious();
      case 'favourite':
        await _outside.toggleFavourite(from: 'the home screen widget');
      case 'jump':
        await _jump(of);
      default:
        return false;
    }
    return true;
  }

  /// To the song [id] of those up next, which may have moved on since.
  Future<void> _jump(String id) async {
    final at = _service.queue.value.indexWhere(
      (t) => t.itemId == id,
      _service.currentIndex + 1,
    );
    if (at < 0) return _changed();
    _controller.skipToQueueItem(at);
    if (_service.snapshot.value.playWhenReady) return;
    _controller.play();
    await _heard();
  }

  /// Until sound comes out. Once a press is answered the system may put an app
  /// that nobody hears to sleep, before its song has begun.
  Future<void> _heard() async {
    if (_service.snapshot.value.playing) return;
    await _service.snapshot.stream
        .firstWhere((s) => s.playing, orElse: () => _service.snapshot.value)
        .timeout(sounding, onTimeout: () => _service.snapshot.value);
  }

  /// With the queue's own wait it stays within what a press is given: 20
  /// seconds on Android, 30 on iOS.
  @visibleForTesting
  static Duration sounding = const Duration(seconds: 8);

  /// The mix [id] as last made or, with no queue to go back to, the first.
  Future<bool> _playMix([String? id]) async {
    if (_outside.inRoom) return false;
    try {
      final feed = await _outside.feed();
      final mix = id == null ? feed?.mixes.firstOrNull : feed?.mixById(id);
      if (mix == null || !_ref.mounted) return false;
      await _controller.playAlbum(
        mix.tracks,
        own: true,
        from: QueueSource.mix(id: mix.id, name: mix.title),
      );
      return _service.current.value != null;
    } catch (e, s) {
      ErrorReporter.report(
        e,
        s,
        source: 'player',
        context: 'a mix from the home screen widget',
      );
      return false;
    }
  }

  void _changed() {
    _timer?.cancel();
    _timer = Timer(_together, () => unawaited(_tell()));
  }

  Future<void> _tell() async {
    final turn = ++_turn;
    final track = _service.current.value;
    if (track == null) {
      // The last song stays, quiet.
      _follow(null);
      if (_told == null) return;
      _told = null;
      _toldNext = null;
      return _send('rest');
    }
    final serverId = track.sourceServerId(_ref.read(ownServerIdProvider));
    if (_removed.contains(serverId)) return;
    _follow(
      track.track.toArtworkRef(serverId),
      coloured: _ref.read(themeControllerProvider).coverField,
    );
    await _settled().timeout(patience, onTimeout: () {});
    if (turn != _turn || !_ref.mounted) return;
    final playing = _service.snapshot.value.playWhenReady;
    // Each by itself: a colour that is late does not hold the cover back.
    final cover = _cover?.read().value;
    final color = cover == null ? null : _color?.read().value;
    final now = _Told(
      title: track.title,
      artist: track.artist ?? '',
      server: serverId ?? '',
      playing: playing,
      favourite: _outside.favouriteOf(track, _hearts.read()),
      // Where it goes on from, for when the app is gone. While it plays that
      // changes, and is not told.
      at: playing ? 0 : _ref.read(queuePersistenceProvider).place.inSeconds,
      cover: cover,
      color: color,
    );
    final before = _told;
    if (now == before) return _tellNext(turn);
    _told = now;
    await _send('show', {
      'title': now.title,
      'artist': now.artist,
      'server': now.server,
      'playing': now.playing,
      'favourite': now.favourite,
      'at': now.at,
      'colours': coloursOf(color),
      // Left out, the one before stays.
      if (before == null || !identical(before.cover, cover)) 'cover': cover,
    });
    await _tellNext(turn);
  }

  /// What is up next, after the song itself: its covers do not hold it back.
  Future<void> _tellNext(int turn) async {
    if (turn != _turn || !_ref.mounted) return;
    final own = _ref.read(ownServerIdProvider);
    final next = [
      for (final t in _service.queue.value.skip(_service.currentIndex + 1))
        if (!_removed.contains(t.sourceServerId(own)))
          (
            id: t.itemId,
            title: t.title,
            artist: t.artist ?? '',
            art: t.track.toArtworkRef(t.sourceServerId(own)),
          ),
    ].take(_upNext).toList();
    final told = _toldNext;
    if (told != null &&
        listEquals([for (final (song, _) in told) song], next) &&
        told.every((t) => t.$2 || t.$1.art == null)) {
      return;
    }
    final covers = await Future.wait([
      for (final song in next) coverOf(_ref.container, song.art),
    ]);
    if (turn != _turn || !_ref.mounted) return;
    final now = [
      for (final (i, song) in next.indexed) (song, covers[i] != null),
    ];
    if (listEquals(told, now)) return;
    _toldNext = now;
    await _send('upNext', [
      for (final (i, song) in next.indexed)
        {
          'id': song.id,
          'title': song.title,
          'artist': song.artist,
          'cover': covers[i],
        },
    ]);
  }

  /// The cover [art], or null when it does not come in a while.
  static Future<Uint8List?> coverOf(
    ProviderContainer container,
    ArtworkRef? art,
  ) => OutsidePlayer.coverOf(container, art, patience: patience);

  void _follow(ArtworkRef? art, {bool coloured = false}) {
    final of = art == null ? null : (art, coloured);
    if (of == _followed) return;
    _followed = of;
    final (cover, color) = (_cover, _color);
    _cover = _color = null;
    if (art != null) {
      // In the container: a provider's own subscriptions rest while nobody
      // listens to it.
      final container = _ref.container;
      _cover = container.listen(
        artworkBytesProvider(art),
        (_, _) => _changed(),
      );
      if (coloured) {
        _color = container.listen(
          coverColorProvider(art),
          (_, _) => _changed(),
        );
      }
    }
    cover?.close();
    color?.close();
  }

  /// Once the cover and its colour are there, or are known not to be.
  Future<void> _settled() async {
    final of = _followed;
    if (of == null) return;
    final (art, coloured) = of;
    try {
      await Future.wait([
        _ref.read(artworkBytesProvider(art).future),
        if (coloured) _ref.read(coverColorProvider(art).future),
      ]);
    } catch (_) {
      // The pipeline has said why.
    }
  }

  Future<void> _purge(String serverId) {
    _removed.add(serverId);
    _turn++;
    _timer?.cancel();
    if (_followed?.$1.serverId == serverId) _follow(null);
    if (_told?.server == serverId) _told = null;
    // The others' songs up next stay.
    _toldNext = null;
    if (_told != null) _changed();
    return forget(serverId: serverId);
  }

  /// Takes the last song and the mixes off the widgets: any, or only
  /// [serverId]'s. Throws when it could not.
  static Future<void> forget({String? serverId}) async {
    if (!supported) return;
    await _channel.invokeMethod<void>('forget', serverId);
  }

  static Future<void> _send(String method, [Object? arguments]) async {
    try {
      await _channel.invokeMethod<void>(method, arguments);
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'player',
        key: 'home-widget',
        context: 'telling the home screen widget',
      );
    }
  }

  /// The player's colours over a cover in [cover], for the light theme and then
  /// the dark one: ground, ink, second ink, Play, the glyph on it, the fill of
  /// the other buttons.
  static List<int> coloursOf(Color? cover) => [
    for (final brightness in [Brightness.light, Brightness.dark])
      if (FlumaelTokens.field(cover ?? neutralField, brightness) case final t)
        for (final color in [
          t.ground,
          t.onSurface,
          t.inkMuted,
          t.primary,
          t.onPrimary,
          t.surfaceContainerHigh,
        ])
          color.toARGB32(),
  ];
}

typedef _Next = ({String id, String title, String artist, ArtworkRef? art});

@immutable
class _Told {
  const _Told({
    required this.title,
    required this.artist,
    required this.server,
    required this.playing,
    required this.favourite,
    required this.at,
    required this.cover,
    required this.color,
  });

  final String title;
  final String artist;
  final String server;
  final bool playing;
  final bool? favourite;
  final int at;
  final Uint8List? cover;
  final Color? color;

  @override
  bool operator ==(Object other) =>
      other is _Told &&
      other.title == title &&
      other.artist == artist &&
      other.server == server &&
      other.playing == playing &&
      other.favourite == favourite &&
      other.at == at &&
      identical(other.cover, cover) &&
      other.color == color;

  @override
  int get hashCode =>
      Object.hash(title, artist, server, playing, favourite, at, color);
}
