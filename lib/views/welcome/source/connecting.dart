import 'dart:async';

import 'package:flumael/infrastructure/domain/music_library.dart';
import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/address_refused.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/plex_link.dart';
import 'package:flumael/infrastructure/servers/samba/samba_path.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/widgets/wall/reading_albums.dart';
import 'package:flumael/views/settings/pages/servers/server_actions.dart';
import 'package:flumael/views/settings/pages/servers/server_errors.dart';
import 'package:flumael/views/settings/pages/servers/server_sign_in.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// What the first question asks, until a source answers.
enum SourceStep {
  choose,

  /// Plex: the code, the servers of the account, or address and password.
  plex,
  servers,
  account,

  /// Jellyfin.
  address,
  user,

  /// A folder: the host, the place on it, or one of this device; then what
  /// is found in it.
  network,
  share,
  folder,
  reading,

  libraries,
}

/// The way from a source to a library in use. It keeps what was typed, so a
/// step back loses nothing; what was left adds nothing when it answers.
class Connecting extends ChangeNotifier {
  Connecting(this._ref, {required this.onReady, this.again});

  final WidgetRef _ref;

  /// A Plex server that is here already and has to be signed in to again: the
  /// code is for it alone, and nothing is added.
  final MusicServer? again;

  /// The library is in use, and has something to show.
  final VoidCallback onReady;

  /// Set at each build: what goes wrong is said in the language of then.
  late AppLocalizations l10n;

  SourceStep step = SourceStep.choose;

  /// The kind of source, and whose tile is grown.
  String? type;
  bool busy = false;
  SignInProblem? problem;

  /// The code is being typed somewhere.
  bool opened = false;
  String? code;
  List<PlexLinkServer> servers = const [];
  List<MusicLibrary> libraries = const [];

  /// The server or the library that was pressed.
  String? chosen;

  final address = TextEditingController();
  final user = TextEditingController();
  final password = TextEditingController();

  SambaPath share = const SambaPath();
  String folder = '';

  /// The songs the folder has so far, and some of its albums.
  int songs = 0;
  List<MediaEntity> albums = const [];

  /// The folder was read to its end.
  bool read = false;

  PlexLink? _link;
  RequestScope _attempt = RequestScope();
  ProviderSubscription<LocalIndexingState>? _indexing;
  ReadingAlbums? _look;
  bool _gone = false;

  /// Enough albums to fill a wall and to ask by: the rest of a large share
  /// is read behind the questions.
  static const int _plenty = 150;

  static String get codePage => PlexLink.page.toString().split('//').last;

  MusicServiceController get _controller =>
      _ref.read(musicServiceControllerProvider.notifier);
  ServerSignIn get _signIn => ServerSignIn(_ref, l10n);

  String get title => switch (step) {
    SourceStep.choose => l10n.homeSourcesTitle,
    SourceStep.servers => l10n.welcomeServer,
    SourceStep.libraries => l10n.welcomeLibrary,
    _ => sourceTitle(l10n, type!),
  };

  /// Whether the step begins with a field.
  bool get typing => switch (step) {
    SourceStep.account ||
    SourceStep.address ||
    SourceStep.user ||
    SourceStep.network => true,
    _ => false,
  };

  /// One line under the title, and whether something is waited for.
  (String, bool)? get line {
    if (busy && step != SourceStep.servers && step != SourceStep.libraries) {
      return (l10n.welcomeConnecting, true);
    }
    // A field says what is wrong with it.
    final wrong = problem?.place == SignInErrorPlace.form ? problem : null;
    if (wrong != null) return (wrong.words, false);
    return switch (step) {
      SourceStep.choose => (l10n.homeSourcesFirst, false),
      SourceStep.plex when opened => (l10n.welcomeCodeWaits, true),
      SourceStep.plex => (l10n.welcomeCode(codePage), false),
      SourceStep.account => (l10n.settingsAddPlexAccount, false),
      SourceStep.user => (address.text, false),
      SourceStep.network => (l10n.welcomeOptionalSignIn, false),
      SourceStep.share => (
        share.share == null
            ? l10n.settingsAddShareHint
            : l10n.settingsAddSharePath('/${share.joined}'),
        false,
      ),
      _ => null,
    };
  }

  /// The one button's words; null where the choice is in the tiles.
  String? get action => switch (step) {
    SourceStep.plex when problem != null => l10n.commonTryAgain,
    SourceStep.plex => l10n.welcomeCodeOpen(codePage),
    SourceStep.address || SourceStep.network => l10n.settingsAddContinue,
    SourceStep.account || SourceStep.user => l10n.commonConnect,
    SourceStep.share when share.share != null => l10n.settingsAddUseThisFolder,
    SourceStep.folder when problem != null => l10n.welcomeAnotherFolder,
    SourceStep.reading when read && albums.isEmpty => l10n.welcomeAnotherFolder,
    SourceStep.reading when albums.isNotEmpty => l10n.settingsAddContinue,
    _ => null,
  };

  void act() {
    if (busy) return;
    switch (step) {
      case SourceStep.plex when problem != null:
        unawaited(_askCode());
      case SourceStep.plex:
        if (code != null) unawaited(_open());
      case SourceStep.address:
        unawaited(
          _try((attempt) async {
            final url = _signIn.address(address.text, type: type!);
            _wait();
            await _signIn.reach(url, type: type!, attempt: attempt);
            if (!attempt.isCancelled) _show(SourceStep.user);
          }),
        );
      case SourceStep.user || SourceStep.account:
        unawaited(_try(_enter));
      case SourceStep.network:
        if (address.text.trim().isEmpty) {
          _fail(
            SignInProblem(
              SignInErrorPlace.address,
              l10n.settingsServersHostRequired,
            ),
          );
        } else {
          _show(SourceStep.share);
        }
      case SourceStep.share:
        folder = share.folders.lastOrNull ?? share.share!;
        unawaited(_try(_addFolder));
      case SourceStep.folder:
        unawaited(_pick());
      case SourceStep.reading when albums.isEmpty:
        back();
      case SourceStep.reading:
        _ready();
      case _:
    }
  }

  void choose(String source) {
    type = source;
    switch (source) {
      case 'plex':
        unawaited(_askCode());
      case 'jellyfin':
        _show(SourceStep.address);
      case 'samba':
        _show(SourceStep.network);
      case _:
        unawaited(_pick());
    }
  }

  // Plex.

  /// Asks for a code, and for another when nobody typed it in time, until it
  /// is typed or given up.
  Future<void> _askCode() async {
    _link?.close();
    _link = null;
    code = null;
    opened = false;
    servers = const [];
    _show(SourceStep.plex);
    await _try((attempt) async {
      final link = await _controller.linkPlex();
      if (attempt.isCancelled) return link.close();
      _link = link;
      while (true) {
        code = await link.code();
        _tell();
        try {
          servers = await link.servers();
          break;
        } on PlexCodeExpired {
          code = null;
          opened = false;
          _tell();
        }
      }
      if (attempt.isCancelled) return;
      if (servers.isEmpty) {
        throw SignInProblem(SignInErrorPlace.form, l10n.welcomeNoServers);
      }
      if (again case final server?) return _signInAgain(server, attempt);
      if (servers.length > 1) return _show(SourceStep.servers);
      await _reach(servers.single, attempt);
    });
  }

  Future<void> _signInAgain(MusicServer server, RequestScope attempt) async {
    final found = servers;
    servers = const [];
    _wait();
    final PlexLinkServer? same;
    try {
      same = await _controller.sameServer(server.id, found);
    } on AddressRefused {
      throw SignInProblem(
        SignInErrorPlace.form,
        l10n.settingsServersSmbUnreachable,
      );
    }
    if (attempt.isCancelled) return;
    if (same == null) {
      throw SignInProblem(
        SignInErrorPlace.form,
        l10n.settingsServerNotInAccount(server.name),
      );
    }
    final (url: _, :token) = await _link!.reach(same);
    if (attempt.isCancelled) return;
    await _controller.signInAgain(server.id, token: token);
    if (!attempt.isCancelled) onReady();
  }

  Future<void> _open() async {
    opened = true;
    _tell();
    try {
      await launchUrl(PlexLink.page, mode: LaunchMode.externalApplication);
    } catch (e, s) {
      // The address is on the page: it can be opened by hand.
      ErrorReporter.report(e, s, source: 'platform', context: 'opening a page');
    }
  }

  void useServer(PlexLinkServer server) {
    if (busy) return;
    chosen = server.id;
    unawaited(_try((attempt) => _reach(server, attempt)));
  }

  Future<void> _reach(PlexLinkServer server, RequestScope attempt) async {
    _wait();
    final (:url, :token) = await _link!.reach(server);
    if (attempt.isCancelled) return;
    await _controller.addSignedIn(
      name: server.name,
      url: url,
      type: 'plex',
      token: token,
    );
    _link?.close();
    await _askLibrary(attempt);
  }

  /// Plex with nothing but its address: no browser, or a server that is not
  /// among the account's.
  void byPassword() {
    _giveUp();
    _show(SourceStep.account);
  }

  // An account.

  Future<void> _enter(RequestScope attempt) async {
    final signIn = _signIn;
    final url = signIn.address(address.text, type: type!);
    _wait();
    await signIn.signIn(
      type: type!,
      url: url,
      user: user.text,
      password: password.text,
      attempt: attempt,
    );
    if (attempt.isCancelled) return;
    TextInput.finishAutofillContext();
    await _askLibrary(attempt);
  }

  Future<void> _askLibrary(RequestScope attempt) async {
    final music = await _signIn.musicLibraries();
    if (attempt.isCancelled) return;
    if (music.length < 2) return onReady();
    libraries = music;
    _show(SourceStep.libraries);
  }

  void useLibrary(MusicLibrary library) {
    final server = _server;
    if (busy || server == null) return;
    chosen = library.id;
    unawaited(
      _try((attempt) async {
        _wait();
        await _controller.setServerLibraryId(server, library.id);
        if (!attempt.isCancelled) onReady();
      }),
    );
  }

  String? get _server =>
      _ref.read(musicServiceControllerProvider).value?.currentServer?.id;

  // A folder.

  /// Where the user is on the host.
  void browse(SambaPath path) {
    share = path;
    _tell();
  }

  Future<void> _pick() => _try((attempt) async {
    final String? path;
    try {
      path = await ServerSignIn.pickFolder();
    } catch (e, s) {
      // No window to choose in: a desktop without one of the system's.
      ErrorReporter.report(e, s, source: 'platform', context: 'a folder');
      throw SignInProblem(
        SignInErrorPlace.form,
        l10n.settingsServersFolderFailed,
      );
    }
    if (path == null || attempt.isCancelled) return;
    folder = path;
    _show(SourceStep.folder);
    await _addFolder(_attempt);
  });

  Future<void> _addFolder(RequestScope attempt) async {
    _wait();
    await _signIn.addFolder(
      type: type!,
      place: type == 'samba' ? address.text.trim() : folder,
      share: share,
      user: user.text,
      password: password.text,
      attempt: attempt,
    );
    if (!attempt.isCancelled) _watch();
  }

  /// Follows the folder as it is read.
  void _watch() {
    songs = 0;
    albums = const [];
    read = false;
    _show(SourceStep.reading);
    final server = _server;
    _indexing = _ref.listenManual(
      localIndexingProvider,
      fireImmediately: true,
      (before, now) {
        if (now.isIndexing && now.total > songs) {
          songs = now.total;
          _tell();
        }
        if (now.isIndexing || read) return;
        if ((before?.isIndexing ?? false) ||
            now.lastIndexedAt.containsKey(server)) {
          unawaited(_finished());
        }
      },
    );
    _look = ReadingAlbums(
      service: () => _controller.service,
      most: _plenty,
      // Nothing is written before the first songs are read.
      ready: () => songs > 0,
      onFound: _onAlbums,
    )..start();
  }

  void _onAlbums(List<MediaEntity> found) {
    if (_gone || step != SourceStep.reading) return;
    if (found.length > albums.length) {
      albums = found;
      _tell();
    }
    if (found.length >= _plenty) _ready();
  }

  Future<void> _finished() async {
    read = true;
    _look?.stop();
    await _look?.look(last: true);
    if (_gone || step != SourceStep.reading) return;
    if (albums.isEmpty) return _tell();
    _ready();
  }

  void _ready() {
    if (_indexing == null) return;
    _unwatch();
    onReady();
  }

  void _unwatch() {
    _look?.dispose();
    _look = null;
    _indexing?.close();
    _indexing = null;
  }

  // The way back.

  bool get canGoBack => step != SourceStep.choose;

  void back() {
    // Being taken away: there is nothing to give up.
    if (_dropping) return;
    final from = step;
    _giveUp();
    switch (from) {
      case SourceStep.user:
        _show(SourceStep.address);
      case SourceStep.share:
        _show(SourceStep.network);
      case SourceStep.account:
        unawaited(_askCode());
      case SourceStep.reading:
        unawaited(
          _drop(type == 'samba' ? SourceStep.share : SourceStep.choose),
        );
      case SourceStep.libraries:
        unawaited(_drop(SourceStep.choose));
      case _:
        _show(SourceStep.choose);
    }
  }

  bool _dropping = false;

  /// The source just added goes again.
  Future<void> _drop(SourceStep to) async {
    final server = _server;
    _dropping = true;
    _wait();
    try {
      if (server != null) await _controller.removeServer(server);
    } catch (e, s) {
      ErrorReporter.report(
        e,
        s,
        source: 'server-removal',
        context: 'taken back',
      );
    }
    _dropping = false;
    if (!_gone) _show(to);
  }

  void _giveUp() {
    _attempt.cancel();
    _link?.close();
    _link = null;
    _unwatch();
  }

  /// The page goes to Home: what waits adds nothing any more.
  void leave() => _giveUp();

  // What every wait shares.

  void _tell() {
    if (!_gone) notifyListeners();
  }

  void _show(SourceStep next) {
    step = next;
    busy = false;
    problem = null;
    chosen = null;
    _tell();
  }

  /// What was wrong is being typed again.
  void mend() {
    if (problem == null) return;
    problem = null;
    _tell();
  }

  void _wait() {
    busy = true;
    problem = null;
    _tell();
  }

  void _fail(SignInProblem p) {
    busy = false;
    chosen = null;
    problem = p;
    if (step == SourceStep.user && p.place == SignInErrorPlace.address) {
      // Mended where it was typed.
      step = SourceStep.address;
    } else if (step == SourceStep.plex && servers.isNotEmpty) {
      // The code did its part: the server can be tried again.
      step = SourceStep.servers;
    }
    _tell();
  }

  /// [work], until it is left: then how it ended is nobody's news.
  Future<void> _try(Future<void> Function(RequestScope attempt) work) async {
    _attempt.cancel();
    final attempt = _attempt = RequestScope();
    try {
      await attempt.run(() => work(attempt));
    } on SignInProblem catch (e) {
      if (!attempt.isCancelled) _fail(e);
    } on PlexLinkClosed {
      return;
    } catch (e, s) {
      if (attempt.isCancelled || isRequestCancelled(e)) return;
      final words = step == SourceStep.plex && !busy
          ? signInError(l10n, e, s, type: 'plex').$2
          : serverErrorText(l10n, e, s, type: type!, context: 'first run');
      _fail(SignInProblem(SignInErrorPlace.form, words));
    }
  }

  @override
  void dispose() {
    _gone = true;
    _giveUp();
    address.dispose();
    user.dispose();
    password.dispose();
    super.dispose();
  }
}
