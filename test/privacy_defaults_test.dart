// What leaves the device starts off: nothing is on the network or shown to
// anyone before the user says so.

import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/shared/services/discord/discord_presence_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the friends node is off until it is turned on', () {
    expect(const FriendsSettings().enabled, isFalse);
  });

  test('a choice the user made is kept', () {
    final back = FriendsSettings.fromJson(
      const FriendsSettings(enabled: true, privateSession: true).toJson(),
    );
    expect(back.enabled, isTrue);
    expect(back.privateSession, isTrue);
  });

  test('Discord shows nothing by default', () {
    expect(DiscordPresenceService.enabledByDefault, isFalse);
  });
}
