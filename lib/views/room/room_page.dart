import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// One step of the Together page, which scrolls on its own: the next one
/// starts at its top.
class RoomPage extends StatelessWidget {
  final Widget child;

  const RoomPage({super.key, required this.child});

  @override
  Widget build(BuildContext context) => ListView(
    padding: EdgeInsets.symmetric(
      horizontal: PageInset.of(context),
      vertical: FlumaelTokens.titleGap,
    ),
    children: [child],
  );
}
