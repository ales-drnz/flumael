import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The device's network, for who waits for it.
class DeviceNetwork {
  const DeviceNetwork();

  Future<bool> onMobileData() => isOnMobileData();

  /// Whether the device has no network at all, as it changes. False where the
  /// system cannot say: a server may be out of reach for other reasons.
  Stream<bool> get offline async* {
    bool none(List<ConnectivityResult> now) =>
        now.isNotEmpty && now.every((c) => c == ConnectivityResult.none);
    try {
      yield none(await Connectivity().checkConnectivity());
      yield* Connectivity().onConnectivityChanged.map(none);
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'network',
        key: 'connectivity',
        context: 'asking whether there is a network',
      );
      yield false;
    }
  }

  /// An event each time the device gets a connection it did not have. Listen
  /// only while something waits: a system that cannot say (Linux without
  /// NetworkManager) answers with an error, or with nothing.
  Stream<void> get connections async* {
    // Some systems begin by saying what is there already.
    var last = await Connectivity().checkConnectivity();
    await for (final now in Connectivity().onConnectivityChanged) {
      final same = now.length == last.length && now.every(last.contains);
      last = now;
      if (same || now.every((c) => c == ConnectivityResult.none)) continue;
      yield null;
    }
  }
}

final deviceNetworkProvider = Provider<DeviceNetwork>(
  (_) => const DeviceNetwork(),
);

/// Whether the device has no network: watched where a failure is put in words.
final deviceOfflineProvider = StreamProvider.autoDispose<bool>(
  (ref) => ref.watch(deviceNetworkProvider).offline.distinct(),
);

/// Whether the device is on mobile data, which has its own quality. A system
/// that cannot say (Linux without NetworkManager) is not: a question about
/// the network never keeps music from starting.
Future<bool> isOnMobileData() async {
  try {
    final results = await Connectivity().checkConnectivity();
    return results.contains(ConnectivityResult.mobile);
  } catch (e, s) {
    ErrorReporter.reportOnce(
      e,
      s,
      source: 'network',
      key: 'connectivity',
      context: 'asking for the kind of connection',
    );
    return false;
  }
}
