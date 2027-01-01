import 'dart:async';
import 'dart:collection';

import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_transcoder.dart';
import 'package:flumael/player/audio/services/outside_player.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The covers of what the car lists, under keys that say nothing: only what was
/// listed can be asked for.
class CarCovers {
  CarCovers(this._container);

  final ProviderContainer _container;

  /// More than the lists a car keeps open have together.
  @visibleForTesting
  static const most = 1000;

  /// Those made small at a time: out of sight each one is decoded whole, in
  /// Dart.
  static const _together = 3;

  static const _smallest = 32;

  @visibleForTesting
  static Duration patience = const Duration(seconds: 8);

  /// The one listed longest ago first.
  final _arts = <String, ArtworkRef>{};
  final _keys = <ArtworkRef, String>{};
  final _asked = <(String, int), Future<Uint8List?>>{};
  final _turns = Queue<Completer<void>>();
  int _busy = 0;
  int _next = 0;

  /// The key of [art], the same as long as it is kept: the car may keep the
  /// picture by it.
  String? keyOf(ArtworkRef? art) {
    if (art == null) return null;
    final key = _keys[art] ??= 'c${_next++}';
    _arts
      ..remove(key)
      ..[key] = art;
    if (_arts.length > most) _keys.remove(_arts.remove(_arts.keys.first));
    return key;
  }

  void forget(String serverId) {
    _keys.removeWhere((art, _) => art.serverId == serverId);
    _arts.removeWhere((_, art) => art.serverId == serverId);
  }

  /// The cover [key] as a square of [size] pixels at most, or null.
  Future<Uint8List?> read(Object? key, Object? size) {
    final art = _arts[key];
    if (key is! String || art == null || size is! int) {
      return Future.value();
    }
    final side = size.clamp(_smallest, artworkCacheSize);
    return _asked[(key, side)] ??= _read(art, side).whenComplete(() {
      // Not returned: it is this very future, which would wait for itself.
      _asked.remove((key, side));
    });
  }

  Future<Uint8List?> _read(ArtworkRef art, int side) async {
    final bytes = await OutsidePlayer.coverOf(
      _container,
      art,
      patience: patience,
    );
    if (bytes == null) return null;
    if (_busy >= _together) {
      final turn = Completer<void>();
      _turns.add(turn);
      await turn.future;
    } else {
      _busy++;
    }
    try {
      // The app may go out of sight halfway, where the engine never answers.
      return await transcodeSquareThumbnail(
        bytes,
        size: side,
      ).timeout(patience, onTimeout: () => null);
    } catch (_) {
      return null; // Not a picture: the row goes without.
    } finally {
      _turns.isEmpty ? _busy-- : _turns.removeFirst().complete();
    }
  }
}
