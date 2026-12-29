// A system that cannot tell its kind of network must not stop playback.
import 'package:connectivity_plus_platform_interface/connectivity_plus_platform_interface.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _Kind extends ConnectivityPlatform {
  _Kind(this.answer);

  final List<ConnectivityResult>? answer;

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async =>
      answer ?? (throw StateError('no system bus'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final (answer, mobile) in [
    (null, false),
    ([ConnectivityResult.wifi], false),
    ([ConnectivityResult.mobile], true),
  ]) {
    test('$answer: mobile $mobile', () async {
      ConnectivityPlatform.instance = _Kind(answer);
      expect(await isOnMobileData(), mobile);
    });
  }
}
