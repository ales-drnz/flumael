import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/widgets/room/own_library_scope.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

/// The tracks of an album's or a playlist's page, read from the server with
/// the copy saved on this device behind them: with the server out of reach
/// the page shows what was downloaded. A server that answers badly is said as
/// it is.
mixin SavedCopy<W extends ConsumerStatefulWidget> on ConsumerState<W> {
  /// How long a server is waited for when there is a copy.
  static const patience = Duration(seconds: 5);

  /// Whether the page is the saved copy's.
  bool savedCopy = false;

  /// Reads [future], [tracks]' own, which is listened to until it answers: a
  /// provider nobody listens to is disposed of while it waits to ask again,
  /// and fails with that instead of the lost connection.
  Future<List<MediaEntity>> readTracks(
    String id,
    ProviderListenable<AsyncValue<List<MediaEntity>>> tracks,
    ProviderListenable<Future<List<MediaEntity>>> future, {
    bool orSaved = true,
  }) async {
    final downloads = ref.read(downloadServiceProvider.notifier);
    // A room host's album is not what this device has.
    final own = orSaved && readHostLibrary(context, ref) == null;
    var saved = false;
    void check(AsyncValue<List<MediaEntity>> value) {
      if (saved && value.hasError && isNetworkFailure(value.error!)) {
        _show(true);
      }
    }

    final state = ref.listenManual(tracks, (_, value) => check(value));
    final answer = ref.listenManual(future, (_, _) {});
    try {
      saved = own && await downloads.getAlbumSnapshot(id) != null;
      if (!mounted) return const [];
      check(state.read());
      final read = answer.read();
      final list = await (saved ? read.timeout(patience) : read);
      _show(false);
      return list;
    } catch (e) {
      if (saved && isNetworkFailure(e)) _show(true);
      rethrow;
    } finally {
      state.close();
      answer.close();
    }
  }

  void _show(bool saved) {
    if (mounted && savedCopy != saved) setState(() => savedCopy = saved);
  }
}
