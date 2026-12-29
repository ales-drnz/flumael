import 'dart:async';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/shared/services/error_reporter.dart';

/// Looks now and then at the albums of a library while it is being read: the
/// newest [most] of what is there so far.
class ReadingAlbums {
  final MusicService? Function() service;
  final int most;

  /// Whether there can be something to look at.
  final bool Function() ready;
  final void Function(List<MediaEntity> found) onFound;

  ReadingAlbums({
    required this.service,
    required this.most,
    required this.ready,
    required this.onFound,
  });

  static const Duration _every = Duration(milliseconds: 1200);

  Timer? _timer;
  bool _looking = false;
  bool _over = false;

  void start() => _timer ??= Timer.periodic(_every, (_) => unawaited(look()));

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// The [last] look is made whatever else is going on.
  Future<void> look({bool last = false}) async {
    if (_over || !last && (_looking || !ready())) return;
    _looking = true;
    try {
      final found = await service()?.getAlbums(
        limit: most,
        sortBy: SortField.dateAdded,
      );
      if (!_over && found != null) onFound(found);
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'library',
        key: 'first-albums',
        context: 'the albums of a folder being read',
      );
    } finally {
      _looking = false;
    }
  }

  void dispose() {
    _over = true;
    stop();
  }
}
