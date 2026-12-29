import 'package:freezed_annotation/freezed_annotation.dart';

part 'music_server.freezed.dart';
part 'music_server.g.dart';

@Freezed(toStringOverride: false)
abstract class MusicServer with _$MusicServer {
  /// Private constructor so the generated class *extends* this one, which is
  /// what makes the hand-written [toString] below actually inherited.
  const MusicServer._();

  const factory MusicServer({
    required String id,
    required String name,
    required String url,
    required String type, // 'jellyfin', 'plex', etc.
    String? username,
    // SECRETS. Present in memory for the whole session, but deliberately
    // excluded from JSON in both directions: the config blob this model is
    // serialized into is `shared_preferences.json`, a world-readable
    // plaintext file. They live in the platform keychain instead — see
    // `SecureCredentialStore`, and `ServerConfigStore.load` for
    // the hydration + one-time migration off plaintext fields.
    //
    // `includeFromJson: false` matters as much as `includeToJson: false`:
    // it is what stops a stale plaintext value in an un-migrated blob from
    // silently outranking the keychain.
    @JsonKey(includeToJson: false, includeFromJson: false) String? password,
    @JsonKey(includeToJson: false, includeFromJson: false) String? token,
    // Not a secret: an opaque account identifier, useless without the token.
    // Stays in the config blob so a keychain outage can't strand a session.
    String? userId,
    // ID of the music library the user picked on this server.
    //
    // For Plex this is the section key (e.g. "3" for the music library).
    // For Jellyfin this is the view ItemId (a GUID-ish string).
    //
    // When null the service falls back to auto-detecting the first
    // music-type library, which is right for single-library setups but
    // non-deterministic when the server has more than one.
    String? libraryId,
    // The same server from other networks, after [url]: the first that answers
    // is used (`ServerAddresses`). Plex and Jellyfin only.
    @Default(<String>[]) List<String> otherUrls,
    // What the server calls itself, learnt with its second address: an address
    // that answers with another name is not this server, and gets no token.
    String? identity,
  }) = _MusicServer;

  factory MusicServer.fromJson(Map<String, dynamic> json) =>
      _$MusicServerFromJson(json);

  /// Every address, in the order they were given.
  List<String> get addresses => [url, ...otherUrls];

  /// Redacted on purpose — a generated `toString` would interpolate every
  /// field, including [password] and [token]. That output reaches `debugPrint`
  /// and, more durably, Riverpod's DevTools labels: `serverPingProvider` is a
  /// family keyed on the whole `MusicServer`, so the credentials would be
  /// rendered into the provider's display name. Keeping the non-secret fields
  /// means those labels stay readable.
  ///
  /// `toStringOverride: false` on the annotation is what stops freezed from
  /// generating a competing implementation that would win over this one.
  @override
  String toString() =>
      'MusicServer(id: $id, name: $name, url: $url, type: $type, '
      'username: $username, userId: $userId, libraryId: $libraryId)';
}
