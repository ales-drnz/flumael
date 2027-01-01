// What the dialog says goes, and what stays for another download.
import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller_state.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/dialogs/remove_download.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Servers extends MusicServiceController {
  @override
  MusicServiceControllerState build() => const MusicServiceControllerState();
}

DownloadRemoval _removal({
  required List<String> going,
  Set<String> staying = const {},
  List<String> others = const [],
}) => DownloadRemoval(
  serverId: 's',
  id: 'album',
  going: going,
  staying: staying,
  others: [
    for (final name in others)
      (id: name, name: name, isPlaylist: true, trackIds: staying),
  ],
);

void main() {
  Future<void> open(WidgetTester tester, DownloadRemoval removal) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [musicServiceControllerProvider.overrideWith(_Servers.new)],
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Consumer(
            builder: (context, ref, _) => Center(
              child: TextButton(
                onPressed: () => confirmRemoveDownload(
                  context,
                  ref,
                  name: 'Wobbly Zip',
                  count: removal.going.length,
                  removal: removal,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('with none held elsewhere there is nothing more to say', (
    tester,
  ) async {
    await open(tester, _removal(going: ['1', '2']));
    expect(find.textContaining('2 songs will be removed'), findsOneWidget);
    expect(find.textContaining('Also in'), findsNothing);
  });

  testWidgets('it says how many stay, and where', (tester) async {
    await open(
      tester,
      _removal(going: ['1'], staying: {'2', '3'}, others: ['Trip', 'Sea']),
    );
    expect(find.textContaining('1 song will be removed'), findsOneWidget);
    expect(find.text('2 songs stay here'), findsOneWidget);
    expect(find.text('Also in “Trip” and in 1 more download'), findsOneWidget);
  });

  testWidgets('with all of them held it says that the album goes', (
    tester,
  ) async {
    await open(
      tester,
      _removal(going: const [], staying: {'1', '2'}, others: ['Trip']),
    );
    expect(
      find.text('“Wobbly Zip” will leave your downloads.'),
      findsOneWidget,
    );
    expect(find.text('Also in “Trip”'), findsOneWidget);
  });

  testWidgets('here only for others, it says that they lose them', (
    tester,
  ) async {
    await open(tester, _removal(going: ['1', '2'], others: ['Trip']));
    expect(find.text('They go from your other downloads too'), findsOneWidget);
    expect(find.text('Also in “Trip”'), findsOneWidget);
  });
}
