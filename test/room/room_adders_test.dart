// Who added a queue entry, as the queue draws it: a change of anything the
// mark shows reaches it, a sync report does not.

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/player/widgets/player/room_adders.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../friends/friend_fakes.dart';

const _track = PlayableTrack(
  track: MediaEntity(id: '1', name: 'Vetri', type: MediaItemType.song),
  mediaId: 'http://plex/1',
  playSessionId: 's',
  playbackSource: 'Streaming',
);

RoomHostState _room(RoomMember giulia) =>
    hosting('Venerdì', [
      const RoomMember(
        id: 'a',
        name: 'Alex',
        color: 0,
        device: 'PC',
        isHost: true,
      ),
      giulia,
    ]).copyWith(
      addedBy: {
        RoomHost.entryKeys(const [_track]).single: 'b',
      },
    );

void main() {
  const giulia = RoomMember(
    id: 'b',
    name: 'Giulia',
    color: 1,
    device: 'Mac',
    avatarKey: '0123456789abcdef',
  );

  test('a new picture reaches the queue, a sync report does not', () async {
    final host = FakeRoomHost(_room(giulia));
    final container = ProviderContainer(
      overrides: [
        roomHostProvider.overrideWith(() => host),
        roomGuestProvider.overrideWith(FakeRoomGuest.new),
        playerQueueProvider.overrideWith((ref) => Stream.value(const [_track])),
      ],
    );
    addTearDown(container.dispose);
    final seen = <String?>[];
    container.listen(
      roomQueueAddersProvider,
      (_, adders) => seen.add(adders[_track.id]?.avatarKey),
    );
    await container.read(playerQueueProvider.future);
    await container.pump();
    expect(seen, ['0123456789abcdef']);

    host.value = _room(
      giulia.copyWith(sync: RoomSyncState.inSync, offsetMs: 3),
    );
    await container.pump();
    expect(seen, hasLength(1));

    host.value = _room(
      const RoomMember(
        id: 'b',
        name: 'Giulia',
        color: 1,
        device: 'Mac',
        avatarKey: 'fedcba9876543210',
      ),
    );
    await container.pump();
    expect(seen, ['0123456789abcdef', 'fedcba9876543210']);
  });
}
