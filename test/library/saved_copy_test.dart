// An album's and a playlist's page with the server out of reach: the saved
// copy where there is one, and the lost connection said as such where there is
// not, through the app's own retries.
import 'dart:io';

import 'package:flumael/infrastructure/downloads/offline_songs_models.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/widgets/flumael/page_pull.dart';
import 'package:flumael/views/library/pages/album_page.dart';
import 'package:flumael/views/library/pages/downloaded_album_page.dart';
import 'package:flumael/views/library/pages/playlist_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/real_fonts.dart';
import 'library_harness.dart';

const _saved = MediaEntity(id: 's1', name: 'Saved', type: MediaItemType.song);

class _Service extends NullMusicService {
  Object? error;
  int asked = 0;

  Future<List<MediaEntity>> _tracks() async {
    asked++;
    if (error case final e?) throw e;
    return const [
      MediaEntity(id: 'f1', name: 'Fresh', type: MediaItemType.song),
    ];
  }

  @override
  Future<List<MediaEntity>> getAlbumTracks(String albumId) => _tracks();
  @override
  Future<List<MediaEntity>> getPlaylistTracks(String playlistId) => _tracks();
  @override
  Future<MediaEntity?> getItem(String itemId) async => null;
}

class _Downloads extends FakeDownloads {
  _Downloads(this.snapshot) : super(here: {'s1'});

  final AlbumSnapshot? snapshot;

  @override
  Future<AlbumSnapshot?> getAlbumSnapshot(String albumId) async => snapshot;
}

void main() {
  late AppLocalizations l10n;
  late _Service service;
  setUpAll(() async {
    await loadRealFonts();
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });
  setUp(() => service = _Service());

  for (final (name, type, page) in [
    ('album', MediaItemType.album, const AlbumPage(id: 'x') as Widget),
    ('playlist', MediaItemType.playlist, const PlaylistPage(id: 'x') as Widget),
  ]) {
    Future<void> open(WidgetTester tester, {required bool saved}) async {
      await pumpLibrary(
        tester,
        // The app's retries, not the harness's: a provider that waits to ask
        // again must not be disposed of meanwhile.
        page,
        retry: appRetryPolicy,
        service: service,
        downloads: _Downloads(
          saved
              ? AlbumSnapshot(
                  album: MediaEntity(id: 'x', name: 'Mare', type: type),
                  tracks: const [_saved],
                )
              : null,
        ),
      );
    }

    testWidgets('the $name with no copy says there is no connection', (
      tester,
    ) async {
      service.error = const SocketException('x');
      await open(tester, saved: false);
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(service.asked, 1 + maxNetworkRetries);
      expect(find.text(l10n.noConnection), findsOneWidget);
    });

    testWidgets('the $name with a copy shows it at once, and the server\'s '
        'when it is back', (tester) async {
      service.error = const SocketException('x');
      await open(tester, saved: true);
      expect(find.byType(DownloadedAlbumPage), findsOneWidget);
      expect(find.text('Saved'), findsOneWidget);
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(find.text('Saved'), findsOneWidget);

      service.error = null;
      PageRefresh.ask();
      await settle(tester);
      await settle(tester);
      expect(find.byType(DownloadedAlbumPage), findsNothing);
      expect(find.text('Fresh'), findsOneWidget);
    });

    testWidgets('the $name never hides a server that answers badly', (
      tester,
    ) async {
      service.error = Exception('broken');
      await open(tester, saved: true);
      expect(find.byType(DownloadedAlbumPage), findsNothing);
      expect(find.text(l10n.commonAnErrorOccurred), findsOneWidget);
    });

    testWidgets('the $name is read again from the keyboard', (tester) async {
      await open(tester, saved: false);
      expect(service.asked, 1);
      PageRefresh.ask();
      await settle(tester);
      expect(service.asked, 2);
    });
  }
}
