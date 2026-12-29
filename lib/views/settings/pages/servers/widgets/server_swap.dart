import 'dart:ui' show lerpDouble;

import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/fill_level.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/server_mark.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_rounded.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/settings/pages/servers/server_actions.dart';
import 'package:flumael/views/settings/pages/servers/widgets/server_widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Shows a change of the server in use: the one chosen grows and rises to the
/// place of the one in use, which goes down to the others and shrinks. What
/// the new one holds comes in last.
///
/// The two that travel are drawn over the page, from place to place, while
/// their [ServerSpot]s stay out of sight. A server with no place in sight at
/// one of the ends does not travel.
class ServerSwap extends StatefulWidget {
  /// The server in use.
  final MusicServer? active;
  final Widget child;

  const ServerSwap({super.key, required this.active, required this.child});

  @override
  State<ServerSwap> createState() => _ServerSwapState();
}

class _ServerSwapState extends State<ServerSwap>
    with SingleTickerProviderStateMixin {
  late final AnimationController _run = AnimationController.unbounded(
    vsync: this,
    value: 1,
  );
  final Map<String, _ServerSpotState> _spots = {};

  /// Those on their way, the one that grows last: it goes over the other.
  List<_Travel> _travels = const [];

  _Place? _placeOf(String? id) {
    final spot = _spots[id];
    final box = spot?.context.findRenderObject();
    final mine = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return null;
    final at = box.localToGlobal(Offset.zero, ancestor: mine) & box.size;
    return _Place(spot!.widget.outset.inflateRect(at), spot.widget.corners);
  }

  @override
  void didUpdateWidget(ServerSwap old) {
    super.didUpdateWidget(old);
    final (was, now) = (old.active, widget.active);
    if (was?.id == now?.id || FlumaelMotion.reduced(context)) return;
    _travels = [
      for (final (server, grows) in [(was, false), (now, true)])
        if (server != null)
          if (_placeOf(server.id) case final from?)
            _Travel(server, from, grows: grows),
    ];
    if (_travels.isEmpty) return;
    _run.value = 0;
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  void _start() {
    if (!mounted) return;
    setState(() {
      _travels = [
        for (final travel in _travels)
          if (_placeOf(travel.server.id) case final to?) travel..to = to,
      ];
    });
    _run.animateWith(ArrivingSpring(FlumaelSprings.spatial)).whenComplete(() {
      if (mounted) setState(() => _travels = const []);
    });
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _SwapScope(
    state: this,
    away: {for (final travel in _travels) travel.server.id},
    child: Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (_travels.isNotEmpty)
          ExcludeSemantics(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _run,
                builder: (context, _) => Stack(
                  children: [
                    for (final travel in _travels)
                      Positioned.fromRect(
                        rect: travel.rect(_run.value),
                        child: _Traveller(travel: travel, way: _run.value),
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Where a server's slice stands in the page, and its corners there.
class _Place {
  final Rect rect;
  final BorderRadius corners;

  const _Place(this.rect, this.corners);
}

class _Travel {
  final MusicServer server;

  /// To the place of the server in use, or from it.
  final bool grows;
  final _Place from;
  _Place to;

  _Travel(this.server, this.from, {required this.grows}) : to = from;

  Rect rect(double way) => Rect.lerp(from.rect, to.rect, way)!;
}

/// A server between its two slices.
class _Traveller extends StatelessWidget {
  final _Travel travel;
  final double way;

  const _Traveller({required this.travel, required this.way});

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final server = travel.server;
    final large = travel.grows ? way : 1 - way;
    final end = const Interval(0.6, 1).transform(way.clamp(0.0, 1.0));
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: FillLevel.segment(context),
        shape: RoundedBorder(
          borderRadius: BorderRadius.lerp(
            travel.from.corners,
            travel.to.corners,
            way.clamp(0.0, 1.0),
          )!,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: FlumaelTokens.rowInset),
        child: Row(
          children: [
            ServerMark(
              server.type,
              size: lerpDouble(smallServerMark, serverMarkSize, large)!,
            ),
            SizedBox(width: lerpDouble(12, FlumaelTokens.itemGap, large)),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    server.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle.lerp(
                      FlumaelTokens.titleM(color: t.ink),
                      TitleRole.section.style(context),
                      large.clamp(0.0, 1.0),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    serverLocation(server),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: FlumaelTokens.meta(color: t.inkMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: FlumaelTokens.controlGap),
            Opacity(
              opacity: end,
              child: travel.grows
                  ? Icon(AppIcons.chevron_right, size: 22, color: t.inkMuted)
                  : FlumaelButton(
                      label: AppLocalizations.of(context).settingsServersUse,
                      style: FlumaelButtonStyle.soft,
                      onTap: () {},
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SwapScope extends InheritedWidget {
  final _ServerSwapState state;
  final Set<String> away;

  const _SwapScope({
    required this.state,
    required this.away,
    required super.child,
  });

  static _SwapScope? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SwapScope>();

  @override
  bool updateShouldNotify(_SwapScope old) =>
      away.length != old.away.length || !away.containsAll(old.away);
}

/// The place of a server's slice, out of sight while the server is on its way
/// ([ServerSwap]).
class ServerSpot extends StatefulWidget {
  final MusicServer server;

  /// Those of the slice, and how far it goes past [child].
  final BorderRadius corners;
  final EdgeInsets outset;
  final Widget child;

  ServerSpot({
    required this.server,
    required this.corners,
    this.outset = EdgeInsets.zero,
    required this.child,
  }) : super(key: ValueKey(server.id));

  @override
  State<ServerSpot> createState() => _ServerSpotState();
}

class _ServerSpotState extends State<ServerSpot> {
  _ServerSwapState? _swap;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _swap = _SwapScope.of(context)?.state;
    _swap?._spots[widget.server.id] = this;
  }

  @override
  void dispose() {
    if (_swap?._spots[widget.server.id] == this) {
      _swap!._spots.remove(widget.server.id);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: _SwapScope.of(context)?.away.contains(widget.server.id) ?? false
        ? 0
        : 1,
    child: widget.child,
  );
}

/// What stands under the server in use, which comes in once it is there.
class SwapRest extends StatelessWidget {
  final Widget child;

  const SwapRest({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final run = _SwapScope.of(context)?.state._run;
    return FadeTransition(
      opacity: run?.drive(_Last()) ?? const AlwaysStoppedAnimation<double>(1),
      child: child,
    );
  }
}

/// The last part of a way that may pass its end.
class _Last extends Animatable<double> {
  @override
  double transform(double t) => ((t - 0.6) / 0.4).clamp(0.0, 1.0);
}
