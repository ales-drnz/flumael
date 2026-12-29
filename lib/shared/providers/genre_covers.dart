import 'dart:async';
import 'dart:collection';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/shared/providers/keep_alive_for.dart';
import 'package:flumael/shared/providers/request_scope_ref.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A genre, and whether it is of the user's own library whatever is browsed.
typedef GenreOf = ({String id, bool own});

/// An album of a genre, whose cover stands for it: the lists of genres come
/// without one, and a server's own picture of a genre may be a mosaic of one
/// cover over and over. Null where the genre has none, or the server did not
/// answer: its icon stays.
///
/// Asked for by the tiles in sight alone, a few at a time; a tile that goes
/// out of sight before its turn asks nothing.
// ignore: specify_nonobvious_property_types
final genreCoverProvider = FutureProvider.autoDispose
    .family<MediaEntity?, GenreOf>((ref, genre) async {
      final service = ref.watch(
        genre.own ? ownMusicServiceProvider : catalogueServiceProvider,
      );
      final scope = requestScopeOf(ref);
      try {
        final album = await _turns.take(
          () => scope.isCancelled,
          () => scope.run(() => _coverOf(service, genre.id)),
        );
        if (ref.mounted) keepAliveFor(ref, const Duration(minutes: 30));
        return album;
      } catch (e, s) {
        if (!isRequestCancelled(e) && !isNetworkFailure(e)) {
          ErrorReporter.reportOnce(
            e,
            s,
            source: 'library',
            key: 'genre-cover',
            context: 'the cover of a genre',
          );
        }
        return null;
      }
    });

/// The first of its albums with a picture. The indexed libraries do not say
/// which have one.
Future<MediaEntity?> _coverOf(MusicService service, String genre) async {
  final albums = await service.getGenreAlbums(genre, limit: 6);
  return albums.where((a) => a.imageTag != null).firstOrNull ??
      (service.capabilities.indexed ? albums.firstOrNull : null);
}

final _turns = _Turns(3);

/// So many at once, the others in the order they came.
class _Turns {
  final int most;
  int _running = 0;
  final Queue<Completer<void>> _waiting = Queue();

  _Turns(this.most);

  Future<T?> take<T>(bool Function() gone, Future<T?> Function() work) async {
    if (_running == most) {
      final turn = Completer<void>();
      _waiting.add(turn);
      await turn.future;
    } else {
      _running++;
    }
    try {
      return gone() ? null : await work();
    } finally {
      // The place goes to the next one, never free in between.
      if (_waiting.isEmpty) {
        _running--;
      } else {
        _waiting.removeFirst().complete();
      }
    }
  }
}
