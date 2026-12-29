import 'dart:math' as math;

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/detail/beside_sheet.dart';
import 'package:flumael/shared/widgets/detail/cover_journey.dart';
import 'package:flumael/shared/widgets/detail/detail_actions.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/library/cover_card.dart';
import 'package:flumael/shared/widgets/library/entity_words.dart';
import 'package:flumael/shared/widgets/library/loading.dart';
import 'package:flumael/shared/widgets/room/own_library_scope.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/foundation.dart' show clampDouble;
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The page of one thing — an album, an artist, a playlist, a mix, a genre:
/// its picture, its name and what can be done with it on the app's colour
/// ([PageHead]), one over the other in the middle of a phone, side by side on
/// a wide page, then a sheet with what it holds. On a page of [besideFrom] or
/// more they stand still at the start, and the sheet scrolls beside them.
class DetailPage extends ConsumerWidget {
  /// Fills the square it is given.
  final Widget artwork;

  /// The cover whose colours the header wears; null for the page's own.
  final ArtworkRef? cover;

  /// Null while it is on its way.
  final String? title;

  /// Whose it is, usually a link.
  final Widget? subtitle;

  /// One muted line of figures; its place is kept while it is not known.
  final String? meta;

  /// A muted line of links under the figures: genres.
  final Widget? links;

  /// The main action first, then the icon buttons. On a phone they share its
  /// line, or stand in the middle of the one under it where they do not
  /// fit. They are always circles, but for the favourite, which is squared
  /// when on and so never the last.
  final List<Widget> actions;

  /// The ⋯: last of all.
  final Widget? menu;

  /// Something about it that is not itself: friends listening to it.
  final Widget? aside;
  final List<Widget> slivers;

  /// Reads it again when it is pulled down.
  final RefreshCallback? onRefresh;

  /// A line of actions that stays in sight at the page's foot, while there is
  /// something for it to do: the picked songs'.
  final Widget? foot;

  const DetailPage({
    super.key,
    required this.artwork,
    this.cover,
    required this.title,
    this.subtitle,
    this.meta,
    this.links,
    required this.actions,
    this.menu,
    this.aside,
    required this.slivers,
    this.onRefresh,
    this.foot,
  });

  /// The width of a page from which its header is a column beside the sheet,
  /// that column's, and the least height it takes.
  static const double besideFrom = 1040;
  static const double _column = 380;
  static const double _columnLeast = 560;

  /// The least side of the picture beside the words: it grows as tall as
  /// they are, so that it is as far from the pane's edge all round.
  static const double _artWide = 256;

  /// Over the words it leaves this at its sides, up to [_artMost], so that
  /// what it holds starts on a phone's first screen.
  static const double _artSide = 50;
  static const double _artMost = 320;

  /// In a low window the picture gives way, down to this, so that Play is in
  /// sight; with less than [_overFrom] of height it goes beside the words.
  static const double _artLeast = 104;
  static const double _overFrom = 300;

  /// A phone's bar over it, with its room.
  static const double _bar = FlumaelTokens.controlL + 16;

  /// Play without its word, and the word at the usual text size.
  static const double _playBare = 80;
  static const double _playWord = 76;

  /// What an icon button adds to the line.
  static const double _iconRoom =
      FlumaelTokens.controlXL + FlumaelTokens.inlineGap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wide = context.isWide;
    final host = watchHostLibrary(context, ref) != null;
    final buttons = [
      for (final a in actions)
        if (!host || a is! OwnLibraryAction) a,
    ];
    final size = MediaQuery.sizeOf(context);
    final beside =
        PageBar.bareOf(context) &&
        size.width >= besideFrom &&
        size.height >= _columnLeast;
    final journey = CoverJourneyScope.maybeOf(context);
    final page = Scaffold(
      // On its way from a cover the page paints its own ground.
      backgroundColor: journey == null || beside ? null : Colors.transparent,
      body: PageScroll(
        // What is read of the list is kept when the window changes.
        key: GlobalObjectKey(context),
        head: beside
            ? null
            : PageHead(
                cover: cover,
                child: wide
                    ? _wide(buttons, _roomOf(context), host: host)
                    : _narrow(buttons, _roomOf(context), host: host),
              ),
        air: beside ? PageInset.of(context) : null,
        onRefresh: onRefresh,
        slivers: [
          if (aside != null)
            PageSliver(
              child: Padding(
                padding: const EdgeInsets.only(
                  bottom: FlumaelTokens.sectionGapDense,
                ),
                child: aside,
              ),
            ),
          ...slivers,
          // What it covers of the list can still be scrolled out of it.
          if (foot != null)
            const SliverToBoxAdapter(child: SizedBox(height: _Foot.room)),
        ],
      ),
    );
    final sheet = Stack(
      fit: StackFit.expand,
      children: [
        page,
        Positioned(
          left: PageInset.of(context),
          right: PageInset.of(context),
          bottom:
              MediaQuery.paddingOf(context).bottom + FlumaelTokens.inlineGap,
          child: _Foot(child: foot),
        ),
      ],
    );
    if (!beside) return ButtonsBeside(actions: buttons, child: sheet);
    // From a folder of this device there is nothing to download, and no place
    // is left for it.
    final downloads = ref.watch(
      ownMusicServiceProvider.select((s) => s.capabilities.downloads),
    );
    return ButtonsBeside(
      actions: buttons,
      child: BesideSheet(
        cover: cover,
        journey: journey,
        column: _column,
        head: _tall([
          for (final b in buttons)
            if (downloads || b is! DetailDownloadButton) b,
        ], host: host),
        sheet: sheet,
      ),
    );
  }

  /// The height the header has before what stands at the page's foot.
  static double _roomOf(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final top = PageBar.bareOf(context)
        ? PageInset.of(context)
        : PageBar.of(context) == null
        ? padding.top
        : padding.top + _bar;
    return MediaQuery.sizeOf(context).height - padding.bottom - top;
  }

  Widget _wide(List<Widget> buttons, double room, {required bool host}) =>
      _CoverBeside(
        least: room.clamp(_artLeast, _artWide),
        gap: 24,
        // Their one line, Play a circle like the others.
        words:
            FlumaelTokens.controlXL +
            (buttons.length - (menu == null ? 1 : 0)) * _iconRoom,
        children: [
          artwork,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _name(centred: false),
              const SizedBox(height: FlumaelTokens.controlGap),
              _words(),
              const SizedBox(height: 20),
              LayoutBuilder(
                builder: (context, c) => _wideLine(
                  context,
                  [...buttons, ?menu],
                  c.maxWidth,
                  host: host,
                ),
              ),
            ],
          ),
        ],
      );

  /// Play and the circles on one line. Where its word has no room Play is its
  /// glyph alone, long or a circle like the others.
  Widget _wideLine(
    BuildContext context,
    List<Widget> buttons,
    double width, {
    required bool host,
  }) {
    final icons = buttons.skip(1).toList();
    final play = width - icons.length * _iconRoom;
    Widget line(Widget first) =>
        Row(spacing: FlumaelTokens.inlineGap, children: [first, ...icons]);
    if (play >= _playBare + _wordOf(context, host: host)) {
      return line(buttons.first);
    }
    final long = play >= FlumaelTokens.controlXL * 1.5;
    return ActionLookScope(
      look: long ? ActionLook.glyph : ActionLook.round,
      child: line(
        SizedBox(
          width: long
              ? math.min(play, 2 * FlumaelTokens.controlXL)
              : FlumaelTokens.controlXL,
          child: buttons.first,
        ),
      ),
    );
  }

  /// The room of the main button's word: "Play", or what a room's guest has in
  /// its place.
  static double _wordOf(BuildContext context, {required bool host}) {
    if (!host) {
      return MediaQuery.textScalerOf(context).scale(_playWord);
    }
    final words = TextPainter(
      text: TextSpan(
        text: AppLocalizations.of(context).roomAddToRoom,
        style: ControlSize.l.label(Colors.transparent),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = words.width;
    words.dispose();
    return width;
  }

  /// The header as a column: the picture as large as leaves the words in
  /// sight, Play with Shuffle, and the others sharing the line under it.
  Widget _tall(List<Widget> buttons, {required bool host}) => LayoutBuilder(
    builder: (context, c) => SingleChildScrollView(
      padding: EdgeInsets.all(PageInset.of(context)),
      child: _CoverOver(
        least: _artWide,
        most: _column,
        side: 0,
        gap: FlumaelTokens.itemGap,
        room: c.maxHeight - 2 * PageInset.of(context),
        children: [
          artwork,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _name(centred: false),
              const SizedBox(height: FlumaelTokens.inlineGap),
              _words(),
              const SizedBox(height: 20),
              _tallLines(buttons, host: host),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _tallLines(List<Widget> buttons, {required bool host}) {
    final shuffle = buttons.whereType<DetailShuffleButton>().firstOrNull;
    final rest = [
      for (final b in buttons.skip(1))
        if (b != shuffle) b,
      ?menu,
    ];
    // One alone goes with the first two.
    final second = rest.length > 1 ? rest : const <Widget>[];
    return LayoutBuilder(
      builder: (context, c) {
        final each =
            (c.maxWidth - (second.length - 1) * FlumaelTokens.inlineGap) /
            math.max(1, second.length);
        // A little wider than tall is an oval: then they are circles.
        final long = each >= FlumaelTokens.controlXL * 1.5;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: FlumaelTokens.inlineGap,
          children: [
            // The column is a phone's page: Play fills its line.
            MediaQuery(
              data: MediaQuery.of(context).copyWith(
                size: Size(_column, MediaQuery.sizeOf(context).height),
              ),
              child: Builder(
                builder: (context) => _line(
                  context,
                  [buttons.first, ?shuffle, if (second.isEmpty) ...rest],
                  c.maxWidth,
                  host: host,
                ),
              ),
            ),
            if (second.isNotEmpty)
              ActionLookScope(
                look: long ? ActionLook.shared : ActionLook.full,
                child: Row(
                  spacing: FlumaelTokens.inlineGap,
                  children: [
                    for (final b in second)
                      if (long) Expanded(child: b) else b,
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _narrow(List<Widget> buttons, double room, {required bool host}) {
    final over = room >= _overFrom;
    final words = Column(
      crossAxisAlignment: over
          ? CrossAxisAlignment.stretch
          : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _name(centred: over),
        const SizedBox(height: 4),
        _words(centred: over),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, c) =>
              _line(context, [...buttons, ?menu], c.maxWidth, host: host),
        ),
      ],
    );
    return over
        ? _CoverOver(
            least: _artLeast,
            most: _artMost,
            side: _artSide,
            gap: FlumaelTokens.itemGap,
            room: room,
            children: [artwork, words],
          )
        : _CoverBeside(
            least: _artLeast,
            gap: FlumaelTokens.itemGap,
            children: [artwork, words],
          );
  }

  /// Play and the icon buttons beside it, or under it.
  Widget _line(
    BuildContext context,
    List<Widget> buttons,
    double width, {
    required bool host,
  }) {
    final icons = buttons.skip(1).toList();
    final play = width - icons.length * _iconRoom;
    if (play >= _playBare + _wordOf(context, host: host)) {
      return Row(
        spacing: FlumaelTokens.inlineGap,
        children: [
          Expanded(child: buttons.first),
          ...icons,
        ],
      );
    }
    if (play >= FlumaelTokens.controlXL) {
      // A little wider than tall is an oval: then a circle like the others.
      final long = play >= FlumaelTokens.controlXL * 1.5;
      return ActionLookScope(
        look: long ? ActionLook.glyph : ActionLook.round,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          spacing: long ? FlumaelTokens.inlineGap : 0,
          children: [
            if (long) Expanded(child: buttons.first) else buttons.first,
            ...icons,
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: FlumaelTokens.controlGap,
      children: [
        buttons.first,
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          // Closer where a narrow phone has many of them.
          spacing: icons.length < 2
              ? 0
              : ((width - icons.length * FlumaelTokens.controlXL) /
                        (icons.length - 1))
                    .clamp(0, FlumaelTokens.controlGap),
          children: icons,
        ),
      ],
    );
  }

  Widget _name({required bool centred}) => title == null
      ? Builder(
          builder: (context) => Center(
            widthFactor: centred ? null : 1,
            child: LoadingBlock(width: 180, height: context.isWide ? 60 : 34),
          ),
        )
      : DetailTitle(title!, centred: centred);

  Widget _words({bool centred = false}) => Column(
    crossAxisAlignment: centred
        ? CrossAxisAlignment.center
        : CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      ?subtitle,
      Builder(
        builder: (context) => Text(
          meta ?? '',
          textAlign: centred ? TextAlign.center : null,
          style: FlumaelTokens.meta(
            color: FlumaelTokens.of(context).onSurfaceVariant,
            height: 20 / 14,
          ),
        ),
      ),
      ?links,
    ],
  );
}

/// The pill of [DetailPage.foot], over the page and flat like the dock.
class _Foot extends StatelessWidget {
  final Widget? child;

  const _Foot({required this.child});

  /// What it takes of the page's end.
  static const double room =
      FlumaelTokens.controlM + 3 * FlumaelTokens.inlineGap;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: FlumaelMotion.swap(context, FlumaelMotion.state),
    child: child == null
        ? const SizedBox.shrink()
        : DecoratedBox(
            decoration: ShapeDecoration(
              // As the way back to the top: clear of the rows under it.
              color: FlumaelTokens.of(context).surfaceContainerHighest,
              shape: const StadiumBorder(),
            ),
            child: Padding(
              padding: const EdgeInsets.all(FlumaelTokens.inlineGap),
              child: child,
            ),
          ),
  );
}

/// A square cover and the words beside it. The cover is as tall as the words,
/// and never less than [least]: whatever they say, it stands as far from the
/// pane's edge above and from the sheet below as at the side.
class _CoverBeside extends MultiChildRenderObjectWidget {
  final double least;
  final double gap;

  /// The least the words take: what they hold on one line.
  final double words;

  const _CoverBeside({
    required this.least,
    required this.gap,
    this.words = 0,
    required super.children,
  });

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderCoverBeside(least, gap, words);

  @override
  void updateRenderObject(BuildContext context, _RenderCoverBeside object) =>
      object
        ..least = least
        ..gap = gap
        ..wordsLeast = words;
}

/// A square cover over the words, in the middle: as large as its width lets
/// it, or as leaves the words in sight in [room].
class _CoverOver extends MultiChildRenderObjectWidget {
  final double least;
  final double most;

  /// What it leaves at its sides.
  final double side;
  final double gap;
  final double room;

  const _CoverOver({
    required this.least,
    required this.most,
    required this.side,
    required this.gap,
    required this.room,
    required super.children,
  });

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderCoverOver(this);

  @override
  void updateRenderObject(BuildContext context, _RenderCoverOver object) =>
      object.spec = this;
}

class _RenderCoverOver extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _BesideData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _BesideData> {
  _RenderCoverOver(this._spec);

  _CoverOver _spec;
  set spec(_CoverOver v) {
    final old = _spec;
    _spec = v;
    if (v.room != old.room || v.gap != old.gap || v.most != old.most) {
      markNeedsLayout();
    }
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _BesideData) child.parentData = _BesideData();
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final cover = firstChild!;
    final words = lastChild!
      ..layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
    final wanted = math.min(_spec.most, width - 2 * _spec.side);
    final side = clampDouble(
      _spec.room - _spec.gap - words.size.height,
      math.min(_spec.least, wanted),
      wanted,
    );
    cover.layout(BoxConstraints.tight(Size.square(side)));
    (cover.parentData! as _BesideData).offset = Offset((width - side) / 2, 0);
    (words.parentData! as _BesideData).offset = Offset(0, side + _spec.gap);
    size = constraints.constrain(
      Size(width, side + _spec.gap + words.size.height),
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}

class _BesideData extends ContainerBoxParentData<RenderBox> {}

class _RenderCoverBeside extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _BesideData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _BesideData> {
  _RenderCoverBeside(this._least, this._gap, this._wordsLeast);

  double _wordsLeast;
  set wordsLeast(double v) {
    if (v == _wordsLeast) return;
    _wordsLeast = v;
    markNeedsLayout();
  }

  double _least;
  set least(double v) {
    if (v == _least) return;
    _least = v;
    markNeedsLayout();
  }

  double _gap;
  set gap(double v) {
    if (v == _gap) return;
    _gap = v;
    markNeedsLayout();
  }

  /// The most of the width the cover takes.
  static const double _share = 0.52;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _BesideData) child.parentData = _BesideData();
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final cover = firstChild!;
    final words = lastChild!;
    final most = math.min(
      width * _share,
      math.max(0.0, width - _gap - _wordsLeast),
    );
    var side = math.min(_least, most);
    // A larger cover leaves the words less room, and they may grow again.
    for (var i = 0; ; i++) {
      words.layout(
        BoxConstraints.tightFor(width: width - side - _gap),
        parentUsesSize: true,
      );
      if (i == 4 || side == most || words.size.height <= side) break;
      side = math.min(most, words.size.height);
    }
    cover.layout(BoxConstraints.tight(Size.square(side)));
    final height = math.max(side, words.size.height);
    (cover.parentData! as _BesideData).offset = Offset(0, (height - side) / 2);
    (words.parentData! as _BesideData).offset = Offset(
      side + _gap,
      (height - words.size.height) / 2,
    );
    size = constraints.constrain(Size(width, height));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}

/// A page's name as large as it can be: no word broken, and no taller than
/// two lines of its full size.
class DetailTitle extends StatelessWidget {
  final String text;

  /// In the middle of its line: on a phone.
  final bool centred;

  const DetailTitle(this.text, {super.key, this.centred = false});

  static const List<double> _steps = [1, 0.8, 0.64, 0.5];

  static int _linesAt(double step) => switch (step) {
    > 0.64 => 2,
    > 0.5 => 3,
    _ => 4,
  };

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final style = TitleRole.entity.style(context);
      final scaler = TitleRole.entity.scalerOf(context);
      final full = TitleRole.entity.sizeFor(context);
      TextStyle at(double step) => style.merge(
        FlumaelTokens.text(
          full * step,
          weight: style.fontWeight!,
          // 57/60, 28/34.
          height: context.isWide ? 60 / 57 : 34 / 28,
        ),
      );
      double widestWord(double step) => text
          .split(' ')
          .map((word) {
            final p = TextPainter(
              textDirection: Directionality.of(context),
              textScaler: scaler,
              text: TextSpan(text: word, style: at(step)),
            )..layout();
            final w = p.width;
            p.dispose();
            return w;
          })
          .reduce(math.max);
      bool fits(double step) {
        final painter = TextPainter(
          textDirection: Directionality.of(context),
          textScaler: scaler,
          maxLines: _linesAt(step),
          text: TextSpan(text: text, style: at(step)),
        )..layout(maxWidth: c.maxWidth);
        final ok = !painter.didExceedMaxLines && widestWord(step) <= c.maxWidth;
        painter.dispose();
        return ok;
      }

      var step = _steps.firstWhere(fits, orElse: () => _steps.last);
      // Too long even there: a little smaller before it is cut, and as small
      // as it takes for a single word wider than the room.
      while (step > 0.4 && !fits(step) ||
          step > 0.25 && widestWord(step) > c.maxWidth) {
        step *= 0.95;
      }
      return Semantics(
        header: true,
        child: Text(
          text,
          maxLines: _linesAt(step),
          overflow: TextOverflow.ellipsis,
          textScaler: scaler,
          textAlign: centred ? TextAlign.center : null,
          style: at(step),
        ),
      );
    },
  );
}

/// An entity's picture on its page, with its download over it.
class DetailCover extends ConsumerWidget {
  final MediaEntity entity;

  /// The square it is given unless said.
  final double? size;

  const DetailCover(this.entity, {super.key, this.size});

  @override
  Widget build(BuildContext context, WidgetRef ref) => size == null
      ? LayoutBuilder(builder: (context, c) => _picture(ref, c.maxWidth))
      : _picture(ref, size!);

  Widget _picture(WidgetRef ref, double size) {
    final radius = artworkBorderRadius(size);
    final circle = entity.type == MediaItemType.artist;
    return CoverLanding(
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CommonImage(
              artwork: entity.toArtworkRef(ref.watch(currentServerIdProvider)),
              placeholderIcon: entityIcon(entity),
              shape: circle ? BoxShape.circle : BoxShape.rectangle,
              width: size,
              height: size,
              borderRadius: radius,
            ),
            CoverDownload(
              id: entity.id,
              shape: circle
                  ? const ControlShape.pill()
                  : ControlShape.rounded(radius),
            ),
          ],
        ),
      ),
    );
  }
}

/// The title of a part of a detail page, with what orders it at its end.
class DetailSection extends StatelessWidget {
  final String title;
  final Widget? trailing;

  /// The first part stands right under the header.
  final bool first;

  const DetailSection(
    this.title, {
    super.key,
    this.trailing,
    this.first = false,
  });

  @override
  Widget build(BuildContext context) => SliverPadding(
    padding: EdgeInsets.fromLTRB(
      PageInset.of(context),
      first ? 0 : FlumaelTokens.sectionGap,
      PageInset.of(context),
      FlumaelTokens.controlGap,
    ),
    sliver: SliverToBoxAdapter(
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: TitleText(title, role: TitleRole.section),
            ),
          ),
          ?trailing,
        ],
      ),
    ),
  );
}
