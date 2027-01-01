import 'dart:async';
import 'dart:math' as math;

import 'package:dart_smb2/dart_smb2.dart';
import 'package:flumael/infrastructure/servers/samba/samba_folders.dart';
import 'package:flumael/infrastructure/servers/samba/samba_path.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/permissions.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_loading.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/loading.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/settings/pages/servers/server_errors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The shares and folders of a host, as a tree that opens in its place: the
/// one pressed is the one chosen, and opens under itself. A sliver, on the
/// page's line, since a folder can hold thousands.
class SambaTree extends ConsumerStatefulWidget {
  final String host;
  final String username;
  final String password;
  final SambaPath initial;
  final ValueChanged<SambaPath> onChanged;

  /// Whether the host is being waited for.
  final ValueChanged<bool>? onReading;

  const SambaTree({
    super.key,
    required this.host,
    required this.username,
    required this.password,
    this.initial = const SambaPath(),
    required this.onChanged,
    this.onReading,
  });

  @override
  ConsumerState<SambaTree> createState() => _SambaTreeState();
}

class _SambaTreeState extends ConsumerState<SambaTree> {
  /// How far a folder stands inside the one over it, and how many times: a
  /// deep one would run out of a narrow page.
  static const double _step = 24;
  static const int _steps = 6;

  late final SambaFolders _host = ref.read(sambaFoldersProvider)(
    host: widget.host,
    user: widget.username,
    password: widget.password,
  );

  /// By their path, `''` for the host.
  final Map<String, SambaContent> _read = {};
  final Map<String, String> _errors = {};
  final Set<String> _reading = {};
  final Map<String, DateTime> _open = {};
  late SambaPath _chosen = widget.initial;

  @override
  void initState() {
    super.initState();
    // After the first build, which the one waiting for it is part of.
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    unawaited(_host.close());
    super.dispose();
  }

  /// The host, then the folders down to the one chosen before.
  Future<void> _start() async {
    if (!mounted || !await _fill(const SambaPath())) return;
    final share = _chosen.share;
    if (share == null) return;
    for (var i = 0; i <= _chosen.folders.length; i++) {
      final path = SambaPath(
        share: share,
        folders: _chosen.folders.sublist(0, i),
      );
      _open[path.joined] = DateTime.now();
      if (!mounted || !await _fill(path)) return;
    }
  }

  /// Whether [path] is known.
  Future<bool> _fill(SambaPath path) async {
    final key = path.joined;
    if (_read.containsKey(key)) return true;
    if (_reading.contains(key)) return false;
    setState(() {
      _errors.remove(key);
      _reading.add(key);
    });
    widget.onReading?.call(true);
    String? wrong;
    SambaContent? content;
    try {
      await ref.read(permissionsProvider.notifier).beforeReaching([
        widget.host,
      ], refuse: true);
      content = await _host.read(path);
    } catch (e, s) {
      if (!mounted) return false;
      final l10n = AppLocalizations.of(context);
      wrong = e is Smb2Exception && e.type == Smb2ErrorType.timeout
          ? l10n.settingsServersSmbTimeout
          : serverErrorText(
              l10n,
              e,
              s,
              // A folder that cannot be opened, on a host that answers.
              type: path.share == null ? 'samba' : 'local',
              context: 'browse share',
            );
    }
    if (!mounted) return false;
    setState(() {
      _reading.remove(key);
      if (content != null) _read[key] = content;
      if (wrong != null) _errors[key] = wrong;
      if (_open.containsKey(key)) _open[key] = DateTime.now();
    });
    if (_reading.isEmpty) widget.onReading?.call(false);
    // What cannot be opened cannot be read for its music either.
    if (wrong != null && key.isNotEmpty && _chosen.joined == key) {
      _choose(const SambaPath());
    }
    return content != null;
  }

  void _choose(SambaPath path) {
    setState(() => _chosen = path);
    widget.onChanged(path);
  }

  void _press(SambaPath path) {
    final key = path.joined;
    if (_chosen.joined == key &&
        _open.containsKey(key) &&
        !_errors.containsKey(key)) {
      setState(() => _open.remove(key));
      return;
    }
    _open.putIfAbsent(key, DateTime.now);
    _choose(path);
    unawaited(_fill(path));
  }

  List<_Row> _rows() {
    final rows = <_Row>[];
    void add(SambaPath parent, int depth) {
      final content = _read[parent.joined];
      final since = _open[parent.joined];
      for (final name in content?.folders ?? const <String>[]) {
        final path = parent.share == null
            ? SambaPath(share: name)
            : SambaPath(
                share: parent.share,
                folders: [...parent.folders, name],
              );
        rows.add(_Row(path, name, depth, since));
        if (_open.containsKey(path.joined)) add(path, depth + 1);
      }
      if (depth == 0) return;
      final wrong = _errors[parent.joined];
      final songs = content?.songs ?? 0;
      if (wrong != null || content != null && (songs > 0 || content.isEmpty)) {
        rows.add(_Row(null, wrong, depth, since, songs: songs));
      }
    }

    add(const SambaPath(), 0);
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    if (_errors[''] case final wrong?) {
      return PageSliver(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: FlumaelTokens.controlGap,
          children: [
            Semantics(
              liveRegion: true,
              child: NoteBox(wrong, icon: AppIcons.error, danger: true),
            ),
            FlumaelButton(
              label: l10n.commonTryAgain,
              style: FlumaelButtonStyle.soft,
              onTap: () => unawaited(_start()),
            ),
          ],
        ),
      );
    }
    if (!_read.containsKey('')) {
      return SliverSegments(
        itemCount: 4,
        itemBuilder: (context, i, place) => HoverRow(
          place: place,
          child: LoadingBlock(width: 120.0 + 37 * i % 70, height: 16),
        ),
      );
    }
    final rows = _rows();
    if (rows.isEmpty) {
      return PageSliver(
        child: Text(
          l10n.commonEmpty,
          style: FlumaelTokens.body(color: t.inkMuted),
        ),
      );
    }
    return SliverSegments(
      itemCount: rows.length,
      itemBuilder: (context, i, place) {
        final row = rows[i];
        final path = row.path;
        return _Arriving(
          key: ValueKey('${path?.joined ?? 'in $i'}/${row.depth}'),
          since: row.since,
          child: path == null
              ? _note(t, l10n, row, place)
              : _folder(t, row, path, place),
        );
      },
    );
  }

  double _inset(_Row row) => math.min(row.depth, _steps) * _step;

  Widget _folder(FlumaelTokens t, _Row row, SambaPath path, RowPlace place) {
    final key = path.joined;
    final open = _open.containsKey(key);
    final chosen = _chosen.joined == key;
    final ink = chosen ? t.onSecondaryContainer : t.ink;
    return Semantics(
      expanded: open,
      child: HoverRow(
        place: place,
        selected: chosen,
        onTap: () => _press(path),
        minHeight: FlumaelTokens.controlL,
        child: Row(
          children: [
            SizedBox(width: _inset(row)),
            SizedBox.square(
              dimension: 24,
              child: _reading.contains(key)
                  ? const FlumaelLoading(size: 24)
                  : SpringTo.number(
                      value: open ? 0.25 : 0,
                      builder: (context, turn, child) => Transform.rotate(
                        angle: turn * 2 * math.pi,
                        child: child,
                      ),
                      child: Icon(
                        AppIcons.chevron_right,
                        size: 22,
                        color: chosen ? ink : t.inkMuted,
                      ),
                    ),
            ),
            const SizedBox(width: FlumaelTokens.inlineGap),
            Icon(
              open ? AppIcons.folder_open : AppIcons.folder,
              size: 24,
              color: ink,
            ),
            const SizedBox(width: FlumaelTokens.controlGap),
            Expanded(
              child: Text(
                row.words!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: FlumaelTokens.labelL(color: ink),
              ),
            ),
            if (chosen) Icon(AppIcons.check, size: 22, color: ink),
          ],
        ),
      ),
    );
  }

  /// What a folder holds that is not a folder: its songs, nothing, or why it
  /// cannot be opened.
  Widget _note(
    FlumaelTokens t,
    AppLocalizations l10n,
    _Row row,
    RowPlace place,
  ) {
    final wrong = row.words;
    final color = wrong == null ? t.inkMuted : t.danger;
    return HoverRow(
      place: place,
      minHeight: FlumaelTokens.controlL,
      child: Row(
        children: [
          // Under the folders' own icons.
          SizedBox(width: _inset(row) + 24 + FlumaelTokens.inlineGap),
          Icon(
            wrong != null
                ? AppIcons.error
                : row.songs > 0
                ? AppIcons.music_note
                : AppIcons.folder_open,
            size: 24,
            color: color,
          ),
          const SizedBox(width: FlumaelTokens.controlGap),
          Expanded(
            child: Text(
              wrong ??
                  (row.songs > 0
                      ? l10n.settingsAddSongsHere(row.songs)
                      : l10n.commonEmpty),
              style: FlumaelTokens.body(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

extension on SambaContent {
  bool get isEmpty => folders.isEmpty && songs == 0;
}

/// A folder of the tree, or with no [path] what is said of the one over it.
class _Row {
  final SambaPath? path;
  final String? words;
  final int depth;
  final int songs;

  /// When the folder it is in was opened.
  final DateTime? since;

  const _Row(this.path, this.words, this.depth, this.since, {this.songs = 0});
}

/// Fades in with the folder it belongs to, and is simply there when it is only
/// scrolled to.
class _Arriving extends StatefulWidget {
  final DateTime? since;
  final Widget child;

  const _Arriving({super.key, required this.since, required this.child});

  @override
  State<_Arriving> createState() => _ArrivingState();
}

class _ArrivingState extends State<_Arriving>
    with SingleTickerProviderStateMixin {
  AnimationController? _run;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final since = widget.since;
    if (_run != null ||
        since == null ||
        DateTime.now().difference(since) > FlumaelMotion.swapIn) {
      return;
    }
    _run = AnimationController(
      vsync: this,
      duration: FlumaelMotion.swap(context, FlumaelMotion.swapIn),
    )..forward();
  }

  @override
  void dispose() {
    _run?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _run ?? kAlwaysCompleteAnimation,
    child: widget.child,
  );
}

/// The tree on its own, scrolling in the height it is given and no taller than
/// what it holds.
class SambaTreeBox extends StatelessWidget {
  final SambaTree tree;
  final EdgeInsets padding;

  const SambaTreeBox({
    super.key,
    required this.tree,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) => PageInset(
    inset: 0,
    child: CustomScrollView(
      shrinkWrap: true,
      slivers: [SliverPadding(padding: padding, sliver: tree)],
    ),
  );
}

/// Picks a new share/folder for an existing Samba server, in the sheet.
/// Resolves to the chosen path, or null.
Future<SambaPath?> pickSambaFolder(
  BuildContext context, {
  required String host,
  required String username,
  required String password,
  required SambaPath initial,
}) {
  var current = initial;
  return showFlumaelSheet<SambaPath>(
    context,
    builder: (context) {
      final l10n = AppLocalizations.of(context);
      return StatefulBuilder(
        builder: (context, setSheet) => FlumaelSheetBody(
          title: l10n.settingsServersChooseShareTitle,
          body: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 420),
            child: SambaTreeBox(
              tree: SambaTree(
                host: host,
                username: username,
                password: password,
                initial: initial,
                onChanged: (p) => setSheet(() => current = p),
              ),
            ),
          ),
          actions: [
            FlumaelButton(
              label: l10n.commonCancel,
              style: FlumaelButtonStyle.soft,
              onTap: () => Navigator.pop(context),
            ),
            FlumaelButton(
              label: l10n.settingsAddUseThisFolder,
              onTap: current.share == null
                  ? null
                  : () => Navigator.pop(context, current),
            ),
          ],
        ),
      );
    },
  );
}
