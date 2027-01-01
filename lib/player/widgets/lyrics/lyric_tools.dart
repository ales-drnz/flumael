import 'dart:async';

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/providers/lyric_shift_provider.dart';
import 'package:flumael/player/providers/lyrics_settings_provider.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// A synced text with the button that moves it, there while it is touched or
/// under the pointer: read, it has nothing over it.
class LyricTools extends StatefulWidget {
  final double inset;

  /// Some of its lines have a translation.
  final bool translated;
  final Widget child;

  const LyricTools({
    super.key,
    required this.inset,
    required this.translated,
    required this.child,
  });

  /// How long after a touch it stays.
  static const Duration stay = Duration(seconds: 3);

  @override
  State<LyricTools> createState() => _LyricToolsState();
}

class _LyricToolsState extends State<LyricTools> {
  bool _touched = false;
  bool _under = false;
  bool _open = false;
  bool _focused = false;
  Timer? _leaves;

  void _touch(PointerEvent _) {
    _leaves?.cancel();
    if (!_touched) setState(() => _touched = true);
  }

  void _letGo(PointerEvent _) {
    _leaves?.cancel();
    _leaves = Timer(LyricTools.stay, () => setState(() => _touched = false));
  }

  @override
  void dispose() {
    _leaves?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final shown =
        _touched ||
        _under ||
        _open ||
        _focused ||
        MediaQuery.accessibleNavigationOf(context);
    return MouseRegion(
      onEnter: (_) => setState(() => _under = true),
      onExit: (_) => setState(() => _under = false),
      child: Listener(
        onPointerDown: _touch,
        onPointerUp: _letGo,
        onPointerCancel: _letGo,
        child: Stack(
          fit: StackFit.expand,
          children: [
            widget.child,
            PositionedDirectional(
              end: widget.inset,
              bottom: widget.inset,
              child: IgnorePointer(
                ignoring: !shown,
                child: AnimatedOpacity(
                  opacity: shown ? 1 : 0,
                  // There for a screen reader at any time.
                  alwaysIncludeSemantics: true,
                  duration: FlumaelMotion.swap(context, FlumaelMotion.swapIn),
                  child: Focus(
                    canRequestFocus: false,
                    skipTraversal: true,
                    onFocusChange: (on) => setState(() => _focused = on),
                    child: MenuDrop(
                      onOpenChanged: (open) => setState(() => _open = open),
                      menuBuilder: (_) => [
                        const _Shift(),
                        if (widget.translated) ...[
                          const AppMenuDivider(),
                          const _Translation(),
                        ],
                      ],
                      builder: (context, toggle) => FlumaelIconButton(
                        icon: AppIcons.tune,
                        size: FlumaelTokens.controlL,
                        style: FlumaelButtonStyle.soft,
                        tooltip: l10n.lyricsShiftTitle,
                        onTap: toggle,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// How much later the text is, in words: "+0.5 s".
String lyricShiftLabel(AppLocalizations l10n, Duration shift) {
  final seconds = shift.inMilliseconds / 1000;
  final figure = NumberFormat(
    seconds == 0 ? '0' : '+0.0;-0.0',
    l10n.localeName,
  ).format(seconds);
  return l10n.lyricsShiftBy(figure);
}

class _Shift extends ConsumerWidget {
  const _Shift();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final t = FlumaelTokens.of(context);
    final shift = ref.watch(lyricShiftProvider) ?? Duration.zero;
    final mover = ref.read(lyricShiftProvider.notifier);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppMenuLabel(l10n.lyricsShiftTitle),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              FlumaelIconButton(
                icon: AppIcons.remove,
                style: FlumaelButtonStyle.soft,
                tooltip: l10n.lyricsShiftEarlier,
                onTap: shift <= -LyricShift.most ? null : mover.earlier,
              ),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    lyricShiftLabel(l10n, shift),
                    textAlign: TextAlign.center,
                    style: FlumaelTokens.figures(color: t.ink, size: 16),
                  ),
                ),
              ),
              FlumaelIconButton(
                icon: AppIcons.add,
                style: FlumaelButtonStyle.soft,
                tooltip: l10n.lyricsShiftLater,
                onTap: shift >= LyricShift.most ? null : mover.later,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Text(
            l10n.lyricsShiftNote,
            style: FlumaelTokens.caption(color: t.inkMuted),
          ),
        ),
        if (shift != Duration.zero)
          FlumaelButton(
            label: l10n.settingsPedalReset,
            style: FlumaelButtonStyle.soft,
            onTap: mover.reset,
          ),
      ],
    );
  }
}

class _Translation extends ConsumerWidget {
  const _Translation();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final now = ref.watch(lyricsSettingsProvider);
    final settings = ref.read(lyricsSettingsProvider.notifier);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: FlumaelTokens.segmentGap,
      children: MenuItemPlace.group([
        AppMenuLabel(l10n.settingsPlaybackLyricsTranslationTitle),
        for (final mode in LyricsTranslationMode.values)
          AppMenuItem(
            label: switch (mode) {
              LyricsTranslationMode.hidden => l10n.lyricsTranslationHidden,
              LyricsTranslationMode.below => l10n.lyricsTranslationBelow,
              LyricsTranslationMode.replace => l10n.lyricsTranslationReplace,
            },
            selected: mode == now,
            onPressed: () => unawaited(settings.setTranslationMode(mode)),
          ),
      ]),
    );
  }
}
