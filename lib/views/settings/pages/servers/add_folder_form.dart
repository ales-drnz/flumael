import 'dart:async';

import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:flumael/infrastructure/servers/nearby_servers.dart';
import 'package:flumael/infrastructure/servers/samba/samba_path.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/services/permissions/permission_backend.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/flumael/field_pair.dart';
import 'package:flumael/shared/widgets/flumael/fill_level.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_text_field.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/permissions/permission_pass.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/settings/pages/servers/server_sign_in.dart';
import 'package:flumael/views/settings/pages/servers/widgets/nearby_choice.dart';
import 'package:flumael/views/settings/pages/servers/widgets/samba_tree.dart';
import 'package:flumael/views/settings/pages/servers/widgets/source_form.dart';
import 'package:flumael/views/settings/widgets/settings_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

enum _Step { host, share, folder }

/// Adds a folder of music: over the network the host and how to enter it, then
/// the folder inside a share, on this device the folder alone. Reading it
/// starts at once; its name and its covers are changed on its page.
class AddFolderForm extends ConsumerStatefulWidget {
  /// `samba` or `local`.
  final String type;

  const AddFolderForm({super.key, required this.type});

  @override
  ConsumerState<AddFolderForm> createState() => _AddFolderFormState();
}

class _AddFolderFormState extends ConsumerState<AddFolderForm> {
  late final bool _samba = widget.type == 'samba';
  late final List<_Step> _steps = _samba
      ? const [_Step.host, _Step.share]
      : const [_Step.folder];
  int _at = 0;
  bool _busy = false;
  bool _reading = false;

  /// The name it was added with.
  String? _added;

  /// No window of the system's to choose in: the path is typed.
  bool _typed = false;

  /// The host, or the folder's path on this device.
  final _place = TextEditingController();
  final _user = TextEditingController();
  final _password = TextEditingController();

  String? _placeError;
  String? _formError;
  SambaPath _share = const SambaPath();

  _Step get _step => _steps[_at];

  late final PermissionPass _pass = PermissionPass(ref);

  /// What waits for the permission; given up once the page is left.
  RequestScope _attempt = RequestScope();

  @override
  void initState() {
    super.initState();
    if (_samba) unawaited(_pass.toSearch(attempt: _attempt));
  }

  @override
  void dispose() {
    _attempt.cancel();
    _pass.dispose();
    for (final c in [_place, _user, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  void _go(int to) => setState(() {
    _at = to;
    _formError = null;
  });

  /// [work], until it is left.
  Future<void> _through(
    Future<void> Function(RequestScope attempt) permission,
    VoidCallback work,
  ) async {
    _attempt.cancel();
    final attempt = _attempt = RequestScope();
    await permission(attempt);
    if (mounted && !attempt.isCancelled) work();
  }

  void _stop() => _attempt.cancel();

  void _next() {
    if (_busy) return;
    if (_place.text.trim().isEmpty) {
      final l10n = AppLocalizations.of(context);
      setState(
        () => _placeError = _samba
            ? l10n.settingsServersHostRequired
            : l10n.settingsServersPathRequired,
      );
      return;
    }
    if (_at == _steps.length - 1) {
      unawaited(_add());
    } else {
      final host = _place.text.trim();
      unawaited(
        _through(
          (a) => _pass.toReach([host], attempt: a, name: host),
          () => _go(_at + 1),
        ),
      );
    }
  }

  Future<void> _add() async {
    setState(() {
      _busy = true;
      _formError = null;
    });
    try {
      final name = await ServerSignIn(ref, AppLocalizations.of(context))
          .addFolder(
            type: widget.type,
            place: _place.text.trim(),
            share: _share,
            user: _user.text,
            password: _password.text,
          );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _added = name;
      });
    } on SignInProblem catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _formError = e.words;
      });
    }
  }

  /// Android shows the folder empty to who may not read it: it is asked first.
  void _pickFolder() => unawaited(
    _through(
      (a) => _pass.through(SystemPermission.audio, attempt: a),
      () => unawaited(_openPicker()),
    ),
  );

  Future<void> _openPicker() async {
    final String? dir;
    try {
      dir = await ServerSignIn.pickFolder();
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'platform', context: 'a folder');
      if (mounted) setState(() => _typed = true);
      return;
    }
    if (dir == null || !mounted) return;
    _place.text = dir;
    setState(() => _placeError = _formError = null);
  }

  void _useFound(NearbyServer server) {
    _place.text = server.address;
    setState(() => _placeError = null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ready = switch (_step) {
      _Step.share => _share.share != null,
      _Step.folder => _place.text.trim().isNotEmpty,
      _ => true,
    };
    final last = _at == _steps.length - 1;
    return PopScope(
      // Back goes through the steps before it leaves.
      canPop: _at == 0 || _added != null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy) _go(_at - 1);
      },
      child: SourceForm(
        type: widget.type,
        parts: _samba
            ? [
                (name: l10n.settingsAddPartServer, value: _place.text.trim()),
                (name: l10n.settingsAddPartFolder, value: '/${_share.joined}'),
              ]
            : [(name: l10n.settingsAddPartFolder, value: _place.text.trim())],
        at: _added == null ? _at : _steps.length,
        title: switch (_step) {
          _Step.host => null,
          _Step.share => l10n.settingsAddWhere,
          _Step.folder => l10n.settingsAddFolderQuestion,
        },
        body: _body(l10n),
        list: _step == _Step.share
            ? SambaTree(
                host: _place.text.trim(),
                username: _user.text.trim(),
                password: _password.text,
                initial: _share,
                onChanged: (p) => setState(() {
                  _share = p;
                  _formError = null;
                }),
                onReading: (v) => setState(() => _reading = v),
              )
            : null,
        beside: _step == _Step.share ? _Path(_share) : null,
        error: _formError,
        submitLabel: last ? l10n.commonAdd : l10n.settingsAddContinue,
        onSubmit: ready ? _next : null,
        busy: _busy,
        working: _reading && _step == _Step.share,
        onBack: _at == 0 ? null : () => _go(_at - 1),
        added: switch (_added) {
          null => null,
          final name => (
            l10n.settingsAddConnected(name),
            l10n.settingsAddConnectedReading,
          ),
        },
        onAdded: () => leaveForHome(context),
        pass: _pass,
        onPassLeft: _stop,
        without: _samba
            ? (l10n.permissionOtherAddress, _stop)
            : (l10n.permissionUseServer, () => Navigator.of(context).pop()),
      ),
    );
  }

  Widget _body(AppLocalizations l10n) => switch (_step) {
    _Step.host => AutofillGroup(
      onDisposeAction: AutofillContextAction.cancel,
      child: NearbyChoice(
        type: widget.type,
        address: _place,
        onChosen: _useFound,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: FlumaelTokens.itemGap,
          children: [
            FlumaelTextField(
              label: l10n.settingsServerAddressField,
              controller: _place,
              // A phone's keyboard would hide what was found.
              autofocus: !context.isPhoneWindow,
              error: _placeError,
              placeholder: 'nas.local',
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.url],
              onChanged: (_) => setState(() => _placeError = null),
            ),
            FieldPair(
              first: FlumaelTextField(
                label: l10n.settingsServersUsernameField,
                controller: _user,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.username],
              ),
              second: FlumaelTextField(
                label: l10n.settingsServersPasswordField,
                controller: _password,
                obscure: true,
                textInputAction: TextInputAction.go,
                autofillHints: const [AutofillHints.password],
                onSubmitted: (_) => _next(),
              ),
            ),
            NoteBox(l10n.settingsAddOpenShares),
          ],
        ),
      ),
    ),
    _Step.share => const SizedBox.shrink(),
    _Step.folder =>
      _typed
          ? FlumaelTextField(
              label: l10n.settingsAddLocalPathField,
              controller: _place,
              autofocus: true,
              error: _placeError,
              textInputAction: TextInputAction.go,
              onChanged: (_) => setState(() => _placeError = null),
              onSubmitted: (_) => _next(),
            )
          : _ChosenFolder(
              path: _place.text,
              onChoose: _busy ? null : _pickFolder,
            ),
  };
}

/// The folder chosen on the host, beside the buttons.
class _Path extends StatelessWidget {
  final SambaPath path;

  const _Path(this.path);

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final chosen = path.share != null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: FlumaelTokens.inlineGap,
      children: [
        if (chosen) Icon(AppIcons.folder, size: 20, color: t.inkMuted),
        Flexible(
          child: Text(
            chosen ? '/${path.joined}' : l10n.settingsAddShareHint,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: FlumaelTokens.body(color: t.inkMuted),
          ),
        ),
      ],
    );
  }
}

/// The folder of this device, or the room for one.
class _ChosenFolder extends StatelessWidget {
  final String path;
  final VoidCallback? onChoose;

  const _ChosenFolder({required this.path, required this.onChoose});

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    if (path.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(
          vertical: FlumaelTokens.sectionGap,
          horizontal: FlumaelTokens.itemGap,
        ),
        decoration: BoxDecoration(
          color: FillLevel.segment(context),
          borderRadius: BorderRadius.circular(FlumaelShape.pane),
        ),
        child: Column(
          children: [
            const FillLevel(
              surface: FillSurface.segment,
              child: IconMark(AppIcons.folder_open, size: 72),
            ),
            const SizedBox(height: FlumaelTokens.itemGap),
            Text(
              l10n.settingsAddNoFolder,
              style: FlumaelTokens.body(color: t.inkMuted),
            ),
            const SizedBox(height: FlumaelTokens.itemGap),
            FlumaelButton(
              label: l10n.settingsAddChooseFolder,
              style: FlumaelButtonStyle.soft,
              onTap: onChoose,
            ),
          ],
        ),
      );
    }
    final name = path.split(RegExp(r'[/\\]')).last;
    return SettingsSection(
      rows: [
        SettingRow(
          leading: const IconMark(AppIcons.folder),
          title: name.isEmpty ? path : name,
          description: path,
          short: true,
          control: FlumaelButton(
            label: l10n.settingsAddChangeFolder,
            style: FlumaelButtonStyle.soft,
            onTap: onChoose,
          ),
        ),
      ],
    );
  }
}
