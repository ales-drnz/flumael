import 'dart:async';
import 'dart:io';

import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/for_you/for_you_feed_store.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/music_service_controller/server_purge_hooks.dart';
import 'package:flumael/infrastructure/pins/pins_controller.dart';
import 'package:flumael/player/audio/models/track_repeat_mode.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/car/car_id.dart';
import 'package:flumael/player/car/car_library.dart';
import 'package:flumael/player/car/car_search.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/shared/providers/entity_optimistic_state.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/providers/language_controller.dart';
import 'package:flumael/shared/providers/library_local_state.dart';
import 'package:flumael/shared/providers/live_library_updates.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

/// Lets a car choose what to play (Android and iOS).
void initCar(Ref ref, PlayerController controller) {
  if (!CarChannel.supported) return;
  final car = CarChannel._(ref, controller);
  ref.onDispose(car._dispose);
}

/// [CarLibrary] over the channel that the platforms' cars share. No list, no id
/// and no word is made there.
///
/// Until a car asks for something it only listens: who has none pays nothing.
class CarChannel {
  CarChannel._(this._ref, this._controller) {
    _library = CarLibrary(
      _ref,
      _controller,
      onProblem: (text) => unawaited(_send('problem', {'text': text})),
    );
    _channel.setMethodCallHandler(_asked);
    _ref.onDispose(
      _ref.read(serverPurgeHooksProvider).register((id) async {
        _library.forget(id);
        _again();
      }),
    );
    _on(ownServerIdProvider, () {
      _library.forget();
      _again();
    });
    // A car that started the app waits for this.
    unawaited(_send('hello'));
  }

  static const _channel = MethodChannel('flumael/car');

  @visibleForTesting
  static bool? debugSupported;

  static bool get supported =>
      debugSupported ?? (Platform.isAndroid || Platform.isIOS);

  /// What changes together is told once, and an album being downloaded not at
  /// each song.
  @visibleForTesting
  static Duration together = const Duration(seconds: 1);

  static const _stateAfter = Duration(milliseconds: 100);

  final Ref _ref;
  final PlayerController _controller;
  late final CarLibrary _library;

  bool _listening = false;
  final _stops = <void Function()>[];

  /// The lists that changed, to be told of with the next [_tell].
  final _changed = <CarId>{};
  bool _tabs = false;
  Timer? _timer;
  Timer? _stateTimer;
  Map<String, Object?>? _told;

  void _dispose() {
    _timer?.cancel();
    _stateTimer?.cancel();
    for (final stop in _stops) {
      stop();
    }
    _library.dispose();
    _channel.setMethodCallHandler(null);
  }

  Future<Object?> _asked(MethodCall call) async {
    final given = call.arguments;
    final arguments = given is Map ? given : const <Object?, Object?>{};
    final id = arguments['id'];
    if (!_listening) _listen();
    switch (call.method) {
      case 'children':
        final limit = arguments['limit'];
        final answer = await _library.children(
          id,
          limit: limit is int ? limit : CarLibrary.most,
        );
        // Which of its songs plays is known better with the list read.
        _stateSoon();
        return {
          'items': [for (final item in answer.items) _item(item)],
          'error': answer.error,
          'empty': answer.empty,
        };
      case 'play':
        return _library.play(id);
      case 'search':
        return _library.search(CarSearch.of(arguments));
      case 'cover':
        return _library.cover(id, arguments['size']);
      case 'favourite':
        return _library.outside.toggleFavourite(from: 'the car');
      case 'shuffle':
        final on = arguments['on'];
        if (on is! bool || !_plays) return false;
        _controller.setShuffle(on);
        return true;
      case 'repeat':
        final mode = TrackRepeatMode.values.asNameMap()[arguments['mode']];
        if (mode == null || !_plays) return false;
        _controller.setRepeat(mode);
        return true;
      default:
        throw MissingPluginException();
    }
  }

  /// Whether there is a queue, and it is not a room host's to order.
  bool get _plays =>
      !_library.outside.inRoom &&
      _ref.read(playbackServiceProvider).current.value != null;

  Map<String, Object?> _item(CarItem item) => {
    'id': '${item.id}',
    'title': item.title,
    'subtitle': item.subtitle,
    'art': _library.artKeyOf(item),
    'icon': item.icon,
    'kind': item.id.song == null ? 'list' : 'play',
    'style': item.style.name,
    'section': item.section,
  };

  /// In the container: a provider's own subscriptions rest while nobody listens
  /// to it, as with no window.
  void _on<T>(ProviderListenable<T> provider, void Function() then) =>
      _stops.add(_ref.container.listen(provider, (_, _) => then()).close);

  void _follow(Stream<Object?> stream, void Function() then) {
    final sub = stream.listen((_) => then());
    _stops.add(() => unawaited(sub.cancel()));
  }

  void _listen() {
    _listening = true;
    // What every list depends on.
    _on(ownMusicServiceProvider, _again);
    _on(deviceOfflineProvider.select((s) => s.value ?? false), _again);
    _on(roomGuestProvider.select((s) => s?.joined ?? false), _again);
    _on(languageControllerProvider, _again);

    _follow(ForYouFeedStore.saved, () {
      _mark((id) => id.list == CarList.forYou, tabs: true);
    });
    _on(
      downloadServiceProvider.select((s) => s.contentRevision),
      () => _mark(
        (id) => switch (id.list) {
          CarList.downloads || CarList.savedSongs || CarList.saved => true,
          _ => false,
        },
        tabs: true,
      ),
    );
    void collections() => _mark(
      (id) => switch (id.list) {
        CarList.playlists || CarList.albums || CarList.artists => true,
        _ => false,
      },
    );
    _on(pinsProvider, collections);
    _on(collectionRevisionProvider, collections);
    _on(libraryLiveRevisionProvider, collections);
    _on(libraryMutationSignalProvider, collections);
    _on(nameOverridesProvider, collections);
    _on(deletedEntityIdsProvider, collections);
    _on(favoritesRepositoryProvider, () {
      _mark(_library.isFavourites);
      _stateSoon();
    });

    final service = _ref.read(playbackServiceProvider);
    _follow(service.current.stream, _stateSoon);
    // The same song twice in a row is one song to the stream above.
    _follow(
      service.snapshot.stream.map((s) => s.queueIndex).distinct(),
      _stateSoon,
    );
    _on(queueSourceProvider, _stateSoon);
    _stateSoon();
  }

  /// Everything the car may be showing is another.
  void _again() {
    if (!_listening) return;
    _changed.add(CarId.root);
    _mark((_) => true);
    _stateSoon();
  }

  /// The lists among those shown that [which] picks are told of soon; with
  /// [tabs], the tabs too if they are others.
  void _mark(bool Function(CarId id) which, {bool tabs = false}) {
    _changed.addAll(_library.shown.where(which));
    _tabs |= tabs;
    if (_changed.isEmpty && !_tabs) return;
    _timer ??= Timer(together, () => unawaited(_tell()));
  }

  Future<void> _tell() async {
    _timer = null;
    final changed = {..._changed};
    final tabs = _tabs;
    _changed.clear();
    _tabs = false;
    if (tabs && !changed.contains(CarId.root) && await _library.tabsMoved()) {
      changed.add(CarId.root);
    }
    if (!_ref.mounted) return;
    // The tabs first: with another server the lists under them are others.
    for (final id in [if (changed.remove(CarId.root)) CarId.root, ...changed]) {
      await _send('changed', {'id': '$id'});
    }
  }

  void _stateSoon() =>
      _stateTimer ??= Timer(_stateAfter, () => unawaited(_tellState()));

  Future<void> _tellState() async {
    _stateTimer = null;
    final track = _ref.read(playbackServiceProvider).current.value;
    final container = _ref.container;
    final favourite = track == null
        ? null
        : _library.outside.favouriteOf(
            track,
            container.read(favoritesRepositoryProvider),
          );
    final now = {
      'favourite': favourite ?? false,
      'canFavourite': favourite != null,
      'playingId': _library.playingId(
        track,
        container.read(queueSourceProvider),
      ),
    };
    if (mapEquals(now, _told)) return;
    _told = now;
    await _send('state', now);
  }

  static Future<void> _send(String method, [Object? arguments]) async {
    try {
      await _channel.invokeMethod<void>(method, arguments);
    } on MissingPluginException {
      // This system has no car to tell.
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'player',
        key: 'car',
        context: 'telling the car',
      );
    }
  }
}
