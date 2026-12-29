import 'package:device_info_plus/device_info_plus.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';

/// Fetches a sanitized device name for authentication purposes.
/// Used across platforms to generate a clean client device name.
Future<String> getSanitizedDeviceName() async {
  try {
    final deviceInfo = DeviceInfoPlugin();
    if (kIsWeb) {
      final webInfo = await deviceInfo.webBrowserInfo;
      return 'Web (${webInfo.browserName.name})';
    }

    String name = 'Flumael Client';
    if (defaultTargetPlatform == TargetPlatform.android) {
      final androidInfo = await deviceInfo.androidInfo;
      name = '${androidInfo.manufacturer} ${androidInfo.model}';
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      final iosInfo = await deviceInfo.iosInfo;
      name = iosInfo.name;
    } else if (defaultTargetPlatform == TargetPlatform.macOS) {
      final macInfo = await deviceInfo.macOsInfo;
      name = macInfo.computerName;
    } else if (defaultTargetPlatform == TargetPlatform.windows) {
      final winInfo = await deviceInfo.windowsInfo;
      name = winInfo.computerName;
    } else if (defaultTargetPlatform == TargetPlatform.linux) {
      final linuxInfo = await deviceInfo.linuxInfo;
      name = linuxInfo.name;
    }

    // Convert smart quotes to standard ASCII apostrophe
    name = name.replaceAll('’', "'").replaceAll('‘', "'");
    // Remove double quotes to avoid breaking the header format
    name = name.replaceAll('"', '');

    // Sanitize remaining name: keep ASCII printable characters only
    final sanitized = name.replaceAll(RegExp(r'[^\x20-\x7E]'), '').trim();
    return sanitized.isEmpty ? 'Flumael Client' : sanitized;
  } catch (e, s) {
    ErrorReporter.reportOnce(
      e,
      s,
      source: 'server',
      key: 'device-name',
      context: 'reading the device name for the client header',
    );
    return 'Flumael Client';
  }
}
