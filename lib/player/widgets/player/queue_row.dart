import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/widgets/player/player_track.dart';
import 'package:flumael/shared/utils/duration_utils.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A queued track: its cover, its name and artist, its length.
class QueueRow extends StatelessWidget {
  final PlayableTrack track;

  /// Null: shown, and cannot be played from (a room guest without the
  /// controls).
  final VoidCallback? onTap;

  /// What stands at the end, the length in it: null where the length is left
  /// out, or beside the artist. Null: the length alone.
  final Widget Function(Widget? length)? end;

  /// Already played.
  final bool dimmed;

  /// Left out beside a cover, where a row is only 288 wide.
  final bool duration;
  final FocusNode? focusNode;

  /// Its place in a list in segments; null: it lies on the field.
  final RowPlace? place;

  /// A fill of its own, while it is dragged.
  final Color? color;

  const QueueRow({
    super.key,
    required this.track,
    required this.onTap,
    this.end,
    this.dimmed = false,
    this.duration = true,
    this.focusNode,
    this.place,
    this.color,
  });

  static const double _cover = 44;
  static const double height = 60;

  /// Under this a row with large text is [tallOf].
  static const double _wide = 600;

  static bool _large(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(16) >= 24;

  /// Whether the text is so large that a name has no room beside its length,
  /// [width] wide: it then takes two lines, and the length goes after the
  /// artist. The rows of a list keep one height.
  static bool tallOf(BuildContext context, double width) =>
      width < _wide && _large(context);

  /// How tall a row [width] wide is: its lines, each rounded up, and its own
  /// padding.
  static double heightOf(BuildContext context, double width) {
    final words = _wordsHeight(context, tall: tallOf(context, width)) + 12;
    return words > height ? words : height;
  }

  static double _wordsHeight(BuildContext context, {required bool tall}) =>
      (MediaQuery.textScalerOf(context).scale(20) * (tall ? 3 : 2))
          .ceilToDouble() +
      2;

  @override
  Widget build(BuildContext context) => HoverRow(
    onTap: onTap,
    focusNode: focusNode,
    place: place,
    color: color,
    minHeight: height,
    picture: _cover,
    child: _large(context)
        ? LayoutBuilder(
            builder: (context, c) =>
                _content(context, tall: tallOf(context, c.maxWidth)),
          )
        : _content(context, tall: false),
  );

  Widget _content(BuildContext context, {required bool tall}) {
    final t = FlumaelTokens.of(context);
    final length = duration && track.duration != null
        ? formatDuration(track.duration!)
        : null;
    final beside = tall || length == null
        ? null
        : Text(length, style: FlumaelTokens.figures(color: t.inkMuted));
    final end = this.end == null ? beside : this.end!(beside);
    return Row(
      children: [
        TrackCover(track: track, size: _cover),
        const SizedBox(width: FlumaelTokens.controlGap),
        Expanded(
          child: tall
              ? _TallWords(track, length: length, dimmed: dimmed)
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: FlumaelTokens.titleS(
                        color: dimmed ? t.inkMuted : t.ink,
                      ),
                    ),
                    if (track.artist case final artist? when artist.isNotEmpty)
                      _artist(artist, t),
                  ],
                ),
        ),
        if (end != null) ...[
          const SizedBox(width: FlumaelTokens.controlGap),
          end,
        ],
      ],
    );
  }

  static Widget _artist(String artist, FlumaelTokens t) => Text(
    artist,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: FlumaelTokens.meta(color: t.inkMuted),
  );
}

/// The words of a tall row: a name of two lines, never broken inside a word,
/// and the artist, with the length after it where both are whole.
class _TallWords extends StatelessWidget {
  final PlayableTrack track;
  final String? length;
  final bool dimmed;

  const _TallWords(this.track, {required this.length, required this.dimmed});

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final artist = track.artist ?? '';
    final both = [if (artist.isNotEmpty) artist, ?length].join(', ');
    return SizedBox(
      height: QueueRow._wordsHeight(context, tall: true),
      child: LayoutBuilder(
        builder: (context, c) {
          final style = FlumaelTokens.titleS(
            color: dimmed ? t.inkMuted : t.ink,
          );
          final part = TitleText.partOf(
            context,
            track.title,
            width: c.maxWidth,
            styleOf: (part) => style.copyWith(fontSize: style.fontSize! * part),
          );
          final fits =
              TitleText.widthOf(context, both, FlumaelTokens.meta()) <=
              c.maxWidth;
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                track.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: style.copyWith(fontSize: style.fontSize! * part),
              ),
              if (both.isNotEmpty)
                QueueRow._artist(fits || artist.isEmpty ? both : artist, t),
            ],
          );
        },
      ),
    );
  }
}
