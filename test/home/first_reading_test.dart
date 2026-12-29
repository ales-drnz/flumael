// Home while the first library is read: the wall alone, that fills as far as
// the reading has gone, and then the covers on their way to Home's own.

import 'dart:convert';

import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller_state.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_bytes_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/wall/wall_view.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/home/first_reading.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../settings/server_fakes.dart';

final _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

const _folder = MusicServer(
  id: 'folder',
  name: 'Music',
  url: '/music',
  type: 'local',
);
const _other = MusicServer(
  id: 'other',
  name: 'Attic',
  url: 'http://plex.lan:32400',
  type: 'plex',
);

class _Library extends NullMusicService {
  int found = 0;
  int asked = 0;

  @override
  Future<List<MediaEntity>> getAlbums({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) async {
    asked++;
    return [
      for (var i = 0; i < found && i < limit; i++)
        MediaEntity(id: 'al$i', name: 'Album $i', type: MediaItemType.album),
    ];
  }

  @override
  Future<LibraryCounts> getCounts() async =>
      LibraryCounts(albums: found, artists: 1, songs: found * 10);
}

class _Servers extends FakeServers {
  _Servers(this.library) : super(const [_folder, _other]);

  final _Library library;

  @override
  Future<MusicServiceControllerState> build() async =>
      MusicServiceControllerState(servers: saved, currentServer: _folder);

  @override
  MusicService get service => library;

  void use(MusicServer server) => state = AsyncData(
    MusicServiceControllerState(servers: saved, currentServer: server),
  );
}

const _place = Rect.fromLTWH(500, 40, 200, 200);

class _Home extends StatelessWidget {
  const _Home();

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      const Text('Home'),
      Positioned.fromRect(
        rect: _place,
        child: const CommonImage(
          artwork: ArtworkRef(serverId: 'folder', itemId: 'al0'),
          placeholderIcon: AppIcons.album,
          width: 200,
          height: 200,
        ),
      ),
    ],
  );
}

void main() {
  late _Library library;
  late ProviderContainer container;

  LocalIndexingNotifier indexing() =>
      container.read(localIndexingProvider.notifier);

  Future<void> pump(WidgetTester tester, {bool reduce = false}) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    library = _Library();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    container = ProviderContainer.test(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        musicServiceControllerProvider.overrideWith(() => _Servers(library)),
        artworkBytesProvider.overrideWith((ref, _) async => _pixel),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
            child: child!,
          ),
          home: const FirstReading(home: _Home()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  /// Time goes in frames.
  Future<void> go(WidgetTester tester, int ms) async {
    for (var i = 0; i < ms; i += 50) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  int covers() => find
      .descendant(of: find.byType(WallView), matching: find.byType(CommonImage))
      .evaluate()
      .length;

  testWidgets('the wall is all there is, and fills as it is read', (t) async {
    await pump(t);
    expect(find.text('Home'), findsOneWidget);
    indexing().startIndexing('folder', first: true);
    await go(t, 100);
    expect(find.text('Home'), findsNothing);
    expect(find.text('Looking for files…'), findsOneWidget);
    expect(find.text('Stop'), findsOneWidget);
    expect(covers(), 0);

    library.found = 100;
    indexing().updateProgress(scanned: 200, total: 1000);
    await go(t, 4000);
    final some = covers();
    expect(some, greaterThan(0));
    expect(find.text('1,000 songs'), findsOneWidget);
    expect(find.text('100 albums, 1 artist'), findsOneWidget);
    indexing().updateProgress(scanned: 600, total: 1000);
    await go(t, 4000);
    expect(covers(), closeTo(some * 3, 3));

    indexing().finishIndexing('folder');
    await go(t, 5000);
    expect(find.byType(WallView), findsNothing);
    expect(find.text('Home').hitTestable(), findsOneWidget);
    // Nothing is looked at any more.
    final asked = library.asked;
    await go(t, 3000);
    expect(library.asked, asked);
  });

  testWidgets('a cover goes to where Home has it', (t) async {
    await pump(t);
    library.found = 12;
    indexing()
      ..startIndexing('folder', first: true)
      ..updateProgress(scanned: 500, total: 1000);
    await go(t, 3000);
    indexing().finishIndexing('folder');
    Rect? last;
    for (var i = 0; i < 120; i++) {
      await t.pump(const Duration(milliseconds: 25));
      final wall = find.byType(WallView);
      if (wall.evaluate().isEmpty) break;
      final cover = find.descendant(
        of: wall,
        matching: find.byWidgetPredicate(
          (w) =>
              w is CommonImage &&
              w.artwork == const ArtworkRef(serverId: 'folder', itemId: 'al0'),
        ),
      );
      if (cover.evaluate().isNotEmpty) last = t.getRect(cover);
    }
    expect(last, isNotNull);
    expect(last!.center.dx, closeTo(_place.center.dx, 1));
    expect(last.center.dy, closeTo(_place.center.dy, 1));
    expect(last.width, closeTo(_place.width, 1));
  });

  testWidgets('a reading that is not the first leaves Home there', (t) async {
    await pump(t);
    indexing()
      ..startIndexing('folder')
      ..updateProgress(scanned: 500, total: 1000);
    await go(t, 300);
    expect(find.byType(WallView), findsNothing);
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('stopped, or with another server, Home is back', (t) async {
    await pump(t);
    indexing().startIndexing('folder', first: true);
    await go(t, 300);
    indexing().cancelIndexing();
    await go(t, 3500);
    expect(find.byType(WallView), findsNothing);
    expect(find.text('Home').hitTestable(), findsOneWidget);

    indexing().startIndexing('folder', first: true);
    await go(t, 300);
    expect(find.byType(WallView), findsOneWidget);
    (container.read(musicServiceControllerProvider.notifier) as _Servers).use(
      _other,
    );
    await go(t, 100);
    expect(find.byType(WallView), findsNothing);
    expect(find.text('Home').hitTestable(), findsOneWidget);
  });

  testWidgets('without motion nothing travels', (t) async {
    await pump(t, reduce: true);
    library.found = 12;
    indexing()
      ..startIndexing('folder', first: true)
      ..updateProgress(scanned: 500, total: 1000);
    await go(t, 3000);
    indexing().finishIndexing('folder');
    for (var i = 0; i < 80; i++) {
      await t.pump(const Duration(milliseconds: 50));
      final wall = find.byType(WallView).evaluate().firstOrNull?.widget;
      expect((wall as WallView?)?.places ?? const {}, isEmpty);
    }
    expect(find.byType(WallView), findsNothing);
  });
}
