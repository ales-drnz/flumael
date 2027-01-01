import 'package:flumael/l10n/app_localizations.dart';

/// What is said of a favourite [added] or let go; not [told], the server did not
/// answer and will know later.
String favouriteWords(
  AppLocalizations l10n, {
  required bool added,
  required bool told,
}) => switch ((added, told)) {
  (true, true) => l10n.menuFavoriteAdded,
  (false, true) => l10n.menuFavoriteRemoved,
  (true, false) => l10n.menuFavoriteAddedLater,
  (false, false) => l10n.menuFavoriteRemovedLater,
};
