import 'dart:async';

import 'package:flumael/player/audio/providers/spectrum_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the spectrum is listened to only while the app can be seen', (
    tester,
  ) async {
    void turn(AppLifecycleState to) =>
        tester.binding.handleAppLifecycleStateChanged(to);
    addTearDown(() => turn(AppLifecycleState.resumed));
    turn(AppLifecycleState.resumed);

    final source = StreamController<int>.broadcast();
    addTearDown(source.close);
    final provider = StreamProvider.autoDispose<int>(
      (ref) => whileInSight(ref, source.stream),
    );
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final heard = <int?>[];
    final sub = container.listen(provider, (_, next) => heard.add(next.value));
    source.add(1);
    await tester.pump();
    expect(heard, [1]);

    turn(AppLifecycleState.inactive);
    expect(source.hasListener, isTrue, reason: 'still in sight');
    turn(AppLifecycleState.hidden);
    turn(AppLifecycleState.paused);
    expect(source.hasListener, isFalse);

    turn(AppLifecycleState.hidden);
    turn(AppLifecycleState.inactive);
    source.add(2);
    await tester.pump();
    expect(heard, [1, 2]);

    sub.close();
    await tester.pump(const Duration(milliseconds: 1));
    expect(source.hasListener, isFalse);
  });
}
