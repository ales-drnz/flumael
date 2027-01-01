import 'dart:async';

import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/favourites/favourites_place.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/server_address_provider.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/server_ping_provider.dart';
import 'package:flumael/infrastructure/servers/samba/samba_path.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_options.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/providers/permissions.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/utils/format_bytes.dart';
import 'package:flumael/shared/widgets/collection/collection_file.dart';
import 'package:flumael/shared/widgets/collection/what_to_show.dart';
import 'package:flumael/shared/widgets/dialogs/error_dialog.dart';
import 'package:flumael/shared/widgets/flumael/app_message.dart';
import 'package:flumael/shared/widgets/flumael/button_groups.dart';
import 'package:flumael/shared/widgets/flumael/equal_buttons.dart';
import 'package:flumael/shared/widgets/flumael/field_pair.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_text_field.dart';
import 'package:flumael/shared/widgets/flumael/height_follow.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/icons/server_mark.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/settings/pages/servers/plex_code_form.dart';
import 'package:flumael/views/settings/pages/servers/server_actions.dart';
import 'package:flumael/views/settings/pages/servers/server_errors.dart';
import 'package:flumael/views/settings/pages/servers/server_sign_in.dart';
import 'package:flumael/views/settings/pages/servers/widgets/cover_source.dart';
import 'package:flumael/views/settings/pages/servers/widgets/samba_tree.dart';
import 'package:flumael/views/settings/pages/servers/widgets/server_widgets.dart';
import 'package:flumael/views/settings/pages/storage/providers/storage_picker_providers.dart';
import 'package:flumael/views/settings/widgets/settings_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The settings of one server: in a line whether it is in use, whether it
/// answers and where it is, then what the Library shows of it, how it is
/// indexed (Samba/local), its name, address and sign-in, and, last, removing
/// it.
class ServerDetailPage extends ConsumerWidget {
  final String serverId;

  const ServerDetailPage({super.key, required this.serverId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(musicServiceControllerProvider).value;
    final server = state?.servers.where((s) => s.id == serverId).firstOrNull;
    // Removed while the page was open: nothing left to show.
    if (server == null) return const Scaffold(body: PageScroll(slivers: []));
    final active = state?.currentServer?.id == server.id;
    final choose = ref.watch(folderToChooseProvider(server)).value ?? false;

    return SettingsPage(
      title: server.name,
      leading: ServerMark(server.type),
      actions: [
        if (choose)
          FlumaelButton(
            label: AppLocalizations.of(context).settingsAddChooseFolder,
            onTap: () => ServerSignIn.chooseAgain(context, ref, server),
          )
        else if (!active)
          FlumaelButton(
            label: AppLocalizations.of(context).settingsServersUse,
            onTap: () => useServer(context, ref, server),
          )
        // A phone pulls the page before down.
        else if (context.isWide)
          FlumaelButton(
            label: AppLocalizations.of(context).settingsServersRecheck,
            style: FlumaelButtonStyle.soft,
            loading: ref.watch(serverPingProvider(server)).isLoading,
            onTap: () => ref.invalidate(serverPingProvider(server)),
          ),
      ],
      line: ServerReachability(
        server: server,
        inUse: active,
        suffix: serverLocation(server),
      ),
      sections: [
        SettingsColumns(
          start: [
            if (active) _WhatToShowSection(server: server),
            if (active && (server.type == 'plex' || server.type == 'jellyfin'))
              const _FavouritesSection(),
            if (isIndexedServer(server))
              _IndexingSection(server: server, active: active),
          ],
          end: [
            _AccessForm(server: server),
            if (server.type == 'plex' || server.type == 'jellyfin')
              _AddressesSection(server: server, active: active),
            _RemoveSection(server: server),
          ],
        ),
      ],
    );
  }
}

/// Everything the server has in the Library, or only what is chosen: the same
/// choice as in the first run.
class _WhatToShowSection extends ConsumerWidget {
  final MusicServer server;

  const _WhatToShowSection({required this.server});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(collectionProvider.select((c) => c.on));
    return SettingsSection(
      title: AppLocalizations.of(context).collectionWhatToShow,
      rows: [
        if (!isIndexedServer(server))
          SettingRow(
            leading: const IconMark(AppIcons.library_music),
            title:
                activeLibraryName(ref, server) ??
                AppLocalizations.of(context).settingsServerLibraryAuto,
            description: AppLocalizations.of(context).settingsServerLibraryRow,
            control: FlumaelButton(
              label: AppLocalizations.of(context).settingsServersChange,
              style: FlumaelButtonStyle.soft,
              onTap: () => chooseLibrary(context, ref, server),
            ),
          ),
        SettingRow(
          leading: const IconMark(AppIcons.visibility),
          title: AppLocalizations.of(context).navLibrary,
          description: on
              ? AppLocalizations.of(context).collectionOnlyChosenBody
              : AppLocalizations.of(context).collectionSettingBody,
          control: ConnectedButtonGroup<bool>(
            items: [
              GroupItem(
                false,
                AppLocalizations.of(context).collectionEverything,
              ),
              GroupItem(
                true,
                AppLocalizations.of(context).collectionOnlyChosen,
              ),
            ],
            selected: on,
            onSelected: (chosen) => showWhat(context, ref, chosen: chosen),
          ),
        ),
        SettingRow(
          leading: const IconMark(AppIcons.file_open),
          title: AppLocalizations.of(context).collectionImport,
          control: FlumaelButton(
            label: AppLocalizations.of(context).collectionImportButton,
            style: FlumaelButtonStyle.soft,
            onTap: () => importCollection(context, ref, server: server.name),
          ),
        ),
      ],
    );
  }
}

/// Where the favourites are kept: on the server, for everyone with the same
/// account, or here. Kept here for the first time, they start from the
/// server's or from nothing.
class _FavouritesSection extends ConsumerStatefulWidget {
  const _FavouritesSection();

  @override
  ConsumerState<_FavouritesSection> createState() => _FavouritesSectionState();
}

class _FavouritesSectionState extends ConsumerState<_FavouritesSection> {
  /// "Here" was chosen, and not where to start from yet.
  bool _asking = false;
  bool _copying = false;

  Future<void> _here() async {
    final place = ref.read(favouritesOnDeviceProvider.notifier);
    if (await place.hasKept()) return place.keepHere();
    if (mounted) setState(() => _asking = true);
  }

  void _server() {
    setState(() => _asking = false);
    unawaited(ref.read(favouritesOnDeviceProvider.notifier).useServer());
  }

  Future<void> _start({required bool copy}) async {
    final l10n = AppLocalizations.of(context);
    final since = ref.read(favoritesRepositoryProvider).favoritedAt;
    setState(() => _copying = copy);
    try {
      await ref
          .read(favouritesOnDeviceProvider.notifier)
          .keepHere(copy: copy, since: (id) => since[id]);
      if (mounted) setState(() => _asking = false);
    } catch (e, s) {
      if (!isNetworkFailure(e)) {
        ErrorReporter.report(e, s, source: 'favourites', context: 'copying');
      }
      if (mounted) {
        unawaited(
          ErrorDialog.failure(
            context,
            l10n.favouritesCopyFailed,
            e,
            onRetry: () => unawaited(_start(copy: copy)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _copying = false);
    }
  }

  /// The server's first. [under] the words they start where the words do.
  Widget _starts(AppLocalizations l10n, {bool under = false}) => EqualButtons(
    start: under,
    children: [
      FlumaelButton(
        label: l10n.favouritesFromServer,
        style: FlumaelButtonStyle.soft,
        loading: _copying,
        onTap: () => unawaited(_start(copy: true)),
      ),
      FlumaelButton(
        label: l10n.favouritesFromNothing,
        style: FlumaelButtonStyle.soft,
        onTap: _copying ? null : () => unawaited(_start(copy: false)),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final on = ref.watch(favouritesOnDeviceProvider);
    final asking = _asking && !on;
    final here = on || asking;
    return SettingsSection(
      title: l10n.favouritesPlace,
      rows: [
        SettingRow(
          leading: const IconMark(AppIcons.favorite),
          title: l10n.favouritesWhere,
          description: here
              ? l10n.favouritesOnDeviceBody
              : l10n.favouritesOnServerBody,
          control: ConnectedButtonGroup<bool>(
            items: [
              GroupItem(false, l10n.favouritesOnServer),
              GroupItem(true, l10n.favouritesOnDevice),
            ],
            selected: here,
            onSelected: (device) {
              if (device == here || _copying) return;
              device ? unawaited(_here()) : _server();
            },
          ),
        ),
        if (asking)
          SettingRow(
            leading: const IconMark(AppIcons.content_copy),
            title: l10n.favouritesStart,
            description: l10n.favouritesStartBody,
            control: _starts(l10n),
            stacked: _starts(l10n, under: true),
          ),
      ],
    );
  }
}

/// Samba and local folders: the two options, what they do shown on a
/// folder, and the two ways to read the library again.
class _IndexingSection extends ConsumerWidget {
  final MusicServer server;
  final bool active;

  const _IndexingSection({required this.server, required this.active});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final running = ref.watch(
      localIndexingProvider.select((s) => s.isIndexing),
    );
    return SettingsSection(
      title: l10n.settingsServerIndexingSection,
      rows: indexingRows(
        l10n,
        ref.watch(indexingOptionsProvider(server.id)),
        (o) => saveIndexingOptions(ref, server.id, o),
      ),
      footnote: l10n.settingsServersIndexingFootnote,
      buttons: [
        // The one in use has its own on the page before, beside when it was
        // last read.
        if (!active)
          FlumaelButton(
            label: l10n.settingsServersUseAndUpdate,
            style: FlumaelButtonStyle.soft,
            onTap: running ? null : () => reindexServer(context, ref, server),
          ),
        FlumaelButton(
          label: l10n.settingsServersRebuild,
          style: FlumaelButtonStyle.soft,
          loading: watchIndexing(ref, server),
          onTap: running ? null : () => confirmRebuild(context, ref, server),
        ),
      ],
    );
  }
}

/// Where else the server answers: at home it has one address, outside another.
/// One is a field of the form above; from the second they are listed here.
class _AddressesSection extends ConsumerWidget {
  final MusicServer server;
  final bool active;

  const _AddressesSection({required this.server, required this.active});

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    String address,
  ) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref
          .read(musicServiceControllerProvider.notifier)
          .removeAddress(server.id, address);
    } catch (e, s) {
      final message = serverErrorText(
        l10n,
        e,
        s,
        type: server.type,
        context: 'removeAddress',
      );
      if (context.mounted) {
        unawaited(
          ErrorDialog.show(context, l10n.settingsServersAddressKept, message),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final several = server.otherUrls.isNotEmpty;
    final now = active ? ref.watch(serverAddressProvider) : null;
    return SettingsSection(
      title: l10n.settingsServerAddresses,
      rows: [
        if (several)
          for (final address in server.addresses)
            SettingRow(
              leading: const IconMark(AppIcons.link),
              title: addressLabel(address),
              description: address == now ? l10n.settingsServersInUse : null,
              control: FlumaelButton(
                label: l10n.commonRemove,
                style: FlumaelButtonStyle.soft,
                onTap: () => _remove(context, ref, address),
              ),
            ),
        SettingRow(
          leading: const IconMark(AppIcons.add),
          title: l10n.settingsServerAddAddress,
          description: l10n.settingsServerAddAddressBody,
          control: FlumaelButton(
            label: l10n.commonAdd,
            style: FlumaelButtonStyle.soft,
            onTap: () => addServerAddress(context, ref, server),
          ),
        ),
      ],
    );
  }
}

/// Removing the server, with the figures of what goes with it.
class _RemoveSection extends ConsumerWidget {
  final MusicServer server;

  const _RemoveSection({required this.server});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final (downloads, covers) = removalSizes(
      ref.watch(offlineSizesByServerProvider),
      ref.watch(imageSizesByServerProvider),
      server,
    );
    final d = formatMegabytes(downloads, locale: locale);
    final c = formatMegabytes(covers, locale: locale);
    return SettingsSection(
      rows: [
        SettingRow(
          leading: const IconMark(AppIcons.delete),
          title: l10n.settingsServerRemoveTitle,
          description: isIndexedServer(server)
              ? l10n.settingsServerRemoveNoteIndexed(d, c)
              : l10n.settingsServerRemoveNote(d, c),
          control: FlumaelButton(
            label: l10n.commonRemove,
            style: FlumaelButtonStyle.dangerSoft,
            onTap: () async {
              final navigator = Navigator.of(context);
              if (await confirmRemoveServer(context, ref, server)) {
                unawaited(navigator.maybePop());
              }
            },
          ),
        ),
      ],
    );
  }
}

/// Name, address and sign-in, edited in place. "Save" shows once something
/// differs from what is stored. An empty password keeps the stored one, which
/// the field shows as dots. A Plex server linked with a code has neither user
/// name nor password: they are asked for only by who wants them.
class _AccessForm extends ConsumerStatefulWidget {
  final MusicServer server;

  const _AccessForm({required this.server});

  @override
  ConsumerState<_AccessForm> createState() => _AccessFormState();
}

class _AccessFormState extends ConsumerState<_AccessForm> {
  late final _name = TextEditingController(text: widget.server.name);
  late final _url = TextEditingController(text: _initialAddress);
  late final _user = TextEditingController(text: widget.server.username ?? '');
  final _pass = TextEditingController();
  late SambaPath _share = SambaPath.parseUrl(widget.server.url).$2;
  bool _saving = false;

  /// Signed in with a code on Plex's page, and content with it.
  late bool _withCode =
      _type == 'plex' &&
      (widget.server.username ?? '').isEmpty &&
      (widget.server.password ?? '').isEmpty;

  String get _type => widget.server.type;

  /// Samba keeps host and share in one url; the host is edited alone.
  String get _initialAddress => _type == 'samba'
      ? SambaPath.parseUrl(widget.server.url).$1
      : widget.server.url;

  String get _composedUrl => _type == 'samba'
      ? '${_url.text.trim()}/${_share.joined}'
      : _url.text.trim();

  bool get _dirty =>
      _name.text.trim() != widget.server.name ||
      _composedUrl != widget.server.url.trim() ||
      (_type != 'local' &&
          (_user.text.trim() != (widget.server.username ?? '') ||
              _pass.text.isNotEmpty));

  @override
  void initState() {
    super.initState();
    for (final c in [_name, _url, _user, _pass]) {
      c.addListener(_changed);
    }
  }

  void _changed() => setState(() {});

  @override
  void didUpdateWidget(_AccessForm old) {
    super.didUpdateWidget(old);
    // Its addresses are changed below, not in this field.
    if (old.server.url != widget.server.url && _url.text == old.server.url) {
      _url.text = _initialAddress;
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _url, _user, _pass]) {
      c.dispose();
    }
    super.dispose();
  }

  void _reset() {
    _name.text = widget.server.name;
    _url.text = _initialAddress;
    _user.text = widget.server.username ?? '';
    _pass.clear();
    setState(() => _share = SambaPath.parseUrl(widget.server.url).$2);
  }

  Future<void> _pickFolder() async {
    final dir = await ServerSignIn.pickFolder(from: widget.server.url);
    if (dir == null || !mounted) return;
    _url.text = dir;
    // Nothing to save, and the way into it is new.
    final server = widget.server;
    if (dir == server.url &&
        (ref.read(folderToChooseProvider(server)).value ?? false)) {
      await ref
          .read(musicServiceControllerProvider.notifier)
          .reopenFolder(server.id, dir);
      if (mounted) ref.invalidate(serverPingProvider(server));
    }
  }

  Future<void> _pickShare() async {
    final picked = await pickSambaFolder(
      context,
      host: _url.text.trim(),
      username: _user.text.trim(),
      password: _pass.text.isNotEmpty
          ? _pass.text
          : (widget.server.password ?? ''),
      initial: _share,
    );
    if (picked != null && mounted) setState(() => _share = picked);
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    if (_url.text.trim().isEmpty) {
      unawaited(
        ErrorDialog.show(
          context,
          l10n.settingsServersUnsaved,
          '${_type == 'local' ? l10n.settingsServersPathRequired : l10n.settingsServersHostRequired}.',
        ),
      );
      return;
    }
    setState(() => _saving = true);
    // Read before any wait: what was asked for is saved also if the page is left.
    final controller = ref.read(musicServiceControllerProvider.notifier);
    final permissions = ref.read(permissionsProvider.notifier);
    final id = widget.server.id;
    final type = _type;
    final name = _name.text.trim();
    final url = _composedUrl;
    final user = _user.text.trim();
    final password = _pass.text;
    try {
      if (type != 'local') await permissions.beforeReaching([url]);
      await controller.updateServer(
        id: id,
        name: name.isEmpty ? null : name,
        url: url,
        username: type == 'local' ? null : user,
        password: password.isEmpty ? null : password,
      );
      if (mounted) {
        _pass.clear();
        showAppMessage(ScaffoldMessenger.of(context), l10n.settingsServerSaved);
      }
    } catch (e, s) {
      final message = serverErrorText(
        l10n,
        e,
        s,
        type: type,
        context: 'updateServer',
      );
      if (mounted) {
        unawaited(
          ErrorDialog.show(context, l10n.settingsServersUnsaved, message),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final address = _type == 'local'
        ? FlumaelTextField(
            label: l10n.settingsAddLocalPathField,
            controller: _url,
            trailing: FlumaelButton(
              label: l10n.settingsAddChoose,
              style: FlumaelButtonStyle.soft,
              size: ControlSize.l,
              onTap: _pickFolder,
            ),
          )
        : FlumaelTextField(
            label: l10n.settingsServerAddressField,
            controller: _url,
            keyboardType: TextInputType.url,
          );
    final name = FlumaelTextField(
      label: l10n.settingsServerNameField,
      controller: _name,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(l10n.settingsServerAccessSection),
        const SizedBox(height: FlumaelTokens.titleGap),
        if (widget.server.otherUrls.isEmpty)
          FieldPair(first: name, second: address)
        else
          name,
        if (_withCode) ...[
          const SizedBox(height: FlumaelTokens.itemGap),
          RowGroup(
            children: [
              SettingRow(
                leading: const IconMark(AppIcons.key),
                title: l10n.settingsServerPlexCode,
                description: l10n.settingsServerPlexCodeBody,
                control: FlumaelButton(
                  label: l10n.settingsServerUsePassword,
                  style: FlumaelButtonStyle.soft,
                  onTap: () => setState(() => _withCode = false),
                ),
              ),
              SettingRow(
                leading: const IconMark(AppIcons.refresh),
                title: l10n.settingsServerSignInAgain,
                description: l10n.settingsServerSignInAgainBody,
                control: FlumaelButton(
                  label: l10n.settingsServerNewCode,
                  style: FlumaelButtonStyle.soft,
                  onTap: () =>
                      openPage(context, PlexCodeForm(again: widget.server)),
                ),
              ),
            ],
          ),
        ] else if (_type != 'local') ...[
          const SizedBox(height: FlumaelTokens.itemGap),
          FieldPair(
            first: FlumaelTextField(
              label: l10n.settingsServersUsernameField,
              controller: _user,
              autofillHints: const [AutofillHints.username],
            ),
            second: FlumaelTextField(
              label: l10n.settingsServersPasswordField,
              controller: _pass,
              obscure: true,
              // One is stored, and it cannot be shown.
              placeholder: (widget.server.password ?? '').isEmpty
                  ? null
                  : r'********',
              autofillHints: const [AutofillHints.password],
            ),
          ),
        ],
        if (_type == 'samba') ...[
          const SizedBox(height: FlumaelTokens.itemGap),
          RowGroup(
            children: [
              SettingRow(
                leading: const IconMark(AppIcons.folder),
                title: l10n.settingsServerShareField,
                description: '/${_share.joined}',
                control: FlumaelButton(
                  label: l10n.settingsServersChangeFolder,
                  style: FlumaelButtonStyle.soft,
                  onTap: _pickShare,
                ),
              ),
            ],
          ),
        ],
        HeightFollow(
          child: !_dirty
              ? null
              : Padding(
                  padding: const EdgeInsets.only(top: FlumaelTokens.itemGap),
                  child: EqualButtons(
                    children: [
                      FlumaelButton(
                        label: l10n.commonCancel,
                        style: FlumaelButtonStyle.soft,
                        onTap: _saving ? null : _reset,
                      ),
                      FlumaelButton(
                        label: l10n.commonSave,
                        loading: _saving,
                        onTap: _save,
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}
