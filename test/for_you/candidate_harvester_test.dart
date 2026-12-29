// The harvester asks for each thing once, and what fails costs a mix those
// tracks, not the feed.

import 'dart:math';

import 'package:flumael/infrastructure/for_you/candidate_harvester.dart';
import 'package:flumael/infrastructure/for_you/mix_spec.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_music_service.dart';

class _Music extends FakeMusicService {
  final asked = <String>[];

  int now = 0;
  int most = 0;

  @override
  Future<List<MediaEntity>> getArtistTracks(String artistId) async {
    asked.add(artistId);
    most = max(most, ++now);
    await pumpEventQueue();
    now--;
    if (artistId == 'gone') throw StateError('no such artist');
    return [MediaEntity(id: artistId, name: '', type: MediaItemType.song)];
  }
}

void main() {
  test('an artist two mixes want is asked for once', () async {
    final music = _Music();
    final harvester = CandidateHarvester(music);
    await harvester.harvest(const ArtistTracksSource(['a', 'b']));
    final again = await harvester.harvest(const ArtistTracksSource(['b', 'c']));
    expect(again.map((t) => t.id), ['b', 'c']);
    expect(music.asked, ['a', 'b', 'c']);
    expect(harvester.requestCount, 3);
    expect(harvester.failures, 0);
  });

  test('mixes asked for together keep to the few requests at once', () async {
    final music = _Music();
    final harvester = CandidateHarvester(music);
    final got = await Future.wait([
      for (var mix = 0; mix < 5; mix++)
        harvester.harvest(
          ArtistTracksSource([for (var i = 0; i < 3; i++) '$mix-$i', 'gone']),
        ),
    ]);
    expect([for (final t in got[4]) t.id], ['4-0', '4-1', '4-2']);
    expect(music.asked, hasLength(16));
    expect(music.most, CandidateHarvester.concurrency);
  });

  test('one that fails leaves the others, and is counted', () async {
    final harvester = CandidateHarvester(_Music());
    final tracks = await harvester.harvest(
      const ArtistTracksSource(['a', 'gone', 'b']),
    );
    expect(tracks.map((t) => t.id), ['a', 'b']);
    expect(harvester.failures, 1);
  });
}
