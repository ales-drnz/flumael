import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/player/providers/album_tint_provider.dart';
import 'package:flumael/shared/providers/cover_color_provider.dart';
import 'package:flumael/shared/providers/theme_controller.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// What is under it belongs to one cover, and takes its colours: its buttons
/// on the page's own ground (an album's actions), or with [CoverScope.surface]
/// everything that stands on a surface in the cover's container colour (a
/// page's header, a genre), which the child paints with
/// [FlumaelTokens.ground]. A blend takes its first cover's colour.
///
/// The page's own greys until the colour is read, without a cover, and with
/// "Colours from the cover" off. For a few things on a page: a row of a long
/// list takes its set from [FlumaelTokens.cover] directly.
///
/// A page's header is a [CoverScope.header]: a surface that takes the colour of
/// what is playing, a tone away from the player's, as the whole app does, and
/// its own cover's once that is what plays ([appFollowsPlayingProvider]).
class CoverScope extends ConsumerWidget {
  final ArtworkRef? artwork;
  final bool _surface;
  final bool _header;
  final Widget child;

  const CoverScope({super.key, required this.artwork, required this.child})
    : _surface = false,
      _header = false;

  const CoverScope.surface({
    super.key,
    required this.artwork,
    required this.child,
  }) : _surface = true,
       _header = false;

  const CoverScope.header({
    super.key,
    required this.artwork,
    required this.child,
  }) : _surface = true,
       _header = true;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(themeControllerProvider.select((s) => s.coverField));
    final color = _header && ref.watch(appFollowsPlayingProvider)
        ? ref.watch(albumTintProvider)
        : on
        ? ref.watch(coverColorProvider(artwork?.leading)).value
        : null;
    final set = FlumaelTokens.page(context).accentedBy(color);
    // Without a colour a surface is a quiet one, not the greys' strongest.
    return TokenFade.on(
      color,
      tokens: !_surface
          ? set
          : color == null
          ? set.onSheet
          : _header
          ? set.onHeader
          : set.onContainer,
      child: child,
    );
  }
}

/// A [TokenScope] whose set fades to the next one: the player going from
/// one cover's field to another's.
class TokenFade extends StatefulWidget {
  final FlumaelTokens tokens;
  final Object? _cause;

  /// The next change is taken at once: a first colour that is on its way
  /// while the page itself arrives is not a change to look at.
  final bool still;
  final Widget child;

  /// It fades to every new set.
  const TokenFade({
    super.key,
    required this.tokens,
    this.still = false,
    required this.child,
  }) : _cause = tokens;

  /// It fades when [cause] changes, a cover's colour. Any other change is a
  /// step of the page's own turn (`AlbumTintScope`): it is taken at once, and
  /// a fade on its way goes on towards the new end.
  const TokenFade.on(
    Object? cause, {
    super.key,
    required this.tokens,
    this.still = false,
    required this.child,
  }) : _cause = cause;

  @override
  State<TokenFade> createState() => _TokenFadeState();
}

class _TokenFadeState extends State<TokenFade>
    with SingleTickerProviderStateMixin {
  /// Made at the first change: most covers keep their colour.
  AnimationController? _fade;
  late FlumaelTokens _from;

  FlumaelTokens _shown(FlumaelTokens to) {
    final fade = _fade;
    return fade == null || fade.isCompleted
        ? to
        : FlumaelTokens.lerp(
            _from,
            to,
            FlumaelMotion.curve.transform(fade.value),
          );
  }

  @override
  void didUpdateWidget(TokenFade old) {
    super.didUpdateWidget(old);
    if (old._cause == widget._cause) return;
    if (widget.still) {
      _fade?.value = 1;
      return;
    }
    _from = _shown(old.tokens);
    final fade = _fade ??= AnimationController(
      vsync: this,
      duration: FlumaelMotion.field,
    )..addListener(() => setState(() {}));
    fade.forward(from: 0);
  }

  @override
  void dispose() {
    _fade?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      TokenScope(tokens: _shown(widget.tokens), child: widget.child);
}
