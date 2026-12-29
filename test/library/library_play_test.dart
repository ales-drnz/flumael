// Play and Shuffle over a section of the Library: what is behind them is the
// whole list through its filters, not the rows scrolled in, and a failure is
// said.
import 'dart:async';
import 'dart:io';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/downloads/offline_songs_models.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/shared/widgets/library/cover_card.dart';
import 'package:flumael/views/library/library_screen.dart';
import 'package:flumael/views/library/pages/downloaded_album_page.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/real_fonts.dart';
import '../helpers/recording_player.dart';
import 'library_harness.dart';

class _Service extends NullMusicService {
  int total = 1000;

  /// Every request fails as a lost connection.
  bool away = false;

  /// While set, an album's tracks wait for it.
  Completer<void>? gate;
  final calls = <String>[];
  final albumTracks = <String>[];

  @override
  ServiceCapabilities get capabilities => const ServiceCapabilities();

  List<MediaEntity> _page(
    MediaItemType type,
    int start,
    int limit,
    SortField? by,
    bool favourites,
    PlayedFilter played,
  ) {
    calls.add(
      '${type.name} $start+$limit ${by?.name}'
      '${favourites ? ' favourites' : ''}'
      '${played == PlayedFilter.any ? '' : ' ${played.name}'}',
    );
    if (away) throw const SocketException('errno = 111');
    // At random: from the far end, which no page read so far has.
    final from = by == SortField.random ? total - limit : start;
    return [
      for (var i = from < 0 ? 0 : from; i < from + limit && i < total; i++)
        MediaEntity(
          id: '${type.name}$i',
          name: '${type.name} $i',
          type: type,
          isFavorite: favourites,
        ),
    ];
  }

  @override
  Future<List<MediaEntity>> getAlbums({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) async =>
      _page(MediaItemType.album, startIndex, limit, sortBy, isFavorite, played);

  @override
  Future<List<MediaEntity>> getSongs({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) async =>
      _page(MediaItemType.song, startIndex, limit, sortBy, isFavorite, played);

  @override
  Future<List<MediaEntity>> getAlbumTracks(String albumId) async {
    albumTracks.add(albumId);
    await gate?.future;
    if (away) throw const SocketException('errno = 111');
    return [MediaEntity(id: 't-$albumId', name: 'T', type: MediaItemType.song)];
  }

  @override
  Future<int> getAlbumsCount() async => total;

  @override
  Future<int> getSongsCount() async => total;
}

class _Player extends RecordingPlayer {
  _Player() : super([]);

  final played = <List<String>>[];
  final shuffled = <List<String>>[];

  @override
  Future<void> playAlbum(
    List<MediaEntity> tracks, {
    int? initialIndex,
    bool own = false,
    QueueSource? from,
    int? ask,
  }) async => played.add([for (final t in tracks) t.id]);

  @override
  Future<void> shufflePlay(
    List<MediaEntity> tracks, {
    bool own = false,
    QueueSource? from,
    bool unordered = false,
    int? ask,
  }) async => shuffled.add([for (final t in tracks) t.id]);
}

class _Downloads extends FakeDownloads {
  _Downloads(this.saved)
    : super(
        here: {
          for (final s in saved)
            for (final t in s.tracks) t.id,
        },
      );

  final List<AlbumSnapshot> saved;

  @override
  Future<List<AlbumSnapshot>> getAllAlbumSnapshots() async => saved;

  @override
  Future<AlbumSnapshot?> getAlbumSnapshot(String albumId) async =>
      saved.where((s) => s.album.id == albumId).firstOrNull;
}

void main() {
  late AppLocalizations l10n;
  late _Service service;
  late _Player player;
  setUpAll(() async {
    await loadRealFonts();
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });
  setUp(() {
    service = _Service();
    player = _Player();
  });

  Future<LibraryRig> open(
    WidgetTester tester,
    String tab, {
    String? filter,
    FakeDownloads? downloads,
  }) => pumpLibrary(
    tester,
    LibraryScreen(
      link: LibraryLink(tab: tab, filter: filter),
    ),
    service: service,
    player: player,
    downloads: downloads,
  );

  testWidgets('Shuffle on the favourite albums asks for random favourites', (
    tester,
  ) async {
    await open(tester, 'albums', filter: 'favorites');
    await tester.tap(find.text(l10n.commonShuffle));
    await settle(tester);
    expect(service.calls.last, 'album 0+25 random favourites');
    expect(player.shuffled.single, hasLength(25));
  });

  testWidgets('Play on the unplayed songs goes on past what was scrolled', (
    tester,
  ) async {
    await open(tester, 'songs', filter: 'unplayed');
    await tester.tap(find.text(l10n.play));
    await settle(tester);
    expect(service.calls.last, 'song 0+500 name unplayed');
    expect(player.played.single, hasLength(500));
    expect(player.played.single.first, 'song0');
  });

  testWidgets('a filtered list that is all here is played as it is', (
    tester,
  ) async {
    service.total = 12;
    await open(tester, 'songs', filter: 'unplayed');
    final before = service.calls.length;
    await tester.tap(find.text(l10n.commonShuffle));
    await settle(tester);
    expect(service.calls, hasLength(before));
    expect(player.shuffled.single, hasLength(12));
  });

  testWidgets('Shuffle on the albums takes any of them, Play the first', (
    tester,
  ) async {
    await open(tester, 'albums', filter: 'unplayed');
    await tester.tap(find.text(l10n.commonShuffle));
    await settle(tester);
    expect(service.calls.last, 'album 0+25 random unplayed');
    expect(service.albumTracks, hasLength(25));
    expect(service.albumTracks, isNot(contains('album0')));
    expect(player.shuffled.single, hasLength(25));

    service.albumTracks.clear();
    await tester.tap(find.text(l10n.play));
    await settle(tester);
    expect(service.albumTracks.first, 'album0');
    expect(player.played.single, hasLength(25));
  });

  testWidgets('the button waits, and the last one pressed is the one heard', (
    tester,
  ) async {
    await open(tester, 'albums');
    service.gate = Completer();
    await tester.tap(find.text(l10n.play));
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      find.bySemanticsLabel('${l10n.play}, ${l10n.commonLoading}'),
      findsOneWidget,
    );
    await tester.tap(find.text(l10n.commonShuffle));
    await tester.pump(const Duration(milliseconds: 100));
    service.gate!.complete();
    await settle(tester);
    expect(player.played, isEmpty);
    expect(player.shuffled, hasLength(1));
    expect(find.bySemanticsLabel(RegExp(l10n.commonLoading)), findsNothing);
  });

  for (final tab in ['songs', 'albums']) {
    testWidgets('with no network, Play on the $tab says so and tries again', (
      tester,
    ) async {
      await open(tester, tab);
      service.away = true;
      await tester.tap(find.text(l10n.play));
      await settle(tester);
      expect(find.text(l10n.menuPlayFailed('other')), findsOneWidget);
      expect(find.textContaining(l10n.noConnection), findsOneWidget);
      expect(find.textContaining('errno'), findsNothing);
      expect(player.played, isEmpty);

      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      await tester.tap(find.text(l10n.commonCopyDetails));
      await tester.pump();
      expect(copied, contains('errno = 111'));

      service.away = false;
      await tester.tap(find.text(l10n.commonTryAgain));
      await settle(tester);
      expect(player.played, hasLength(1));
    });
  }

  group('downloaded', () {
    const album = MediaEntity(
      id: 'al1',
      name: 'Mare',
      type: MediaItemType.album,
    );
    const list = MediaEntity(
      id: 'pl1',
      name: 'Sera',
      type: MediaItemType.playlist,
    );
    const song = MediaEntity(id: 's1', name: 'One', type: MediaItemType.song);
    _Downloads downloads() => _Downloads([
      const AlbumSnapshot(album: album, tracks: [song]),
      const AlbumSnapshot(album: list, tracks: [song]),
      const AlbumSnapshot(
        album: MediaEntity(
          id: '${DownloadService.mixSnapshotPrefix}new',
          name: 'New for you',
          type: MediaItemType.album,
        ),
        tracks: [song],
      ),
    ]);

    testWidgets('an album opens as it was saved; a playlist or a mix is '
        'not one', (tester) async {
      service.away = true;
      final rig = await open(
        tester,
        'albums',
        filter: 'downloaded',
        downloads: downloads(),
      );
      expect(find.text('Mare'), findsOneWidget);
      expect(find.text('Sera'), findsNothing);
      expect(find.text('New for you'), findsNothing);
      await tester.tap(find.byType(CoverCard));
      await tester.pump();
      expect((rig.opened.single as DownloadedAlbumPage).albumId, 'al1');
    });

    testWidgets('they play with the server away', (tester) async {
      service.away = true;
      await open(
        tester,
        'albums',
        filter: 'downloaded',
        downloads: downloads(),
      );
      await tester.tap(find.text(l10n.play));
      await settle(tester);
      expect(player.played, [
        ['s1'],
      ]);
      expect(service.albumTracks, isEmpty);
    });
  });
}
