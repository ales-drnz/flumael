// The album page's empty and failed states: a failure is said as a failure,
// with a Retry that reads the album again.
import 'dart:io';

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/pins/pin_store.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/shared/providers/library_data_providers.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/views/library/pages/album_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/memory_database.dart';
import '../helpers/real_fonts.dart';
import 'library_harness.dart';

const _album = MediaEntity(
  id: 'al1',
  name: 'Glass',
  type: MediaItemType.album,
  artist: 'Neon Harbour',
);

Future<LibraryRig> _pump(
  WidgetTester tester,
  Future<List<MediaEntity>> Function() tracks, {
  Size size = const Size(900, 1000),
}) => pumpLibrary(
  tester,
  const AlbumPage(id: 'al1', album: _album),
  size: size,
  overrides: [
    itemEntityProvider.overrideWith((ref, id) async => _album),
    albumTracksProvider.overrideWith((ref, id) => tracks()),
  ],
);

void main() {
  late AppLocalizations l10n;
  setUpAll(() async {
    await loadRealFonts();
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });

  testWidgets('a failed album says it failed, not that it is empty, and '
      'Retry reads it again', (tester) async {
    var down = true;
    await _pump(
      tester,
      () async => down
          ? throw Exception('raw words')
          : const [
              MediaEntity(id: 't1', name: 'Undertow', type: MediaItemType.song),
            ],
    );
    expect(find.text(l10n.commonAnErrorOccurred), findsOneWidget);
    expect(find.textContaining('raw words'), findsNothing);
    expect(find.text(l10n.libraryNoTracksFound), findsNothing);

    down = false;
    await tester.tap(find.text(l10n.commonTryAgain));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Undertow'), findsOneWidget);
    expect(find.byType(PageMessage), findsNothing);
  });

  testWidgets('a pinned album the server no longer has says so, and is '
      'unpinned there', (tester) async {
    for (final (pinned, away) in [
      (true, false),
      (false, false),
      (true, true),
    ]) {
      final db = memoryDatabase();
      await PinStore(db, 's').edit((_) => [if (pinned) _album]);
      await pumpLibrary(
        tester,
        const AlbumPage(id: 'al1', album: _album),
        own: ('s', db),
        overrides: [
          itemEntityProvider.overrideWith(
            (ref, id) async => away ? throw const SocketException('x') : null,
          ),
          albumTracksProvider.overrideWith(
            (ref, id) async =>
                away ? throw const SocketException('x') : const [],
          ),
        ],
      );
      final gone = find.text(l10n.pinnedGoneAlbum);
      if (!pinned || away) {
        expect(gone, findsNothing);
        continue;
      }
      expect(gone, findsOneWidget);
      await tester.tap(find.text(l10n.unpinItem));
      await settle(tester);
      expect(gone, findsNothing);
      expect(await PinStore(db, 's').load(), isEmpty);
    }
  });

  testWidgets('a server out of reach is said as no connection', (tester) async {
    await _pump(tester, () async => throw const SocketException('x'));
    expect(find.text(l10n.noConnection), findsOneWidget);
    // Nothing is downloaded: there is nowhere to send to.
    expect(find.text(l10n.offlineDownloads), findsNothing);
  });

  testWidgets('under a page\'s header the message is low: no icon, and its '
      'button over the dock', (tester) async {
    for (final (room, low) in [(230.0, true), (600.0, false)]) {
      await pumpLibrary(
        tester,
        MediaQuery(
          data: const MediaQueryData(padding: EdgeInsets.only(bottom: 88)),
          child: CustomScrollView(
            slivers: [
              const SliverToBoxAdapter(child: SizedBox(height: 300)),
              SliverPageMessage(
                child: PageMessage(
                  icon: AppIcons.queue_music,
                  title: 'Nothing yet',
                  message: 'Add songs to this playlist from the Library.',
                  actionLabel: 'Add songs',
                  onAction: () {},
                ),
              ),
            ],
          ),
        ),
        size: Size(390, 300 + 88 + room),
      );
      expect(
        find.byIcon(AppIcons.queue_music),
        low ? findsNothing : findsOneWidget,
      );
      expect(
        tester.getRect(find.text('Add songs')).bottom,
        lessThan(300 + room),
      );
      expect(find.text('Add songs').hitTestable(), findsOneWidget);
    }
  });

  testWidgets('without a network it says so, and leads to the downloads', (
    tester,
  ) async {
    for (final offline in [true, false]) {
      final gone = <String>[];
      await pumpLibrary(
        tester,
        Builder(
          builder: (context) => PageOpener(
            open: (_) {},
            go: gone.add,
            child: PageMessage(
              icon: AppIcons.cloud_off,
              title: 'x',
              error: const SocketException('x'),
              onAction: () => gone.add('again'),
            ),
          ),
        ),
        downloads: FakeDownloads(here: {'t1'}),
        overrides: [
          deviceOfflineProvider.overrideWith((_) => Stream.value(offline)),
        ],
      );
      expect(
        find.text(offline ? l10n.offlineTitle : l10n.noConnection),
        findsOneWidget,
      );
      await tester.tap(find.text(l10n.offlineDownloads));
      await tester.tap(find.text(l10n.commonTryAgain));
      expect(gone, ['/downloads', 'again']);
    }
  });

  testWidgets('an empty album is not a failure', (tester) async {
    await _pump(tester, () async => const []);
    expect(find.text(l10n.libraryNoTracksFound), findsOneWidget);
    expect(find.text(l10n.commonAnErrorOccurred), findsNothing);
  });

  for (final size in [
    const Size(390, 360),
    const Size(900, 680),
    const Size(900, 360),
  ]) {
    testWidgets('at $size the message makes the page longer, not cut', (
      tester,
    ) async {
      await _pump(tester, () async => throw Exception('down'), size: size);
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(l10n.commonTryAgain).hitTestable(), findsOneWidget);
    });
  }
}
