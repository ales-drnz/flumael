import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/shared/providers/cover_color_provider.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu_region.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu_handler.dart';
import 'package:flumael/shared/widgets/app_menu/menu_items.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/library/cover_card.dart';
import 'package:flumael/shared/widgets/library/entity_words.dart';
import 'package:flumael/shared/widgets/library/playing_album.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/my_music/my_music_store.dart';
import 'package:flumael/views/my_music/wall_plan.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// A piece of the wall. Every one is the same square. An album is its cover.
/// What is known by its name, not by a picture, is a brick that holds one: an
/// artist the round portrait, a playlist its blend of covers, both in the
/// colour of what they hold; and the songs added alone their covers, more and
/// smaller as they grow.
class WallBrickFace extends ConsumerWidget {
  final MediaEntity piece;
  final double side;
  final bool open;
  final bool active;

  const WallBrickFace({
    super.key,
    required this.piece,
    required this.side,
    this.open = false,
    this.active = false,
  });

  /// From here a name stands under the picture.
  static const double _named = 104;

  /// How far an open piece stands inside its place.
  static double insetFor(double side) => side < 100 ? 4 : 8;

  /// Between two songs' covers.
  static const double _songGap = 4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final artwork = piece.toArtworkRef(ref.watch(currentServerIdProvider));
    final album = piece.type == MediaItemType.album;
    Widget faceAt(double v) => album
        ? CommonImage(
            artwork: artwork,
            placeholderIcon: entityIcon(piece),
            width: side,
            height: side,
            borderRadius: 0,
          )
        : _held(context, ref, v);
    final corner = WallPlan.cornerOf(side);
    final playing = !open && side >= 80 && watchPlayingAlbum(ref, piece);
    return SpringTo.number(
      value: open ? 1 : 0,
      spring: FlumaelSprings.calm,
      builder: (context, v, child) {
        final inset = insetFor(side) * v;
        final scale = (side - 2 * inset) / side;
        return Transform.scale(
          scale: scale,
          child: ClipRRect(
            borderRadius: BorderRadius.circular((corner - inset) / scale),
            child: Stack(
              fit: StackFit.expand,
              children: [
                CoverHover(
                  shape: const ControlShape.rounded(0),
                  active: active,
                  child: child ?? faceAt(v),
                ),
                if (album && side >= 80) PlayingAlbumMark(shown: playing),
              ],
            ),
          ),
        );
      },
      child: album ? faceAt(0) : null,
    );
  }

  /// Open ([v] is 1), what opened says the name and the picture has the middle.
  Widget _held(BuildContext context, WidgetRef ref, double v) {
    final page = FlumaelTokens.page(context);
    final songs = piece.id == songsBrick.id;
    final artist = piece.type == MediaItemType.artist;
    final artwork = songs
        ? null
        : piece.toArtworkRef(ref.watch(currentServerIdProvider));
    final color = ref.watch(coverColorProvider(artwork?.leading)).value;
    final t = color == null
        ? page.onSheet
        : FlumaelTokens.cover(color, page.brightness).onContainer;
    final size = side >= 160 ? 16.0 : 13.0;
    final scaler = MediaQuery.textScalerOf(context);
    final line = _lineFor(side, scaler);
    final named = _isNamed(side, scaler);
    // The same room over the picture, between it and the name, and under.
    final picture = _pictureFor(side, scaler);
    final air = named ? (side - picture - line) / 3 : 0.0;
    return ColoredBox(
      color: songs ? page.surfaceContainerHighest : t.ground,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Transform.translate(
            offset: Offset(0, named ? (air + line) / 2 * v : 0),
            child: songs
                ? _songs(ref, picture, page.surfaceContainer)
                : CommonImage(
                    artwork: artwork,
                    placeholderIcon: entityIcon(piece),
                    shape: artist ? BoxShape.circle : BoxShape.rectangle,
                    width: picture,
                    height: picture,
                  ),
          ),
          if (named) ...[
            SizedBox(height: air),
            SizedBox(
              height: line,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: FlumaelTokens.inlineGap,
                ),
                child: Text(
                  piece.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FlumaelTokens.text(
                    size,
                    color: (songs ? page.ink : t.ink).withValues(
                      alpha: (1 - v * 1.5).clamp(0, 1),
                    ),
                    weight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Where the last song added stands in a brick [side] wide.
  static Rect firstSong(double side, int count, TextScaler scaler) {
    final picture = _pictureFor(side, scaler);
    final air = _isNamed(side, scaler)
        ? (side - picture - _lineFor(side, scaler)) / 3
        : (side - picture) / 2;
    final each = _songSide(picture, _songsAcross(count));
    return Rect.fromLTWH((side - picture) / 2, air, each, each);
  }

  static double _lineFor(double side, TextScaler scaler) =>
      scaler.scale(side >= 160 ? 16 : 13) * 1.3;

  static bool _isNamed(double side, TextScaler scaler) =>
      side >= _named && _lineFor(side, scaler) < side * 0.22;

  /// The side of the picture a brick holds.
  static double _pictureFor(double side, TextScaler scaler) =>
      side * (_isNamed(side, scaler) ? 0.6 : 0.78);

  /// How many songs stand on a line, and on how many lines.
  static int _songsAcross(int count) => switch (count) {
    <= 1 => 1,
    <= 4 => 2,
    <= 9 => 3,
    _ => 4,
  };

  static double _songSide(double picture, int across) =>
      (picture - _songGap * (across - 1)) / across;

  /// One cover for each album they are from, the last added first.
  /// The places still free are left in [empty].
  Widget _songs(WidgetRef ref, double picture, Color empty) {
    final serverId = ref.watch(currentServerIdProvider);
    final seen = <String>{};
    final all = [
      for (final s in ref.watch(mySongsProvider))
        if (seen.add(s.albumId ?? s.id)) s,
    ];
    final across = _songsAcross(all.length);
    final each = _songSide(picture, across);
    final corner = artworkBorderRadius(each);
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: _songGap,
      children: [
        for (var y = 0; y < across; y++)
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: _songGap,
            children: [
              for (var x = 0; x < across; x++)
                if (all.elementAtOrNull(y * across + x) case final song?)
                  CommonImage(
                    key: ValueKey(song.id),
                    artwork: song.toArtworkRef(serverId),
                    placeholderIcon: AppIcons.music_note,
                    width: each,
                    height: each,
                    disableFade: true,
                  )
                else
                  SizedBox.square(
                    dimension: each,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: empty,
                        borderRadius: BorderRadius.circular(corner),
                      ),
                    ),
                  ),
            ],
          ),
      ],
    );
  }
}

/// What a brick tells the wall while it is moved by hand.
abstract interface class BrickCarrier {
  void lift(String id, Offset global);
  void carry(Offset global);
  void drop();
}

/// A [WallBrickFace] to press, to pick up and to ask the menu of. A mouse
/// picks it up by dragging, a finger by holding; held and let go where it is,
/// it opens the menu.
class WallBrick extends ConsumerStatefulWidget {
  final MediaEntity piece;
  final double side;
  final bool open;
  final VoidCallback onOpen;
  final VoidCallback onFirst;
  final BrickCarrier carrier;

  const WallBrick({
    super.key,
    required this.piece,
    required this.side,
    required this.open,
    required this.onOpen,
    required this.onFirst,
    required this.carrier,
  });

  @override
  ConsumerState<WallBrick> createState() => _WallBrickState();
}

class _WallBrickState extends ConsumerState<WallBrick> {
  final GlobalKey<AppMenuRegionState> _menu = GlobalKey();
  Offset _held = Offset.zero;
  bool _carried = false;

  void _play() => widget.piece.id == songsBrick.id
      ? ref
            .read(playerControllerProvider.notifier)
            .playNow(ref.read(mySongsProvider))
      : EntityMenuHandler.handleAction(
          context: context,
          ref: ref,
          entity: widget.piece,
          action: 'play',
          isFavorite: widget.piece.isFavorite ?? false,
        );

  @override
  Widget build(BuildContext context) {
    final piece = widget.piece;
    final words = [
      piece.name,
      if (piece.type == MediaItemType.album) piece.artist ?? '',
    ].where((w) => w.isNotEmpty).join(', ');
    final carrier = widget.carrier;
    final play = widget.side < 100
        ? 32.0
        : widget.side < 130
        ? 40.0
        : 48.0;
    final inset = WallBrickFace.insetFor(widget.side) + 8;
    return AppMenuRegion(
      key: _menu,
      longPress: false,
      contextMenuBuilder: (context) => [
        if (piece.id != songsBrick.id) ...[
          ...EntityMenu.buildItems(context: context, ref: ref, entity: piece),
          const AppMenuDivider(),
        ],
        AppMenuItem(
          icon: AppIcons.first_page,
          label: AppLocalizations.of(context).collectionMoveToStart,
          onPressed: widget.onFirst,
        ),
      ],
      child: RawGestureDetector(
        gestures: {
          LongPressGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
                () => LongPressGestureRecognizer(
                  duration: const Duration(milliseconds: 350),
                  supportedDevices: {PointerDeviceKind.touch},
                ),
                (r) => r
                  ..onLongPressStart = (d) {
                    _held = d.globalPosition;
                    _carried = false;
                    carrier.lift(piece.id, d.globalPosition);
                  }
                  ..onLongPressMoveUpdate = (d) {
                    if ((d.globalPosition - _held).distance > 8) {
                      _carried = true;
                    }
                    if (_carried) carrier.carry(d.globalPosition);
                  }
                  ..onLongPressEnd = (d) {
                    carrier.drop();
                    if (!_carried) _menu.currentState?.openAt(_held);
                  },
              ),
          PanGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<PanGestureRecognizer>(
                () => PanGestureRecognizer(
                  supportedDevices: {PointerDeviceKind.mouse},
                ),
                (r) => r
                  ..onStart = (d) {
                    carrier.lift(piece.id, d.globalPosition);
                  }
                  ..onUpdate = (d) {
                    carrier.carry(d.globalPosition);
                  }
                  ..onEnd = ((_) => carrier.drop())
                  ..onCancel = carrier.drop,
              ),
        },
        child: Stack(
          children: [
            Tooltip(
              message: words,
              excludeFromSemantics: true,
              child: Pressable(
                // Open, it leads to its page.
                onTap: widget.open
                    ? () => piece.id == songsBrick.id
                          ? GoRouter.of(context).go('/library?tab=songs')
                          : openEntity(context, piece)
                    : widget.onOpen,
                semanticLabel: words,
                shape: ControlShape.rounded(WallPlan.cornerOf(widget.side)),
                pressedScale: FlumaelTokens.pressLarge,
                builder: (context, states) => WallBrickFace(
                  piece: piece,
                  side: widget.side,
                  open: widget.open,
                  active: states.hovered || states.pressed,
                ),
              ),
            ),
            if (widget.open)
              Positioned(
                right: inset,
                bottom: inset,
                child: FlumaelIconButton(
                  icon: AppIcons.play_arrow,
                  tooltip: AppLocalizations.of(context).play,
                  size: play,
                  filled: true,
                  round: true,
                  onTap: _play,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The wall's last place. It takes the room that is left in its line.
class WallPlus extends StatelessWidget {
  final VoidCallback onTap;

  const WallPlus({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return Pressable(
      onTap: onTap,
      semanticLabel: AppLocalizations.of(context).collectionAdd,
      fill: t.surfaceContainerHigh,
      overlayColor: t.ink,
      shape: const ControlShape.rounded(FlumaelShape.lPlus),
      pressedShape: const ControlShape.rounded(FlumaelShape.xl),
      child: LayoutBuilder(
        builder: (context, c) => Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: FlumaelTokens.inlineGap,
            children: [
              Icon(AppIcons.add, color: t.ink, size: 28),
              if (c.maxWidth >= 160)
                Text(
                  AppLocalizations.of(context).collectionAdd,
                  maxLines: 1,
                  style: FlumaelTokens.titleM(color: t.ink),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
