import 'dart:io';

/// Whether an address of a server, `https://host:port` or `host/share`, leads
/// to the network this device is on: what the system asks a permission for.
/// A name that says nothing by itself is looked up.
Future<bool> isOnLocalNetwork(String address) async {
  final host = _hostOf(address);
  if (host.isEmpty) return false;
  final known = _isLocalHost(host);
  if (known != null) return known;
  try {
    final found = await InternetAddress.lookup(
      host,
    ).timeout(const Duration(seconds: 3));
    return found.any(isLocalAddress);
  } catch (_) {
    // Not found or not in time: what is tried next says so.
    return false;
  }
}

String _hostOf(String address) {
  final text = address.trim();
  return Uri.tryParse(text.contains('://') ? text : 'smb://$text')?.host ?? '';
}

/// By the name alone; null where it has to be looked up.
bool? _isLocalHost(String host) {
  final literal = InternetAddress.tryParse(host);
  if (literal != null) return isLocalAddress(literal);
  final name = host.toLowerCase();
  if (name == 'localhost') return false;
  // Plex's own names begin with the address: 192-168-1-5.….plex.direct.
  if (name.endsWith('.plex.direct')) {
    final ip = InternetAddress.tryParse(
      name.split('.').first.replaceAll('-', '.'),
    );
    if (ip != null) return isLocalAddress(ip);
  }
  if (!name.contains('.')) return true;
  if (const [
    '.local',
    '.lan',
    '.home',
    '.home.arpa',
    '.internal',
  ].any(name.endsWith)) {
    return true;
  }
  return null;
}

/// The private ranges and the link's own. Not the one of Tailscale and of the
/// carriers (100.64.0.0/10): a virtual network is not the local one.
bool isLocalAddress(InternetAddress address) {
  if (address.isLoopback) return false;
  if (address.isLinkLocal) return true;
  final b = address.rawAddress;
  if (address.type == InternetAddressType.IPv6) return b[0] & 0xfe == 0xfc;
  return b[0] == 10 ||
      b[0] == 192 && b[1] == 168 ||
      b[0] == 172 && b[1] >= 16 && b[1] < 32;
}
