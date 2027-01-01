import 'dart:io';

import 'package:bonsoir/bonsoir.dart';

/// Where a service found on the network says it is, or null before it is
/// resolved. bonsoir 7 reports the resolved addresses and the mDNS hostname
/// separately; an address saves the lookup of [reachableHost].
String? announcedHost(BonsoirService service) =>
    easiestAddress(service.hostAddresses) ?? service.hostname;

/// The one of [addresses] that the most ways of connecting understand. Apple's
/// devices give their link-local IPv6 address first, which means nothing
/// without the name of an interface of the device that uses it.
String? easiestAddress(Iterable<String> addresses) {
  int rank(InternetAddress? a) => switch (a) {
    null => 4,
    _ when a.isLoopback => 3,
    _ when a.isLinkLocal => 2,
    _ when a.type == InternetAddressType.IPv6 => 1,
    _ => 0,
  };
  String? best;
  var least = 5;
  for (final address in addresses) {
    final r = rank(InternetAddress.tryParse(address));
    if (r >= least) continue;
    least = r;
    best = address;
  }
  return best;
}

/// [host] as an address, when it is a `.local` name: Avahi and NSD report one,
/// and resolving it later goes through the system resolver, which may not do
/// mDNS.
Future<String> reachableHost(String host) async {
  if (!host.endsWith('.local') && !host.endsWith('.local.')) return host;
  try {
    final found = await InternetAddress.lookup(
      host.endsWith('.') ? host.substring(0, host.length - 1) : host,
    );
    return easiestAddress([for (final a in found) a.address]) ?? host;
  } catch (_) {
    // Keep the name; the HTTP client may still resolve it.
  }
  return host;
}
