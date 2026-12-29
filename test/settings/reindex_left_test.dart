// "Update the library" of a server that is not in use connects to it first, and
// goes on when its page is left meanwhile.

import 'dart:async';

import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller_state.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/views/settings/pages/servers/server_actions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'server_fakes.dart';

const _share = MusicServer(
  id: 'nas',
  name: 'NAS',
  url: 'nas/music',
  type: 'samba',
);

class _Indexed extends NullMusicService implements IndexedLibrary {
  final runs = <bool>[];

  @override
  Future<void> startIndexing({
    bool force = false,
    bool override = false,
  }) async => runs.add(override);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Servers extends FakeServers {
  _Servers(this._library, this._connected) : super(const [_share]);

  final _Indexed _library;
  final Completer<void> _connected;

  @override
  MusicService? get service => _library;

  @override
  Future<void> connectToServer(MusicServer server) async {
    await _connected.future;
    state = AsyncData(
      MusicServiceControllerState(servers: saved, currentServer: server),
    );
  }
}

void main() {
  for (final rebuild in [false, true]) {
    testWidgets('left while it connects, rebuild: $rebuild', (tester) async {
      final library = _Indexed();
      final connected = Completer<void>();
      final shown = ValueNotifier(true);
      addTearDown(shown.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            musicServiceControllerProvider.overrideWith(
              () => _Servers(library, connected),
            ),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: ValueListenableBuilder(
              valueListenable: shown,
              builder: (context, on, _) => !on
                  ? const SizedBox()
                  : Consumer(
                      builder: (context, ref, _) => TextButton(
                        onPressed: () => unawaited(
                          reindexServer(context, ref, _share, rebuild: rebuild),
                        ),
                        child: const Text('go'),
                      ),
                    ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('go'));
      await tester.pump();
      expect(library.runs, isEmpty);

      shown.value = false;
      await tester.pumpAndSettle();
      expect(find.text('go'), findsNothing);
      connected.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(library.runs, [rebuild]);
    });
  }
}
