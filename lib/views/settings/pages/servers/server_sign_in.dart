import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flumael/infrastructure/domain/music_library.dart';
import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/server_ping_provider.dart';
import 'package:flumael/infrastructure/music_service_controller/utils/url_normalizer.dart';
import 'package:flumael/infrastructure/servers/local/folder_bookmarks.dart';
import 'package:flumael/infrastructure/servers/samba/samba_path.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_options.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/permissions.dart';
import 'package:flumael/shared/services/permissions/permission_backend.dart';
import 'package:flumael/shared/widgets/dialogs/error_dialog.dart';
import 'package:flumael/views/settings/pages/servers/add_server_page.dart';
import 'package:flumael/views/settings/pages/servers/server_errors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// Why a source could not be added: what to write, and where.
class SignInProblem implements Exception {
  final SignInErrorPlace place;
  final String words;

  const SignInProblem(this.place, this.words);
}

/// Adding a source, as the settings and the first run both do it. What goes
/// wrong is thrown as a [SignInProblem]; an `attempt` given up adds nothing
/// and throws nothing: ask it after each wait.
///
/// It asks the system for nothing: whoever shows the page does, before
/// (`PermissionPass`).
class ServerSignIn {
  final WidgetRef _ref;
  final AppLocalizations _l10n;

  const ServerSignIn(this._ref, this._l10n);

  MusicServiceController get _controller =>
      _ref.read(musicServiceControllerProvider.notifier);

  List<MusicServer> get _servers =>
      _ref.read(musicServiceControllerProvider).value?.servers ?? const [];

  /// The address of a server as it was [typed], made whole.
  String address(String typed, {required String type}) {
    if (typed.trim().isEmpty) {
      throw SignInProblem(
        SignInErrorPlace.address,
        _l10n.settingsServersHostRequired,
      );
    }
    final url = normalizeServerUrl(typed, type: type);
    final host = Uri.tryParse(url)?.host ?? '';
    // A space in one is read as `%20`.
    if (host.isEmpty || host.contains(RegExp(r'[\s%]'))) {
      throw SignInProblem(
        SignInErrorPlace.address,
        _l10n.settingsServersAddressInvalid,
      );
    }
    return url;
  }

  /// Asks whether anything answers at [url], before the account goes there.
  Future<void> reach(
    String url, {
    required String type,
    required RequestScope attempt,
  }) async {
    final ping = _ref.listenManual(
      serverPingProvider(
        MusicServer(id: '', name: '', url: url, type: type),
      ).future,
      (_, _) {},
    );
    final bool up;
    try {
      up = await ping.read();
    } finally {
      ping.close();
    }
    if (up || attempt.isCancelled) return;
    throw SignInProblem(
      SignInErrorPlace.address,
      _l10n.settingsServersSmbUnreachable,
    );
  }

  /// Signs in to a Plex or Jellyfin server at [url], and adds it.
  Future<void> signIn({
    required String type,
    required String url,
    required String user,
    required String password,
    String name = '',
    required RequestScope attempt,
  }) async {
    if (user.trim().isEmpty) {
      throw SignInProblem(
        SignInErrorPlace.user,
        _l10n.settingsServersUserRequired,
      );
    }
    final controller = _controller;
    final called = name.trim().isEmpty
        ? defaultServerName(type, _servers)
        : name.trim();
    try {
      // Signing in to Plex asks plex.tv first and the server only after it.
      if (type == 'plex') await reach(url, type: type, attempt: attempt);
      if (attempt.isCancelled) return;
      await controller.login(
        name: called,
        url: url,
        username: user.trim(),
        password: password,
        type: type,
        attempt: attempt,
      );
    } on SignInProblem {
      rethrow;
    } catch (e, s) {
      // Given up: how it ended is nobody's news.
      if (attempt.isCancelled) return;
      final (place, words) = signInError(_l10n, e, s, type: type);
      throw SignInProblem(place, words);
    }
  }

  /// The music libraries of the server in use, to ask which one is played.
  Future<List<MusicLibrary>> musicLibraries() async {
    try {
      return [
        for (final l
            in await _controller.service?.fetchLibraries() ??
                const <MusicLibrary>[])
          if (l.type == MusicLibraryType.music) l,
      ];
    } catch (_) {
      // Choosing is a nicety: the first music library is played.
      return const [];
    }
  }

  /// Adds a folder of this device, or the one at [share] on the host [place];
  /// reading it starts at once. Its name is the folder's own ([folderName]),
  /// and the covers beside the songs come first: both are changed on its page.
  /// Answers the name, or null for an [attempt] given up.
  Future<String?> addFolder({
    required String type,
    required String place,
    SambaPath share = const SambaPath(),
    String user = '',
    String password = '',
    RequestScope? attempt,
  }) async {
    final url = type == 'samba' ? '$place/${share.joined}' : place;
    if (_servers.any((s) => s.type == type && s.url == url)) {
      throw SignInProblem(
        SignInErrorPlace.form,
        _l10n.settingsServersFolderAlreadyAdded,
      );
    }
    final controller = _controller;
    final called = folderName(
      type == 'samba' ? share.joined : place,
      _servers,
      none: Platform.isAndroid || Platform.isIOS
          ? _l10n.settingsAddDeviceMusic
          : _l10n.settingsAddComputerMusic,
    );
    if (type == 'local' && !await _mayRead()) {
      throw SignInProblem(
        SignInErrorPlace.form,
        _l10n.settingsServersAudioAccess,
      );
    }
    if (attempt?.isCancelled ?? false) return null;
    try {
      await controller.login(
        name: called,
        url: url,
        username: user.trim(),
        password: password,
        type: type,
        indexingOptions: const IndexingOptions(preferFolderImages: true),
        attempt: attempt,
      );
      return called;
    } catch (e, s) {
      if (attempt?.isCancelled ?? false) return null;
      throw SignInProblem(
        SignInErrorPlace.form,
        serverErrorText(_l10n, e, s, type: type, context: 'login'),
      );
    }
  }

  /// Asked before the folder was chosen (`PermissionPass`): what is left is a
  /// no that came since.
  Future<bool> _mayRead() async {
    final permissions = _ref.read(permissionsProvider.notifier);
    await permissions.refresh();
    return !permissions.of(SystemPermission.audio).isRefusal;
  }

  /// The system's own way to choose a folder; null when nothing was chosen.
  static Future<String?> pickFolder({String? from}) =>
      // There only the picker itself can keep the way into the folder.
      FolderBookmarks.isNeeded
      ? FolderBookmarks.pickFolder(from: from)
      // A local folder is read through dart:io, which needs a path:
      // pickDirectory gives a content:// URI on Android.
      // ignore: deprecated_member_use
      : FilePicker.getDirectoryPath(initialDirectory: from);

  /// Has the folder of [server] chosen again (`folderToChooseProvider`): it is
  /// all that the system asks for, so another folder is refused, and what was
  /// read of this one stays.
  static Future<void> chooseAgain(
    BuildContext context,
    WidgetRef ref,
    MusicServer server,
  ) async {
    final l10n = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    void failed(String why) {
      if (!context.mounted) return;
      unawaited(
        ErrorDialog.show(context, l10n.settingsStorageFolderFailed, why),
      );
    }

    try {
      final path = await pickFolder(from: server.url);
      if (path == null) return;
      if (!p.equals(path, server.url) &&
          !await FileSystemEntity.identical(path, server.url)) {
        return failed(l10n.settingsServersOtherFolder(server.name, server.url));
      }
      await container
          .read(musicServiceControllerProvider.notifier)
          .reopenFolder(server.id, path);
      container.invalidate(serverPingProvider(server));
    } catch (e, s) {
      failed(
        serverErrorText(l10n, e, s, type: server.type, context: 'chooseAgain'),
      );
    }
  }
}
