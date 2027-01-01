import 'package:flumael/infrastructure/domain/music_library.dart';
import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/music_service_controller/plex_link.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/flumael/app_message.dart';
import 'package:flumael/shared/widgets/flumael/fill_level.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_loading.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/settings/pages/servers/connect_form.dart';
import 'package:flumael/views/settings/pages/servers/server_actions.dart';
import 'package:flumael/views/settings/pages/servers/widgets/source_form.dart';
import 'package:flumael/views/welcome/source/connecting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Signs in to Plex with a code typed in a browser, as the first run does
/// ([Connecting]): adds a server, or opens [again] one that refused its
/// session. Address and password are one press away.
class PlexCodeForm extends ConsumerStatefulWidget {
  final MusicServer? again;

  const PlexCodeForm({super.key, this.again});

  @override
  ConsumerState<PlexCodeForm> createState() => _PlexCodeFormState();
}

class _PlexCodeFormState extends ConsumerState<PlexCodeForm> {
  Connecting? _started;
  bool _byPassword = false;
  bool _added = false;

  /// The server and the library chosen of several; null for the first.
  String? _onServer;
  String? _onLibrary;

  Connecting get _ask => _started!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final l10n = AppLocalizations.of(context);
    if (_started case final ask?) {
      ask.l10n = l10n;
      return;
    }
    _started = Connecting(ref, onReady: _ready, again: widget.again)
      ..l10n = l10n
      ..choose('plex')
      ..addListener(_changed);
  }

  @override
  void dispose() {
    _started?.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _ready() {
    if (!mounted) return;
    if (widget.again == null) return setState(() => _added = true);
    final messenger = ScaffoldMessenger.of(context);
    final words = AppLocalizations.of(context).settingsServerSignedIn;
    Navigator.of(context).pop();
    showAppMessage(messenger, words);
  }

  /// The server chosen, or the only one there is.
  PlexLinkServer? get _server =>
      _ask.servers.where((s) => s.id == _onServer).firstOrNull ??
      _ask.servers.firstOrNull;

  MusicLibrary? get _library =>
      _ask.libraries.where((l) => l.id == _onLibrary).firstOrNull ??
      _ask.libraries.firstOrNull;

  /// For another code, or for the page by address and password.
  void _another() {
    _onServer = null;
    _ask.choose('plex');
  }

  @override
  Widget build(BuildContext context) {
    if (_byPassword) {
      return ConnectForm(
        type: 'plex',
        onBack: () {
          setState(() => _byPassword = false);
          _another();
        },
      );
    }
    final l10n = AppLocalizations.of(context);
    final ask = _ask;
    final again = widget.again != null;
    // The code did its part as soon as the account's servers are known.
    final at = _added
        ? 3
        : ask.step == SourceStep.libraries
        ? 2
        : ask.servers.isNotEmpty
        ? 1
        : 0;
    final name = _server?.name ?? sourceTitle(l10n, 'plex');
    return SourceForm(
      type: 'plex',
      parts: [
        (name: l10n.settingsAddPartAccount, value: l10n.settingsAddCodeTaken),
        if (!again) ...[
          (name: l10n.settingsAddPartServer, value: _server?.name),
          (name: l10n.settingsAddPartLibrary, value: _library?.name),
        ],
      ],
      at: at,
      title: switch (at) {
        0 => l10n.settingsAddCode(Connecting.codePage),
        1 => l10n.settingsAddServerQuestion,
        _ => l10n.settingsAddLibraryQuestion,
      },
      line: switch (at) {
        0 => l10n.settingsAddCodeAnywhere,
        1 => null,
        _ => l10n.settingsAddLibraryFootnote,
      },
      body: switch (at) {
        0 => _code(l10n),
        1 => _servers(l10n),
        _ => _libraries(),
      },
      error: ask.problem?.words,
      beside: at == 0 && context.isWide ? _password(l10n) : null,
      submitLabel: switch (at) {
        0 => ask.action!,
        1 => l10n.commonConnect,
        _ => l10n.commonDone,
      },
      onSubmit: switch (at) {
        0 => ask.code == null && ask.problem == null ? null : ask.act,
        1 => () => ask.useServer(_server!),
        _ => () => ask.useLibrary(_library!),
      },
      busy: ask.busy,

      onStop: at == 2 ? null : _another,
      // The server is added: what is left to say is which library.
      cancellable: at < 2,
      added: _added
          ? (l10n.settingsAddConnected(name), l10n.settingsAddConnectedHome)
          : null,
      onAdded: () => leaveForHome(context),
      pass: ask.pass,
      without: ask.permission == null ? null : ask.other,
    );
  }

  VoidCallback? get _renew => _ask.code == null || _ask.busy ? null : _another;

  /// The other way in; none for a server that is here already.
  Widget? _password(AppLocalizations l10n) => widget.again != null
      ? null
      : FlumaelButton(
          label: l10n.welcomeByPassword,
          style: FlumaelButtonStyle.soft,
          onTap: _ask.busy
              ? null
              : () {
                  _ask.leave();
                  setState(() => _byPassword = true);
                },
        );

  Widget _code(AppLocalizations l10n) {
    final t = FlumaelTokens.of(context);
    final code = _ask.code;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: FlumaelTokens.sectionGapDense,
      children: [
        // Their room is there before the letters are.
        Semantics(
          liveRegion: true,
          label: code == null
              ? null
              : l10n.welcomeCodeLetters(code.split('').join(' ')),
          excludeSemantics: true,
          child: Row(
            spacing: FlumaelTokens.inlineGap,
            children: [
              for (final letter in (code ?? '    ').split(''))
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 104),
                    child: AspectRatio(
                      aspectRatio: 0.84,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: FillLevel.segment(context),
                          borderRadius: BorderRadius.circular(FlumaelShape.l),
                        ),
                        child: FractionallySizedBox(
                          heightFactor: 0.62,
                          child: FittedBox(
                            child: Text(
                              letter,
                              style: FlumaelTokens.text(
                                57,
                                color: t.ink,
                                weight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (_ask.problem == null)
          RowGroup(
            children: [
              SettingRow(
                leading: const SizedBox.square(
                  dimension: 40,
                  child: Center(child: FlumaelLoading(size: 32)),
                ),
                title: code == null
                    ? l10n.welcomeConnecting
                    : l10n.welcomeCodeWaits,
                short: true,
                control: context.isWide
                    ? FlumaelButton(
                        label: l10n.settingsServerNewCode,
                        style: FlumaelButtonStyle.soft,
                        onTap: _renew,
                      )
                    : FlumaelIconButton(
                        icon: AppIcons.refresh,
                        tooltip: l10n.settingsServerNewCode,
                        style: FlumaelButtonStyle.soft,
                        onTap: _renew,
                      ),
              ),
            ],
          ),
        // The foot of a phone has room for one.
        if (!context.isWide) Center(child: _password(l10n)),
      ],
    );
  }

  Widget _servers(AppLocalizations l10n) => RowGroup(
    children: [
      for (final s in _ask.servers)
        ChoiceRow(
          title: s.name,
          description: s.owned
              ? l10n.welcomeServerOwn
              : l10n.welcomeServerShared,
          leading: IconMark(s.owned ? AppIcons.dns : AppIcons.group),
          selected: s.id == _server?.id,
          onTap: _ask.busy ? null : () => setState(() => _onServer = s.id),
        ),
    ],
  );

  Widget _libraries() => RowGroup(
    children: [
      for (final l in _ask.libraries)
        ChoiceRow(
          title: l.name,
          leading: const IconMark(AppIcons.library_music),
          selected: l.id == _library?.id,
          onTap: _ask.busy ? null : () => setState(() => _onLibrary = l.id),
        ),
    ],
  );
}
