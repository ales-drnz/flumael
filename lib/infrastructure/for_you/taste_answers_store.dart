import 'dart:convert';
import 'dart:io';

import 'package:flumael/infrastructure/for_you/taste_answers.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/shared/services/error_reporter.dart';

/// Owns `<support>/<serverId>/taste_answers.json`: what the listener said they
/// like on that server, where the ids in it mean something.
abstract final class TasteAnswersStore {
  static const String fileName = 'taste_answers.json';

  static Future<File> _file(String serverId) async =>
      File('${(await ServerStoragePaths.songsDir(serverId)).path}/$fileName');

  /// [TasteAnswers.none] too for a file that cannot be read: the suggestions
  /// then come from the listens alone.
  static Future<TasteAnswers> load(String serverId) async {
    try {
      final file = await _file(serverId);
      if (!await file.exists()) return TasteAnswers.none;
      return TasteAnswers.fromJson(jsonDecode(await file.readAsString()));
    } catch (e, s) {
      ErrorReporter.report(
        e,
        s,
        source: 'for-you',
        context: 'reading $fileName',
      );
      return TasteAnswers.none;
    }
  }

  static Future<void> save(String serverId, TasteAnswers answers) async {
    try {
      final file = await _file(serverId);
      final next = File('${file.path}.tmp');
      await next.writeAsString(jsonEncode(answers.toJson()), flush: true);
      await next.rename(file.path);
    } catch (e, s) {
      ErrorReporter.report(
        e,
        s,
        source: 'for-you',
        context: 'writing $fileName',
      );
    }
  }
}
