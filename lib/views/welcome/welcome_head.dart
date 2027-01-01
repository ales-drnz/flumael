import 'dart:math' as math;

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/language_controller.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/flumael/field_decoration.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_loading.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/flumael_logo.dart';
import 'package:flumael/shared/widgets/wall/wall_grid.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A step's name, and under it the place of one line: as tall in every step,
/// so what is asked begins where the wall does.
class WelcomeHead extends StatelessWidget {
  final String title;
  final Widget? line;

  const WelcomeHead({super.key, required this.title, this.line});

  /// Under the line: a long one takes it too.
  static const double _room = 12;

  static double topOf(BuildContext context) {
    final window = MediaQuery.sizeOf(context);
    return MediaQuery.paddingOf(context).top +
        (WallGrid.isLow(window)
            ? 12
            : WallGrid.isWide(window)
            ? 24
            : 8);
  }

  /// A narrow window's title stands under the bar, not in it.
  static double _above(BuildContext context) =>
      topOf(context) +
      (WallGrid.isWide(MediaQuery.sizeOf(context))
          ? 0
          : FlumaelTokens.controlL + 2);

  static double _title(BuildContext context) =>
      WallGrid.isLow(MediaQuery.sizeOf(context))
      ? 40
      : TitleRole.page
            .scalerOf(context)
            .scale(TitleRole.page.sizeFor(context) * TitleRole.page.height)
            .ceilToDouble();

  static double _line(BuildContext context) {
    final line = MediaQuery.textScalerOf(context).scale(24);
    // Large words take two.
    return line <= 34 ? 48 : 2 * line + 8;
  }

  static double heightOf(BuildContext context) =>
      _above(context) + _title(context) + _line(context) + _room;

  @override
  Widget build(BuildContext context) {
    final wide = WallGrid.isWide(MediaQuery.sizeOf(context));
    return SizedBox(
      height: heightOf(context),
      child: Padding(
        // On a wide window it stands between the bar's two ends.
        padding: EdgeInsets.only(
          top: _above(context),
          left: wide ? 160 : FlumaelTokens.gutterNarrow,
          right: wide ? 160 : FlumaelTokens.gutterNarrow,
        ),
        child: Column(
          children: [
            SizedBox(
              height: _title(context),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Semantics(
                  header: true,
                  liveRegion: true,
                  child: TitleText(title, role: TitleRole.page, maxLines: 1),
                ),
              ),
            ),
            if (line != null)
              ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: _line(context),
                  maxHeight: _line(context) + _room,
                ),
                child: Center(heightFactor: 1, child: line),
              ),
          ],
        ),
      ),
    );
  }
}

/// A step's one line of words.
class WelcomeLine extends StatelessWidget {
  final String words;

  /// Something is waited for.
  final bool waits;

  const WelcomeLine(this.words, {super.key, this.waits = false});

  @override
  Widget build(BuildContext context) {
    final color = FlumaelTokens.of(context).inkMuted;
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 8,
      children: [
        if (waits) const FlumaelLoading(size: 24),
        Flexible(
          child: Semantics(
            liveRegion: true,
            child: Text(
              words,
              maxLines: 3,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: words.length > 64
                  ? FlumaelTokens.body(color: color)
                  : FlumaelTokens.bodyL(color: color),
            ),
          ),
        ),
      ],
    );
  }
}

/// For who is not on the wall: a quiet button that becomes a field.
class ArtistFinder extends StatelessWidget {
  final bool open;
  final TextEditingController name;
  final VoidCallback onOpen;
  final VoidCallback onClose;
  final ValueChanged<String> onChanged;

  const ArtistFinder({
    super.key,
    required this.open,
    required this.name,
    required this.onOpen,
    required this.onClose,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    if (!open) {
      return FlumaelButton(
        icon: AppIcons.search,
        label: l10n.welcomeFindArtist,
        style: FlumaelButtonStyle.plain,
        onTap: onOpen,
      );
    }
    return Container(
      constraints: const BoxConstraints(
        maxWidth: 360,
        minHeight: FlumaelTokens.controlM,
      ),
      padding: const EdgeInsetsDirectional.only(end: 4),
      decoration: ShapeDecoration(
        color: t.surfaceContainerHighest,
        shape: const StadiumBorder(),
      ),
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: Semantics(
              label: l10n.welcomeFindArtist,
              child: TextField(
                controller: name,
                autofocus: true,
                autocorrect: false,
                enableSuggestions: false,
                cursorColor: t.ink,
                textInputAction: TextInputAction.search,
                style: FlumaelTokens.bodyL(color: t.ink),
                onChanged: onChanged,
                decoration: boxedField(
                  context,
                  style: FlumaelTokens.bodyL(color: t.ink),
                  height: FlumaelTokens.controlM,
                  hint: l10n.welcomeFindArtist,
                  hintColor: t.inkMuted,
                  start: 16,
                  leading: Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: Icon(AppIcons.search, size: 20, color: t.inkMuted),
                  ),
                ),
              ),
            ),
          ),
          FlumaelIconButton(
            icon: AppIcons.close,
            size: FlumaelTokens.controlS,
            tooltip: l10n.commonClose,
            onTap: onClose,
          ),
        ],
      ),
    );
  }
}

/// The way back, the language and the way out: in their places from the first
/// step to the last, and they scroll with the page.
class WelcomeBar extends StatelessWidget {
  final ScrollController scroll;
  final bool shown;

  /// Nothing to go back to yet: the app's own sign is there.
  final bool first;
  final VoidCallback? onBack;
  final VoidCallback onLater;

  /// The questions alone, asked again: the way out changes nothing.
  final bool again;

  const WelcomeBar({
    super.key,
    required this.scroll,
    required this.shown,
    required this.first,
    required this.onBack,
    required this.onLater,
    this.again = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final gutter = WallGrid.isWide(MediaQuery.sizeOf(context)) ? 24.0 : 12.0;
    return Positioned(
      top: WelcomeHead.topOf(context),
      left: gutter,
      right: gutter,
      child: IgnorePointer(
        ignoring: !shown,
        child: ExcludeFocus(
          excluding: !shown,
          child: ExcludeSemantics(
            excluding: !shown,
            child: AnimatedOpacity(
              opacity: shown ? 1 : 0,
              duration: FlumaelMotion.swap(context, FlumaelMotion.swapIn),
              child: ScrolledAway(
                scroll: scroll,
                child: SizedBox(
                  height: FlumaelTokens.controlL,
                  child: Row(
                    children: [
                      if (first)
                        const SizedBox.square(
                          dimension: FlumaelTokens.controlL,
                          child: Center(child: FlumaelLogo(size: 40)),
                        )
                      else if (onBack != null)
                        FlumaelIconButton(
                          icon: AppIcons.arrow_back,
                          size: FlumaelTokens.controlL,
                          tooltip: l10n.commonBack,
                          onTap: onBack,
                        ),
                      const Spacer(),
                      if (!again) const _Language(),
                      FlumaelButton(
                        label: again ? l10n.commonCancel : l10n.welcomeLater,
                        style: FlumaelButtonStyle.plain,
                        onTap: onLater,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What goes up with the page without being in it.
class ScrolledAway extends StatelessWidget {
  final ScrollController scroll;
  final Widget child;

  const ScrolledAway({super.key, required this.scroll, required this.child});

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: scroll,
    builder: (context, child) => Transform.translate(
      offset: Offset(
        0,
        // Two while one step takes another's place.
        scroll.positions.length == 1 ? -math.max(0.0, scroll.offset) : 0,
      ),
      child: child,
    ),
    child: child,
  );
}

/// The app's language; the system's until one is picked.
class _Language extends ConsumerWidget {
  const _Language();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final picked = ref.watch(languageControllerProvider);
    void set(String? code) => ref
        .read(languageControllerProvider.notifier)
        .set(code == null ? null : Locale(code));
    return MenuButton(
      icon: AppIcons.translate,
      tooltip: l10n.languageTitle,
      menuBuilder: (context) => [
        AppMenuItem(
          label: l10n.settingsAppearanceThemeModeSystem,
          selected: picked == null,
          onPressed: () => set(null),
        ),
        for (final e in LanguageController.names.entries)
          AppMenuItem(
            label: e.value,
            selected: picked?.languageCode == e.key,
            onPressed: () => set(e.key),
          ),
      ],
    );
  }
}
