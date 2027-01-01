/// The project's pages on the web.
abstract final class ProjectLinks {
  static const String code = 'https://github.com/ales-drnz/flumael';
  static const String changelog = '$code/blob/main/CHANGELOG.md';
  static const String guide = '$code/blob/main/doc/guide.md';
  static const String issues = '$code/issues';

  /// The privacy policy, in the language of the app.
  static String privacy(String languageCode) => languageCode == 'it'
      ? '$code/blob/main/PRIVACY.it.md'
      : '$code/blob/main/PRIVACY.md';
}
