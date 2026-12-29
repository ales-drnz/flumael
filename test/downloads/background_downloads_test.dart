// The downloads the user asked for go on with a phone's app out of sight: what
// the system is asked and told, when, and what its answers and its Stop do.
import 'package:flumael/infrastructure/downloads/background_downloads.dart';
import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/shared/providers/language_controller.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Network extends DeviceNetwork {
  bool mobile = false;

  @override
  Future<bool> onMobileData() async => mobile;
}

class _English extends LanguageController {
  @override
  Locale? build() => const Locale('en');
}

/// What the fake service below is asked for, and was told.
class _Told {
  Set<String> left = {};
  bool held = false;
  int stops = 0;
}

class _Downloads extends DownloadService {
  _Downloads(this._told);

  final _Told _told;

  @override
  DownloadState build() => DownloadState(progress: const {});

  void show({
    Set<String>? left,
    Set<String>? here,
    Map<String, double>? progress,
    DownloadWait? waiting,
  }) {
    _told.left = left ?? _told.left;
    state = state.copyWith(
      fullyDownloadedIds: here,
      progress: progress,
      waiting: () => waiting,
      lastChange: state.lastChange + 1,
    );
  }

  @override
  AskedDownloads askedDownloads() => (
    ids: _told.left,
    bytes: _told.left.length * 1000,
    mobile: false,
    name: 'Mare',
  );

  @override
  void heldBySystem({required bool held}) => _told.held = held;

  @override
  void stopAsked() {
    _told.stops++;
    show(left: {});
  }
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('flumael/background_downloads');

  late List<MethodCall> calls;
  late bool takes;
  late _Told told;
  late _Downloads downloads;
  late _Network network;
  late ProviderContainer container;

  List<String> names() => [for (final c in calls) c.method];
  Map<Object?, Object?> last() => calls.last.arguments as Map<Object?, Object?>;
  bool begun() => container.read(backgroundDownloadsProvider);

  Future<void> says(String method) =>
      binding.defaultBinaryMessenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(MethodCall(method)),
        (_) {},
      );

  void life(List<AppLifecycleState> states) {
    states.forEach(binding.handleAppLifecycleStateChanged);
  }

  const leaves = [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ];
  const comesBack = [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ];

  /// Inside the test's own clock.
  void open(WidgetTester tester) {
    calls = [];
    takes = true;
    told = _Told();
    network = _Network();
    BackgroundDownloads.debugSupported = true;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (c) async {
      calls.add(c);
      return c.method != 'begin' || takes;
    });
    life([AppLifecycleState.resumed]);
    container = ProviderContainer(
      overrides: [
        downloadServiceProvider.overrideWith(() => _Downloads(told)),
        deviceNetworkProvider.overrideWithValue(network),
        languageControllerProvider.overrideWith(_English.new),
      ],
    );
    downloads = container.read(downloadServiceProvider.notifier) as _Downloads;
    container.listen(backgroundDownloadsProvider, (_, _) {});
    addTearDown(() {
      container.dispose();
      binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
      BackgroundDownloads.debugSupported = null;
      life([AppLifecycleState.resumed]);
    });
  }

  Future<void> wait(WidgetTester tester, [int seconds = 3]) async {
    await tester.pump(Duration(seconds: seconds));
    await tester.pump();
  }

  testWidgets('a long one is handed over, told of and ended', (tester) async {
    open(tester);
    downloads.show(left: {'a', 'b', 'c', 'd'});
    await tester.pump(const Duration(seconds: 1));
    expect(calls, isEmpty, reason: 'it may end by itself');
    await wait(tester);
    expect(names(), ['begin']);
    expect(last(), containsPair('title', 'Downloading 1 of 4 songs'));
    expect(last(), containsPair('text', 'Mare'));
    expect(last(), containsPair('percent', 0));
    expect(last(), containsPair('bytes', 4000));
    expect(last(), containsPair('mobile', false));
    expect(begun(), isTrue);

    await says('started');
    expect(told.held, isTrue);

    downloads.show(left: {'b', 'c', 'd'}, here: {'a'}, progress: {'b': .5});
    await wait(tester);
    expect(names(), ['begin', 'update']);
    expect(last(), containsPair('title', 'Downloading 2 of 4 songs'));
    expect(last(), containsPair('percent', 37));

    // Nothing new to say.
    downloads.show(progress: {'b': .5});
    await wait(tester);
    expect(calls, hasLength(2));

    // More asked for meanwhile: they are counted together.
    downloads.show(left: {'d', 'e'}, here: {'a', 'b', 'c'}, progress: {});
    await wait(tester);
    expect(last(), containsPair('title', 'Downloading 4 of 5 songs'));

    downloads.show(left: {}, here: {'a', 'b', 'c', 'd', 'e'});
    await wait(tester);
    expect(names().last, 'end');
    expect(begun(), isFalse);
    expect(told.held, isFalse);
  });

  testWidgets('a short one is not, unless the app is left', (tester) async {
    open(tester);
    downloads.show(left: {'a'});
    await tester.pump(const Duration(seconds: 1));
    downloads.show(left: {}, here: {'a'});
    await wait(tester);
    expect(calls, isEmpty);

    downloads.show(left: {'b'});
    life(leaves);
    await tester.pump();
    expect(names(), ['begin']);
  });

  testWidgets('out of sight nothing is asked, only when back', (tester) async {
    open(tester);
    life(leaves);
    downloads.show(left: {'a'});
    await wait(tester);
    expect(calls, isEmpty);
    life(comesBack);
    await wait(tester);
    expect(names(), ['begin']);
  });

  testWidgets('a system that takes none is asked again on return', (
    tester,
  ) async {
    open(tester);
    takes = false;
    downloads.show(left: {'a'}, waiting: DownloadWait.network);
    await wait(tester);
    downloads.show(waiting: DownloadWait.network);
    await wait(tester);
    expect(names(), ['begin']);
    expect(begun(), isFalse);
    life(leaves);
    life(comesBack);
    await wait(tester);
    expect(names(), ['begin', 'begin']);
  });

  testWidgets('Stop stops them', (tester) async {
    open(tester);
    downloads.show(left: {'a', 'b'});
    await wait(tester);
    await says('started');
    await says('stop');
    await wait(tester);
    expect(told.stops, 1);
    expect(names(), ['begin', 'end']);
    expect(told.held, isFalse);
  });

  testWidgets('ended by the system, they wait for the app', (tester) async {
    open(tester);
    downloads.show(left: {'a', 'b'}, waiting: DownloadWait.network);
    await wait(tester);
    await says('started');
    life(leaves);
    await says('ended');
    await wait(tester);
    expect(told.stops, 0, reason: 'nothing is lost');
    expect(told.held, isFalse);
    expect(names().where((n) => n == 'begin'), hasLength(1));
    life(comesBack);
    await wait(tester);
    expect(names().where((n) => n == 'begin'), hasLength(2));
  });

  testWidgets('paused by the system, it is run again by itself', (
    tester,
  ) async {
    open(tester);
    downloads.show(left: {'a'});
    await wait(tester);
    await says('started');
    await says('paused');
    expect(told.held, isFalse);
    expect(begun(), isTrue);
    await says('started');
    expect(told.held, isTrue);
  });

  testWidgets('a server away does not hold the phone for ever', (tester) async {
    open(tester);
    downloads.show(left: {'a'});
    await wait(tester);
    await says('started');
    downloads.show(waiting: DownloadWait.network);
    await wait(tester);
    expect(last(), containsPair('text', 'Waiting for a connection'));
    await tester.pump(BackgroundDownloads.patience);
    await wait(tester);
    expect(names().last, 'end');
    expect(told.held, isFalse);
  });

  testWidgets('what has no room is not held, mobile data is said', (
    tester,
  ) async {
    open(tester);
    downloads.show(left: {'a'}, waiting: DownloadWait.room);
    await wait(tester);
    expect(calls, isEmpty);
    network.mobile = true;
    downloads.show();
    await wait(tester);
    expect(last(), containsPair('mobile', true));
  });
}
