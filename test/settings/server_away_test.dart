// A server that did not answer offers to be asked again instead of a "Use"
// that cannot be pressed, and what goes wrong with one is told in words.

import 'dart:async';
import 'dart:io';

import 'package:dart_plex/dart_plex.dart';
import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/server_ping_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/settings/pages/servers/server_errors.dart';
import 'package:flumael/views/settings/pages/servers/widgets/server_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'server_fakes.dart';

const _server = MusicServer(
  id: 'nas',
  name: 'NAS',
  url: 'http://nas.lan:8096',
  type: 'jellyfin',
);

/// Never done connecting.
class _Slow extends FakeServers {
  _Slow(super.saved);

  @override
  Future<void> connectToServer(MusicServer server) {
    used.add(server.id);
    return Completer<void>().future;
  }
}

void main() {
  testWidgets('switching says so, and is not asked twice', (tester) async {
    final controller = _Slow(const [_server]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          musicServiceControllerProvider.overrideWith(() => controller),
          serverPingProvider.overrideWith((ref, _) async => true),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: const Scaffold(body: ServerRow(server: _server)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Connecting…'), findsOneWidget);

    await tester.tap(find.text('Use'));
    await tester.pump();
    expect(controller.used, ['nas']);
  });

  testWidgets('away it says "Try again", which asks again', (tester) async {
    var up = false;
    var asked = 0;
    final controller = FakeServers(const [_server]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          musicServiceControllerProvider.overrideWith(() => controller),
          serverPingProvider.overrideWith((ref, _) async {
            asked++;
            return up;
          }),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: const Scaffold(body: ServerRow(server: _server)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Use'), findsNothing);

    up = true;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(asked, 2);
    expect(find.text('Try again'), findsNothing);

    await tester.tap(find.text('Use'));
    await tester.pumpAndSettle();
    expect(controller.used, ['nas']);
  });

  test('errors are told in words', () async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    String text(Object e, [String type = 'plex']) =>
        serverErrorText(l10n, e, StackTrace.empty, type: type, context: 'test');

    expect(
      text(const SocketException('refused')),
      l10n.settingsServersSmbUnreachable,
    );
    expect(
      text(const PlexException('x', type: PlexErrorType.auth)),
      l10n.settingsServersSmbAuthFailed,
    );
    expect(text(Exception('raw')), l10n.settingsServersConnectFailed);
    expect(text(Exception('raw'), 'local'), l10n.settingsServersFolderFailed);
  });
}
