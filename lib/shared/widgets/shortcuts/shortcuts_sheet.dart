import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/rows/list_segments.dart';
import 'package:flumael/shared/widgets/shortcuts/key_cap.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Whether this device has a keyboard to speak of.
bool get hasShortcuts => switch (defaultTargetPlatform) {
  TargetPlatform.linux ||
  TargetPlatform.windows ||
  TargetPlatform.macOS => true,
  _ => false,
};

/// Every key the app answers to, from Ctrl+/ and from Settings.
Future<void> showShortcuts(BuildContext context) => showFlumaelSheet<void>(
  context,
  maxWidth: 880,
  builder: (_) => const _Shortcuts(),
);

/// One action, and the ways to it: each a chord of keys pressed together.
typedef _Shortcut = (String action, List<List<KeyCap>> chords);

class _Shortcuts extends StatelessWidget {
  const _Shortcuts();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final mac = defaultTargetPlatform == TargetPlatform.macOS;
    final left = KeyCap.icon(AppIcons.arrow_back, l10n.keyLeft);
    final right = KeyCap.icon(AppIcons.arrow_forward, l10n.keyRight);
    final up = KeyCap.icon(AppIcons.arrow_upward, l10n.keyUp);
    final down = KeyCap.icon(AppIcons.arrow_downward, l10n.keyDown);
    final command = mac
        ? KeyCap.icon(AppIcons.keyboard_command_key, l10n.keyCommand)
        : const KeyCap('Ctrl');
    final option = mac
        ? KeyCap.icon(AppIcons.keyboard_option_key, l10n.keyOption)
        : const KeyCap('Alt');
    final shift = KeyCap(l10n.keyShift);
    final playback = <_Shortcut>[
      (
        l10n.shortcutPlayPause,
        [
          [KeyCap(l10n.keySpace)],
        ],
      ),
      (
        l10n.shortcutTracks,
        [
          [if (mac) shift, command, left, right],
        ],
      ),
      (
        l10n.shortcutSeek,
        [
          [shift, left, right],
        ],
      ),
      (
        l10n.playerVolume,
        [
          [command, up, down],
        ],
      ),
    ];
    final app = <_Shortcut>[
      (
        l10n.navSearch,
        [
          [command, const KeyCap('F')],
          [command, const KeyCap('K')],
          [const KeyCap('/')],
        ],
      ),
      (
        l10n.shortcutSections,
        [
          [
            command,
            const KeyCap('1'),
            const KeyCap('2'),
            const KeyCap('3'),
            const KeyCap('4'),
          ],
        ],
      ),
      (
        l10n.navSettings,
        [
          [command, const KeyCap(',')],
        ],
      ),
      (
        l10n.shortcutBack,
        [
          [const KeyCap('Esc')],
          [if (mac) command else option, left],
        ],
      ),
      (
        l10n.shortcutPanes,
        [
          [const KeyCap('F6')],
          [shift, const KeyCap('F6')],
        ],
      ),
      (
        l10n.shortcutRefresh,
        [
          [const KeyCap('F5')],
          [command, const KeyCap('R')],
        ],
      ),
      (
        l10n.shortcutSelectAll,
        [
          [command, const KeyCap('A')],
        ],
      ),
      (
        l10n.shortcutMenu,
        [
          [shift, const KeyCap('F10')],
        ],
      ),
      (
        l10n.shortcutThis,
        [
          [command, const KeyCap('/')],
        ],
      ),
    ];
    final queue = <_Shortcut>[
      (
        l10n.shortcutQueueMove,
        [
          [option, up, down],
        ],
      ),
      (
        l10n.queueRemove,
        [
          [
            mac
                ? KeyCap.icon(AppIcons.backspace, l10n.keyBackspace)
                : KeyCap(l10n.keyDelete),
          ],
        ],
      ),
    ];
    return FlumaelSheetBody(
      title: l10n.shortcutsTitle,
      body: LayoutBuilder(
        builder: (context, c) {
          final first = _Group(l10n.shortcutsPlayback, playback);
          final second = _Group(l10n.shortcutsApp, app);
          final third = _Group(l10n.playerQueue, queue);
          const gap = SizedBox(height: FlumaelTokens.sheetPad);
          // Two columns as long as each other.
          return c.maxWidth < 640
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [first, gap, second, gap, third],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: FlumaelTokens.itemGap,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [first, gap, third],
                      ),
                    ),
                    Expanded(child: second),
                  ],
                );
        },
      ),
    );
  }
}

class _Group extends StatelessWidget {
  final String title;
  final List<_Shortcut> shortcuts;

  const _Group(this.title, this.shortcuts);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TitleText(title, role: TitleRole.group),
      const SizedBox(height: FlumaelTokens.inlineGap),
      RowGroup(
        // Round the keys, as far from them as the row's sides.
        corner: KeyCap.radius + FlumaelTokens.rowInset,
        children: [for (final s in shortcuts) _Row(s)],
      ),
    ],
  );
}

class _Row extends StatelessWidget {
  final _Shortcut shortcut;

  const _Row(this.shortcut);

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final (action, chords) = shortcut;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: FlumaelTokens.rowInset),
        child: Row(
          children: [
            Expanded(
              child: Text(action, style: FlumaelTokens.body(color: t.ink)),
            ),
            const SizedBox(width: FlumaelTokens.controlGap),
            Row(
              spacing: FlumaelTokens.itemGap,
              children: [
                for (final keys in chords) Row(spacing: 4, children: keys),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
