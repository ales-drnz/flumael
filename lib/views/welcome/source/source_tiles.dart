import 'dart:math' as math;

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/field_pair.dart';
import 'package:flumael/shared/widgets/flumael/flumael_loading.dart';
import 'package:flumael/shared/widgets/flumael/flumael_text_field.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/server_mark.dart';
import 'package:flumael/shared/widgets/permissions/permission_figure.dart';
import 'package:flumael/shared/widgets/permissions/permission_pass.dart';
import 'package:flumael/shared/widgets/permissions/permission_words.dart';
import 'package:flumael/shared/widgets/wall/wall_grid.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/settings/pages/servers/server_actions.dart';
import 'package:flumael/views/settings/pages/servers/server_errors.dart';
import 'package:flumael/views/settings/pages/servers/widgets/samba_tree.dart';
import 'package:flumael/views/welcome/source/connecting.dart';
import 'package:material_ui/material_ui.dart';

/// The four sources, each over four squares of the wall. They are the same
/// tiles to the end: the letters of a code, the servers of an account, or the
/// one that was pressed, grown to hold what it asks.
class SourceTiles extends StatelessWidget {
  final WallGrid grid;
  final Connecting ask;

  /// The room a tile that holds a list may take, down to the button.
  final double room;

  const SourceTiles({
    super.key,
    required this.grid,
    required this.ask,
    required this.room,
  });

  static const _sources = ['plex', 'jellyfin', 'samba', 'local'];

  static const double _sign = 36;

  /// Two lines of each of a source's words.
  static double _words(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return 2 * (scaler.scale(16) * 1.25 + scaler.scale(14) * 1.3) + 2;
  }

  /// Whether the words are too large to stand under their sign.
  static bool _large(BuildContext context, WallGrid grid) =>
      MediaQuery.textScalerOf(context).scale(16) > 21 ||
      _words(context) + _sign + 24 > 2 * grid.pitch - grid.gap;

  /// The rows a source takes.
  static int _tall(BuildContext context, WallGrid grid) =>
      !_large(context, grid)
      ? grid.low
            ? 1
            : 2
      : math.max(2, grid.rowsFor(_words(context) + 8));

  /// Where each tile stands now, null for one that is not there.
  static List<Rect?> placesOf(
    BuildContext context,
    WallGrid grid,
    Connecting ask,
    double room,
  ) {
    final count = switch (ask.step) {
      SourceStep.servers => ask.servers.length,
      SourceStep.libraries => ask.libraries.length,
      SourceStep.choose => _sources.length,
      SourceStep.plex => 4,
      _ => null,
    };
    if (count == null) {
      return [
        for (final s in _sources)
          s == ask.type ? _grown(context, grid, ask, room) : null,
      ];
    }
    final letters = ask.step == SourceStep.plex;
    if (letters) {
      // Two buttons are under them.
      final free = room - FlumaelTokens.controlGap - FlumaelTokens.controlM;
      final small =
          grid.low || grid.columns < 8 || 2 * grid.pitch - grid.gap > free;
      final top = _topOf(grid, small ? 1 : 2, free);
      return [
        for (var i = 0; i < _sources.length; i++)
          small
              // One row, as it is read.
              ? grid.rect((grid.columns ~/ 2 - 2 + i, top))
              : grid.rect(
                  (grid.columns ~/ 2 - 4 + 2 * i, top),
                  across: 2,
                  down: 2,
                ),
      ];
    }
    // The first question has no button under it.
    final free = ask.step == SourceStep.choose
        ? grid.window.height - grid.top - 2 * grid.gap
        : room;
    return [
      for (var i = 0; i < math.max(count, _sources.length); i++)
        if (i >= count) null else _one(context, grid, i, count, free),
    ];
  }

  /// The first row of what is [down] tall: one is left free over it where all
  /// of it still has room.
  static int _topOf(WallGrid grid, int down, double room) =>
      !grid.low && (1 + down) * grid.pitch - grid.gap <= room ? 1 : 0;

  /// The place of one tile of [count], in the [room] they all have.
  static Rect _one(
    BuildContext context,
    WallGrid grid,
    int i,
    int count,
    double room,
  ) {
    final large = _large(context, grid);
    // Two rows of the usual ones would run out of a window that is not tall.
    final short =
        grid.wide &&
        !large &&
        count > grid.columns ~/ 2 &&
        4 * grid.pitch - grid.gap > room;
    // Lying ones hold large words, and stand where there is little height.
    final lies = grid.low || large || short;
    final across = grid.low || short
        ? grid.columns ~/ 2
        : large
        ? math.min(4, grid.columns)
        : 2;
    final down = short ? 1 : _tall(context, grid);
    final most = grid.columns ~/ across;
    final perRow = count <= most
        ? count
        : count == 4
        ? math.min(2, most)
        : most;
    final row = i ~/ perRow;
    final here = math.min(perRow, count - row * perRow);
    final left = grid.wide ? (grid.columns - here * across) ~/ 2 : 0;
    final top = lies
        ? 0
        : _topOf(grid, ((count - 1) ~/ perRow + 1) * down, room);
    return grid.rect(
      (left + i % perRow * across, top + row * down),
      across: across,
      down: down,
    );
  }

  /// The one that was pressed, as tall as what it holds.
  static Rect _grown(
    BuildContext context,
    WallGrid grid,
    Connecting ask,
    double room,
  ) {
    final across = grid.wide ? (grid.low ? 6 : 4) : grid.columns;
    final columns = math.min(across, grid.columns);
    final width = columns * grid.pitch - grid.gap;
    final scaler = MediaQuery.textScalerOf(context);
    final field =
        scaler.scale(12) * 1.4 +
        6 +
        math.max(FlumaelTokens.controlXL, scaler.scale(24) + 4);
    final pair = FieldPair.fits(context, width - 2 * FlumaelTokens.itemGap)
        ? 1
        : 2;
    final fields = switch (ask.step) {
      SourceStep.address => 1,
      SourceStep.user => pair,
      SourceStep.network || SourceStep.account => 1 + pair,
      _ => 0,
    };
    // What is written under a field: a line, or two of large words.
    final under =
        ask.problem != null && ask.problem!.place != SignInErrorPlace.form ||
            ask.step == SourceStep.address
        ? 6 + scaler.scale(12) * 1.4 * 2
        : 0;
    final down = switch (ask.step) {
      SourceStep.permission => grid.rowsFor(
        _Permission.isFlat(context)
            ? 16 + _lineHeight(context, ask, _Permission.wordsOf(width))
            : PermissionFigure.height +
                  2 * FlumaelTokens.itemGap +
                  _lineHeight(context, ask, width - 2 * FlumaelTokens.itemGap),
      ),
      SourceStep.share => math.max(3, ((room + grid.gap) / grid.pitch).floor()),
      SourceStep.folder || SourceStep.reading => _tall(context, grid),
      _ => math.max(
        2,
        grid.rowsFor(fields * (field + FlumaelTokens.itemGap) + 16 + under),
      ),
    };
    final top = grid.wide ? _topOf(grid, down, room) : 0;
    return grid.rect(
      ((grid.columns - columns) ~/ 2, ask.step == SourceStep.share ? 0 : top),
      across: columns,
      down: down,
    );
  }

  /// The words under a permission's picture, in a tile [width] wide.
  static double _lineHeight(
    BuildContext context,
    Connecting ask,
    double width,
  ) {
    final line = ask.pass.line(
      AppLocalizations.of(context),
      deviceKind(context),
    );
    if (line == null) return 0;
    final painter = TextPainter(
      text: TextSpan(text: line, style: FlumaelTokens.body()),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: width);
    final height = painter.height;
    painter.dispose();
    return height;
  }

  /// [r] in squares of [grid], from the middle of the window and the first row.
  static Rect _squares(WallGrid grid, Rect r) {
    // They stand on whole squares: what is over is the division's.
    double whole(double v) => (v / grid.pitch).roundToDouble();
    return Rect.fromLTWH(
      whole(r.left - (grid.window.width + grid.gap) / 2),
      whole(r.top - grid.top),
      whole(r.width + grid.gap),
      whole(r.height + grid.gap),
    );
  }

  static Rect _pixels(WallGrid grid, Rect r) => Rect.fromLTWH(
    grid.window.width / 2 + grid.gap / 2 + r.left * grid.pitch,
    grid.top + r.top * grid.pitch,
    r.width * grid.pitch - grid.gap,
    r.height * grid.pitch - grid.gap,
  );

  bool get _isForm => switch (ask.step) {
    SourceStep.address ||
    SourceStep.user ||
    SourceStep.account ||
    SourceStep.network ||
    SourceStep.permission ||
    SourceStep.share => true,
    _ => false,
  };

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final places = placesOf(context, grid, ask, room);
    final corner = BorderRadius.circular(grid.corner);
    final code = ask.step == SourceStep.plex ? ask.code : null;
    final tiles = Stack(
      children: [
        for (final (i, place) in places.indexed)
          SpringTo<Rect>(
            key: ValueKey(i),
            // In squares, from the middle: a window that changes takes them
            // along with the wall, and only another place is travelled to.
            // One that goes stays where it was.
            value: _squares(
              grid,
              place ?? _one(context, grid, i, math.max(4, i + 1), room),
            ),
            lerp: (a, b, v) => Rect.lerp(a, b, v)!,
            spring: FlumaelSprings.calm,
            builder: (context, rect, child) =>
                Positioned.fromRect(rect: _pixels(grid, rect), child: child!),
            child: IgnorePointer(
              ignoring: place == null,
              child: ExcludeFocus(
                excluding: place == null,
                child: AnimatedOpacity(
                  opacity: place == null ? 0 : 1,
                  duration: FlumaelMotion.swap(context, FlumaelMotion.swapIn),
                  child: AnimatedContainer(
                    duration: FlumaelMotion.state,
                    decoration: BoxDecoration(
                      // A field has to be seen on it.
                      color: _isForm ? t.surface : t.surfaceContainerHighest,
                      borderRadius: corner,
                    ),
                    child: ClipRRect(
                      borderRadius: corner,
                      child: AnimatedSwitcher(
                        duration: FlumaelMotion.swap(
                          context,
                          const Duration(milliseconds: 260),
                        ),
                        reverseDuration: FlumaelMotion.swap(
                          context,
                          const Duration(milliseconds: 100),
                        ),
                        switchInCurve: const Interval(0.35, 1),
                        child: KeyedSubtree(
                          key: ValueKey(ask.step),
                          child: place == null
                              ? const SizedBox.expand()
                              : _inside(l10n, i, place),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
    return ask.step == SourceStep.plex
        ? Semantics(
            liveRegion: true,
            // Read one by one, not as a word.
            label: code == null
                ? null
                : l10n.welcomeCodeLetters(code.split('').join(' ')),
            excludeSemantics: true,
            child: tiles,
          )
        : tiles;
  }

  Widget _inside(AppLocalizations l10n, int i, Rect place) {
    Widget choice({
      required String mark,
      required String title,
      required String line,
      bool busy = false,
      VoidCallback? onTap,
    }) => _Choice(
      mark: mark,
      title: title,
      line: line,
      place: place.size,
      corner: grid.corner,
      busy: busy,
      onTap: onTap,
    );
    switch (ask.step) {
      case SourceStep.choose:
        final type = _sources[i];
        return choice(
          mark: type,
          title: sourceTitle(l10n, type),
          line: switch (type) {
            'plex' => l10n.settingsAddPlexHint,
            'jellyfin' => l10n.settingsAddJellyfinHint,
            'samba' => l10n.settingsAddSambaHint,
            _ => l10n.settingsAddLocalHint,
          },
          onTap: () => ask.choose(type),
        );
      case SourceStep.plex:
        return _Letter(ask.code?.characters.elementAtOrNull(i));
      case SourceStep.servers:
        final server = ask.servers[i];
        final busy = ask.busy && ask.chosen == server.id;
        return choice(
          mark: 'plex',
          title: server.name,
          line: busy
              ? l10n.welcomeConnecting
              : server.owned
              ? l10n.welcomeServerOwn
              : l10n.welcomeServerShared,
          busy: busy,
          onTap: ask.busy ? null : () => ask.useServer(server),
        );
      case SourceStep.libraries:
        final library = ask.libraries[i];
        return choice(
          mark: ask.type!,
          title: library.name,
          line: '',
          busy: ask.busy && ask.chosen == library.id,
          onTap: ask.busy ? null : () => ask.useLibrary(library),
        );
      case SourceStep.folder || SourceStep.reading:
        final name = ask.folder.split(RegExp(r'[/\\]')).last;
        final none = ask.read && ask.albums.isEmpty;
        return Semantics(
          liveRegion: none,
          child: choice(
            mark: ask.type!,
            title: name.isEmpty ? ask.folder : name,
            line: ask.step == SourceStep.folder
                ? ask.folder
                : none
                ? l10n.welcomeNothingFound
                : ask.songs == 0
                ? l10n.welcomeReading
                : l10n.welcomeFound(ask.songs),
            busy: ask.busy || ask.step == SourceStep.reading && !ask.read,
          ),
        );
      case SourceStep.share:
        return SizedBox.fromSize(
          size: place.size,
          child: OverflowBox(
            minWidth: place.width,
            maxWidth: place.width,
            minHeight: place.height,
            maxHeight: place.height,
            alignment: Alignment.topCenter,
            child: Align(
              alignment: Alignment.topCenter,
              child: SambaTreeBox(
                padding: const EdgeInsets.all(FlumaelTokens.itemGap),
                tree: SambaTree(
                  host: ask.address.text.trim(),
                  username: ask.user.text.trim(),
                  password: ask.password.text,
                  initial: ask.share,
                  onChanged: ask.browse,
                ),
              ),
            ),
          ),
        );
      case SourceStep.permission:
        return _box(place.size, _Permission(ask));
      case _:
        return _box(place.size, _form(l10n));
    }
  }

  /// As large as it ends, whatever the tile is on its way.
  Widget _box(Size place, Widget child) => OverflowBox(
    minWidth: place.width,
    maxWidth: place.width,
    minHeight: 0,
    maxHeight: place.height,
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(FlumaelTokens.itemGap),
      child: child,
    ),
  );

  Widget _form(AppLocalizations l10n) {
    final step = ask.step;
    String? wrong(SignInErrorPlace place) =>
        ask.problem?.place == place ? ask.problem!.words : null;
    final hasAddress = step != SourceStep.user;
    final alone = step == SourceStep.address;
    return AutofillGroup(
      onDisposeAction: AutofillContextAction.cancel,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: FlumaelTokens.itemGap,
        children: [
          if (hasAddress)
            FlumaelTextField(
              label: l10n.settingsServerAddressField,
              controller: ask.address,
              placeholder: switch (step) {
                SourceStep.network => 'nas.local',
                SourceStep.address => 'http://192.168.1.10:8096',
                _ => 'http://192.168.1.10:32400',
              },
              help: alone ? l10n.welcomeAddressHelp : null,
              error: wrong(SignInErrorPlace.address),
              readOnly: ask.busy,
              autofocus: true,
              keyboardType: TextInputType.url,
              autofillHints: const [AutofillHints.url],
              textInputAction: alone
                  ? TextInputAction.go
                  : TextInputAction.next,
              onChanged: (_) => ask.mend(),
              onSubmitted: alone ? (_) => ask.act() : null,
            ),
          if (!alone)
            FieldPair(
              first: FlumaelTextField(
                label: l10n.settingsServersUsernameField,
                controller: ask.user,
                error: wrong(SignInErrorPlace.user),
                readOnly: ask.busy,
                autofocus: !hasAddress,
                autofillHints: const [AutofillHints.username],
                textInputAction: TextInputAction.next,
                onChanged: (_) => ask.mend(),
              ),
              second: FlumaelTextField(
                label: l10n.settingsServersPasswordField,
                controller: ask.password,
                obscure: true,
                error: wrong(SignInErrorPlace.password),
                readOnly: ask.busy,
                autofillHints: const [AutofillHints.password],
                textInputAction: TextInputAction.go,
                onChanged: (_) => ask.mend(),
                onSubmitted: (_) => ask.act(),
              ),
            ),
        ],
      ),
    );
  }
}

/// What the system is asked for: the picture, and why.
class _Permission extends StatelessWidget {
  final Connecting ask;

  const _Permission(this.ask);

  /// Little height: the words are beside the picture, or the button would
  /// cover them.
  static bool isFlat(BuildContext context) =>
      WallGrid.isLow(MediaQuery.sizeOf(context));

  /// The room of the words beside the picture, in a tile [width] wide.
  static double wordsOf(double width) =>
      (width - 3 * FlumaelTokens.itemGap) / 2;

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final line = ask.pass.line(
      AppLocalizations.of(context),
      deviceKind(context),
    );
    final flat = isFlat(context);
    final figure = PermissionFigure(
      stage: ask.permission ?? PassStage.open,
      what: ask.pass.what,
      type: ask.type!,
      boxed: false,
      flat: flat,
    );
    final words = line == null
        ? null
        : Semantics(
            liveRegion: true,
            child: Text(
              line,
              textAlign: flat ? TextAlign.start : TextAlign.center,
              style: FlumaelTokens.body(color: t.inkMuted),
            ),
          );
    return flat
        ? Row(
            spacing: FlumaelTokens.itemGap,
            children: [
              Expanded(child: figure),
              if (words != null) Expanded(child: words),
            ],
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [figure, ?words],
          );
  }
}

/// A source, a server or a folder: its sign over its words, or beside them.
class _Choice extends StatelessWidget {
  final String mark;
  final String title;
  final String line;
  final Size place;
  final double corner;
  final bool busy;
  final VoidCallback? onTap;

  const _Choice({
    required this.mark,
    required this.title,
    required this.line,
    required this.place,
    required this.corner,
    required this.busy,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final tall = place.height > 200;
    final pad = tall ? 20.0 : 12.0;
    final lies = place.width > 1.3 * place.height;
    final sign = tall
        ? 72.0
        : place.height < 160
        ? SourceTiles._sign
        : 44.0;
    final mark = busy
        ? SizedBox.square(
            dimension: sign,
            child: const Center(child: FlumaelLoading(size: 36)),
          )
        : ServerMark(this.mark, size: sign);
    final words = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 2,
      children: [
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: FlumaelTokens.text(
            tall ? 20 : 16,
            color: t.ink,
            weight: FontWeight.w600,
            height: 1.25,
          ),
        ),
        if (line.isNotEmpty)
          Text(
            line,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: FlumaelTokens.text(14, color: t.inkMuted, height: 1.3),
          ),
      ],
    );
    final box = Padding(
      // Large words need what is over and under them.
      padding: EdgeInsets.symmetric(horizontal: pad, vertical: lies ? 4 : pad),
      child: lies
          ? Row(
              spacing: pad,
              children: [
                mark,
                Expanded(child: words),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(alignment: Alignment.topLeft, child: mark),
                const Spacer(),
                words,
              ],
            ),
    );
    return OverflowBox(
      minWidth: place.width,
      maxWidth: place.width,
      minHeight: place.height,
      maxHeight: place.height,
      child: onTap == null
          ? MergeSemantics(child: box)
          : Pressable(
              onTap: onTap,
              shape: ControlShape.rounded(corner),
              pressedShape: const ControlShape.rounded(FlumaelShape.m),
              overlayColor: t.ink,
              child: box,
            ),
    );
  }
}

/// One letter of a code; the place is there before the letter.
class _Letter extends StatelessWidget {
  final String? letter;

  const _Letter(this.letter);

  @override
  Widget build(BuildContext context) => Center(
    child: AnimatedOpacity(
      opacity: letter == null ? 0 : 1,
      duration: FlumaelMotion.swap(context, FlumaelMotion.swapIn),
      child: FractionallySizedBox(
        heightFactor: 0.6,
        child: FittedBox(
          child: Text(
            letter ?? ' ',
            // As large as its square already.
            textScaler: TextScaler.noScaling,
            style: FlumaelTokens.text(
              48,
              color: FlumaelTokens.of(context).ink,
              weight: FontWeight.w700,
              height: 1,
            ),
          ),
        ),
      ),
    ),
  );
}
