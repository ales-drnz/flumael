// The one sheet, measured:
//
// - The keyboard's inset is added: the bottom sheet is on the root navigator,
//   where no Scaffold resizes, so the field and Create would stay under the
//   keyboard. The same goes for a tablet's centred card.
// - The actions stay in view while the content scrolls, with large text too.
// - The title is the sheet's name for a screen reader.
// - A loading FlumaelButton with no icon keeps its width, and Cancel beside it
//   does not move.

import 'dart:async';

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/flumael/flumael_text_field.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<BuildContext> _host(
  WidgetTester tester,
  Size size, {
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late BuildContext ctx;
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) {
            ctx = context;
            return const SizedBox.expand();
          },
        ),
      ),
    ),
  );
  return ctx;
}

void main() {
  group('the keyboard does not cover the text input sheet', () {
    for (final (name, size, keyboard) in [
      ('phone', const Size(390, 844), 320.0),
      // Landscape: in portrait the centred card ends above a 420 pt
      // keyboard by itself, and the case proved nothing.
      ('tablet', const Size(1180, 820), 400.0),
    ]) {
      testWidgets(name, (tester) async {
        final ctx = await _host(tester, size);
        unawaited(
          showTextInputSheet(
            ctx,
            title: 'New preset',
            label: 'Name',
            confirmLabel: 'Create',
          ),
        );
        await tester.pumpAndSettle();
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpAndSettle();

        final top = size.height - keyboard;
        final field = tester.getRect(find.byType(FlumaelTextField));
        final create = tester.getRect(find.text('Create'));
        expect(field.bottom, lessThanOrEqualTo(top), reason: 'field $field');
        expect(create.bottom, lessThanOrEqualTo(top), reason: 'button $create');
        expect(field.top, greaterThanOrEqualTo(0));
      });
    }
  });

  group('the actions stay in view when the content is long', () {
    for (final (name, size) in [
      ('phone', const Size(390, 844)),
      ('desktop', const Size(900, 700)),
    ]) {
      testWidgets('$name at 2x text', (tester) async {
        final ctx = await _host(tester, size, textScale: 2);
        unawaited(
          showDestructiveConfirm(
            ctx,
            title: 'Remove Casa Plex?',
            message:
                'The server, its downloads and its covers go from this device. '
                'Your music on the server is not touched; you can add the '
                'server again later, but the downloads will have to be made '
                'again from the start, one album at a time.',
            consequences: const [
              ('Downloads', '4.2 GB'),
              ('Covers', '312 MB'),
              ('Listening history', '1,204 plays'),
              ('Saved credentials', '1'),
            ],
            footnote:
                'Playlists and favourites live on the server and are kept '
                'there.',
            confirmLabel: 'Remove',
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        for (final label in ['Remove', 'Cancel']) {
          final r = tester.getRect(find.text(label));
          expect(r.bottom, lessThanOrEqualTo(size.height), reason: label);
          expect(r.top, greaterThanOrEqualTo(0), reason: label);
        }
        // The content is what scrolls, above them.
        final remove = tester.getRect(find.text('Remove'));
        final footnote = tester.getRect(find.textContaining('Playlists and'));
        expect(footnote.top, greaterThan(remove.bottom));
      });
    }
  });

  for (final (name, size) in [
    ('phone', const Size(390, 844)),
    ('desktop', const Size(900, 700)),
  ]) {
    testWidgets('$name: the title names the sheet and is a heading', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final ctx = await _host(tester, size);
      unawaited(
        showConfirmSheet(
          ctx,
          title: 'Turn the equalizer on?',
          confirmLabel: 'Turn on',
        ),
      );
      await tester.pumpAndSettle();
      final node = tester.getSemantics(find.text('Turn the equalizer on?'));
      final flags = node.getSemanticsData().flagsCollection;
      expect(flags.namesRoute, isTrue);
      expect(flags.isHeader, isTrue);
      handle.dispose();
    });
  }

  group('a loading button keeps its width', () {
    for (final icon in [null, AppIcons.add]) {
      testWidgets(icon == null ? 'label only' : 'with an icon', (tester) async {
        Future<Rect> pump(bool loading) async {
          await tester.pumpWidget(
            MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FlumaelButton(
                        label: 'Cancel',
                        style: FlumaelButtonStyle.plain,
                        onTap: () {},
                      ),
                      FlumaelButton(
                        key: const ValueKey('confirm'),
                        icon: icon,
                        label: 'Create',
                        loading: loading,
                        onTap: () {},
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 400));
          return tester.getRect(find.byKey(const ValueKey('confirm')));
        }

        final idle = await pump(false);
        final cancelIdle = tester.getRect(find.text('Cancel'));
        final busy = await pump(true);
        final cancelBusy = tester.getRect(find.text('Cancel'));
        expect(busy.size, idle.size);
        expect(cancelBusy, cancelIdle);
      });
    }
  });
}
