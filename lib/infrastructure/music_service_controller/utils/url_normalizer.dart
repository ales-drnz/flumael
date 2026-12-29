/// The address of a server as it was typed, made whole: `http://` where no
/// scheme was given, no slash at the end, and the port the server type
/// listens on (32400 for Plex, 8096 for Jellyfin) where none was given.
///
/// `https://` without a port is left alone: it is a domain in front of the
/// server, answering on 443. A port that was typed is kept even when it is
/// the scheme's own ([Uri] drops those, so it is read from the text).
String normalizeServerUrl(String url, {String type = 'jellyfin'}) {
  final typed = url.trim();
  if (typed.isEmpty) return typed;

  final whole = RegExp(r'^https?://', caseSensitive: false).hasMatch(typed)
      ? typed
      : 'http://$typed';
  final uri = Uri.tryParse(whole);
  final portTyped = RegExp(
    r'^[a-z]+://[^/?#]*:\d+(?=[/?#]|$)',
    caseSensitive: false,
  ).hasMatch(whole);
  final address = uri == null || portTyped || uri.isScheme('https')
      ? whole
      : uri.replace(port: type == 'plex' ? 32400 : 8096).toString();
  return address.replaceAll(RegExp(r'/$'), '');
}
