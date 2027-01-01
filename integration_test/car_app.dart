// The real app with a folder of music, for the checks of a car's lists
// (ios/Runner/CarPlay*.swift):
//
//   flutter build ios --simulator --debug -t integration_test/car_app.dart \
//     --dart-define=CAR_MUSIC=/folder/of/music
//
// The first launch adds the folder as the library, and plays nothing. A later
// one, with a window or without, is the app as it is.
import 'dart:io';

import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/main.dart' as app;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

const _music = String.fromEnvironment('CAR_MUSIC');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final documents = await getApplicationDocumentsDirectory();
  final added = File(p.join(documents.path, 'car_app.txt'));
  app.main();
  if (_music.isEmpty || added.existsSync()) return;

  ProviderContainer? found;
  void look(Element element) {
    if (element.widget is UncontrolledProviderScope ||
        element.widget is ProviderScope) {
      element.visitChildren(
        (c) => found ??= ProviderScope.containerOf(c, listen: false),
      );
    }
    element.visitChildren(look);
  }

  while (found == null) {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    WidgetsBinding.instance.rootElement?.visitChildren(look);
  }
  await found!.read(musicServiceControllerProvider.future);
  await found!
      .read(musicServiceControllerProvider.notifier)
      .login(
        name: 'Home folder',
        url: _music,
        username: '',
        password: '',
        type: 'local',
      );
  added.writeAsStringSync('added');
}
