import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/server_ping_provider.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/fill_level.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_loading.dart';
import 'package:flumael/shared/widgets/flumael/on_edge.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/icons/server_mark.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_rounded.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/settings/pages/servers/providers/server_settings_providers.dart';
import 'package:flumael/views/settings/pages/servers/server_actions.dart';
import 'package:flumael/views/settings/pages/servers/widgets/server_swap.dart';
import 'package:flumael/views/settings/widgets/settings_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

/// Opens a server's own page.
void openServerPage(BuildContext context, MusicServer server) => context
    .pushNamed('settings_server_detail', pathParameters: {'id': server.id});

/// Whether [server] is being indexed now.
bool watchIndexing(WidgetRef ref, MusicServer server) => ref.watch(
  localIndexingProvider.select(
    (s) => s.isIndexing && s.activeServerId == server.id,
  ),
);

/// Whether the server answered its last check, in a word; before it, where it
/// is asked, whether it is the one [inUse].
class ServerReachability extends ConsumerWidget {
  final MusicServer server;
  final String? suffix;
  final bool? inUse;

  const ServerReachability({
    super.key,
    required this.server,
    this.suffix,
    this.inUse,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final ping = ref.watch(serverPingProvider(server));
    final ok = ping.isLoading ? null : !ping.hasError && (ping.value ?? false);
    final word = switch (ok) {
      null => l10n.settingsServersChecking,
      true => l10n.settingsServersReachable,
      false => l10n.settingsServersUnreachable,
    };
    final t = FlumaelTokens.of(context);
    return Text.rich(
      TextSpan(
        children: [
          if (inUse case final inUse?)
            TextSpan(
              text:
                  '${inUse ? l10n.settingsServersInUse : l10n.settingsServersNotInUse}, ',
            ),
          TextSpan(
            text: inUse == null ? word : word.toLowerCase(),
            style: TextStyle(color: ok == false ? t.danger : null),
          ),
          if (suffix != null)
            TextSpan(
              text: ', $suffix',
              style: TextStyle(color: t.inkMuted),
            ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: FlumaelTokens.meta(color: t.inkMuted),
    );
  }
}

/// When a Samba/local library was last indexed and how, or which library
/// of a Plex/Jellyfin server is played.
String? serverDetailLine(
  AppLocalizations l10n,
  WidgetRef ref,
  MusicServer server,
) {
  if (isIndexedServer(server)) {
    final at = ref.watch(
      localIndexingProvider.select((s) => s.lastIndexedAt[server.id]),
    );
    return indexedAtLabel(l10n, at);
  }
  final name = activeLibraryName(ref, server);
  return name == null ? null : l10n.settingsServersLibraryNamed(name);
}

/// The name of the library played on the server in use: the chosen one,
/// or the first music library when none was chosen.
String? activeLibraryName(WidgetRef ref, MusicServer server) {
  final libs = ref.watch(activeLibrariesProvider).value;
  if (libs == null || libs.isEmpty) return null;
  final chosen = libs.where((l) => l.id == server.libraryId);
  if (chosen.isNotEmpty) return chosen.first.name;
  final music = libs.where((l) => l.type.name == 'music');
  return music.isEmpty ? null : music.first.name;
}

/// The server in use, one shape in slices: who it is, its page behind it, what
/// it holds, a slice for each figure, and what is played from it with the way
/// to change that.
class ActiveServerSection extends ConsumerWidget {
  final MusicServer server;
  final VoidCallback onRecheck;

  const ActiveServerSection({
    super.key,
    required this.server,
    required this.onRecheck,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    return SettingsSection(
      title: l10n.settingsServersInUse,
      action: l10n.settingsServersRecheck,
      onAction: onRecheck,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: FlumaelTokens.segmentGap,
        children: [
          ServerSpot(
            server: server,
            corners: RowPlace.first.corners(serverCorner),
            child: Segment(
              place: RowPlace.first,
              corner: serverCorner,
              child: HoverRow(
                minHeight: serverMarkSize + 2 * FlumaelTokens.rowInset,
                onTap: () => openServerPage(context, server),
                child: Row(
                  children: [
                    ServerMark(server.type, size: serverMarkSize),
                    const SizedBox(width: FlumaelTokens.itemGap),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TitleText(server.name, role: TitleRole.section),
                          const SizedBox(height: 2),
                          ServerReachability(
                            server: server,
                            suffix: serverLocation(server),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: FlumaelTokens.controlGap),
                    Icon(AppIcons.chevron_right, size: 22, color: t.inkMuted),
                  ],
                ),
              ),
            ),
          ),
          for (final slice in serverSlices(server)) SwapRest(child: slice),
        ],
      ),
    );
  }
}

/// The marks of the server in use and of its library, the first and the last
/// slice of its shape.
const double serverMarkSize = 56;

/// That of a server not in use.
const double smallServerMark = 40;

/// Half the mark and what is round it.
const double serverCorner = serverMarkSize / 2 + FlumaelTokens.rowInset;

/// What follows who the server in use is: its figures, which grow while it is
/// read, and what is played from it with the way to change that.
List<Widget> serverSlices(MusicServer server) => [
  const _Counts(),
  _LibrarySlice(server: server),
];

/// What is played from the server in use, and the way to change it. While a
/// library is read again the slice is itself the bar: a colour goes across it,
/// its words say how far it is, and *Stop* stands in the place of *Update*.
class _LibrarySlice extends ConsumerWidget {
  final MusicServer server;

  const _LibrarySlice({required this.server});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final indexed = isIndexedServer(server);
    final indexing = watchIndexing(ref, server);
    return Segment(
      place: RowPlace.last,
      corner: serverCorner,
      child: _Filling(
        server: server,
        ground: FillLevel.segment(context),
        child: HoverRow(
          // [_Filling] paints it.
          color: Colors.transparent,
          minHeight: serverMarkSize + 2 * FlumaelTokens.rowInset,
          child: Row(
            children: [
              const IconMark(
                AppIcons.library_music,
                size: serverMarkSize,
                part: 0.5,
              ),
              const SizedBox(width: FlumaelTokens.itemGap),
              Expanded(
                child: indexing
                    ? const _IndexingWords()
                    : SettingWords(
                        title: indexed
                            ? l10n.navLibrary
                            : activeLibraryName(ref, server) ??
                                  l10n.settingsServerLibraryAuto,
                        description: indexed
                            ? serverDetailLine(l10n, ref, server)
                            : l10n.settingsServerLibraryRow,
                      ),
              ),
              const SizedBox(width: FlumaelTokens.controlGap),
              FlumaelButton(
                label: indexing
                    ? l10n.commonStop
                    : indexed
                    ? l10n.settingsServersUpdate
                    : l10n.settingsServersChange,
                style: FlumaelButtonStyle.soft,
                onTap: indexing
                    ? () => confirmStopIndexing(context, ref)
                    : indexed
                    ? () => reindexServer(context, ref, server)
                    : () => chooseLibrary(context, ref, server),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The run's words: what it is doing, and how many songs it has read.
class _IndexingWords extends ConsumerWidget {
  const _IndexingWords();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final (scanned, total) = ref.watch(
      localIndexingProvider.select((s) => (s.scanned, s.total)),
    );
    final nf = NumberFormat.decimalPattern(l10n.localeName);
    // While the folders are walked the total grows and nothing is read yet.
    return scanned == 0
        ? SettingWords(
            title: l10n.settingsServersScanning,
            description: l10n.settingsServersFilesFound(total),
          )
        : SettingWords(
            title: l10n.settingsServersUpdating,
            description: l10n.settingsServersSongsRead(
              nf.format(scanned),
              nf.format(total),
            ),
          );
  }
}

/// The ground of a server's library slice, and over it how far its reading is.
/// When it ends the colour goes to the end and fades; stopped, it fades where
/// it is.
class _Filling extends ConsumerWidget implements SegmentRow {
  final MusicServer server;
  final Color ground;
  final Widget child;

  const _Filling({
    required this.server,
    required this.ground,
    required this.child,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final indexing = watchIndexing(ref, server);
    final (reading, progress) = ref.watch(
      localIndexingProvider.select((s) => (s.scanned > 0, s.progress)),
    );
    final on = indexing && reading;
    final colour = FlumaelTokens.of(context).secondaryContainer;
    return Semantics(
      value: on ? '${(progress * 100).floor()}%' : null,
      child: SpringTo.number(
        value: reading || indexing ? progress : 1,
        spring: FlumaelSprings.calm,
        builder: (context, share, child) => TweenAnimationBuilder<double>(
          tween: Tween(end: on ? 1 : 0),
          duration: FlumaelMotion.swap(context, FlumaelMotion.state),
          builder: (context, shown, child) => CustomPaint(
            painter: _FillPainter(
              ground: ground,
              colour: colour.withValues(alpha: colour.a * shown),
              share: share,
              direction: Directionality.of(context),
            ),
            child: child,
          ),
          child: child,
        ),
        child: child,
      ),
    );
  }
}

class _FillPainter extends CustomPainter {
  final Color ground;
  final Color colour;
  final double share;
  final TextDirection direction;

  const _FillPainter({
    required this.ground,
    required this.colour,
    required this.share,
    required this.direction,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final shape = RowPlace.last
        .corners(serverCorner)
        .toRRect(Offset.zero & size);
    drawRounded(canvas, shape, Paint()..color = ground);
    if (colour.a == 0 || share <= 0) return;
    final width = size.width * share.clamp(0.0, 1.0);
    canvas
      ..save()
      ..clipRect(
        direction == TextDirection.ltr
            ? Rect.fromLTWH(0, 0, width, size.height)
            : Rect.fromLTWH(size.width - width, 0, width, size.height),
      );
    drawRounded(canvas, shape, Paint()..color = colour);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FillPainter old) =>
      old.ground != ground ||
      old.colour != colour ||
      old.share != share ||
      old.direction != direction;
}

/// How many albums, artists and songs the server in use holds, a slice each.
class _Counts extends ConsumerWidget {
  const _Counts();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final nf = NumberFormat.decimalPattern(l10n.localeName);
    final counts = ref.watch(activeLibraryCountsProvider).value;
    String n(int? v) => v == null ? '—' : nf.format(v);
    final figures = [
      (
        AppIcons.album,
        n(counts?.albums),
        l10n.figureAlbums(counts?.albums ?? 2),
      ),
      (
        AppIcons.person,
        n(counts?.artists),
        l10n.figureArtists(counts?.artists ?? 2),
      ),
      (
        AppIcons.music_note,
        n(counts?.songs),
        l10n.figureSongs(counts?.songs ?? 2),
      ),
    ];
    return Row(
      spacing: FlumaelTokens.segmentGap,
      children: [
        for (final (icon, value, name) in figures)
          Expanded(
            child: _Figure(icon: icon, value: value, name: name),
          ),
      ],
    );
  }
}

/// A figure and what it counts, a slice of a shape: beside its mark, or under
/// it where the slice is narrow.
class _Figure extends StatelessWidget {
  final IconData icon;
  final String value;
  final String name;

  const _Figure({required this.icon, required this.value, required this.name});

  /// The least width of the words beside the mark.
  static const double _words = 88;

  @override
  Widget build(BuildContext context) => Segment(
    place: RowPlace.middle,
    corner: FlumaelShape.pane,
    child: MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: FlumaelTokens.rowInset),
        child: LayoutBuilder(
          builder: (context, c) {
            final beside =
                c.maxWidth >=
                40 +
                    FlumaelTokens.controlGap +
                    MediaQuery.textScalerOf(context).scale(_words);
            final mark = IconMark(icon);
            final words = _say(context);
            return beside
                ? Row(
                    children: [
                      mark,
                      const SizedBox(width: FlumaelTokens.controlGap),
                      Expanded(child: words),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: FlumaelTokens.controlGap,
                    children: [mark, words],
                  );
          },
        ),
      ),
    ),
  );

  Widget _say(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // Whatever the size of the text, as tall as those beside it.
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: TitleText(value, role: TitleRole.headline),
      ),
      Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: FlumaelTokens.meta(color: FlumaelTokens.of(context).inkMuted),
      ),
    ],
  );
}

/// The height of a server's row: its mark 16 from every side.
const double serverRowHeight = smallServerMark + 2 * FlumaelTokens.rowInset;

class _ServerWords extends StatelessWidget {
  final MusicServer server;

  /// It is being switched to: said in place of its last check.
  final bool connecting;

  const _ServerWords({required this.server, required this.connecting});

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          server.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: FlumaelTokens.titleM(color: t.ink),
        ),
        const SizedBox(height: 2),
        if (connecting)
          Text(
            AppLocalizations.of(context).roomConnecting,
            style: FlumaelTokens.meta(color: t.inkMuted),
          )
        else
          ServerReachability(server: server, suffix: serverLocation(server)),
      ],
    );
  }
}

/// A saved server that is not in use: the row opens its page, "Use"
/// switches to it. One that did not answer is asked again instead.
class ServerRow extends ConsumerStatefulWidget {
  final MusicServer server;
  final FlumaelButtonStyle style;

  const ServerRow({
    super.key,
    required this.server,
    this.style = FlumaelButtonStyle.soft,
  });

  @override
  ConsumerState<ServerRow> createState() => _ServerRowState();
}

class _ServerRowState extends ConsumerState<ServerRow> {
  bool _connecting = false;

  Future<void> _use() async {
    setState(() => _connecting = true);
    await useServer(context, ref, widget.server);
    if (mounted) setState(() => _connecting = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final server = widget.server;
    final ping = ref.watch(serverPingProvider(server));
    final reachable = ping.value ?? false;
    // Checked and away; kept while it is asked again.
    final away = ping.hasError || ping.value == false;
    return HoverRow(
      minHeight: serverRowHeight,
      onTap: () => openServerPage(context, server),
      child: Row(
        children: [
          AnimatedSwitcher(
            duration: FlumaelMotion.swap(context, FlumaelMotion.swapIn),
            child: _connecting
                ? const FlumaelLoading()
                : ServerMark(server.type),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _ServerWords(server: server, connecting: _connecting),
          ),
          const SizedBox(width: FlumaelTokens.controlGap),
          OnEdge.button(
            style: away && !_connecting
                ? FlumaelButtonStyle.soft
                : widget.style,
            child: away && !_connecting
                ? FlumaelButton(
                    label: l10n.commonTryAgain,
                    style: FlumaelButtonStyle.soft,
                    loading: ping.isLoading,
                    onTap: () => ref.invalidate(serverPingProvider(server)),
                  )
                : FlumaelButton(
                    label: l10n.settingsServersUse,
                    style: widget.style,
                    onTap: reachable && !_connecting ? _use : null,
                  ),
          ),
          // As far from the side as from above and below.
          const SizedBox(
            width:
                (serverRowHeight - FlumaelTokens.controlM) / 2 -
                FlumaelTokens.rowInset,
          ),
        ],
      ),
    );
  }
}
