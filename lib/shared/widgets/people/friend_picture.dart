import 'dart:async';
import 'dart:typed_data';

import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/shared/providers/theme_controller.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/utils/cover_color.dart';
import 'package:flumael/shared/widgets/flumael/cover_scope.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/image/artwork_image.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A picture friends exchanged — a cover or an avatar, by its key — as
/// [builder] wants it: from memory at once when it is there, else read from
/// disk once and shown when it arrives, and again whenever the controller
/// says that key changed (received, replaced, removed).
class FriendPicture extends ConsumerStatefulWidget {
  final String? pictureKey;

  /// An avatar (the avatars' store) rather than a cover.
  final bool avatar;
  final Widget Function(BuildContext context, Uint8List? bytes) builder;

  const FriendPicture({
    super.key,
    required this.pictureKey,
    required this.builder,
    this.avatar = false,
  });

  @override
  ConsumerState<FriendPicture> createState() => _FriendPictureState();
}

class _FriendPictureState extends ConsumerState<FriendPicture> {
  StreamSubscription<String>? _sub;
  String? _asked;
  String? _loadedKey;
  Uint8List? _loaded;

  FriendsController get _c => ref.read(friendsControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    _sub = _c.coverChanges.listen((k) {
      if (k != widget.pictureKey || !mounted) return;
      // Read it again: it arrived, or was replaced or removed.
      setState(() {
        _asked = null;
        _loadedKey = null;
        _loaded = null;
      });
    });
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  Uint8List? _bytes() {
    final key = widget.pictureKey;
    if (key == null) return null;
    final now = widget.avatar ? _c.avatarNow(key) : _c.coverNow(key);
    if (now != null) return now;
    if (_loadedKey == key) return _loaded;
    if (_asked != key) {
      _asked = key;
      final load = widget.avatar ? _c.loadAvatar(key) : _c.loadCover(key);
      unawaited(
        load.then((b) {
          if (!mounted || widget.pictureKey != key) return;
          setState(() {
            _loadedKey = key;
            _loaded = b;
          });
        }),
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _bytes());
}

/// A cover a friend sent (by its key) — kept on disk, so a listen of days
/// ago and a friend offline show theirs too — or a quiet square with a note.
class FriendCover extends StatelessWidget {
  final String? coverKey;
  final double size;

  /// For an artist, who is drawn round.
  final bool circle;

  const FriendCover({
    super.key,
    required this.coverKey,
    this.size = 48,
    this.circle = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final r = BorderRadius.circular(
      circle ? size / 2 : artworkBorderRadius(size),
    );
    return FriendPicture(
      pictureKey: coverKey,
      builder: (context, bytes) => SizedBox.square(
        dimension: size,
        child: ClipRRect(
          borderRadius: r,
          child: bytes != null
              ? Image.memory(
                  bytes,
                  key: const ValueKey('friend_cover_image'),
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  cacheWidth: ArtworkImage.decodeWidthFor(
                    size,
                    MediaQuery.devicePixelRatioOf(context),
                  ),
                )
              : ColoredBox(
                  color: t.soft,
                  child: Icon(
                    AppIcons.music_note,
                    size: size * 0.4,
                    color: t.inkDisabled,
                  ),
                ),
        ),
      ),
    );
  }
}

/// A surface in the container colour of a picture friends exchanged, for a
/// cover that has no `ArtworkRef`: `CoverScope.surface` by its key. The child
/// paints [FlumaelTokens.ground].
///
/// The page's greys until the first colour is read, without a cover, and
/// with "Colours from the cover" off. The last colour stays while the next
/// is being read, so one track after another turns once.
class FriendCoverScope extends ConsumerWidget {
  final String? coverKey;
  final Widget child;

  const FriendCoverScope({
    super.key,
    required this.coverKey,
    required this.child,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on =
        coverKey != null &&
        ref.watch(themeControllerProvider.select((s) => s.coverField));
    return FriendPicture(
      pictureKey: on ? coverKey : null,
      builder: (context, bytes) => _PictureScope(
        coverKey: on ? coverKey : null,
        bytes: bytes,
        child: child,
      ),
    );
  }
}

/// The colours read from friends' covers, by key, so a card is in its colour
/// from the first frame it is drawn. A replaced picture is read again.
class FriendCoverColors {
  FriendCoverColors._();

  static const int _most = 128;
  static final Map<String, (Uint8List, Color?)> _read = {};

  /// The colour of [key] if it is known; the picture may have changed since.
  static Color? now(String? key) => _read[key]?.$2;

  static Future<Color?> of(String key, Uint8List bytes) async {
    if (_read[key] case (
      final known,
      final color,
    ) when identical(known, bytes)) {
      return color;
    }
    final color = await coverColorOf(bytes);
    _read.remove(key);
    if (_read.length >= _most) _read.remove(_read.keys.first);
    _read[key] = (bytes, color);
    return color;
  }

  /// Reads the cover [key] and its colour ahead of the page that draws them.
  static Future<void> warm(FriendsController friends, String key) async {
    try {
      final bytes = friends.coverNow(key) ?? await friends.loadCover(key);
      if (bytes != null) await of(key, bytes);
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'friends',
        key: 'cover-color',
        context: "reading the colour of a friend's cover",
      );
    }
  }
}

class _PictureScope extends StatefulWidget {
  final String? coverKey;
  final Uint8List? bytes;
  final Widget child;

  const _PictureScope({
    required this.coverKey,
    required this.bytes,
    required this.child,
  });

  @override
  State<_PictureScope> createState() => _PictureScopeState();
}

class _PictureScopeState extends State<_PictureScope> {
  late Color? _color = FriendCoverColors.now(widget.coverKey);

  /// When the card was first drawn.
  final Duration _born = SchedulerBinding.instance.currentSystemFrameTimeStamp;
  bool _still = false;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  @override
  void didUpdateWidget(_PictureScope old) {
    super.didUpdateWidget(old);
    if (!identical(old.bytes, widget.bytes) ||
        old.coverKey != widget.coverKey) {
      unawaited(_read());
    }
  }

  Future<void> _read() async {
    final bytes = widget.bytes;
    if (bytes == null) {
      if (widget.coverKey == null) _color = null;
      return;
    }
    try {
      final key = widget.coverKey;
      final color = key != null
          ? await FriendCoverColors.of(key, bytes)
          : await coverColorOf(bytes);
      if (!mounted || !identical(bytes, widget.bytes)) return;
      setState(() {
        // The first one, while the page is still arriving.
        _still =
            _color == null &&
            SchedulerBinding.instance.currentSystemFrameTimeStamp - _born <
                FlumaelMotion.swapIn;
        _color = color;
      });
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'friends',
        key: 'cover-color',
        context: "reading the colour of a friend's cover",
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final page = FlumaelTokens.page(context);
    final color = _color;
    // Without a colour a card is a quiet one, not the greys' strongest.
    return TokenFade.on(
      color,
      tokens: color == null ? page.onSheet : page.accentedBy(color).onContainer,
      still: _still,
      child: widget.child,
    );
  }
}
