/// What the folders a file is in say of it, from the library's own folder
/// down: `Artist/Album/CD 1`. What is over the library says nothing.
class FolderNames {
  const FolderNames._({
    this.artist,
    this.album,
    this.disc,
    required this.albumFolder,
  });

  factory FolderNames.of(List<String> folders) {
    var end = folders.length;
    int? disc;
    if (end > 0) {
      disc = _discOf(folders.last);
      if (disc != null) end--;
    }
    return FolderNames._(
      artist: end >= 2 ? folders[end - 2] : null,
      album: end >= 1 ? folders[end - 1] : null,
      disc: disc,
      albumFolder: folders.take(end).join('/'),
    );
  }

  final String? artist;
  final String? album;
  final int? disc;

  /// Where the whole album is, whatever disc the file is of.
  final String albumFolder;

  /// "CD1", "Disc 2", "disk_03 - Live".
  static final _disc = RegExp(
    r'^(?:cd|dvd|dis[ck]|disco|disque)[\s._-]*0*(\d{1,2})(?!\d|\w)',
    caseSensitive: false,
  );

  static int? _discOf(String folder) {
    final number = _disc.firstMatch(folder.trim())?.group(1);
    return number == null ? null : int.parse(number);
  }

  static bool isDisc(String folder) => _discOf(folder) != null;
}

/// Folders a system keeps for itself, on a disk or a share: bins, snapshots,
/// thumbnails. What starts with a dot is one too.
bool isSystemFolder(String name) {
  final small = name.toLowerCase();
  return small.startsWith('.') || _taken.contains(small);
}

const _taken = {
  r'$recycle.bin',
  'recycler',
  'recycled',
  'system volume information',
  'lost+found',
  '#recycle',
  '#snapshot',
  '@eadir',
  '@recycle',
  '@recently-snapshot',
  '@tmp',
  '__macosx',
};

/// Whether [path] is inside one of [folders], or is one.
bool isUnder(String path, Iterable<String> folders) => folders.any(
  (f) =>
      f.isEmpty ||
      path == f ||
      path.startsWith(f) &&
          (f.endsWith('/') ||
              f.endsWith(r'\') ||
              path[f.length] == '/' ||
              path[f.length] == r'\'),
);
