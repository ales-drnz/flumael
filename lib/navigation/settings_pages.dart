import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/transitions/flumael_page_route.dart';
import 'package:flumael/shared/widgets/flumael/app_message.dart';
import 'package:flumael/views/settings/pages/playback/advanced_page.dart';
import 'package:flumael/views/settings/pages/playback/audio_effects_page.dart';
import 'package:flumael/views/settings/pages/playback/playback_page.dart';
import 'package:flumael/views/welcome/welcome_page.dart';
import 'package:material_ui/material_ui.dart';

/// The settings that are opened from what plays, for `openPage`: over the page
/// one was on, where back finds it, and the player, again.
Widget playbackSettings({String? section}) => PlaybackPage(section: section);
Widget soundSettings({String? section}) => AudioEffectsPage(section: section);
Widget outputSettings() => const AdvancedPage();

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
