// What a library can do is read off `MusicService.capabilities` and the
// role interfaces — never off the service's type. These pin the value
// object, the sort menu built from it, the room protocol carrying a host's
// orders, and (by reading the sources) that no backend type check is left.

import 'dart:io';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/player/room/room_library_service.dart';
import 'package:flumael/views/library/providers/library_sort_provider.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ServiceCapabilities', () {
    const caps = ServiceCapabilities(
      sorts: {
        SortScope.albums: {SortField.name, SortField.year},
      },
    );

    test('an order a list cannot honour is answered by name', () {
      expect(caps.sortsBy(SortScope.albums, SortField.year), isTrue);
      expect(caps.sortsBy(SortScope.albums, SortField.playCount), isFalse);
      // The name always works, on any list.
      expect(caps.sortsBy(SortScope.genreTracks, SortField.name), isTrue);
    });

    test('unknown orders (an older room host): every one offered', () {
      const unknown = ServiceCapabilities();
      expect(unknown.sortsBy(SortScope.artists, SortField.random), isTrue);
    });

    test('the room protocol carries the orders both ways', () {
      final wire = ServiceCapabilities.sortsToWire(caps.sorts);
      expect(wire, {
        'albums': unorderedEquals(['SortName', 'ProductionYear']),
      });
      expect(ServiceCapabilities.sortsFromWire(wire), caps.sorts);
      // A scope or field this build does not know is dropped, not fatal.
      expect(
        ServiceCapabilities.sortsFromWire({
          'albums': ['SortName', 'Bogus'],
          'nope': ['SortName'],
        }),
        {
          SortScope.albums: {SortField.name},
        },
      );
    });

    test('old sort spellings still read (persisted, sent by old hosts)', () {
      for (final (wire, field) in [
        ('Name', SortField.name),
        ('SortName', SortField.name),
        ('ProductionYear', SortField.year),
        ('ProductionYear,SortName', SortField.year),
        ('DateCreated', SortField.dateAdded),
        ('PlayCount', SortField.playCount),
        ('DatePlayed', SortField.lastPlayed),
        ('Random', SortField.random),
      ]) {
        expect(SortField.fromWire(wire), field, reason: wire);
      }
      for (final f in SortField.values) {
        expect(SortField.fromWire(f.wire), f);
      }
    });

    test('a room host\'s caps answer carries its orders', () {
      final caps2 = RoomLibraryCaps.fromJson(
        const RoomLibraryCaps(
          version: 1,
          share: RoomLibraryShare(),
          sorts: {
            SortScope.songs: {SortField.name, SortField.playCount},
          },
        ).toJson(),
      );
      expect(caps2!.sorts, {
        SortScope.songs: {SortField.name, SortField.playCount},
      });
      // An older host sends none.
      expect(
        RoomLibraryCaps.fromJson(const {'v': 1, 'b': true})!.sorts,
        isNull,
      );
    });

    test('a room library is read-only and sorts as its host does', () {
      final room = RoomLibraryService(
        client: () => null,
        serverId: 'room-ns',
        hostName: () => 'Filip',
      );
      expect(room.capabilities.readOnly, isTrue);
      expect(room.capabilities.favourites, isFalse);
      expect(room.capabilities.downloads, isFalse);
      expect(room.capabilities.radio, isFalse);
      expect(room.capabilities.sorts, isNull);
      room.hostSorts = {
        SortScope.albums: {SortField.name},
      };
      expect(
        room.capabilities.sortsBy(SortScope.albums, SortField.playCount),
        isFalse,
      );
    });
  });

  group('the sort menu follows the library', () {
    const noPlays = ServiceCapabilities(
      sorts: {
        SortScope.albums: {SortField.name, SortField.year, SortField.random},
      },
    );

    test('it offers only what the list honours', () {
      expect(LibrarySortCategory.albums.sortOptionsFor(noPlays), [
        LibrarySortBy.name,
        LibrarySortBy.year,
        LibrarySortBy.random,
      ]);
      // The device sorts Downloads; no backend is asked.
      expect(
        LibrarySortCategory.other.sortOptionsFor(noPlays),
        LibrarySortCategory.other.sortOptions,
      );
    });

    test('a chosen order it cannot honour shows and sorts as the name', () {
      final settings = LibrarySortSettings(
        sortBy: LibrarySortBy.mostPlayed,
        sortOrder: LibrarySortOrder.descending,
        viewMode: LibraryViewMode.grid,
      );
      expect(
        settings.effectiveFor(LibrarySortCategory.albums, noPlays),
        LibrarySortBy.name,
      );
      expect(
        settings.fieldFor(
          LibrarySortCategory.albums,
          const ServiceCapabilities(),
        ),
        SortField.playCount,
      );
    });
  });

  test('no call site asks what backend a service is', () {
    // Backends are named only where they are built (the controller's
    // factory) and in their own files; everything else reads
    // `capabilities` or a role (`IndexedLibrary`, `ShareFileCopier`,
    // `TranscodeSessionOwner`).
    final typeCheck = RegExp(
      r'\bis!?\s+(DbMusicService|PlexMusicService|JellyfinMusicService|'
      r'RoomLibraryService|SambaMusicService|LocalMusicService)\b',
    );
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i].trimLeft();
        if (line.startsWith('//')) continue;
        if (typeCheck.hasMatch(line)) offenders.add('${f.path}:${i + 1}');
      }
    }
    expect(offenders, isEmpty);
  });
}
