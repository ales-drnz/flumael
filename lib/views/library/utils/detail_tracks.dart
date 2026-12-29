import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/navigation/route_settled.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The tracks an artist's or a genre's page plays, read once beside its
/// paged albums and again with every refresh. The ones in hand stay until
/// the new ones are in, and when these cannot be read.
mixin DetailTracks<W extends ConsumerStatefulWidget> on ConsumerState<W> {
  List<MediaEntity>? tracks;

  /// There are none because the last read failed.
  bool tracksFailed = false;
  bool tracksRetrying = false;

  /// The running read's request, cancelled by the next one and with the page.
  RequestScope? _requests;

  Future<List<MediaEntity>> readTracks(MusicService service);

  /// Where a failure is reported from.
  String get tracksSource;

  Future<void> fetchTracks() async {
    _requests?.cancel();
    final requests = _requests = RequestScope();
    if (tracksFailed) setState(() => tracksRetrying = true);
    try {
      final service = ref.read(catalogueServiceProvider);
      final read = await requests.run(() => readTracks(service));
      if (!mounted || requests.isCancelled) return;
      await routeSettled(context);
      if (!mounted || requests.isCancelled) return;
      setState(() {
        tracks = read;
        tracksFailed = false;
        tracksRetrying = false;
      });
    } catch (e, s) {
      if (isRequestCancelled(e) || requests.isCancelled) return;
      ErrorReporter.report(e, s, source: tracksSource);
      if (!mounted) return;
      setState(() {
        tracksFailed = tracks == null;
        tracksRetrying = false;
      });
    }
  }

  @override
  void dispose() {
    _requests?.cancel();
    super.dispose();
  }
}
