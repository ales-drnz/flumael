part of 'friends_controller.dart';

/// Requests kept waiting at most, and from any one address at most. A
/// key is free to mint, so without these one device on the network could
/// fill the Requests tab; an address is not (on a LAN).
const int friendMaxIncoming = 20;

const int friendMaxIncomingPerHost = 3;

/// Open links from devices that are not friends, at most.
const int friendMaxStrangerLinks = 16;

/// Messages on a link before it is a friend's, at most: a greeting, a request
/// and its answer are all there is to say.
const int friendMaxStrangerMessages = 16;

/// [incoming] with [req] in it — replacing an earlier request from the same
/// key — or null when the limits refuse it.
List<FriendRequest>? admitFriendRequest(
  List<FriendRequest> incoming,
  FriendRequest req,
) {
  final others = [
    for (final r in incoming)
      if (r.id != req.id) r,
  ];
  if (others.length >= friendMaxIncoming) return null;
  final host = req.address?.host;
  if (host != null &&
      others.where((r) => r.address?.host == host).length >=
          friendMaxIncomingPerHost) {
    return null;
  }
  return [...others, req];
}

/// The friend link of the device [id], reachable at [hosts] on [port]: as many
/// addresses as whoever opens it reads.
String friendLinkOf(List<String> hosts, int port, String id) => Uri(
  scheme: 'flumael',
  host: 'friend',
  queryParameters: {
    'h': hosts.take(RoomAddress.mostInLink).join(','),
    'p': '$port',
    'i': id,
  },
).toString();

/// The id of the device a friend link was made on, which whoever answers must
/// then be; null in an address and in a link that carries none.
String? friendLinkId(String text) {
  final t = text.trim();
  return t.startsWith('flumael://friend')
      ? RoomAddress.linkParts(t)['i']
      : null;
}

/// Reads a friend link (`flumael://friend?h=…&p=…&i=…`) or an address.
List<RoomAddress>? parseFriendAddress(String text) {
  final t = text.trim();
  if (t.startsWith('flumael://friend')) {
    final list = RoomAddress.ofLink(
      RoomAddress.linkParts(t),
      friendDefaultPort,
    );
    return list.isEmpty ? null : list;
  }
  final parsed = RoomAddress.parse(t);
  if (parsed == null) return null;
  // A bare address means the friends port, not the room's.
  return [
    for (final a in parsed.addresses)
      t.contains(':') && !t.startsWith('[') && ':'.allMatches(t).length == 1
          ? a
          : RoomAddress(a.host, friendDefaultPort),
  ];
}
