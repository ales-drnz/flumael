import 'package:flumael/infrastructure/servers/shared/indexing/folder_names.dart';
import 'package:path/path.dart' as p;

/// The images a file's folders have for it: its album's and its artist's.
typedef TrackImages = ({String? folder, String? artistFolder});

/// The images each folder of a library offers, chosen as the walk lists them:
/// one for the album and one for the artist. The same folder always gives the
/// same ones, whatever order it is listed in.
class FolderImages {
  FolderImages() : _albums = {}, _artists = {};

  FolderImages.of({
    required Map<String, String> albums,
    required Map<String, String> artists,
  }) : _albums = albums,
       _artists = artists;

  static const _fronts = ['cover', 'folder', 'front', 'album'];
  static const _extensions = {'.jpg', '.jpeg', '.png'};

  /// What is in the box beside the front, or shows the artist.
  static final _notAFront = RegExp(
    '(?<![a-z])(?:back|rear|inlay|inside|inner|tray|dis[ck]|cd|dvd|label|'
    r'matrix|booklet|scan|page|artist|band|logo|fanart|banner)s?\d*(?![a-z])',
  );

  /// Folder → the path of its image.
  final Map<String, String> _albums;
  final Map<String, String> _artists;

  Map<String, String> get albums => _albums;
  Map<String, String> get artists => _artists;

  /// Offers the file [name] of [folder], at [path].
  void offer(String folder, String name, String path) {
    if (!_extensions.contains(p.extension(name).toLowerCase())) return;
    final stem = _stem(name);
    if (stem == 'artist') {
      final current = _artists[folder];
      if (current == null || _isBefore(name, p.basename(current))) {
        _artists[folder] = path;
      }
      return;
    }
    if (!_fronts.contains(stem) && _notAFront.hasMatch(stem)) return;
    final current = _albums[folder];
    if (current == null || _isBefore(name, p.basename(current))) {
      _albums[folder] = path;
    }
  }

  /// Whether the image at [path] says by its name that it is a front cover.
  /// Any other stands for the album only where nothing else does.
  static bool isFront(String path) => _fronts.contains(_stem(p.basename(path)));

  static String _stem(String name) =>
      p.basenameWithoutExtension(name).toLowerCase();

  static bool _isBefore(String a, String b) {
    final (rankA, rankB) = (_rank(a), _rank(b));
    if (rankA != rankB) return rankA < rankB;
    final order = a.toLowerCase().compareTo(b.toLowerCase());
    return order == 0 ? a.compareTo(b) < 0 : order < 0;
  }

  static int _rank(String name) {
    final at = _fronts.indexOf(_stem(name));
    return at < 0 ? _fronts.length : at;
  }

  /// The images of the files in [folder]. A disc's folder without one has its
  /// album's. [parentOf] goes one folder up; what is over the library was not
  /// walked, and has none.
  TrackImages forFolder(
    String folder, {
    required String Function(String folder) parentOf,
  }) {
    final own = _albums[folder];
    final album = FolderNames.isDisc(p.basename(folder))
        ? parentOf(folder)
        : folder;
    return (
      folder: own ?? _albums[album],
      artistFolder: _artists[parentOf(album)] ?? _artists[album],
    );
  }
}
