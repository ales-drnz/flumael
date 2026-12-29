import 'dart:math' as math;

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/shared/widgets/collection/collection_sign.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/library/cover_card.dart';
import 'package:flumael/shared/widgets/library/cover_grid.dart';
import 'package:flumael/shared/widgets/library/entity_words.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/my_music/my_music_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Adds [piece]; [from] is where its cover is on screen.
typedef AddPiece = void Function(MediaEntity piece, Rect from);

/// What opens under a piece's line, in its colour: why these are here, and
/// the few that go with it.
class CompanionPanel extends ConsumerWidget {
  final MediaEntity piece;
  final List<MediaEntity> items;
  final AddPiece onAdd;
  final VoidCallback onClose;

  const CompanionPanel({
    super.key,
    required this.onClose,
    required this.piece,
    required this.items,
    required this.onAdd,
  });

  static const double pad = FlumaelTokens.boxPad;

  static bool _narrow(double width) => width < 560;

  /// How many stand on the line; a phone's scrolls instead, so that they are
  /// large enough for their names.
  static int _countFor(double width) => (width / 195).round().clamp(4, 7);

  /// A card of the phone's line, the last in sight clearly cut.
  static const double _narrowSide = 136;

  /// Its names take two lines before they are cut.
  static const int _narrowLines = 2;

  static double _sideFor(double width) {
    if (_narrow(width)) return _narrowSide;
    final n = _countFor(width);
    return (width - 2 * pad - (n - 1) * _gap(width)) / n;
  }

  static double _gap(double width) => _narrow(width) ? 12 : 16;

  /// A title follows the text's size only so far, like any other.
  static TextScaler _titleScaler(TextScaler scaler) =>
      scaler.clamp(maxScaleFactor: 1.3);

  /// On a phone the reason takes two lines: it is never cut.
  static double _headFor(double width, TextScaler scaler) => _narrow(width)
      ? _titleScaler(scaler).scale(18) * 24 / 18 * 2
      : _titleScaler(scaler).scale(22) * 28 / 22 +
            scaler.scale(14) * 20 / 14 +
            2;

  /// The most lines of songs.
  static const int _songLines = 4;
  static const double _songGap = 8;

  static double _songLine(TextScaler scaler) =>
      math.max(48, scaler.scale(16) * 1.5 + scaler.scale(14) * 20 / 14 + 2);

  static int _songColumns(double width) => _narrow(width) ? 1 : 2;

  /// Known before it is laid out: the wall plans its lines around it.
  /// [songs]: how many it lists, where it is the songs'.
  static double heightFor(double width, TextScaler scaler, {int? songs}) {
    final lines = songs == null
        ? 0
        : (songs / _songColumns(width)).ceil().clamp(1, _songLines);
    return (2 * pad +
            _headFor(width, scaler) +
            FlumaelTokens.titleGap +
            (songs == null
                ? _sideFor(width) +
                      CoverMetrics.textExtent(scaler) +
                      (_narrow(width)
                          ? scaler.scale(16) * 1.5 * (_narrowLines - 1)
                          : 0)
                : lines * (_songLine(scaler) + _songGap) - _songGap))
        .ceilToDouble();
  }

  bool get _songs => piece.id == songsBrick.id;

  String _openLabel(AppLocalizations l10n) => switch (piece.type) {
    MediaItemType.artist => l10n.collectionOpenArtist,
    MediaItemType.playlist => l10n.collectionOpenPlaylist,
    MediaItemType.song => l10n.collectionOpenSongs,
    _ => l10n.collectionOpenAlbum,
  };

  void _open(BuildContext context) => _songs
      ? GoRouter.of(context).go('/library?tab=songs')
      : openEntity(context, piece);

  /// The songs, in as many lines as the covers of another piece are tall.
  Widget _list(BuildContext context, WidgetRef ref, double width) {
    final t = FlumaelTokens.of(context);
    final songs = ref.watch(mySongsProvider);
    final columns = _songColumns(width);
    const lines = _songLines;
    final line = _songLine(MediaQuery.textScalerOf(context));
    return Row(
      spacing: FlumaelTokens.itemGap,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var x = 0; x < columns; x++)
          Expanded(
            child: Column(
              spacing: _songGap,
              children: [
                for (final s in songs.skip(x * lines).take(lines))
                  Pressable(
                    onTap: () => ref
                        .read(playerControllerProvider.notifier)
                        .playAlbum(songs, initialIndex: songs.indexOf(s)),
                    overlayColor: t.ink,
                    shape: const ControlShape.rounded(FlumaelShape.s),
                    child: SizedBox(
                      height: line,
                      child: Row(
                        children: [
                          CommonImage(
                            artwork: s.toArtworkRef(
                              ref.watch(currentServerIdProvider),
                            ),
                            placeholderIcon: AppIcons.music_note,
                            width: 48,
                            height: 48,
                          ),
                          const SizedBox(width: FlumaelTokens.controlGap),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: CoverMetrics.title(t.ink),
                                ),
                                Text(
                                  s.artist ?? '',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: CoverMetrics.subtitle(t.inkMuted),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _companions(double width) {
    final narrow = _narrow(width);
    Widget card(MediaEntity e) => CoverCard(
      key: ValueKey(e.id),
      entity: e,
      sign: SignShow.adding,
      nameLines: narrow ? _narrowLines : 1,
      onAdd: (from) => onAdd(e, from),
    );
    if (narrow) {
      return Expanded(
        child: OverflowBox(
          // Out to the panel's edges.
          maxWidth: width,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: pad),
            itemCount: items.length,
            separatorBuilder: (_, _) => SizedBox(width: _gap(width)),
            itemBuilder: (_, i) => Align(
              alignment: Alignment.topCenter,
              child: SizedBox(width: _narrowSide, child: card(items[i])),
            ),
          ),
        ),
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: _gap(width),
      children: [
        for (var i = 0; i < _countFor(width); i++)
          Expanded(
            child: i < items.length ? card(items[i]) : const SizedBox.shrink(),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => LayoutBuilder(
    builder: (context, c) {
      final t = FlumaelTokens.of(context);
      final width = c.maxWidth;
      final scaler = MediaQuery.textScalerOf(context);
      return Padding(
        padding: const EdgeInsets.all(pad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: _headFor(width, scaler),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          _songs
                              ? AppLocalizations.of(context).collectionSongs
                              : AppLocalizations.of(
                                  context,
                                ).collectionBecause(piece.name),
                          maxLines: _narrow(width) ? 2 : 1,
                          overflow: TextOverflow.ellipsis,
                          textScaler: _titleScaler(scaler),
                          style: FlumaelTokens.text(
                            _narrow(width) ? 18 : 22,
                            color: t.ink,
                            weight: FontWeight.w600,
                            height: _narrow(width) ? 24 / 18 : 28 / 22,
                          ),
                        ),
                        if (!_narrow(width))
                          Text(
                            _songs
                                ? AppLocalizations.of(
                                    context,
                                  ).collectionSongsBody
                                : entitySubtitle(
                                    AppLocalizations.of(context),
                                    piece,
                                  ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: FlumaelTokens.meta(color: t.inkMuted),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: FlumaelTokens.controlGap),
                  if (_narrow(width))
                    FlumaelIconButton(
                      icon: AppIcons.arrow_forward,
                      tooltip: _openLabel(AppLocalizations.of(context)),
                      style: FlumaelButtonStyle.soft,
                      onTap: () => _open(context),
                    )
                  else
                    FlumaelButton(
                      label: _openLabel(AppLocalizations.of(context)),
                      style: FlumaelButtonStyle.soft,
                      onTap: () => _open(context),
                    ),
                  const SizedBox(width: FlumaelTokens.inlineGap),
                  FlumaelIconButton(
                    icon: AppIcons.close,
                    tooltip: AppLocalizations.of(context).commonClose,
                    style: FlumaelButtonStyle.soft,
                    onTap: onClose,
                  ),
                ],
              ),
            ),
            const SizedBox(height: FlumaelTokens.titleGap),
            if (_songs)
              Expanded(child: _list(context, ref, width))
            else
              _companions(width),
          ],
        ),
      );
    },
  );
}
