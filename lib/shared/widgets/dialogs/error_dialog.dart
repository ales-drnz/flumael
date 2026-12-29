import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/widgets/flumael/copy_button.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:material_ui/material_ui.dart';

/// What to do about [error], in words: a lost connection and a server that
/// answered badly are different, and neither shows the raw exception.
String failureWords(AppLocalizations l10n, Object error) =>
    isNetworkFailure(error)
    ? '${l10n.noConnection}. ${l10n.noConnectionMessage}'
    : isSignInRefused(error)
    ? l10n.settingsServersSignInRequired
    : l10n.libraryLoadFailedMessage;

/// Shows a failure in the one sheet, like every other question the app asks.
///
/// ```dart
/// ErrorDialog.failure(context, l10n.menuRadioFailed, error, onRetry: start);
/// ```
abstract final class ErrorDialog {
  /// [what] did not work, and [why], in words that are known: the sheet has
  /// nothing more to say, and nothing to try again by itself.
  static Future<void> show(BuildContext context, String what, String why) =>
      showFlumaelSheet<void>(
        context,
        builder: (context) =>
            _ErrorSheet(title: what, message: why, details: '$what\n$why'),
      );

  /// [what] did not work, because of [error]: the sheet says what to do, and
  /// the technical text is only copied. [onRetry] must not need the widget it
  /// was asked from. A request nobody waits for any more is not a failure.
  static Future<void> failure(
    BuildContext context,
    String what,
    Object error, {
    VoidCallback? onRetry,
  }) async {
    if (isRequestCancelled(error)) return;
    return showFlumaelSheet<void>(
      context,
      builder: (context) => _ErrorSheet(
        title: what,
        message: failureWords(AppLocalizations.of(context), error),
        details: '$what\n${ErrorReporter.redact('$error')}',
        onRetry: onRetry,
      ),
    );
  }

  /// A failure whose own words are known: [title] says what, [message] why and
  /// what to do. [details] is only copied.
  static Future<void> explained(
    BuildContext context, {
    required String title,
    required String message,
    required String details,
    VoidCallback? onRetry,
  }) => showFlumaelSheet<void>(
    context,
    builder: (context) => _ErrorSheet(
      title: title,
      message: message,
      details: '$title\n$details',
      onRetry: onRetry,
    ),
  );
}

class _ErrorSheet extends StatelessWidget {
  final String title;
  final String message;

  /// What Copy takes.
  final String details;
  final VoidCallback? onRetry;

  const _ErrorSheet({
    required this.title,
    required this.message,
    required this.details,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FlumaelSheetBody(
      title: title,
      message: message,
      actions: [
        // Copy leaves the sheet open; the other closes it.
        CopyButton(
          label: l10n.commonCopyDetails,
          text: () => details,
          style: FlumaelButtonStyle.soft,
        ),
        FlumaelButton(
          label: onRetry == null ? l10n.commonOk : l10n.commonTryAgain,
          autofocus: true,
          onTap: () {
            Navigator.pop(context);
            onRetry?.call();
          },
        ),
      ],
    );
  }
}
