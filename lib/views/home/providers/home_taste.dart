import 'package:flumael/infrastructure/for_you/day_draw.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/shared/providers/suggestions.dart';
import 'package:flumael/views/home/for_you/for_you_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The artists the user listens to most, then those they said they like: from
/// the log on this device, with no request. Their names are in it, since a
/// server's track says who plays it.
final listenedArtistsProvider = FutureProvider<List<MediaEntity>>((ref) async {
  final taste = await ref.watch(tasteProfileProvider.future);
  return [
    for (final id in taste.topArtists(limit: 16))
      if (taste.artistNames[id] case final name? when name.isNotEmpty)
        MediaEntity(id: id, name: name, type: MediaItemType.artist),
  ];
});

/// How many of the reasons for something new stand on Home.
const int becauseOnHome = 2;

/// Music beside something the user is fond of: what they chose, where the
/// Library is only that, or an artist they listen to. The day's, and made
/// again only when what is known of them has doubled: nothing changes under
/// the pointer.
final becauseProvider = FutureProvider<List<Suggestions>>((ref) async {
  final server = ref.watch(ownServerIdProvider);
  if (ref.watch(collectingProvider)) {
    final all = await ref.watch(suggestionsProvider.future);
    return all.take(becauseOnHome).toList();
  }
  ref.watch(
    listenedArtistsProvider.select((a) => a.value?.length.bitLength ?? 0),
  );
  if (server == null) return const [];
  final artists = await ref.read(listenedArtistsProvider.future);
  final now = DateTime.now();
  final draw = DayDraw(server, now.year * 400 + now.month * 31 + now.day);
  final seeds = artists.take(_seeds).toList();
  final chance = {for (final a in seeds) a.id: draw.factor(a.id, 1)};
  seeds.sort((a, b) => chance[b.id]!.compareTo(chance[a.id]!));
  final taken = <String>{};
  final found = <Suggestions>[];
  for (final seed in seeds.take(_mostAsked)) {
    if (found.length == becauseOnHome) break;
    final items = [
      for (final e in await ref.read(similarProvider(seed).future))
        if (!taken.contains(e.id)) e,
    ].take(_most).toList();
    if (items.length < _least) continue;
    taken.addAll([for (final e in items) e.id]);
    found.add((because: seed, items: items));
  }
  return found;
});

const int _seeds = 6;
const int _mostAsked = 4;
const int _least = 4;
const int _most = 8;
