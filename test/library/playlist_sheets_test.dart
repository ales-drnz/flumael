// The two sheets that fill a playlist: what each says when it finds nothing,
// cannot ask or cannot add, and a playlist made on the way.
import 'dart:io';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/sheets/add_to_playlist_sheet.dart';
import 'package:flumael/shared/widgets/sheets/cover_wall.dart';
import 'package:flumael/views/library/sheets/add_tracks_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/real_fonts.dart';
import 'library_harness.dart';

const _song = MediaEntity(id: 's1', name: 'Undertow', type: MediaItemType.song);
MediaEntity _list(String id, String name) =>
    MediaEntity(id: id, name: name, type: MediaItemType.playlist);

class _Service extends NullMusicService {
  bool away = false;
  final playlists = [_list('p1', 'Sera'), _list('p2', 'Viaggio')];
  final added = <(String, List<String>)>[];

  void _ask() {
    if (away) throw const SocketException('errno = 111');
  }

  @override
  ServiceCapabilities get capabilities => const ServiceCapabilities();

  @override
  Future<List<MediaEntity>> getSongs({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) async {
    _ask();
    return searchTerm == 'zzz' ? const [] : const [_song];
  }

  @override
  Future<List<MediaEntity>> getPlaylists({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool favoritesOnly = false,
  }) async {
    _ask();
    return [
      for (final p in playlists)
        if (searchTerm == null || p.name.contains(searchTerm)) p,
    ];
  }

  @override
  Future<MediaEntity> createPlaylist(
    String name, {
    List<String>? itemIds,
  }) async {
    final made = _list('new', name);
    playlists.add(made);
    return made;
  }

  @override
  Future<void> addToPlaylist(String playlistId, List<String> itemIds) async {
    _ask();
    added.add((playlistId, itemIds));
  }
}

void main() {
  late AppLocalizations l10n;
  late _Service service;
  setUpAll(() async {
    await loadRealFonts();
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });
  setUp(() => service = _Service());

  Future<void> open(
    WidgetTester tester,
    void Function(BuildContext) show,
  ) async {
    await pumpLibrary(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => show(context),
          child: const Text('open'),
        ),
      ),
      service: service,
      size: const Size(390, 844),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
  }

  group('Add songs', () {
    Future<void> openSongs(WidgetTester tester) => open(
      tester,
      (c) => AddTracksSheet.show(c, playlist: _list('p1', 'Sera')).ignore(),
    );
    Future<void> type(WidgetTester tester, String words) async {
      await tester.enterText(find.byType(TextField), words);
      await settle(tester);
    }

    testWidgets('names what was looked for when nothing matches', (
      tester,
    ) async {
      await openSongs(tester);
      expect(find.text('Undertow'), findsOneWidget);
      await type(tester, 'zzz');
      expect(find.text(l10n.libraryAddTracksNone('zzz')), findsOneWidget);
      expect(find.text(l10n.libraryAddTracksEmpty), findsNothing);
    });

    testWidgets('says there is no connection, and asks again', (tester) async {
      await openSongs(tester);
      service.away = true;
      await type(tester, 'under');
      expect(find.textContaining(l10n.noConnection), findsOneWidget);
      // What was found before is not the answer.
      expect(find.text('Undertow'), findsNothing);
      service.away = false;
      await tester.tap(find.text(l10n.commonTryAgain));
      await settle(tester);
      expect(find.text('Undertow'), findsOneWidget);
    });

    testWidgets('says which song was not added, until it is', (tester) async {
      await openSongs(tester);
      service.away = true;
      await tester.tap(find.byIcon(AppIcons.add));
      await settle(tester);
      final failed = find.text(l10n.libraryAddTrackFailed('Undertow'));
      expect(failed, findsOneWidget);
      service.away = false;
      await tester.tap(find.text(l10n.commonTryAgain));
      await settle(tester);
      expect(failed, findsNothing);
      expect(service.added.single.$1, 'p1');
      expect(service.added.single.$2, ['s1']);
      expect(find.byIcon(AppIcons.check), findsOneWidget);
    });
  });

  group('Add to playlist', () {
    List<CoverChoice> wall(WidgetTester tester) =>
        tester.widgetList<CoverChoice>(find.byType(CoverChoice)).toList();

    Future<void> create(WidgetTester tester, {required String press}) async {
      await tester.tap(find.text(l10n.libraryCreatePlaylist));
      await settle(tester);
      if (press == l10n.commonCreate) {
        await tester.enterText(find.byType(TextField).last, 'Estate');
        await tester.pump();
      }
      await tester.tap(find.text(press).last);
      await settle(tester);
    }

    testWidgets('a playlist made here is the first, and chosen', (
      tester,
    ) async {
      await open(tester, (c) => AddToPlaylistSheet.show(c, _song));
      await create(tester, press: l10n.commonCreate);
      expect(wall(tester).map((c) => c.entity.name), [
        'Estate',
        'Sera',
        'Viaggio',
      ]);
      expect(wall(tester).map((c) => c.chosen), [true, false, false]);
      await tester.tap(find.text(l10n.commonAdd));
      await settle(tester);
      expect(service.added.single.$1, 'new');
      expect(service.added.single.$2, ['s1']);
    });

    testWidgets('one given up on chooses nothing', (tester) async {
      await open(tester, (c) => AddToPlaylistSheet.show(c, _song));
      await create(tester, press: l10n.commonCancel);
      expect(wall(tester).map((c) => c.chosen), [false, false]);
      final add = tester.widget<FlumaelButton>(
        find.widgetWithText(FlumaelButton, l10n.commonAdd),
      );
      expect(add.onTap, isNull);
    });
  });
}
