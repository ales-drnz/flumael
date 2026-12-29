import 'dart:io';

import 'package:bonsoir/bonsoir.dart';

/// Where a service found on the network says it is, or null before it is
/// resolved. bonsoir 7 reports the resolved addresses (IP first) and the mDNS
/// hostname separately; an address saves the lookup of [reachableHost].
String? announcedHost(BonsoirService service) =>
    service.hostAddress ?? service.hostname;

/// [host] as an address, when it is a `.local` name: Avahi and NSD report one,
/// and resolving it later goes through the system resolver, which may not do
/// mDNS.
Future<String> reachableHost(String host) async {
  if (!host.endsWith('.local') && !host.endsWith('.local.')) return host;
  try {
    final found = await InternetAddress.lookup(
      host.endsWith('.') ? host.substring(0, host.length - 1) : host,
    );
    if (found.isNotEmpty) return found.first.address;
  } catch (_) {
    // Keep the name; the HTTP client may still resolve it.
  }
  return host;
}
