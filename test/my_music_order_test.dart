// The order given by hand to the wall of the Library: each server's, and there
// at the next launch.
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/views/my_music/my_music_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('kept for each server, and at the next launch', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    ProviderContainer launch(String? server) {
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ownServerIdProvider.overrideWithValue(server),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    final one = launch('one');
    one.read(wallOrderProvider.notifier).set(['b', 'a']);
    one
        .read(wallOrderProvider.notifier)
        .place('c', beside: 'b', there: ['b', 'a']);
    expect(launch('one').read(wallOrderProvider), ['b', 'c', 'a']);
    expect(launch('two').read(wallOrderProvider), isEmpty);

    final none = launch(null);
    none.read(wallOrderProvider.notifier).set(['x']);
    expect(launch(null).read(wallOrderProvider), isEmpty);
  });
}
