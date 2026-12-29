import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/transitions/flumael_page_route.dart';
import 'package:flumael/shared/widgets/flumael/app_message.dart';
import 'package:flumael/views/settings/pages/playback/advanced_page.dart';
import 'package:flumael/views/welcome/welcome_page.dart';
import 'package:material_ui/material_ui.dart';

/// Pushes the output and buffer settings (`AdvancedPage`) on [navigator].
///
/// It lives here, not with its caller (the conversions sheet in
/// `lib/shared`), because `lib/shared` may not import `lib/views`: like
/// `openPage`'s entity pages, the pages themselves are known to navigation.
void pushAdvancedSettings(NavigatorState navigator) =>
    navigator.push(FlumaelPageRoute<void>.page(const AdvancedPage()));

/// The questions of the first run, asked again over all of the window: [root]
/// is the app's own navigator. [messenger] says when they were answered.
Future<void> askTasteAgain(
  NavigatorState root,
  ScaffoldMessengerState messenger,
) async {
  final route = FlumaelPageRoute<bool>.page(const WelcomePage.again());
  root.push(route).ignore();
  // Once it has gone: a message would go with it.
  final answered = await route.completed;
  if (!(answered ?? false) || !messenger.mounted) return;
  showAppMessage(
    messenger,
    AppLocalizations.of(messenger.context).tasteAgainDone,
  );
}
