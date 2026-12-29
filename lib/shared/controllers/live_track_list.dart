import 'dart:async';

import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/shared/providers/live_library_updates.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Keeps an open album's or playlist's track list in step with the
/// server's live changes ([libraryLiveChangesProvider]).
///
/// The page reads its tracks once into a `PagedDataController`, so the
/// invalidation [applyLibraryChange] does reaches nothing on screen. This
/// listens to each batch and, when it names the [itemId] itself or one of
/// the tracks on screen ([trackIds] — an edit, a removal, a play or a
/// favourite on another device), [fetch]es the list again and hands it to
/// [onFresh], which swaps it in place (`PagedDataController.replaceItems`):
/// the old rows stay until the new ones are there — no skeleton, no
/// scroll jump.
///
/// One fetch at a time: a newer batch cancels the older fetch's requests
/// ([RequestScope]), and [dispose] cancels the last. A failed fetch keeps
/// the list as it was; a network failure or a cancellation is not news.
class LiveTrackList {
  LiveTrackList({
    required this.itemId,
    required this.trackIds,
    required this.invalidate,
    required this.fetch,
    required this.onFresh,
  });

  /// The album or playlist the page shows.
  final String itemId;

  /// The ids of the tracks on screen.
  final Iterable<String> Function() trackIds;

  /// Drops the cached track list, so [fetch] asks the server.
  final void Function() invalidate;

  final Future<List<MediaEntity>> Function() fetch;

  final void Function(List<MediaEntity> tracks) onFresh;

  ProviderSubscription<LibraryLiveEvent?>? _sub;
  RequestScope? _scope;

  /// Starts listening; call from `initState`.
  void listen(WidgetRef ref) {
    _sub = ref.listenManual(libraryLiveChangesProvider, (_, event) {
      if (event == null) return;
      final change = event.change;
      if (change.names(itemId) || change.namesAny(trackIds())) {
        unawaited(refresh());
      }
    });
  }

  /// Reads the list again and swaps it in place, as after a change.
  Future<void> refresh() async {
    _scope?.cancel();
    final scope = _scope = RequestScope();
    invalidate();
    try {
      final tracks = await scope.run(fetch);
      if (scope.isCancelled) return;
      onFresh(tracks);
    } catch (e, s) {
      if (scope.isCancelled || isRequestCancelled(e) || isNetworkFailure(e)) {
        return;
      }
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'server',
        key: 'live-track-list',
        context: 'track list after a library change',
      );
    }
  }

  void dispose() {
    _sub?.close();
    _sub = null;
    _scope?.cancel();
  }
}
