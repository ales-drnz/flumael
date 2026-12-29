import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/shared/widgets/flumael/person_shape.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/entity_row.dart';
import 'package:flumael/shared/widgets/people/friend_picture.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/theme/person_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Whether [name] is an address rather than a person's name: a request
/// sent by IP, host:port or link is labelled with what was typed until the
/// other side answers. Its avatar shows a network glyph, not "1".
bool roomNameIsAddress(String name) {
  final n = name.trim();
  if (n.isEmpty) return false;
  if (n.contains('://')) return true;
  // IPv4, optionally with a port.
  if (RegExp(r'^\d{1,3}(\.\d{1,3}){3}(:\d+)?$').hasMatch(n)) return true;
  // IPv6, bare or bracketed (with a port).
  return n.contains(':') && RegExp(r'^\[?[0-9a-fA-F:]+\]?(:\d+)?$').hasMatch(n);
}

/// A person in a room: their picture, or their initial on their colour.
class RoomAvatar extends StatelessWidget {
  final String name;
  final int color;
  final double size;

  /// Listening right now: a petal instead of a circle.
  final bool live;

  /// A border in the colour of what it stands on, outside [size]: a person
  /// over a cover, or over another person.
  final Color? rim;
  final double rimWidth;

  /// Their picture (a small square JPEG); null: the initial and colour.
  final Uint8List? image;

  /// Their picture's key ([RoomMember.avatarKey]): read from the avatars
  /// on this device (a friend's, or one a room brought) when [image] is
  /// not given — the initial until it is there, in the same circle, so
  /// nothing moves when it arrives.
  final String? pictureKey;

  const RoomAvatar({
    super.key,
    required this.name,
    required this.color,
    this.size = 40,
    this.live = false,
    this.rim,
    this.rimWidth = 2,
    this.image,
    this.pictureKey,
  });

  @override
  Widget build(BuildContext context) {
    final key = pictureKey;
    if (image == null && key != null) {
      return FriendPicture(
        pictureKey: key,
        avatar: true,
        builder: (context, bytes) => _face(context, bytes),
      );
    }
    return _face(context, image);
  }

  Widget _face(BuildContext context, Uint8List? picture) {
    final trimmed = name.trim();
    final initial = trimmed.isEmpty
        ? '?'
        : String.fromCharCode(trimmed.runes.first).toUpperCase();
    final Widget face = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      // Not under a picture: it would show through the edge.
      color: picture == null ? personColor(color) : null,
      // A drawing in a circle of fixed size: the initial does not follow
      // the text scale.
      child: picture != null
          ? Image.memory(
              picture,
              width: size,
              height: size,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              // Decoded at the size drawn (64 px steps), never above 256.
              cacheWidth: math.min(
                256,
                (size * MediaQuery.devicePixelRatioOf(context) / 64).ceil() *
                    64,
              ),
            )
          : roomNameIsAddress(trimmed)
          ? Icon(AppIcons.lan, size: size * 0.45, color: onPerson)
          : Text(
              initial,
              textScaler: TextScaler.noScaling,
              style: FlumaelTokens.text(
                size * 0.4,
                color: onPerson,
                weight: FontWeight.w600,
                height: 1,
              ),
            ),
    );
    return ExcludeSemantics(
      child: PersonShape(
        listening: live,
        size: size,
        rim: rim,
        rimWidth: rimWidth,
        child: face,
      ),
    );
  }
}

/// Overlapping avatars, the first on top.
class RoomAvatarStack extends StatelessWidget {
  final List<RoomMember> members;
  final double size;
  final int max;

  /// The surface they stand on (the rim between two of them).
  final Color? surface;

  /// Builds one avatar (a friend's, with its picture), with its rim; null:
  /// [RoomAvatar].
  final Widget Function(
    RoomMember member,
    double size,
    Color? rim,
    double rimWidth,
  )?
  avatarBuilder;

  const RoomAvatarStack({
    super.key,
    required this.members,
    this.size = 24,
    this.max = 4,
    this.surface,
    this.avatarBuilder,
  });

  static const double _gap = 2;

  Widget _avatar(RoomMember m, Color? rim) =>
      avatarBuilder?.call(m, size, rim, _gap) ??
      RoomAvatar(
        name: m.name,
        color: m.color,
        size: size,
        rim: rim,
        pictureKey: m.avatarKey,
      );

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final shown = members.take(max).toList();
    if (shown.isEmpty) return const SizedBox.shrink();
    final step = size * 0.7;
    return SizedBox(
      width: size + step * (shown.length - 1),
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = shown.length - 1; i >= 0; i--)
            Positioned(
              left: step * i,
              child: _avatar(
                shown[i],
                // The last lies under all the others: over nobody.
                i < shown.length - 1 ? surface ?? t.ground : null,
              ),
            ),
        ],
      ),
    );
  }
}

/// A person, a device or a room in a list: who, a muted line, and what can
/// be done at the end.
class PersonRow extends StatelessWidget {
  final Widget avatar;
  final String title;
  final String? subtitle;
  final List<Widget> end;
  final VoidCallback? onTap;

  const PersonRow({
    super.key,
    required this.avatar,
    required this.title,
    this.subtitle,
    this.end = const [],
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => HoverRow(
    onTap: onTap,
    minHeight: 64,
    // Every avatar given is 40.
    picture: 40,
    circle: true,
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        avatar,
        const SizedBox(width: FlumaelTokens.controlGap),
        Expanded(child: MarkedWords(title, line: subtitle)),
        for (final w in end) ...[
          const SizedBox(width: FlumaelTokens.inlineGap),
          w,
        ],
      ],
    ),
  );
}

/// A name over a muted line, with a mark before the line.
class MarkedWords extends StatelessWidget {
  final String title;
  final Widget? mark;
  final String? line;

  const MarkedWords(this.title, {super.key, this.mark, this.line});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RowWords(title),
        if (line case final l? when l.isNotEmpty)
          Row(
            children: [
              if (mark != null) ...[
                mark!,
                const SizedBox(width: FlumaelTokens.glyphGap),
              ],
              Expanded(
                child: Text(
                  l,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FlumaelTokens.meta(
                    color: FlumaelTokens.of(context).inkMuted,
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}
