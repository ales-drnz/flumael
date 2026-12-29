import 'dart:io';

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/widgets/dialogs/error_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// Whether the system has a file manager to open a folder in.
bool get canOpenFolders =>
    Platform.isLinux || Platform.isMacOS || Platform.isWindows;

/// Opens [where] in the system file manager.
Future<void> openFolder(
  BuildContext context,
  Future<Directory> where,
  String notFound,
) async {
  final dir = await where;
  if (!await dir.exists()) {
    if (context.mounted) {
      await ErrorDialog.show(
        context,
        AppLocalizations.of(context).settingsStorageFolderFailed,
        notFound,
      );
    }
    return;
  }
  try {
    if (Platform.isMacOS) {
      await Process.run('open', [dir.path]);
    } else if (Platform.isWindows) {
      await Process.run('explorer.exe', [dir.path.replaceAll('/', r'\')]);
    } else if (Platform.isLinux) {
      await Process.run('xdg-open', [dir.path]);
    }
  } catch (e, s) {
    ErrorReporter.report(e, s, source: 'open-folder', context: dir.path);
  }
}
