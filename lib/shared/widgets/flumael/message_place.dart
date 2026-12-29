import 'package:flumael/theme/flumael_motion.dart';
import 'package:material_ui/material_ui.dart';

/// Where the messages of the Scaffold in [child] stand. One that is shown
/// never jumps: while the player is on its way, or when its [place] becomes
/// another, it fades out where it is and back in where it goes. How long it
/// stays is the messenger's to say, and goes on meanwhile.
///
/// Another [inset] of the same place, a column being resized, is followed as
/// it is. Under reduce motion every place is taken at once.
class MessagePlace extends StatefulWidget {
  /// Which place it is; compared by value.
  final Object place;
  final EdgeInsets inset;

  /// The player, from 0 in its place to 1 open.
  final Animation<double> player;
  final Widget child;

  const MessagePlace({
    super.key,
    required this.place,
    required this.inset,
    required this.player,
    required this.child,
  });

  @override
  State<MessagePlace> createState() => _MessagePlaceState();
}

class _MessagePlaceState extends State<MessagePlace>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shown = AnimationController(
    vsync: this,
    duration: FlumaelMotion.micro,
    value: 1,
  )..addStatusListener(_onStatus);
  late final Animation<double> _opacity = _shown.drive(
    CurveTween(curve: FlumaelMotion.fadeCurve),
  );

  late Object _place = widget.place;
  late EdgeInsets _inset = widget.inset;

  /// The parts of a message on screen: with none, nothing has to fade.
  int _parts = 0;

  @override
  void initState() {
    super.initState();
    widget.player.addListener(_follow);
  }

  @override
  void didUpdateWidget(MessagePlace old) {
    super.didUpdateWidget(old);
    if (old.player != widget.player) {
      old.player.removeListener(_follow);
      widget.player.addListener(_follow);
    }
    if (_parts == 0 || _shown.isDismissed || FlumaelMotion.reduced(context)) {
      _place = widget.place;
    }
    if (_place == widget.place) _inset = widget.inset;
    _follow();
  }

  @override
  void dispose() {
    widget.player.removeListener(_follow);
    _shown.dispose();
    super.dispose();
  }

  bool get _onItsWay =>
      widget.player.value > 0.001 && widget.player.value < 0.999;

  void _follow() {
    if (_parts == 0 || FlumaelMotion.reduced(context)) {
      if (_shown.value != 1) _shown.value = 1;
    } else if (_onItsWay || _place != widget.place) {
      if (!_shown.isDismissed && _shown.status != AnimationStatus.reverse) {
        _shown.reverse();
      }
    } else if (!_shown.isForwardOrCompleted) {
      _shown.forward();
    }
  }

  void _onStatus(AnimationStatus status) {
    if (!status.isDismissed || _place == widget.place) return;
    setState(() {
      _place = widget.place;
      _inset = widget.inset;
    });
    _follow();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _opacity,
    builder: (context, child) {
      final theme = Theme.of(context);
      final messages = theme.snackBarTheme;
      final ground = messages.backgroundColor;
      return Theme(
        data: theme.copyWith(
          snackBarTheme: messages.copyWith(
            insetPadding: _inset,
            // What is written on it fades by itself ([MessagePart]).
            backgroundColor: ground?.withValues(
              alpha: ground.a * _opacity.value,
            ),
          ),
        ),
        child: child!,
      );
    },
    child: widget.child,
  );
}

/// The words of a message, or its button: they fade with the ground under
/// them, which is the theme's. Outside a [MessagePlace] they are only there.
class MessagePart extends StatefulWidget {
  final Widget child;

  const MessagePart({super.key, required this.child});

  @override
  State<MessagePart> createState() => _MessagePartState();
}

class _MessagePartState extends State<MessagePart> {
  late final _MessagePlaceState? _at = context
      .findAncestorStateOfType<_MessagePlaceState>();

  @override
  void initState() {
    super.initState();
    _at?._parts++;
  }

  @override
  void dispose() {
    _at?._parts--;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => switch (_at) {
    null => widget.child,
    final at => FadeTransition(
      opacity: at._opacity,
      // Still read while it moves.
      alwaysIncludeSemantics: true,
      child: widget.child,
    ),
  };
}
