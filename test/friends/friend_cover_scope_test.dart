import 'dart:convert';

import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/widgets/people/friend_picture.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'friend_fakes.dart';

void main() {
  testWidgets("a cover's colour lands when its reading ends between frames", (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final bytes = base64Decode(_rust);
    final friends = FakeFriends(const FriendsState())
      ..coversOnDisk['cover'] = bytes;
    late FlumaelTokens t;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          friendsControllerProvider.overrideWith(() => friends),
        ],
        child: MaterialApp(
          home: FriendCoverScope(
            coverKey: 'cover',
            child: Builder(
              builder: (context) {
                t = FlumaelTokens.of(context);
                return const SizedBox();
              },
            ),
          ),
        ),
      ),
    );
    final grey = t.ground;
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(FriendCoverColors.now('cover'), isNotNull);
    expect(t.ground, isNot(grey));
  });

  for (final brightness in Brightness.values) {
    testWidgets('a card without a cover to follow is a quiet one '
        '(${brightness.name})', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      late FlumaelTokens t;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            friendsControllerProvider.overrideWith(
              () => FakeFriends(const FriendsState()),
            ),
          ],
          child: MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: FriendCoverScope(
              coverKey: null,
              child: Builder(
                builder: (context) {
                  t = FlumaelTokens.of(context);
                  return const SizedBox();
                },
              ),
            ),
          ),
        ),
      );
      // Never the greys' own accent, a near white on the dark page and a near
      // black on the light one.
      final page = brightness == Brightness.dark
          ? FlumaelTokens.dark
          : FlumaelTokens.light;
      expect(t.ground, page.surfaceContainer);
      expect(t.ink, page.onSurface);
    });
  }
}

/// Eight by eight, all of one rust.
const _rust =
    'iVBORw0KGgoAAAANSUhEUgAAAAgAAAAICAIAAABLbSncAAAAEUlEQVR4nGM44KCAFTEMLQkASmxIAVhuqSoAAAAASUVORK5CYII=';
