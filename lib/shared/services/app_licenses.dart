import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The licences Flutter's [LicenseRegistry] does not find by itself.
///
/// libsmb2 (bundled by dart_smb2's build hook, LGPL-2.1-or-later), the
/// OpenSSL libcrypto linked into it (Apache 2.0), the icons (Apache 2.0)
/// and the font (SIL OFL
/// 1.1) ship with the app but are no Dart package, so the licences page
/// would not list them. libmpv and FFmpeg are added by
/// `MpvAudioKit.ensureInitialized`.
abstract final class AppLicenses {
  /// The texts, read from the bundle only when the page asks for them.
  @visibleForTesting
  static const entries = <(List<String>, List<String>)>[
    (
      ['libsmb2'],
      [
        'assets/licenses/libsmb2-COPYING.txt',
        'assets/licenses/libsmb2-LGPL-2.1.txt',
      ],
    ),
    (['OpenSSL'], ['assets/licenses/openssl-LICENSE.txt']),
    (['Material Symbols'], ['assets/licenses/material-symbols-LICENSE.txt']),
    (['Google Sans Flex'], ['assets/fonts/GoogleSansFlex-OFL.txt']),
  ];

  static bool _registered = false;

  /// Adds the entries once per isolate.
  static void register() {
    if (_registered) return;
    _registered = true;
    LicenseRegistry.addLicense(_licenses);
  }

  /// Discord's SDK and what is inside it: there only in a build that has it
  /// (tool/discord_sdk.sh).
  static const _discord = 'assets/licenses/DiscordSocialSDK.txt';

  static Stream<LicenseEntry> _licenses() async* {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    if (manifest.listAssets().contains(_discord)) {
      yield LicenseEntryWithLineBreaks(const [
        'Discord Social SDK',
      ], await rootBundle.loadString(_discord));
    }
    for (final (packages, assets) in entries) {
      for (final asset in assets) {
        yield LicenseEntryWithLineBreaks(
          packages,
          await rootBundle.loadString(asset),
        );
      }
    }
  }
}
