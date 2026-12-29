// The frame of every Settings page:
//
// - `focus:` brings a section far down into view when the page opens (the
//   track Info links straight to Transcoding, or to one effect);
// - Tab goes through a section whole before the next one, in the order
//   given, on a phone and in a wide window;
// - Output lists the devices as they come and go;
// - the button that turns every effect off is there only while one is on.

import 'dart:async';
import 'dart:io';

import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller_state.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/providers/output_device_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/models/playback_prefs.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/settings/pages/playback/advanced_page.dart';
import 'package:flumael/views/settings/pages/playback/audio_effects_page.dart';
import 'package:flumael/views/settings/pages/playback/playback_page.dart';
import 'package:flumael/views/settings/pages/playback/widgets/effect_row.dart';
import 'package:flumael/views/settings/widgets/settings_page.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpv_audio_kit/mpv_audio_kit.dart' show Device;
import 'package:shared_preferences/shared_preferences.dart';

/// Only what the settings controller tells the engine; nothing plays.
class _Playback implements PlaybackService {
  @override
  Future<void> updateSettings(Map<String, dynamic> extras) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pump(
  WidgetTester tester,
  Widget page, {
  required Size size,
  List<Override> overrides = const [],
  Locale locale = const Locale('en'),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      // ignore: riverpod_lint/scoped_providers_should_specify_dependencies -- a test's root scope
      overrides: overrides,
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: page,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// The button the keyboard is on.
String _focusedLabel() =>
    FocusManager.instance.primaryFocus?.context
        ?.findAncestorWidgetOfExactType<FlumaelButton>()
        ?.label ??
    '?';

void main() {
  group('two columns', () {
    SettingsSection section(String name) => SettingsSection(
      title: name,
      rows: [
        SettingRow(
          title: 'Row',
          control: FlumaelButton(label: name, onTap: () {}),
        ),
      ],
    );
    Widget page({bool end = true}) => SettingsPage(
      title: 'Page',
      sections: [
        SettingsColumns(
          start: [section('A'), section('B')],
          end: [if (end) section('C')],
        ),
      ],
    );
    Rect title(WidgetTester tester, String name) => tester.getRect(
      find.descendant(
        of: find.byType(SectionHeader),
        matching: find.text(name),
      ),
    );

    testWidgets('stand side by side where the page is wide', (tester) async {
      await _pump(tester, page(), size: const Size(1400, 800));
      expect(title(tester, 'C').top, title(tester, 'A').top);
      expect(title(tester, 'C').left, greaterThan(700));
      final walk = <String>[];
      for (var i = 0; i < 3; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        walk.add(_focusedLabel());
      }
      expect(walk, ['A', 'B', 'C'], reason: 'a column whole, then the other');
    });

    testWidgets('follow one another where it is not', (tester) async {
      await _pump(tester, page(), size: const Size(800, 800));
      expect(title(tester, 'C').left, title(tester, 'A').left);
      expect(title(tester, 'C').top, greaterThan(title(tester, 'B').top));
    });

    testWidgets('one alone has all the room', (tester) async {
      await _pump(tester, page(end: false), size: const Size(1400, 800));
      expect(
        tester.getSize(find.byType(SettingRow).first).width,
        greaterThan(1200),
      );
    });
  });

  for (final size in const [Size(390, 844), Size(1280, 800)]) {
    group('at ${size.width.toInt()}', () {
      Widget page({GlobalKey? focus, int? target}) => SettingsPage(
        title: 'Page',
        focus: focus,
        sections: [
          for (var s = 0; s < 4; s++)
            SettingsSection(
              key: s == target ? focus : null,
              title: 'Section $s',
              rows: [
                SettingRow(
                  title: 'Row $s',
                  control: FlumaelButton(label: '$s first', onTap: () {}),
                ),
                const SizedBox(height: 500),
              ],
              buttons: [
                FlumaelButton(label: '$s second', onTap: () {}),
                FlumaelButton(label: '$s third', onTap: () {}),
              ],
            ),
        ],
      );

      testWidgets('focus: opens on the section asked for', (tester) async {
        await _pump(tester, page(), size: size);
        expect(
          tester.getTopLeft(find.text('Section 2')).dy,
          greaterThan(size.height),
          reason: 'under the fold by itself',
        );
        await tester.pumpWidget(const SizedBox());

        await _pump(tester, page(focus: GlobalKey(), target: 2), size: size);
        final title = tester.getRect(find.text('Section 2'));
        expect(title.top, inInclusiveRange(0, size.height * 0.1));
      });

      testWidgets('Tab goes through the sections whole, in order', (
        tester,
      ) async {
        await _pump(tester, page(), size: size);
        final walk = <String>[];
        for (var i = 0; i < 12; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pumpAndSettle();
          walk.add(_focusedLabel());
        }
        expect(walk, [
          for (var s = 0; s < 4; s++) ...['$s first', '$s second', '$s third'],
        ]);
      });
    });
  }

  group('Output', () {
    Future<SharedPreferences> open(
      WidgetTester tester,
      Map<String, Object> saved, {
      Locale locale = const Locale('en'),
      Stream<List<Device>>? devices,
    }) async {
      SharedPreferences.setMockInitialValues(saved);
      final prefs = await SharedPreferences.getInstance();
      await _pump(
        tester,
        const AdvancedPage(),
        size: const Size(390, 2400),
        locale: locale,
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          playbackServiceProvider.overrideWithValue(_Playback()),
          audioDevicesProvider.overrideWith(
            (ref) =>
                devices ??
                Stream.value(const [Device(name: 'auto', description: 'Auto')]),
          ),
        ],
      );
      return prefs;
    }

    testWidgets('the outputs there are, as they come and go', (tester) async {
      final devices = StreamController<List<Device>>();
      addTearDown(devices.close);
      const auto = Device(name: 'auto', description: 'Autoselect device');
      const usb = Device(name: 'usb', description: 'Desk speakers');
      devices.add(const [auto, usb]);
      await open(tester, {
        PlaybackPrefs.audioDevice: 'usb',
      }, devices: devices.stream);
      String chosen() => tester
          .widgetList<ChoiceRow>(find.byType(ChoiceRow))
          // The choices under it are rows too, in their own order.
          .firstWhere((r) => r.selected)
          .title;
      expect(chosen(), 'Desk speakers');
      devices.add(const [auto]);
      await tester.pumpAndSettle();
      expect(find.text('Desk speakers'), findsNothing);
      expect(chosen(), 'Auto');
    }, skip: Platform.isAndroid || Platform.isIOS);

    testWidgets('that cannot be read is the one chosen, in the reader\'s '
        'words', (tester) async {
      await open(tester, {}, devices: Stream.error(StateError('no list')));
      final row = tester.widget<ChoiceRow>(find.byType(ChoiceRow).first);
      expect(row.title, 'Auto');
      expect(row.onTap, isNotNull, reason: 'not greyed');
    }, skip: Platform.isAndroid || Platform.isIOS);

    testWidgets('its row says the device in use', (tester) async {
      SharedPreferences.setMockInitialValues({
        PlaybackPrefs.audioDevice: 'usb',
      });
      final prefs = await SharedPreferences.getInstance();
      final devices = StreamController<List<Device>>();
      addTearDown(devices.close);
      const auto = Device(name: 'auto', description: 'Autoselect device');
      await _pump(
        tester,
        const PlaybackPage(),
        size: const Size(900, 2400),
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          playbackServiceProvider.overrideWithValue(_Playback()),
          musicServiceControllerProvider.overrideWithBuild(
            (ref, _) => const MusicServiceControllerState(),
          ),
          audioDevicesProvider.overrideWith((ref) => devices.stream),
        ],
      );
      String? value() => tester
          .widgetList<SettingRow>(find.byType(SettingRow))
          .firstWhere((r) => r.title == 'Output')
          .value;
      devices.add(const [
        auto,
        Device(name: 'usb', description: 'Desk speakers'),
      ]);
      await tester.pumpAndSettle();
      expect(value(), 'Desk speakers');
      // Away, the system's has its place.
      devices.add(const [auto]);
      await tester.pumpAndSettle();
      expect(value(), 'Auto');
    }, skip: Platform.isAndroid || Platform.isIOS);

    testWidgets('sample rates use the locale\'s decimal separator', (
      tester,
    ) async {
      await open(tester, {}, locale: const Locale('it'));
      expect(find.text('44,1 kHz'), findsOneWidget);
      expect(find.text('48 kHz'), findsOneWidget);
    });
  });

  group('how one is listening', () {
    late SharedPreferences prefs;

    Future<void> open(
      WidgetTester tester, {
      double width = 1000,
      Map<String, Object> stored = const {},
    }) async {
      SharedPreferences.setMockInitialValues(stored);
      prefs = await SharedPreferences.getInstance();
      await _pump(
        tester,
        const AudioEffectsPage(),
        size: Size(width, 4000),
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          playbackServiceProvider.overrideWithValue(_Playback()),
        ],
      );
    }

    Future<void> press(WidgetTester tester, String words) async {
      await tester.tap(find.text(words));
      await tester.pumpAndSettle();
    }

    for (final width in const [390.0, 1000.0]) {
      testWidgets('each way brings its effects and keeps its own, $width', (
        tester,
      ) async {
        await open(tester, width: width);
        expect(find.byType(EffectRow), findsNothing);

        await press(tester, 'On headphones');
        expect(prefs.getBool(PlaybackPrefs.crossfeedEnabled), isTrue);
        expect(find.byType(EffectRow), findsNWidgets(2));
        await press(tester, 'Mono');
        await press(tester, 'Jazz');
        expect(prefs.getBool(PlaybackPrefs.eqEnabled), isTrue);

        await press(tester, 'At night');
        expect(prefs.getBool(PlaybackPrefs.drcEnabled), isTrue);
        for (final key in [
          PlaybackPrefs.crossfeedEnabled,
          PlaybackPrefs.monoEnabled,
          PlaybackPrefs.eqEnabled,
        ]) {
          expect(prefs.getBool(key), isFalse, reason: key);
        }

        await press(tester, 'On headphones');
        expect(find.byType(EffectRow), findsNWidgets(3));
        expect(prefs.getString(PlaybackPrefs.eqProfile), 'jazz');
        expect(prefs.getBool(PlaybackPrefs.eqEnabled), isTrue);
      });
    }

    testWidgets('reset gives back what it came with, and then goes', (
      tester,
    ) async {
      await open(tester);
      await press(tester, 'On headphones');
      expect(find.text('Reset'), findsNothing);
      await press(tester, 'Mono');
      await press(tester, 'Reset');
      expect(prefs.getBool(PlaybackPrefs.monoEnabled), isFalse);
      expect(prefs.getBool(PlaybackPrefs.crossfeedEnabled), isTrue);
      expect(find.text('Reset'), findsNothing);
    });

    testWidgets('"As recorded" says when something was added to it', (
      tester,
    ) async {
      await open(tester);
      expect(find.text('No effects'), findsOneWidget);
      await press(tester, 'Mono');
      expect(find.text('No effects'), findsNothing);
      await press(tester, 'At night');
      expect(find.text('With what you added'), findsOneWidget);
    });

    testWidgets('a sound set before there were ways keeps on', (tester) async {
      await open(tester, stored: {PlaybackPrefs.crossfeedEnabled: true});
      expect(prefs.getString(PlaybackPrefs.situation), 'headphones');
      expect(prefs.getBool(PlaybackPrefs.crossfeedEnabled), isTrue);
      expect(prefs.getString(PlaybackPrefs.replaygain), isNull);
    });
  });
}
