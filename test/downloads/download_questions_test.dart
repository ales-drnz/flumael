import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/library/widgets/download_questions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Downloads extends DownloadService {
  @override
  DownloadState build() => DownloadState(
    progress: const {},
    askMobile: (name: null, bytes: 200 * 1024 * 1024),
    leftOut: const {'p': 12},
  );

  void more() => state = state.copyWith(
    askMobile: () => (name: null, bytes: 300 * 1024 * 1024),
  );
}

Future<BuildContext> _pump(WidgetTester tester) async {
  late BuildContext page;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [downloadServiceProvider.overrideWith(_Downloads.new)],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: Builder(
          builder: (context) {
            page = context;
            return const Column(
              children: [
                LeftOutLine('p', style: TextStyle()),
                LeftOutLine('whole', style: TextStyle()),
              ],
            );
          },
        ),
      ),
    ),
  );
  await tester.pump();
  return page;
}

void main() {
  testWidgets('mobile data is asked for with the size as it grows', (
    tester,
  ) async {
    final page = await _pump(tester);
    final answer = showAskMobile(page);
    await tester.pumpAndSettle();
    expect(find.text('It is about 200.0 MB.'), findsOneWidget);
    final downloads = ProviderScope.containerOf(
      page,
    ).read(downloadServiceProvider.notifier);
    (downloads as _Downloads).more();
    await tester.pump();
    expect(find.text('It is about 300.0 MB.'), findsOneWidget);
    await tester.tap(find.text('Wait for Wi-Fi'));
    await tester.pumpAndSettle();
    expect(await answer, isFalse);
  });

  testWidgets('what has no room says what it needs, and leads to Downloads', (
    tester,
  ) async {
    final page = await _pump(tester);
    final answer = showNoRoom(page, (
      name: 'Mix',
      neededBytes: 6 << 30,
      freeBytes: 3 << 30,
    ));
    await tester.pumpAndSettle();
    expect(find.text('“Mix” does not fit'), findsOneWidget);
    expect(find.textContaining('6.00 GB'), findsOneWidget);
    await tester.tap(find.text('Go to Downloads'));
    await tester.pumpAndSettle();
    expect(await answer, isTrue);
  });

  testWidgets('a playlist says how many songs had no room', (tester) async {
    await _pump(tester);
    expect(
      find.text('12 songs not downloaded, there is no space'),
      findsOneWidget,
    );
  });
}
