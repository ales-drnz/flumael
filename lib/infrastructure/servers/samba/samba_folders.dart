import 'dart:async';

import 'package:dart_smb2/dart_smb2.dart';
import 'package:flumael/infrastructure/servers/samba/samba_path.dart';
import 'package:flumael/infrastructure/servers/shared/audio_extensions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

/// What a folder of a host holds: its folders by name, and how many songs.
typedef SambaContent = ({List<String> folders, int songs});

/// Reads the folders of a host, for one who chooses among them. [close] when
/// done.
abstract interface class SambaFolders {
  /// The shares of the host where [path] names none.
  Future<SambaContent> read(SambaPath path);
  Future<void> close();
}

typedef SambaFoldersOf =
    SambaFolders Function({
      required String host,
      required String user,
      required String password,
    });

final sambaFoldersProvider = Provider<SambaFoldersOf>((_) => _HostFolders.new);

class _HostFolders implements SambaFolders {
  _HostFolders({
    required this.host,
    required this.user,
    required this.password,
  });

  final String host;
  final String user;
  final String password;

  Smb2Pool? _pool;
  String? _share;
  bool _closed = false;

  /// One read at a time: another share takes the place of the connection.
  Future<void> _last = Future.value();

  @override
  Future<SambaContent> read(SambaPath path) {
    final read = _last.then((_) => _read(path));
    _last = read.then<void>((_) {}, onError: (_) {});
    return read;
  }

  Future<SambaContent> _read(SambaPath path) async {
    if (_closed) return (folders: const <String>[], songs: 0);
    final share = path.share;
    if (share == null) {
      final shares = await Smb2Pool.listSharesOn(
        host: host,
        user: user,
        password: password,
      );
      return (
        folders: _sorted([
          for (final s in shares)
            if (!s.isHidden && s.isDisk) s.name,
        ]),
        songs: 0,
      );
    }
    if (_share != share) {
      await _leave();
      _pool = await Smb2Pool.connect(
        host: host,
        share: share,
        user: user,
        password: password,
        workers: 1,
        timeout: const Duration(seconds: 15),
      );
      _share = share;
    }
    final found = await _pool!.listDirectory(path.folders.join('/'));
    final seen = found.where((f) => !f.name.startsWith('.'));
    return (
      folders: _sorted([
        for (final f in seen)
          if (f.isDirectory) f.name,
      ]),
      songs: seen
          .where(
            (f) =>
                !f.isDirectory &&
                audioExtensionsWithDot.contains(
                  p.extension(f.name).toLowerCase(),
                ),
          )
          .length,
    );
  }

  static List<String> _sorted(List<String> names) =>
      names..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

  Future<void> _leave() async {
    final pool = _pool;
    _pool = null;
    _share = null;
    try {
      await pool?.disconnect();
    } catch (_) {
      // Best effort: it only held what was being looked at.
    }
  }

  @override
  Future<void> close() {
    _closed = true;
    return _last.then((_) => _leave());
  }
}
