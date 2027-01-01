// The music that stops by itself: after a while, going down first, or at the
// end of the track; and the choices of the player's ⋯.
import 'dart:async';

import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/models/track_repeat_mode.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/providers/playback_settings_provider.dart';
import 'package:flumael/player/providers/sleep_timer_provider.dart';
import 'package:flumael/player/widgets/player/player_track.dart';
import 'package:flumael/player/widgets/player/playing_choices.dart';
import 'package:flumael/shared/widgets/app_menu/menu_items.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/real_fonts.dart';
import 'player_harness.dart';

/// Writes down the volume, and pauses as the engine does.
class _Player extends FakePlayer {
  _Player(super.initial, {this.own = true});

  final bool own;
  final volumes = <double>[];

  @override
  void setVolume(double volume) => volumes.add(volume);
  @override
  Future<bool> pauseHere() async {
    calls.add('pause here');
    publish(paused);
    return own;
  }
}

class _Engine implements PlaybackService {
  _Engine(PlayableTrack track) : current = ValueStream(track);

  final ticks = StreamController<Duration>.broadcast();
  final intent = StreamController<bool>.broadcast();

  @override
  final ValueStream<PlayableTrack?> current;
  @override
  final queue = ValueStream<List<PlayableTrack>>(const []);
  @override
  Duration position = Duration.zero;
  @override
  Stream<Duration> get positionStream => ticks.stream;
  @override
  Stream<bool> get playWhenReadyStream => intent.stream;
  @override
  Stream<void> get seekCompletedStream => const Stream.empty();
  @override
  Future<void> updateSettings(Map<String, dynamic> extras) async {}

  void at(Duration now) {
    position = now;
    ticks.add(now);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  setUpAll(loadRealFonts);

  late _Player player;
  late _Engine engine;

  Future<SleepTimerController> start(
    WidgetTester tester, {
    PlaybackSnapshot snapshot = playing,
    bool own = true,
    Widget child = const Column(children: [PlayingMenu(), UnderNames()]),
  }) async {
    player = _Player(snapshot, own: own);
    engine = _Engine(track('1'));
    final h = await pumpPlayer(
      tester,
      child,
      current: track('1'),
      snapshot: snapshot,
      player: player,
      playback: engine,
    );
    h.container.listen(playerControllerProvider, (_, _) {});
    await tester.pump();
    final timer = h.container.read(sleepTimerProvider.notifier);
    timer.now = tester.binding.clock.now;
    return timer;
  }

  SleepTimer? now(WidgetTester tester) => ProviderScope.containerOf(
    tester.element(find.byType(UnderNames)),
  ).read(sleepTimerProvider);

  testWidgets('it counts the minutes, goes down, pauses, and gives the volume '
      'back', (tester) async {
    final timer = await start(tester);
    timer.after(15);
    await tester.pump();
    expect(find.text('Stops in 15 minutes'), findsOneWidget);
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('Stops in 14 minutes'), findsOneWidget);
    for (var i = 0; i < 13; i++) {
      await tester.pump(const Duration(minutes: 1));
    }
    expect(find.text('Stops in a minute'), findsOneWidget);
    expect(player.volumes, isEmpty);
    await tester.pump(const Duration(minutes: 1));
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(player.calls, isEmpty);
    expect(player.volumes.last, closeTo(0.25, 0.001));
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(player.calls, ['pause here']);
    expect(player.volumes.last, 0);
    for (var i = 1; i < player.volumes.length; i++) {
      expect(player.volumes[i], lessThan(player.volumes[i - 1]));
    }
    await tester.pump(const Duration(milliseconds: 300));
    expect(player.volumes.last, 0.5);
    expect(now(tester), isNull);
    await unmount(tester);
  });

  testWidgets('paused by hand while it goes down, the volume is back at once', (
    tester,
  ) async {
    final timer = await start(tester);
    timer.after(15);
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(minutes: 1));
    }
    await tester.pump(const Duration(milliseconds: 200));
    player.publish(paused);
    await tester.pump(const Duration(milliseconds: 200));
    expect(player.calls, isEmpty);
    expect(player.volumes.last, 0.5);
    expect(now(tester), isNull);
    await unmount(tester);
  });

  testWidgets('with nothing playing there is nothing to stop', (tester) async {
    final timer = await start(tester, snapshot: paused);
    timer.after(15);
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(minutes: 1));
    }
    expect(player.calls, isEmpty);
    expect(player.volumes, isEmpty);
    expect(now(tester), isNull);
    await unmount(tester);
  });

  testWidgets('it goes by the clock, which goes on while the device sleeps', (
    tester,
  ) async {
    Future<void> hears(PlaybackSnapshot snapshot) async {
      player.publish(snapshot);
      engine.intent.add(snapshot.playWhenReady);
      await tester.pump();
    }

    final timer = await start(tester);
    var asleep = Duration.zero;
    timer
      ..now = (() => tester.binding.clock.now().add(asleep))
      ..after(60);
    await tester.pump(const Duration(minutes: 10));
    await hears(paused);
    asleep = const Duration(minutes: 20);
    await hears(playing);
    await tester.pump(const Duration(minutes: 1));
    expect(now(tester)?.minutes, 29);
    // And past its end: the music of the morning is not stopped.
    await hears(paused);
    asleep = const Duration(hours: 8);
    await hears(playing);
    expect(now(tester), isNull);
    await tester.pump(const Duration(hours: 1));
    expect(player.calls, isEmpty);
    expect(player.volumes, isEmpty);
    await unmount(tester);
  });

  Future<void> toTheEnd(WidgetTester tester) async {
    engine.at(const Duration(seconds: 100));
    await tester.pump();
    engine.at(const Duration(milliseconds: 199000));
    await tester.pump();
    engine.position = const Duration(milliseconds: 199920);
    await tester.pump(const Duration(milliseconds: 921));
    await tester.pump();
  }

  testWidgets('at the end of the track it pauses, and waits on the next', (
    tester,
  ) async {
    for (final (snapshot, own, calls) in [
      (playing.copyWith(hasNext: true), true, ['pause here', 'next']),
      (playing, true, ['pause here', 'seek 0']),
      (
        playing.copyWith(repeatMode: TrackRepeatMode.one),
        true,
        ['pause here', 'seek 0'],
      ),
      (playing.copyWith(hasNext: true), false, ['pause here']),
    ]) {
      final timer = await start(tester, snapshot: snapshot, own: own);
      timer.atEndOfTrack();
      await tester.pump();
      expect(find.text('Stops at the end of the song'), findsOneWidget);
      await toTheEnd(tester);
      expect(player.calls, calls);
      expect(player.volumes, isEmpty);
      expect(now(tester), isNull);
      await unmount(tester);
    }
  });

  testWidgets('taken back from the end, it waits for the end again', (
    tester,
  ) async {
    final timer = await start(tester);
    timer.atEndOfTrack();
    engine.at(const Duration(seconds: 199));
    await tester.pump();
    engine.at(const Duration(seconds: 20));
    await tester.pump(const Duration(seconds: 2));
    expect(player.calls, isEmpty);
    expect(now(tester)?.atEnd, isTrue);
    await toTheEnd(tester);
    expect(player.calls, ['pause here', 'seek 0']);
    await unmount(tester);
  });

  Future<List<AppMenuItem>> open(WidgetTester tester, String row) async {
    await tester.tap(find.byTooltip('More options for Song 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(row));
    await tester.pumpAndSettle();
    return tester.widgetList<AppMenuItem>(find.byType(AppMenuItem)).toList();
  }

  testWidgets('it is chosen in the menu, which says the choice and takes it '
      'back', (tester) async {
    await start(tester);
    await open(tester, 'Stop the music');
    expect(find.text("Don't stop it"), findsNothing);
    await tester.tap(find.text('In 30 minutes'));
    await tester.pumpAndSettle();
    expect(now(tester)?.of, 30);
    final rows = await open(tester, 'Stop the music');
    expect(rows.where((r) => r.selected).map((r) => r.label), [
      'In 30 minutes',
    ]);
    await tester.tap(find.text("Don't stop it"));
    await tester.pumpAndSettle();
    expect(now(tester), isNull);
    expect(tester.getSize(find.byType(UnderNames)).height, 0);
    // The line opens the same choices.
    ProviderScope.containerOf(
      tester.element(find.byType(UnderNames)),
    ).read(sleepTimerProvider.notifier).after(45);
    await tester.pump();
    await tester.tap(find.text('Stops in 45 minutes'));
    await tester.pumpAndSettle();
    expect(find.text('In an hour'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('how one is listening and the speed are chosen there too', (
    tester,
  ) async {
    await start(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(UnderNames)),
    );
    PlaybackSettings settings() =>
        container.read(playbackSettingsControllerProvider);
    await open(tester, 'How you are listening');
    expect(find.text('All the settings'), findsOneWidget);
    await tester.tap(find.text('At night'));
    await tester.pumpAndSettle();
    expect(settings().situation, ListeningSituation.night);

    // One set by hand has its own row.
    await container
        .read(playbackSettingsControllerProvider.notifier)
        .setPlaybackRate(0.6);
    await tester.pump();
    expect(find.text('Speed 0.6×'), findsOneWidget);
    final rows = await open(tester, 'Speed');
    expect(rows.where((r) => r.label.endsWith('×')).map((r) => r.label), [
      '0.6×',
      '0.75×',
      '1×',
      '1.25×',
      '1.5×',
      '2×',
    ]);
    expect(rows.where((r) => r.selected).map((r) => r.label), ['0.6×']);
    await tester.tap(find.text('1×'));
    await tester.pumpAndSettle();
    expect(settings().playbackRate, 1);
    expect(tester.getSize(find.byType(UnderNames)).height, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await unmount(tester);
  });
}
