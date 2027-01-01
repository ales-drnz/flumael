// A tile whose server did not answer asks it again at a tap instead of
// listening from it, and what goes wrong with one is told in words.

import 'dart:async';
import 'dart:io';

import 'package:dart_plex/dart_plex.dart';
import 'package:dart_smb2/dart_smb2.dart';
import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/server_ping_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/settings/pages/servers/providers/sources_provider.dart';
import 'package:flumael/views/settings/pages/servers/server_errors.dart';
import 'package:flumael/views/settings/pages/servers/widgets/source_tiles.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

late SharedPreferences prefs;

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  testWidgets('switching says so, and is not asked twice', (tester) async {
    final controller = _Slow(const [_server]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          musicServiceControllerProvider.overrideWith(() => controller),
          serverPingProvider.overrideWith((ref, _) async => true),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: const Scaffold(
            body: SourceTiles(
              sources: [MusicSource(server: _server, inUse: false)],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('NAS'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Connecting…'), findsOneWidget);

    await tester.tap(find.text('NAS'));
    await tester.pump();
    expect(controller.used, ['nas']);
  });

  testWidgets('away a tap asks again', (tester) async {
    var up = false;
    var asked = 0;
    final controller = FakeServers(const [_server]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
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
          home: const Scaffold(
            body: SourceTiles(
              sources: [MusicSource(server: _server, inUse: false)],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Not answering'), findsOneWidget);

    up = true;
    await tester.tap(find.text('NAS'));
    await tester.pumpAndSettle();
    expect(asked, 2);
    expect(controller.used, isEmpty);
    expect(find.text('Not answering'), findsNothing);

    await tester.tap(find.text('NAS'));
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
    // Some of them answer a wrong name so; of a folder it is not the sign-in.
    const denied = Smb2Exception('no', type: Smb2ErrorType.accessDenied);
    expect(text(denied, 'samba'), l10n.settingsServersSmbAuthFailed);
    expect(text(denied, 'local'), l10n.settingsServersFolderFailed);
    expect(text(Exception('raw')), l10n.settingsServersConnectFailed);
    expect(text(Exception('raw'), 'local'), l10n.settingsServersFolderFailed);
  });
}
