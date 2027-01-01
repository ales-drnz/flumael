// What the player's ⋯ leaves to the buttons beside it, the one question asked
// before a download is taken away, and the one form of a failure.
import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/player/widgets/player/player_track.dart';
import 'package:flumael/shared/widgets/app_menu/menu_items.dart';
import 'package:flumael/shared/widgets/dialogs/error_dialog.dart';
import 'package:flumael/shared/widgets/dialogs/remove_download.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/memory_database.dart';
import '../library/library_harness.dart';
import '../settings/server_fakes.dart';

const _song = MediaEntity(
  id: 't1',
  name: 'Undertow',
  type: MediaItemType.song,
  artist: 'Neon Harbour',
  artistId: 'ar1',
  album: 'Tides',
  albumId: 'al1',
);

class _Radio extends NullMusicService {
  @override
  ServiceCapabilities get capabilities =>
      const ServiceCapabilities(radio: true);
}

void main() {
  testWidgets("the player's ⋯ has five entries, and the heart where the player "
      'does not show it', (tester) async {
    for (final heart in [true, false]) {
      await pumpLibrary(
        tester,
        PlayingMenu(heart: heart),
        playing: _song,
        service: _Radio(),
        own: ('s1', memoryDatabase()),
        overrides: [ownMusicServiceProvider.overrideWithValue(_Radio())],
      );
      await tester.tap(find.byIcon(AppIcons.more_horiz));
      await settle(tester);
      expect(
        [
          for (final item in tester.widgetList<AppMenuItem>(
            find.byType(AppMenuItem),
          ))
            item.label,
        ],
        [
          'Start radio',
          if (!heart) 'Add to favourites',
          'Add to playlist',
          'Download',
          'Go to album',
          'Go to artist',
          'Stop the music',
          'How you are listening',
          'Speed',
        ],
      );
    }
  });

  testWidgets('before a download goes it says how many songs do, and where '
      'they stay', (tester) async {
    Future<String> asked(
      String type, {
      String? name,
      required int count,
      bool song = false,
    }) async {
      await pumpLibrary(
        tester,
        Consumer(
          builder: (context, ref, _) {
            ref.watch(musicServiceControllerProvider);
            return TextButton(
              onPressed: () => confirmRemoveDownload(
                context,
                ref,
                name: name,
                count: count,
                song: song,
                serverId: 's1',
              ),
              child: const Text('ask'),
            );
          },
        ),
        overrides: [
          musicServiceControllerProvider.overrideWith(
            () => FakeServers([
              MusicServer(id: 's1', name: 'Home', type: type, url: 'x'),
            ]),
          ),
        ],
      );
      await tester.tap(find.text('ask'));
      await settle(tester);
      expect(find.text('Remove'), findsOneWidget);
      expect(find.text('Delete'), findsNothing);
      return tester
          .widget<Text>(find.textContaining('from this device.'))
          .data!;
    }

    expect(
      await asked('plex', name: 'Tides', count: 12),
      '“Tides”: 12 songs will be removed from this device. '
      'They stay on the server.',
    );
    expect(
      await asked('jellyfin', name: 'Undertow', count: 1, song: true),
      '“Undertow” will be removed from this device. It stays on the server.',
    );
    expect(
      await asked('samba', count: 3),
      '3 songs will be removed from this device. They stay on the share.',
    );
  });

  testWidgets('a failure says what did not work, and why under it', (
    tester,
  ) async {
    await pumpLibrary(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => ErrorDialog.show(
            context,
            'The folder did not open',
            'It is gone.',
          ),
          child: const Text('fail'),
        ),
      ),
    );
    await tester.tap(find.text('fail'));
    await settle(tester);
    final title = tester.getRect(find.text('The folder did not open'));
    expect(
      title.bottom,
      lessThan(tester.getRect(find.text('It is gone.')).top),
    );
    expect(find.text('Error'), findsNothing);
    expect(find.text('Copy details'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await settle(tester);
    expect(find.text('It is gone.'), findsNothing);
  });
}
