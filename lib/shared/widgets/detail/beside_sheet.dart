import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/shared/widgets/detail/cover_journey.dart';
import 'package:flumael/shared/widgets/flumael/cover_scope.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A page whose header is a column that stays, in its colour, with the sheet
/// beside it. Opened from a cover, the sheet rises into its place.
class BesideSheet extends StatelessWidget {
  final ArtworkRef? cover;
  final CoverJourney? journey;

  /// How wide the column is.
  final double column;
  final Widget head;
  final Widget sheet;

  const BesideSheet({
    super.key,
    this.cover,
    this.journey,
    required this.column,
    required this.head,
    required this.sheet,
  });

  @override
  Widget build(BuildContext context) {
    final journey = this.journey;
    final room = MediaQuery.of(context);
    final width = room.size.width - column;
    final corner = Radius.circular(PageHead.cornerOf(context));
    Widget side = ClipRRect(
      borderRadius: BorderRadiusDirectional.only(
        topStart: corner,
        bottomStart: corner,
      ),
      // Its own room, as any page's.
      child: MediaQuery(
        data: room.copyWith(size: Size(width, room.size.height)),
        child: sheet,
      ),
    );
    if (journey != null) {
      side = AnimatedBuilder(
        animation: journey.progress,
        builder: (context, sheet) => Transform.translate(
          offset: Offset(0, room.size.height * (1 - journey.progress.value)),
          child: sheet,
        ),
        child: side,
      );
    }
    return CoverScope.header(
      artwork: cover,
      child: Builder(
        builder: (context) {
          final t = FlumaelTokens.of(context);
          final ground = ColoredBox(color: t.ground);
          return Stack(
            fit: StackFit.expand,
            children: [
              if (journey == null)
                ground
              else
                FadeTransition(opacity: journey.head, child: ground),
              Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: column,
                    child: Material(
                      type: MaterialType.transparency,
                      child: journey == null
                          ? head
                          : FadeTransition(opacity: journey.words, child: head),
                    ),
                  ),
                  Expanded(
                    child: TokenScope(
                      tokens: FlumaelTokens.page(context),
                      child: side,
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
