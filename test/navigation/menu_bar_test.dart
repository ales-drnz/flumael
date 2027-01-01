// The Mac's menu bar: what it is told, and what it asks back.

import 'package:flumael/navigation/menu_bar.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../player/player_harness.dart';

const _channel = MethodChannel('flumael/menu_bar');

void main() {
  testWidgets('its words follow what plays, and what it asks is done once', (
    tester,
  ) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    final said = <List<Object?>>[];
    messenger.setMockMethodCallHandler(_channel, (call) async {
      said.add(call.arguments as List<Object?>);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));

    Map<Object?, Object?> item(String id) {
      Iterable<Map<Object?, Object?>> all(List<Object?> of) sync* {
        for (final i in of.cast<Map<Object?, Object?>>()) {
          yield i;
          if (i['items'] case final List<Object?> inside) yield* all(inside);
        }
      }

      return all(said.last).firstWhere((i) => i['id'] == id);
    }

    Future<void> choose(String id) async {
      await messenger.handlePlatformMessage(
        _channel.name,
        _channel.codec.encodeMethodCall(MethodCall(id)),
        (_) {},
      );
      await tester.pump();
    }

    final field = TextEditingController(text: 'words');
    addTearDown(field.dispose);
    final h = await pumpPlayer(
      tester,
      MenuBarWords(child: TextField(controller: field)),
      current: track('1'),
      locale: const Locale('it'),
    );
    expect(item('settings')['title'], 'Impostazioni…');
    expect(item('playPause')['title'], 'Riproduci');
    // Nobody is there to do it yet.
    expect(item('settings')['enabled'], isFalse);

    final asked = <MenuCommand>[];
    h.container.read(menuCommandsProvider.notifier).take(asked.add);
    await tester.pump();
    await tester.pump();
    expect(item('settings')['enabled'], isTrue);
    await choose('settings');
    await choose('playPause');
    expect(h.player.calls, ['play']);

    // All of a field is the field's; with none, of the list.
    await choose('selectAll');
    await tester.tap(find.byType(TextField));
    await tester.pump();
    await choose('selectAll');
    expect(asked, [MenuCommand.settings, MenuCommand.selectAll]);
    expect(
      field.selection,
      const TextSelection(baseOffset: 0, extentOffset: 5),
    );
    await unmount(tester);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
}
