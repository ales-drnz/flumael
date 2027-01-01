import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The one keychain configuration the app uses: server credentials
/// (`SecureCredentialStore`) and the room/friends identity key.
///
/// **macOS uses the legacy (file-based) login keychain, not the data
/// protection keychain** — `flutter_secure_storage`'s default. The data
/// protection keychain needs the `keychain-access-groups` entitlement, which
/// needs a team signature and a provisioning profile. A build without them
/// (ad-hoc signed: every build from source, every CI build) reads back
/// "nothing stored" without an error and fails every write with -34018, so
/// the server token would never persist and each launch start signed out.
/// The legacy keychain works with any signature, sandboxed or not, which is
/// what a build from source needs; a Developer ID or App Store build keeps
/// a stable identity, so it is not asked for keychain access again after an
/// update. Don't flip this back without signing every build.
///
/// **iOS reads it with the phone locked**, once it was unlocked since it was
/// switched on: the car, the widget and a session renewed in the background
/// need the server's token then. The package's default is only while unlocked.
/// An item written under it is still found, and takes this level when it is
/// next written.
const FlutterSecureStorage appSecureStorage = FlutterSecureStorage(
  iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  mOptions: MacOsOptions(usesDataProtectionKeychain: false),
);
