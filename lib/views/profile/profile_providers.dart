import 'package:flumael/infrastructure/models/listening_stats.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/player/providers/play_event_providers.dart';
import 'package:flumael/shared/providers/keep_alive_for.dart';
import 'package:flumael/shared/providers/request_scope_ref.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'profile_providers.g.dart';

/// How long what the server said of the most listened outlives the page:
/// going from one period to another and back asks nothing again.
const Duration _grace = Duration(minutes: 5);

/// The statistics of [period], read again as listening goes on.
@riverpod
Future<ListeningStats> listeningStats(Ref ref, ListeningPeriod period) {
  ref.watch(ownServerIdProvider);
  ref.watch(playEventRevisionProvider);
  return ref.watch(playEventStoreProvider).stats(period);
}

/// An item of the user's own library, whichever library the app is
/// browsing: the log's ids are the own server's.
@riverpod
Future<MediaEntity?> ownItem(Ref ref, String id) {
  keepAliveFor(ref, _grace);
  final service = ref.watch(ownMusicServiceProvider);
  return requestScopeOf(ref).run(() => service.getItem(id));
}

/// The own library's genres by lower-case name: the log knows them by name.
@riverpod
Future<Map<String, MediaEntity>> ownGenres(Ref ref) async {
  keepAliveFor(ref, _grace);
  final service = ref.watch(ownMusicServiceProvider);
  final genres = await requestScopeOf(
    ref,
  ).run(() => service.getGenres(limit: 500, enrich: false));
  return {for (final g in genres) g.name.toLowerCase(): g};
}
