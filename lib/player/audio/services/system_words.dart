import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/language_controller.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The app's words for what the system draws, where there is no context: in the
/// language picked, or the system's.
AppLocalizations systemWords(Ref ref) => lookupAppLocalizations(
  ref.read(languageControllerProvider) ??
      basicLocaleListResolution(
        WidgetsBinding.instance.platformDispatcher.locales,
        AppLocalizations.supportedLocales,
      ),
);
