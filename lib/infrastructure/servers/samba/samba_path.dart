/// Where a Samba server's music lives: a share and a folder inside it.
class SambaPath {
  final String? share;
  final List<String> folders;

  const SambaPath({this.share, this.folders = const []});

  /// `share/sub/path` — the part of a Samba server's url after the host.
  String get joined => [?share, ...folders].join('/');

  /// Parses `host/share/sub/path` (the stored url) into host and path.
  static (String host, SambaPath path) parseUrl(String url) {
    var raw = url.trim().replaceFirst(RegExp(r'^smb2?://'), '');
    raw = raw.replaceFirst(RegExp(r'^/+'), '');
    final parts = raw.split('/').where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return ('', const SambaPath());
    return (
      parts.first,
      SambaPath(
        share: parts.length > 1 ? parts[1] : null,
        folders: parts.length > 2 ? parts.sublist(2) : const [],
      ),
    );
  }
}

/// The `smb2://` URL the player opens for [path] on [host]'s [share].
///
/// The player splits the URL on its delimiters and then percent-decodes the
/// user, the domain, the share and the path, so what a delimiter or a `%`
/// would change is escaped. A `;` in [username] separates a domain from the
/// user, and stays one.
///
/// Letters outside ASCII go as they are: libsmb2 refuses a URL of 1024 bytes
/// or more, and escaping them triples their length.
String sambaPlaybackUrl({
  required String host,
  required String share,
  required String path,
  required String username,
  required String password,
}) {
  final split = username.indexOf(';');
  final domain = split < 0
      ? ''
      : '${_escape(username.substring(0, split), _credential)};';
  final user = _escape(username.substring(split + 1), _credential);
  final secret = password.isEmpty ? '' : ':${Uri.encodeComponent(password)}';
  return 'smb2://$domain$user$secret@$host/'
      '${_escape(share, _location)}/${_escape(path, _location)}';
}

/// What ends or splits a user name, and the escape character itself.
final _credential = RegExp('[%@:;/?]');

/// What ends a share or a path, and the escape character itself.
final _location = RegExp('[%?]');

String _escape(String text, RegExp reserved) =>
    text.replaceAllMapped(reserved, (m) => Uri.encodeComponent(m[0]!));
