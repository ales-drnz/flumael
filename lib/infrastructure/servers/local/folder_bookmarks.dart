import 'dart:convert';
import 'dart:io';

import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Keeps the way into a folder across launches: iOS and the sandbox of macOS
/// open a folder the user picked only to who holds its bookmark.
///
/// A bookmark is saved when the folder is added and goes with the server, not
/// with a disconnect. On the other platforms nothing here does anything.
abstract final class FolderBookmarks {
  static const _channel = MethodChannel('com.flumael/bookmarks');
  static const _prefsPrefix = 'folder_bookmark_';

  /// Whether folders need a bookmark here.
  static bool get isNeeded =>
      debugIsNeeded ?? (Platform.isIOS || Platform.isMacOS);

  @visibleForTesting
  static bool? debugIsNeeded;

  /// The bookmark of the folder last picked, by its path, until it is saved
  /// under a server.
  static (String, Uint8List)? _picked;

  /// Asks for a folder, starting [from] one where the system can, and holds
  /// its bookmark for [saveBookmark]. Null when none was chosen.
  static Future<String?> pickFolder({String? from}) async {
    final answer = await _channel.invokeMapMethod<String, dynamic>(
      'pickFolder',
      from,
    );
    final path = answer?['path'] as String?;
    final bookmark = answer?['bookmark'] as Uint8List?;
    if (path != null && bookmark != null) _picked = (path, bookmark);
    return path;
  }

  /// Keeps the bookmark of [folderPath], just picked, for [serverId], in the
  /// place of the one it had, which is of another folder.
  static Future<void> saveBookmark(String serverId, String folderPath) async {
    if (!isNeeded) return;
    try {
      final bookmark = switch (_picked) {
        (final path, final bytes) when path == folderPath => bytes,
        // Typed, or picked in another session: the system may still allow it.
        _ => await _channel.invokeMethod<Uint8List>(
          'createBookmark',
          folderPath,
        ),
      };
      if (bookmark == null) return await removeBookmark(serverId);
      await _write(serverId, bookmark);
    } catch (e, s) {
      _report(e, s, 'saving the bookmark of a folder');
    }
  }

  /// Opens the folder of [serverId] for as long as the app runs, and gives the
  /// path it has now. Null with no bookmark, or when the folder is away: the
  /// bookmark stays, since it may be back at the next launch.
  static Future<String?> resolveBookmark(String serverId) async {
    if (!isNeeded) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString('$_prefsPrefix$serverId');
      if (stored == null) return null;
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'resolveBookmark',
        base64Decode(stored),
      );
      if (result?['granted'] != true) return null;
      if (result!['bookmark'] case final Uint8List renewed) {
        await _write(serverId, renewed);
      }
      return result['path'] as String?;
    } catch (e, s) {
      _report(e, s, 'opening a folder by its bookmark');
      return null;
    }
  }

  /// iOS does not even show a folder that it does not open, so one that is
  /// not seen may be there.
  @visibleForTesting
  static bool? debugHidesFolders;
  static bool get _hidesFolders => debugHidesFolders ?? Platform.isIOS;

  /// Whether the folder [path] of [serverId] is there and has to be chosen
  /// again before it opens: its bookmark is lost, or no longer good. From the
  /// sandbox a folder is seen without being open, so that it exists says
  /// nothing.
  static Future<bool> needsChoosing(String serverId, String path) async {
    if (!isNeeded) return false;
    final folder = Directory(path);
    if (!folder.existsSync()) {
      if (!_hidesFolders) return false;
      // With a bookmark that finds nothing the folder is away.
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('$_prefsPrefix$serverId') == null;
    }
    if (await _opens(folder)) return false;
    final now = await resolveBookmark(serverId);
    return now == null || !await _opens(Directory(now));
  }

  static Future<bool> _opens(Directory folder) async {
    try {
      await folder.list(followLinks: false).isEmpty;
      return true;
    } on FileSystemException {
      return false;
    }
  }

  /// Forgets the bookmark of a server that is removed.
  static Future<void> removeBookmark(String serverId) async {
    if (!isNeeded) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_prefsPrefix$serverId');
  }

  static Future<void> _write(String serverId, Uint8List bookmark) async {
    final prefs = await SharedPreferences.getInstance();
    // As text: Apple's preferences end a string at its first zero.
    await prefs.setString('$_prefsPrefix$serverId', base64Encode(bookmark));
  }

  static void _report(Object e, StackTrace s, String context) =>
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'storage',
        key: 'folder-bookmark',
        context: context,
      );
}
