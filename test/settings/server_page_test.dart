import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/settings/pages/servers/server_actions.dart';
import 'package:flumael/views/settings/pages/servers/widgets/add_source_tiles.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

MusicServer _at(String url, {String type = 'plex'}) =>
    MusicServer(id: 'a', name: 'NAS', url: url, type: type);

void main() {
  test('a plex.direct name is said as the address written in it', () {
    expect(
      serverLocation(_at('https://10-0-0-7.0123abcd.plex.direct:32400')),
      '10.0.0.7:32400',
    );
    expect(serverLocation(_at('https://plex.lan:32400')), 'plex.lan:32400');
    expect(
      serverLocation(_at('https://my-nas.plex.direct.lan')),
      'my-nas.plex.direct.lan',
    );
    expect(serverLocation(_at('nas/music', type: 'samba')), 'nas/music');
  });

  for (final (width, lines) in [(350.0, 2), (520.0, 2), (900.0, 1)]) {
    for (final scale in [1.0, 1.6]) {
      testWidgets('the sources in tiles, $width wide, text at $scale', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              theme: AppTheme.light,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: const Scaffold(
                body: SingleChildScrollView(child: AddSourceTiles()),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        final tops = {
          for (final name in ['Plex', 'Jellyfin'])
            tester.getTopLeft(find.text(name)).dy,
          tester.getTopLeft(find.text('Network folder')).dy,
        };
        if (scale == 1) expect(tops, hasLength(lines));
      });
    }
  }
}
