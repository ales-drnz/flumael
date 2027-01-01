import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/domain/sort_field.dart';
import 'package:flumael/infrastructure/for_you/day_draw.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/shared/providers/keep_alive_for.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/utils/library_lists.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Albums that go with [seed] on the same server, from its radio: one request,
/// and the same the servers answer for *Start radio*. Empty where the server
/// has none, or did not answer: a shelf that is not there, never an error.
// ignore: specify_nonobvious_property_types
final similarProvider = FutureProvider.autoDispose
    .family<List<MediaEntity>, MediaEntity>((ref, seed) async {
      keepAliveFor(ref, const Duration(minutes: 30));
      final service = ref.watch(catalogueServiceProvider);
      if (!service.capabilities.radio) return const [];
      try {
        final tracks = await service.getRadio(seed, limit: 60);
        return [
          for (final a in albumsOf(tracks))
            if (a.id != seed.id &&
                a.id != seed.albumId &&
                // An artist's own albums are on the page already.
                (seed.type != MediaItemType.artist || a.artistId != seed.id))
              a,
        ];
      } catch (e, s) {
        if (!isRequestCancelled(e) && !isNetworkFailure(e)) {
          ErrorReporter.reportOnce(
            e,
            s,
            source: 'library',
            key: 'similar',
            context: 'what goes with an item',
          );
        }
        return const [];
      }
    });

/// The first page of an artist's albums, from the newest where the server can
/// say it. Empty where it did not answer, as [similarProvider].
// ignore: specify_nonobvious_property_types
final albumsByArtistProvider = FutureProvider.autoDispose
    .family<List<MediaEntity>, String>((ref, artistId) async {
      keepAliveFor(ref, const Duration(minutes: 30));
      final service = ref.watch(catalogueServiceProvider);
      final byYear = service.capabilities.sortsBy(
        SortScope.artistAlbums,
        SortField.year,
      );
      try {
        return await service.getArtistAlbums(
          artistId,
          sortBy: byYear ? SortField.year : SortField.name,
          descending: byYear,
        );
      } catch (e, s) {
        if (!isRequestCancelled(e) && !isNetworkFailure(e)) {
          ErrorReporter.reportOnce(
            e,
            s,
            source: 'library',
            key: 'others-by-artist',
            context: "an artist's other albums",
          );
        }
        return const [];
      }
    });

/// Items suggested together, and what they were asked from.
typedef Suggestions = ({MediaEntity because, List<MediaEntity> items});

/// The day's suggestions from what is in the Library, a shelf for each piece
/// they start from: the last one added, then others by the day's chance. Built
/// again when the pieces have doubled, never for one more: a cover just added
/// stays where it is.
final suggestionsProvider = FutureProvider<List<Suggestions>>((ref) async {
  final server = ref.watch(ownServerIdProvider);
  ref.watch(
    collectionProvider.select(
      (c) => (c.on, c.loaded, c.pieces.length.bitLength),
    ),
  );
  final collection = ref.read(collectionProvider);
  if (server == null || !collection.on || collection.isEmpty) return const [];
  final now = DateTime.now();
  final draw = DayDraw(server, now.year * 400 + now.month * 31 + now.day);
  final chance = {
    for (final p in collection.pieces) p.id: draw.factor(p.id, 1),
  };
  final seeds = [
    collection.pieces.last,
    ...collection.pieces.sublist(0, collection.pieces.length - 1)
      ..sort((a, b) => chance[b.id]!.compareTo(chance[a.id]!)),
  ];
  final taken = <String>{};
  final shelves = <Suggestions>[];
  // A few askings: those that answer little give way to the next.
  for (final seed in seeds.take(_mostAsked)) {
    if (shelves.length == _shelves) break;
    final items = [
      for (final e in await ref.read(similarProvider(seed).future))
        if (!collection.holds(e) &&
            !collection.isSetAside(e) &&
            !taken.contains(e.id))
          e,
    ].take(_onShelf).toList();
    if (items.length < 3) continue;
    taken.addAll([for (final e in items) e.id]);
    shelves.add((because: seed, items: items));
  }
  return shelves;
});

const int _shelves = 5;
const int _mostAsked = 8;
const int _onShelf = 20;
