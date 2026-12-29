import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_bytes_provider.dart';
import 'package:flumael/shared/widgets/wall/wall_grid.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Which album hangs on which square, and whether its cover is there: a few
/// are asked for at a time, and each shows as it comes, from the middle out.
/// An album without a cover gives its square to the next.
class WallCovers extends ChangeNotifier {
  WallCovers(this._ref);

  final WidgetRef _ref;

  /// Covers asked for at once.
  static const int atOnce = 8;

  /// How much later one shows for each square it is from the middle, in
  /// seconds.
  static const double _apart = 0.115;

  final Map<WallCell, MediaEntity> _hung = {};
  final Set<WallCell> _shown = {};
  final Queue<WallCell> _asked = Queue();
  final Queue<MediaEntity> _spare = Queue();
  final Set<String> _used = {};
  final Map<WallCell, ProviderSubscription<AsyncValue<Uint8List?>>> _coming =
      {};
  final List<Timer> _timers = [];
  WallGrid? _grid;
  DateTime? _start;

  MediaEntity? operator [](WallCell cell) =>
      _shown.contains(cell) ? _hung[cell] : null;

  /// Whether an album has this square, come or not.
  bool holds(WallCell cell) => _hung.containsKey(cell);

  /// Where an album hangs, come or not.
  WallCell? cellOf(String albumId) => _hung.entries
      .where((e) => e.value.id == albumId)
      .map((e) => e.key)
      .firstOrNull;

  bool get isEmpty => _hung.isEmpty;
  int get shown => _shown.length;

  /// Whether every cover that was asked for is there, or will not come.
  bool get isDone => _asked.isEmpty && _coming.isEmpty && _timers.isEmpty;

  /// Hangs [first] on their squares, and [others] on the free ones of
  /// [cells], in their order. What hangs already stays, where it is not in
  /// the way.
  void hang(
    WallGrid grid, {
    Map<WallCell, MediaEntity> first = const {},
    required List<MediaEntity> others,
    required Iterable<WallCell> cells,
  }) {
    if (_grid != grid) _clear();
    _grid = grid;
    _start ??= DateTime.now();
    for (final MapEntry(key: cell, value: album) in first.entries) {
      if (_hung[cell]?.id == album.id) continue;
      _drop(cell);
      // Elsewhere on the wall it would be there twice.
      for (final other in [
        for (final e in _hung.entries)
          if (e.value.id == album.id) e.key,
      ]) {
        _drop(other);
      }
      _put(cell, album);
    }
    _spare.addAll(others.where((a) => !_used.contains(a.id)));
    for (final cell in cells) {
      if (_hung.containsKey(cell)) continue;
      final next = _next();
      if (next == null) break;
      _put(cell, next);
    }
    _ask();
    notifyListeners();
  }

  MediaEntity? _next() {
    while (_spare.isNotEmpty) {
      final album = _spare.removeFirst();
      if (!_used.contains(album.id)) return album;
    }
    return null;
  }

  void _put(WallCell cell, MediaEntity album) {
    _used.add(album.id);
    _hung[cell] = album;
    _asked.add(cell);
  }

  void _drop(WallCell cell) {
    _hung.remove(cell);
    _shown.remove(cell);
    _asked.remove(cell);
    _coming.remove(cell)?.close();
  }

  void _ask() {
    while (_coming.length < atOnce && _asked.isNotEmpty) {
      final cell = _asked.removeFirst();
      final art = _hung[cell]!.toArtworkRef(_ref.read(currentServerIdProvider));
      if (art == null) {
        _without(cell);
        continue;
      }
      _coming[cell] = _ref.listenManual(artworkBytesProvider(art), (_, now) {
        _answered(cell, now);
      });
      // Not `fireImmediately`: the subscription has to be there first.
      final now = _ref.read(artworkBytesProvider(art));
      if (!now.isLoading) _answered(cell, now);
    }
  }

  void _answered(WallCell cell, AsyncValue<Uint8List?> now) {
    if (now.isLoading && !now.hasError || !_coming.containsKey(cell)) return;
    _coming.remove(cell)?.close();
    if (now.value == null) {
      _without(cell);
    } else {
      _show(cell);
    }
    _ask();
    notifyListeners();
  }

  void _without(WallCell cell) {
    _hung.remove(cell);
    if (_next() case final next?) _put(cell, next);
  }

  void _show(WallCell cell) {
    final album = _hung[cell];
    final due = _start!.add(
      Duration(milliseconds: (_grid!.fromHeart(cell) * _apart * 1000).round()),
    );
    final wait = due.difference(DateTime.now()).inMilliseconds;
    late final Timer timer;
    timer = Timer(Duration(milliseconds: math.max(0, wait)), () {
      _timers.remove(timer);
      if (_hung[cell] != album) return;
      _shown.add(cell);
      notifyListeners();
    });
    _timers.add(timer);
  }

  void _clear() {
    for (final s in _coming.values) {
      s.close();
    }
    for (final t in _timers) {
      t.cancel();
    }
    _coming.clear();
    _timers.clear();
    _asked.clear();
    // Their covers are at hand: they hang again on the new squares.
    _spare.addAll(_hung.values);
    _hung.clear();
    _shown.clear();
    _used.clear();
  }

  /// Lets every square go: what hung waits for the next [hang].
  void rehang() => _clear();

  /// Takes it all down: nothing more is asked for.
  void takeDown() {
    _clear();
    _spare.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }
}
