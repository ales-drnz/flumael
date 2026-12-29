import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The sections of the app, in the order in which they stand everywhere, with
/// the shell branch each one is. The search is a layer over whatever page is
/// shown, never a section.
enum ShellSection {
  home(0, AppIcons.home),
  library(1, AppIcons.library_music),
  downloads(4, AppIcons.download),
  friends(5, AppIcons.group);

  final int branch;
  final IconData icon;

  const ShellSection(this.branch, this.icon);

  String label(AppLocalizations l10n) => switch (this) {
    home => l10n.navHome,
    library => l10n.navLibrary,
    downloads => l10n.navDownloads,
    friends => l10n.navFriends,
  };
}

/// The branches no section leads to.
const int searchBranch = 2;
const int settingsBranch = 3;
const int profileBranch = 6;

/// The section a shell branch is; the others are none.
ShellSection? sectionOf(int branch) =>
    ShellSection.values.where((s) => s.branch == branch).firstOrNull;

/// Where a branch's button stands among the others at the edges of a phone: the
/// dock's in their order, then the pill of settings and profile. Null for one
/// that has none.
int? placeOfBranch(int branch) => switch (branch) {
  settingsBranch => ShellSection.values.length,
  profileBranch => ShellSection.values.length + 1,
  _ => sectionOf(branch)?.index,
};

/// A section's glyph; the downloads' says that something is on its way.
class SectionGlyph extends ConsumerWidget {
  final ShellSection section;
  final double size;
  final Color color;

  const SectionGlyph(
    this.section, {
    super.key,
    required this.size,
    required this.color,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final running =
        section == ShellSection.downloads &&
        ref.watch(downloadServiceProvider.select((s) => s.batches.isNotEmpty));
    return Icon(
      running ? AppIcons.downloading : section.icon,
      size: size,
      color: color,
    );
  }
}

/// The system's own icons in the ink of the surface under them.
SystemUiOverlayStyle systemOverlayFor(FlumaelTokens t) {
  final icons = t.isDark ? Brightness.light : Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: icons,
    statusBarBrightness: t.brightness,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: icons,
  );
}
