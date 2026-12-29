import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/providers/library_data_providers.dart';
import 'package:flumael/shared/providers/library_local_state.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/widgets/dialogs/rename_playlist_dialog.dart';
import 'package:flumael/views/library/providers/playlist_entity.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// An album or playlist header is one server entity plus two local overlays
/// (favourite flag, renamed title). The overlays must move without a round
/// trip, and a rename must actually reach the screen.
class _Service implements MusicService {
  int getItemCalls = 0;
  final renamed = <String, String>{};

  @override
  Future<MediaEntity?> getItem(String itemId) async {
    getItemCalls++;
    return MediaEntity(
      id: itemId,
      name: 'Server name',
      type: MediaItemType.playlist,
      isFavorite: false,
    );
  }

  @override
  Future<void> renamePlaylist(String playlistId, String newName) async {
    renamed[playlistId] = newName;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<(ProviderContainer, _Service)> _container() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final service = _Service();
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      musicServiceProvider.overrideWithValue(service),
      catalogueServiceProvider.overrideWithValue(service),
      ownMusicServiceProvider.overrideWithValue(service),
    ],
  );
  addTearDown(container.dispose);
  return (container, service);
}

void main() {
  test('flipping a favourite does not refetch the item', () async {
    final (c, service) = await _container();
    c.listen(itemEntityProvider('a1'), (_, _) {});
    final before = await c.read(itemEntityProvider('a1').future);
    expect(before!.isFavorite, isFalse);

    c.read(favoritesRepositoryProvider.notifier).setFavorite(before, true);
    final after = await c.read(itemEntityProvider('a1').future);

    expect(after!.isFavorite, isTrue);
    expect(service.getItemCalls, 1);
  });

  test('a playlist favourite does not refetch either', () async {
    final (c, service) = await _container();
    c.listen(playlistEntityProvider('p1'), (_, _) {});
    final before = await c.read(playlistEntityProvider('p1').future);

    c.read(favoritesRepositoryProvider.notifier).setFavorite(before!, true);
    await c.read(playlistEntityProvider('p1').future);

    expect(service.getItemCalls, 1);
  });

  testWidgets('a rename reaches the playlist header', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final service = _Service();
    const playlist = MediaEntity(
      id: 'p1',
      name: 'Server name',
      type: MediaItemType.playlist,
    );
    late WidgetRef widgetRef;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          musicServiceProvider.overrideWithValue(service),
          catalogueServiceProvider.overrideWithValue(service),
          ownMusicServiceProvider.overrideWithValue(service),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Consumer(
            builder: (context, ref, _) {
              widgetRef = ref;
              return Scaffold(
                body: TextButton(
                  onPressed: () =>
                      RenamePlaylistDialog.show(context, ref, playlist),
                  child: const Text('open'),
                ),
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'New name');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(service.renamed['p1'], 'New name');
    expect(widgetRef.read(nameOverridesProvider)['p1'], 'New name');
    // Watched, as the detail screen does.
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold)),
    );
    container.listen(playlistEntityProvider('p1'), (_, _) {});
    await tester.pump();
    final header = container.read(playlistEntityProvider('p1')).value;
    expect(header!.name, 'New name');
  });
}
