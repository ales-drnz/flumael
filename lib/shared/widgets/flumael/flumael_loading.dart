import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Something is on its way and has no shape yet to stand in for it: a
/// search, a connection, the next page. Content whose shape is known has a
/// `LoadingBlock` instead. Still under reduce motion.
class FlumaelLoading extends StatelessWidget {
  final double size;

  /// How far it has come, where a finger brings it; null once it turns by
  /// itself.
  final double? value;

  const FlumaelLoading({super.key, this.size = 48, this.value});

  @override
  Widget build(BuildContext context) {
    return LoadingIndicator(
      value: FlumaelMotion.reduced(context) ? 0.0 : value,
      color: FlumaelTokens.of(context).primary,
      constraints: BoxConstraints.tight(Size.square(size)),
      semanticsLabel: AppLocalizations.of(context).commonLoading,
    );
  }
}
