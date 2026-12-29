import 'dart:io';

import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Keeps the way into a folder of an iPhone or iPad across launches: iOS opens
/// a folder the user picked only to who holds its bookmark.
///
/// A bookmark is saved when the folder is added and goes with the server, not
/// with a disconnect. On the other platforms nothing here does anything.
class IosBookmarkService {
  static const _channel = MethodChannel('com.flumael/bookmarks');
  static const _prefsPrefix = 'ios_bookmark_';

  /// Whether folders need a bookmark here.
  static bool get isNeeded => debugIsNeeded ?? Platform.isIOS;

  @visibleForTesting
  static bool? debugIsNeeded;

  /// The bookmark of the folder last picked, by its path, until it is saved
  /// under a server.
  static (String, Uint8List)? _picked;

  /// Asks for a folder, and holds its bookmark for [saveBookmark]. Null when
  /// none was chosen.
  static Future<String?> pickFolder() async {
    final answer = await _channel.invokeMapMethod<String, dynamic>(
      'pickFolder',
    );
    final path = answer?['path'] as String?;
    final bookmark = answer?['bookmark'] as Uint8List?;
    if (path != null && bookmark != null) _picked = (path, bookmark);
    return path;
  }

  /// Keeps the bookmark of [folderPath], just picked, for [serverId].
  static Future<void> saveBookmark(String serverId, String folderPath) async {
    if (!isNeeded) return;
    try {
      final bookmark = switch (_picked) {
        (final path, final bytes) when path == folderPath => bytes,
        // Typed, or picked in another session: iOS may still allow it.
        _ => await _channel.invokeMethod<Uint8List>(
          'createBookmark',
          folderPath,
        ),
      };
      if (bookmark == null) return;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        '$_prefsPrefix$serverId',
        String.fromCharCodes(bookmark),
      );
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
        Uint8List.fromList(stored.codeUnits),
      );
      final granted = result?['granted'] as bool? ?? false;
      return granted ? result!['path'] as String? : null;
    } catch (e, s) {
      _report(e, s, 'opening a folder by its bookmark');
      return null;
    }
  }

  /// Forgets the bookmark of a server that is removed.
  static Future<void> removeBookmark(String serverId) async {
    if (!isNeeded) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_prefsPrefix$serverId');
  }

  static void _report(Object e, StackTrace s, String context) =>
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'storage',
        key: 'ios-bookmark',
        context: context,
      );
}
