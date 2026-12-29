// The addresses of a server on its page, and what is said when it no longer
// accepts the session.

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/music_service_controller/address_refused.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller_state.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/server_ping_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/settings/pages/servers/server_detail_page.dart';
import 'package:flumael/views/settings/pages/storage/providers/storage_picker_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'server_fakes.dart';

const _server = MusicServer(
  id: 'casa',
  name: 'Casa',
  url: 'http://10.0.0.7:8096',
  type: 'jellyfin',
  username: 'ann',
);

class _Servers extends FakeServers {
  _Servers(this._problem) : super(const [_server]);

  final AddressProblem? Function() _problem;

  void _set(List<String> addresses) => state = AsyncData(
    MusicServiceControllerState(
      servers: [
        _server.copyWith(url: addresses.first, otherUrls: addresses.sublist(1)),
      ],
    ),
  );

  List<String> get _now => state.value!.servers.single.addresses;

  @override
  Future<void> addAddress(String id, String url) async {
    if (_problem() case final problem?) throw AddressRefused(problem);
    _set([..._now, url]);
  }

  @override
  Future<void> removeAddress(String id, String address) async =>
      _set([..._now]..remove(address));
}

Widget _app(Widget home) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: AppTheme.light,
  home: home,
);

void main() {
  for (final width in [390.0, 1100.0]) {
    testWidgets('a second address is added and taken away, $width wide', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      AddressProblem? problem = AddressProblem.otherServer;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            musicServiceControllerProvider.overrideWith(
              () => _Servers(() => problem),
            ),
            serverPingProvider.overrideWith((ref, _) async => true),
            offlineSizesByServerProvider.overrideWith((ref) async => const []),
            imageSizesByServerProvider.overrideWith((ref) async => const []),
          ],
          child: _app(const ServerDetailPage(serverId: 'casa')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, _server.url), findsOneWidget);

      Future<void> press(String label, {bool last = false}) async {
        final button = find.text(label);
        await tester.ensureVisible(last ? button.last : button.first);
        await tester.tap(last ? button.last : button.first);
        await tester.pumpAndSettle();
      }

      await press('Add');
      await tester.enterText(
        find.byType(EditableText).last,
        'https://music.example.com',
      );
      await press('Add', last: true);
      expect(
        find.text(
          "“Casa” doesn't answer at this address. Check it and try "
          'again.',
        ),
        findsOneWidget,
      );
      problem = null;
      await press('Add', last: true);

      // Both are listed, and the field gives way to them.
      expect(find.text('music.example.com'), findsOneWidget);
      expect(find.widgetWithText(TextField, _server.url), findsNothing);

      final remove = find.descendant(
        of: find.ancestor(
          of: find.text('music.example.com'),
          matching: find.byWidgetPredicate(
            (w) => '${w.runtimeType}' == 'SettingRow',
          ),
        ),
        matching: find.text('Remove'),
      );
      await tester.ensureVisible(remove);
      await tester.tap(remove);
      await tester.pumpAndSettle();
      expect(find.text('music.example.com'), findsNothing);
      expect(find.widgetWithText(TextField, _server.url), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a session that ended is said, with the way to the servers', (
    tester,
  ) async {
    String? went;
    await tester.pumpWidget(
      _app(
        PageOpener(
          open: (_) {},
          go: (location) => went = location,
          child: Scaffold(
            body: PageMessage(
              icon: AppIcons.error,
              title: 'Not loaded',
              error: const JellyfinException(
                'HTTP 401',
                type: JellyfinErrorType.auth,
                statusCode: 401,
              ),
              onAction: () {},
            ),
          ),
        ),
      ),
    );
    expect(find.text('Your session has ended'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
    await tester.tap(find.text('Go to servers'));
    expect(went, '/settings/server');
  });
}
