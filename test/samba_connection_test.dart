// The share's connections, opened on demand and closed when nobody uses
// them, and the URL the player opens a file of the share with.

import 'dart:async';

import 'package:flumael/infrastructure/servers/samba/on_demand_connection.dart';
import 'package:flumael/infrastructure/servers/samba/samba_path.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('OnDemandConnection', () {
    late int opened;
    late List<int> closed;
    Object? refuse;

    setUp(() {
      opened = 0;
      closed = [];
      refuse = null;
    });

    OnDemandConnection<int> connection() => OnDemandConnection<int>(
      connect: () async {
        if (refuse case final error?) throw error;
        return ++opened;
      },
      close: (c) async => closed.add(c),
    );

    test('a failed connection is tried again by the next use', () async {
      final c = connection();
      refuse = StateError('the share is away');
      await expectLater(c.use((n) async => n), throwsStateError);
      refuse = null;
      expect(await c.use((n) async => n), 1);
    });

    test('uses at once share one, and a failure reaches them all', () async {
      final c = connection();
      expect(
        await Future.wait([c.use((n) async => n), c.use((n) async => n)]),
        [1, 1],
      );
      final failing = connection();
      refuse = StateError('the share is away');
      for (final use in [
        failing.use((n) async => n),
        failing.use((n) async => n),
      ]) {
        await expectLater(use, throwsStateError);
      }
    });

    testWidgets('it closes after the idle time and opens again on demand', (
      tester,
    ) async {
      final c = connection();
      unawaited(c.use((n) async => n));
      await tester.pump(const Duration(minutes: 9));
      expect(closed, isEmpty);
      // A use starts the wait again.
      unawaited(c.use((n) async => n));
      await tester.pump(const Duration(minutes: 9));
      expect(closed, isEmpty);
      await tester.pump(const Duration(minutes: 1));
      expect(closed, [1]);

      int? second;
      unawaited(c.use((n) async => second = n));
      await tester.pump();
      expect(second, 2);
      await tester.pump(const Duration(minutes: 10));
      expect(closed, [1, 2]);
    });

    testWidgets('a use in progress keeps it open, however long', (
      tester,
    ) async {
      final c = connection();
      final reading = Completer<void>();
      unawaited(c.use((_) => reading.future));
      await tester.pump(const Duration(hours: 1));
      unawaited(c.closeIfUnused());
      await tester.pump();
      expect(closed, isEmpty);
      reading.complete();
      await tester.pump();
      unawaited(c.closeIfUnused());
      await tester.pump();
      expect(closed, [1]);
    });
  });

  group('the playback URL', () {
    String url({
      String user = 'alex',
      String password = '',
      String share = 'Music',
      String path = 'Artist/Song.mp3',
    }) => sambaPlaybackUrl(
      host: 'nas',
      share: share,
      path: path,
      username: user,
      password: password,
    );

    test('a plain one stays plain, letters outside ASCII included', () {
      expect(url(), 'smb2://alex@nas/Music/Artist/Song.mp3');
      expect(
        url(path: 'Björsk/Tóla #1; live & more.mp3'),
        'smb2://alex@nas/Music/Björsk/Tóla #1; live & more.mp3',
      );
    });

    test('what the player would decode or split at is escaped', () {
      expect(
        url(share: '50%41', path: 'a%41b/what?.mp3'),
        'smb2://alex@nas/50%2541/a%2541b/what%3F.mp3',
      );
      expect(
        url(user: 'me@home:x', password: 'p@ss:/%'),
        'smb2://me%40home%3Ax:p%40ss%3A%2F%25@nas/Music/Artist/Song.mp3',
      );
    });

    test('a domain stays a domain', () {
      expect(
        url(user: 'WORK;al@ex', password: 'p'),
        'smb2://WORK;al%40ex:p@nas/Music/Artist/Song.mp3',
      );
    });
  });
}
