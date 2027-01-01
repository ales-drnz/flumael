import 'dart:async';

import 'package:flumael/infrastructure/domain/music_library.dart';
import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/servers/nearby_servers.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/flumael/field_pair.dart';
import 'package:flumael/shared/widgets/flumael/flumael_text_field.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/permissions/permission_pass.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/settings/pages/servers/add_server_page.dart';
import 'package:flumael/views/settings/pages/servers/server_errors.dart';
import 'package:flumael/views/settings/pages/servers/server_sign_in.dart';
import 'package:flumael/views/settings/pages/servers/widgets/nearby_choice.dart';
import 'package:flumael/views/settings/pages/servers/widgets/source_form.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Connects to a Jellyfin server, a step at a time: its address, then the
/// account and the name it gets here; or to a Plex one, whose address and
/// account are asked together, since the account is plex.tv's. What goes wrong
/// is written under the field it is about.
///
/// Connecting is what adds the server. Where it has several music libraries
/// the page then asks which one; left unanswered, the first is played.
class ConnectForm extends ConsumerStatefulWidget {
  final String type;

  /// The way back from the first step; without one the page is left.
  final VoidCallback? onBack;

  const ConnectForm({super.key, required this.type, this.onBack});

  @override
  ConsumerState<ConnectForm> createState() => _ConnectFormState();
}

class _ConnectFormState extends ConsumerState<ConnectForm> {
  final _address = TextEditingController();
  final _user = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();

  final _addressFocus = FocusNode();
  final _userFocus = FocusNode();
  final _passwordFocus = FocusNode();

  String? _addressError;
  String? _userError;
  String? _passwordError;
  String? _formError;
  bool _busy = false;
  bool _added = false;

  /// The name given by itself, until another is typed.
  late String _given;

  /// What the server found on the network calls itself.
  NearbyServer? _found;

  late final bool _plex = widget.type == 'plex';

  /// The address is known, and the account is asked.
  late bool _reached = _plex;

  /// The sign-in under way, until it can no longer be taken back.
  RequestScope? _attempt;

  /// The music libraries to choose from, once connected.
  List<MusicLibrary> _libraries = const [];
  String? _library;

  late final PermissionPass _pass = PermissionPass(ref);

  /// Given up once the page is left.
  final _search = RequestScope();

  @override
  void initState() {
    super.initState();
    _given = _name.text = defaultServerName(
      widget.type,
      ref.read(musicServiceControllerProvider).value?.servers ?? const [],
    );
    if (!_plex && searchesNearby(widget.type)) {
      unawaited(_pass.toSearch(attempt: _search));
    }
  }

  @override
  void dispose() {
    // Left while it waited: a server not wanted any more is not added.
    _attempt?.cancel();
    _search.cancel();
    _pass.dispose();
    for (final c in [_address, _user, _password, _name]) {
      c.dispose();
    }
    for (final f in [_addressFocus, _userFocus, _passwordFocus]) {
      f.dispose();
    }
    super.dispose();
  }

  /// Back to the form as it was filled in.
  void _stop() {
    _attempt?.cancel();
    setState(() {
      _attempt = null;
      _busy = false;
    });
  }

  void _fail({String? address, String? user, String? password, String? form}) {
    setState(() {
      _busy = false;
      _attempt = null;
      // Mended where it was typed.
      if (address != null) _reached = _plex;
      _addressError = address;
      _userError = user;
      _passwordError = password;
      _formError = form;
    });
    if (address != null) {
      _addressFocus.requestFocus();
    } else if (user != null) {
      _userFocus.requestFocus();
    } else if (password != null) {
      _passwordFocus.requestFocus();
    }
  }

  void _useFound(NearbyServer server) {
    _address.text = server.address;
    if (_name.text == _given) _given = _name.text = server.name;
    setState(() {
      _found = server;
      _addressError = _formError = null;
    });
  }

  /// To the address, from the account.
  void _back() {
    _stop();
    setState(() {
      _reached = false;
      _userError = _passwordError = _formError = null;
    });
  }

  /// Whether anything answers there, before the account goes to it.
  Future<void> _reach() async {
    if (_busy) return;
    final signIn = ServerSignIn(ref, AppLocalizations.of(context));
    final attempt = RequestScope();
    try {
      final url = signIn.address(_address.text, type: widget.type);
      setState(() {
        _busy = true;
        _attempt = attempt;
        _addressError = _formError = null;
      });
      await attempt.run(() async {
        await _pass.toReach([url], attempt: attempt, name: _host);
        if (attempt.isCancelled) return;
        await signIn.reach(url, type: widget.type, attempt: attempt);
      });
    } on SignInProblem catch (e) {
      if (mounted && !attempt.isCancelled) _fail(address: e.words);
      return;
    }
    if (attempt.isCancelled || !mounted) return;
    setState(() {
      _busy = false;
      _attempt = null;
      _reached = true;
    });
  }

  Future<void> _connect() async {
    if (_busy) return;
    final signIn = ServerSignIn(ref, AppLocalizations.of(context));
    final attempt = RequestScope();
    try {
      final url = signIn.address(_address.text, type: widget.type);
      setState(() {
        _busy = true;
        _attempt = attempt;
        _addressError = _userError = _passwordError = _formError = null;
      });
      await _pass.toReach([url], attempt: attempt, name: _host);
      if (attempt.isCancelled) return;
      await signIn.signIn(
        type: widget.type,
        url: url,
        user: _user.text,
        password: _password.text,
        name: _name.text,
        attempt: attempt,
      );
    } on SignInProblem catch (e) {
      if (!mounted) return;
      return switch (e.place) {
        SignInErrorPlace.address => _fail(address: e.words),
        SignInErrorPlace.user => _fail(user: e.words),
        SignInErrorPlace.password => _fail(password: e.words),
        SignInErrorPlace.form => _fail(form: e.words),
      };
    }
    if (attempt.isCancelled) return;
    setState(() => _attempt = null);
    TextInput.finishAutofillContext();
    final music = await signIn.musicLibraries();
    if (!mounted) return;
    if (music.length < 2) return _done();
    setState(() {
      _busy = false;
      _libraries = music;
      _library = music.first.id;
    });
  }

  void _done() => setState(() {
    _busy = false;
    _added = true;
  });

  Future<void> _choose() async {
    setState(() => _busy = true);
    final server = ref
        .read(musicServiceControllerProvider)
        .value
        ?.currentServer;
    final library = _library;
    if (server != null && library != null) {
      await ref
          .read(musicServiceControllerProvider.notifier)
          .setServerLibraryId(server.id, library);
    }
    if (mounted) _done();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final choosing = _libraries.isNotEmpty;
    final name = _name.text.trim().isEmpty ? _given : _name.text.trim();
    final parts = <SourcePart>[
      if (!_plex) (name: l10n.settingsAddPartServer, value: _host),
      (name: l10n.settingsAddPartAccess, value: _user.text.trim()),
      (
        name: l10n.settingsAddPartLibrary,
        value: _libraries.where((l) => l.id == _library).firstOrNull?.name,
      ),
    ];
    final account = parts.length - 2;
    final back = choosing || _added
        ? null
        : _reached && !_plex
        ? _back
        : widget.onBack;
    return PopScope(
      canPop: back == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) back?.call();
      },
      child: SourceForm(
        type: widget.type,
        parts: parts,
        at: _added
            ? parts.length
            : choosing
            ? account + 1
            : _reached
            ? account
            : 0,
        title: choosing
            ? l10n.settingsAddLibraryQuestion
            : !_reached
            ? null
            : _plex
            ? l10n.settingsAddEnter('Plex')
            : l10n.settingsAddEnter(_host),
        line: choosing ? l10n.settingsAddLibraryFootnote : null,
        body: choosing
            ? _choice()
            : _reached
            ? _account(l10n)
            : NearbyChoice(
                type: widget.type,
                address: _address,
                enabled: !_busy,
                onChosen: _useFound,
                child: _addressField(l10n, TextInputAction.go),
              ),
        error: _formError,
        submitLabel: choosing
            ? l10n.commonDone
            : _reached
            ? l10n.commonConnect
            : l10n.settingsAddContinue,
        onSubmit: choosing
            ? _choose
            : _reached
            ? _connect
            : _reach,
        busy: _busy,
        onStop: _attempt == null ? null : _stop,
        onBack: back,
        cancellable: !choosing,
        added: _added
            ? (l10n.settingsAddConnected(name), l10n.settingsAddConnectedHome)
            : null,
        onAdded: () => leaveForHome(context),
        pass: _pass,
        onPassLeft: _attempt == null ? null : _stop,
        without: (
          l10n.permissionOtherAddress,
          () {
            _reached && !_plex ? _back() : _stop();
            _addressFocus.requestFocus();
          },
        ),
      ),
    );
  }

  /// The server's own name if it told one, else where it is.
  String get _host {
    final address = _address.text.trim();
    if (_found case final found? when found.address == address) {
      return found.name;
    }
    final host = Uri.tryParse(
      address.contains('://') ? address : 'http://$address',
    )?.host;
    return host == null || host.isEmpty ? address : host;
  }

  Widget _choice() => RowGroup(
    children: [
      for (final l in _libraries)
        ChoiceRow(
          title: l.name,
          leading: const IconMark(AppIcons.library_music),
          selected: l.id == _library,
          onTap: _busy ? null : () => setState(() => _library = l.id),
        ),
    ],
  );

  Widget _addressField(AppLocalizations l10n, TextInputAction action) =>
      FlumaelTextField(
        label: l10n.settingsServerAddressField,
        controller: _address,
        focusNode: _addressFocus,
        // A phone's keyboard would hide what was found.
        autofocus: !context.isPhoneWindow,
        readOnly: _busy,
        error: _addressError,
        keyboardType: TextInputType.url,
        textInputAction: action,
        autofillHints: const [AutofillHints.url],
        placeholder: _plex
            ? 'http://192.168.1.100:32400'
            : 'http://192.168.1.100:8096',
        onChanged: (_) => setState(() => _addressError = _formError = null),
        onSubmitted: _plex ? null : (_) => _reach(),
      );

  Widget _account(AppLocalizations l10n) => AutofillGroup(
    onDisposeAction: AutofillContextAction.cancel,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: FlumaelTokens.itemGap,
      children: [
        if (_plex) _addressField(l10n, TextInputAction.next),
        FieldPair(
          first: FlumaelTextField(
            label: l10n.settingsServersUsernameField,
            controller: _user,
            focusNode: _userFocus,
            autofocus: !_plex,
            readOnly: _busy,
            error: _userError,
            help: _plex ? l10n.settingsAddPlexAccount : null,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.username],
            onChanged: (_) => setState(() => _userError = _formError = null),
          ),
          second: FlumaelTextField(
            label: l10n.settingsServersPasswordField,
            controller: _password,
            focusNode: _passwordFocus,
            obscure: true,
            readOnly: _busy,
            error: _passwordError,
            textInputAction: TextInputAction.go,
            autofillHints: const [AutofillHints.password],
            onChanged: (_) =>
                setState(() => _passwordError = _formError = null),
            onSubmitted: (_) => _connect(),
          ),
        ),
        FlumaelTextField(
          label: l10n.settingsServerNameField,
          controller: _name,
          readOnly: _busy,
          textInputAction: TextInputAction.go,
          onSubmitted: (_) => _connect(),
        ),
      ],
    ),
  );
}
