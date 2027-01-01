import 'dart:async';
import 'dart:typed_data';

import 'package:flumael/infrastructure/for_you/for_you_feed.dart';
import 'package:flumael/infrastructure/for_you/for_you_feed_store.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_bytes_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/services/queue_persistence.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mpv_audio_kit/mpv_audio_kit.dart' show EndFileError, LogError;

/// What the places outside the app's pages need of the player: the home
/// screen's widget and the car. They may have started the app themselves, with
/// no window, so nothing here asks for one.
class OutsidePlayer {
  const OutsidePlayer(this._ref);

  final Ref _ref;

  static const _restoring = Duration(seconds: 10);

  /// Whether the player is a room's. Leaving one is asked in the app.
  bool get inRoom => _ref.read(roomGuestProvider)?.joined == true;

  /// Whether there is a queue to go on with. The one the launch before left may
  /// still be on its way back, and is waited for.
  Future<bool> hasQueue() async {
    if (_ref.read(ownServerIdProvider) == null) return false;
    await _ref
        .read(queuePersistenceProvider)
        .restored
        .timeout(_restoring, onTimeout: () {});
    return _ref.mounted &&
        _ref.read(playbackServiceProvider).current.value != null;
  }

  /// The day's mixes as last made: none is made here.
  Future<ForYouFeed?> feed() =>
      ForYouFeedStore(() => _ref.read(ownServerIdProvider)).load();

  /// Whether [track]'s heart is full; null where it has none to press: a
  /// room's, or one of a server no longer in use.
  bool? favouriteOf(PlayableTrack track, FavoritesState hearts) {
    if (track.room != null ||
        !track.isFromOwnServer(_ref.read(ownServerIdProvider))) {
      return null;
    }
    return hearts.effectiveFavorite(
      track.track.id,
      serverIsFavorite: track.track.isFavorite,
    );
  }

  /// Turns the heart of the playing song, asked [from] there. It turns at once:
  /// the server is waited for only a moment, before the system may put the app
  /// to sleep. False when it has none.
  Future<bool> toggleFavourite({required String from}) async {
    final track = _ref.read(playbackServiceProvider).current.value;
    final hearts = _ref.container.read(favoritesRepositoryProvider);
    if (track == null || favouriteOf(track, hearts) == null) return false;
    final kept = toggleFavoriteIn(_ref.container, track.track).catchError((
      Object e,
      StackTrace s,
    ) {
      ErrorReporter.report(
        e,
        s,
        source: 'player',
        context: 'favorite, from $from',
      );
      return false;
    });
    await kept.timeout(const Duration(seconds: 2), onTimeout: () => false);
    return true;
  }

  /// How long [starts] waits for word of a song.
  static const opening = Duration(seconds: 2);

  /// Whether what [start] puts on begins. False when it put nothing on, or when
  /// the player gives up on it with nothing after it to play; true at its first
  /// sound, or with no word of it in [opening].
  Future<bool> starts(Future<bool> Function() start) async {
    final service = _ref.read(playbackServiceProvider);
    final player = service.player;
    var failed = 0;
    final word = Completer<bool>();
    void say(bool begun) {
      if (!word.isCompleted) word.complete(begun);
    }

    // Heard from before the start: a file that is not there fails at once.
    final heard = [
      player.stream.seekCompleted.listen((_) => say(true)),
      // The first is what was already playing.
      player.stream.playing.skip(1).where((on) => on).listen((_) => say(true)),
      player.stream.error.listen((error) async {
        if (error is LogError) return;
        if (error is EndFileError) failed++;
        // The player takes its wish to play back just after the error, and
        // only when it goes no further. Repeating, it goes round instead.
        await Future<void>.delayed(Duration.zero);
        if (!player.state.playback.playWhenReady ||
            failed > 0 && failed >= service.queue.value.length) {
          say(false);
        }
      }),
    ];
    try {
      if (!await start()) return false;
      return await word.future.timeout(opening, onTimeout: () => true);
    } finally {
      for (final ear in heard) {
        unawaited(ear.cancel());
      }
    }
  }

  /// The cover [art], or null when it does not come in [patience].
  static Future<Uint8List?> coverOf(
    ProviderContainer container,
    ArtworkRef? art, {
    required Duration patience,
  }) async {
    if (art == null) return null;
    try {
      return await readArtworkBytes(
        container,
        art,
      ).timeout(patience, onTimeout: () => null);
    } catch (_) {
      // The pipeline has said why.
      return null;
    }
  }
}
