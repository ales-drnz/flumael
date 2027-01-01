import 'dart:async';
import 'dart:convert';

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/models/track_repeat_mode.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/providers/player_volume_provider.dart';
import 'package:flumael/player/room/room_controls.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// What the menu bar asks of the window.
enum MenuCommand {
  settings,
  home,
  library,
  downloads,
  friends,
  search,
  lyrics,
  queue,
  player,
  refresh,
  selectAll,
  seekForward,
  seekBack,
  shortcuts,
}

/// Who does it: the shell while it is there, or nobody.
final menuCommandsProvider =
    NotifierProvider<MenuCommands, ValueChanged<MenuCommand>?>(
      MenuCommands.new,
    );

class MenuCommands extends Notifier<ValueChanged<MenuCommand>?> {
  @override
  ValueChanged<MenuCommand>? build() => null;

  // A provider cannot change while widgets are built.
  void take(ValueChanged<MenuCommand> shell) => scheduleMicrotask(() {
    if (ref.mounted) state = shell;
  });

  void leave(ValueChanged<MenuCommand> shell) => scheduleMicrotask(() {
    if (ref.mounted && state == shell) state = null;
  });
}

/// The Mac's menu bar (macos/Runner/MenuBar.swift draws what is said here),
/// in the app's language and with what plays. Its playback and view menus only
/// show their keys: `ShellKeys` hears them, where they are not a field's.
class MenuBarWords extends ConsumerStatefulWidget {
  final Widget child;

  const MenuBarWords({super.key, required this.child});

  @override
  ConsumerState<MenuBarWords> createState() => _MenuBarWordsState();
}

class _MenuBarWordsState extends ConsumerState<MenuBarWords> {
  static const _channel = MethodChannel('flumael/menu_bar');
  static bool get _mac =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;

  String? _said;

  @override
  void initState() {
    super.initState();
    if (_mac) {
      _channel.setMethodCallHandler((call) async => _chosen(call.method));
    }
  }

  @override
  void dispose() {
    if (_mac) _channel.setMethodCallHandler(null);
    super.dispose();
  }

  void _chosen(String id) {
    final edit = switch (id) {
      'undo' => const UndoTextIntent(SelectionChangedCause.toolbar),
      'redo' => const RedoTextIntent(SelectionChangedCause.toolbar),
      'cut' => const CopySelectionTextIntent.cut(SelectionChangedCause.toolbar),
      'copy' => CopySelectionTextIntent.copy,
      'paste' => const PasteTextIntent(SelectionChangedCause.toolbar),
      'selectAll' => const SelectAllTextIntent(SelectionChangedCause.toolbar),
      _ => null,
    };
    if (edit != null) {
      final field = FocusManager.instance.primaryFocus?.context;
      if (field != null &&
          Actions.maybeFind<Intent>(field, intent: edit) != null) {
        Actions.maybeInvoke(field, edit);
        return;
      }
      if (id != 'selectAll') return;
    }
    if (MenuCommand.values.asNameMap()[id] case final command?) {
      ref.read(menuCommandsProvider)?.call(command);
      return;
    }
    final player = ref.read(playerControllerProvider.notifier);
    switch (id) {
      case 'playPause':
        ref.read(playerControllerProvider).value?.playWhenReady ?? false
            ? player.pause()
            : player.play();
      case 'next':
        player.skipToNext();
      case 'previous':
        player.skipToPrevious();
      case 'louder':
        ref.read(playerVolumeProvider.notifier).turn(1);
      case 'quieter':
        ref.read(playerVolumeProvider.notifier).turn(-1);
      case 'shuffle':
        player.setShuffle(
          !(ref.read(playerControllerProvider).value?.shuffle ?? false),
        );
      case 'repeatOff':
        player.setRepeat(TrackRepeatMode.off);
      case 'repeatAll':
        player.setRepeat(TrackRepeatMode.all);
      case 'repeatOne':
        player.setRepeat(TrackRepeatMode.one);
    }
  }

  List<Map<String, Object?>> _menus(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final words = MaterialLocalizations.of(context);
    final (playing, shuffle, repeat) = ref.watch(
      playerControllerProvider.select(
        (s) => (
          s.value?.playWhenReady ?? false,
          s.value?.shuffle ?? false,
          s.value?.repeatMode ?? TrackRepeatMode.off,
        ),
      ),
    );
    final track = ref.watch(
      currentTrackProvider.select((s) => s.value != null),
    );
    final room = ref.watch(roomControlsProvider);
    final shell = ref.watch(menuCommandsProvider) != null;
    final skips = track && room.canControl;

    // [key]: with ⌘ unless [mods] says otherwise. [system]: AppKit's own.
    Map<String, Object?> item(
      String id,
      String title, {
      String? key,
      String mods = '⌘',
      bool? on,
      bool enabled = true,
      String? system,
    }) => {
      'id': id,
      'title': title,
      'key': key ?? '',
      'mods': mods,
      'on': on ?? false,
      'enabled': enabled,
      'system': system,
    };
    Map<String, Object?> go(MenuCommand to, String title, {String? key}) =>
        item(to.name, title, key: key, enabled: shell);
    const line = <String, Object?>{};
    Map<String, Object?> menu(
      String id,
      String title,
      List<Map<String, Object?>> items, {
      bool enabled = true,
    }) => {'id': id, 'title': title, 'items': items, 'enabled': enabled};
    const app = 'Flumael';

    return [
      menu('app', app, [
        item(
          'about',
          l10n.menuBarAbout(app),
          system: 'orderFrontStandardAboutPanel:',
        ),
        line,
        go(MenuCommand.settings, l10n.menuBarSettings, key: ','),
        line,
        menu('services', l10n.menuBarServices, const []),
        line,
        item('hide', l10n.menuBarHide(app), key: 'h', system: 'hide:'),
        item(
          'hideOthers',
          l10n.menuBarHideOthers,
          key: 'h',
          mods: '⌥⌘',
          system: 'hideOtherApplications:',
        ),
        item('showAll', l10n.menuBarShowAll, system: 'unhideAllApplications:'),
        line,
        item('quit', l10n.menuBarQuit(app), key: 'q', system: 'terminate:'),
      ]),
      menu('edit', l10n.menuBarEdit, [
        item('undo', l10n.commonUndo, key: 'z', system: 'undo:'),
        item('redo', l10n.menuBarRedo, key: 'z', mods: '⇧⌘', system: 'redo:'),
        line,
        item('cut', words.cutButtonLabel, key: 'x', system: 'cut:'),
        item('copy', words.copyButtonLabel, key: 'c', system: 'copy:'),
        item('paste', words.pasteButtonLabel, key: 'v', system: 'paste:'),
        item(
          'selectAll',
          words.selectAllButtonLabel,
          key: 'a',
          system: 'selectAll:',
        ),
      ]),
      menu('playback', l10n.shortcutsPlayback, [
        item(
          'playPause',
          playing ? l10n.pause : l10n.play,
          key: ' ',
          mods: '',
          enabled: track,
        ),
        item('next', l10n.nextTrack, key: 'right', mods: '⇧⌘', enabled: skips),
        item(
          'previous',
          l10n.previousTrack,
          key: 'left',
          mods: '⇧⌘',
          enabled: skips,
        ),
        line,
        item(
          MenuCommand.seekForward.name,
          l10n.menuBarForward,
          key: 'right',
          mods: '⇧',
          enabled: skips && shell,
        ),
        item(
          MenuCommand.seekBack.name,
          l10n.menuBarBack,
          key: 'left',
          mods: '⇧',
          enabled: skips && shell,
        ),
        line,
        item('louder', l10n.menuBarLouder, key: 'up'),
        item('quieter', l10n.menuBarQuieter, key: 'down'),
        line,
        item(
          'shuffle',
          l10n.commonShuffle,
          on: shuffle,
          enabled: room.canShuffleRepeat,
        ),
        menu('repeat', l10n.menuBarRepeat, [
          for (final (id, title, mode) in [
            ('repeatOff', l10n.menuBarRepeatOff, TrackRepeatMode.off),
            ('repeatAll', l10n.menuBarRepeatAll, TrackRepeatMode.all),
            ('repeatOne', l10n.menuBarRepeatOne, TrackRepeatMode.one),
          ])
            item(id, title, on: repeat == mode, enabled: room.canShuffleRepeat),
        ]),
      ]),
      menu('view', l10n.menuBarView, [
        go(MenuCommand.home, l10n.navHome, key: '1'),
        go(MenuCommand.library, l10n.navLibrary, key: '2'),
        go(MenuCommand.downloads, l10n.navDownloads, key: '3'),
        go(MenuCommand.friends, l10n.navFriends, key: '4'),
        go(MenuCommand.search, l10n.navSearch, key: 'f'),
        line,
        go(MenuCommand.lyrics, l10n.playerLyrics),
        go(MenuCommand.queue, l10n.playerQueue),
        go(MenuCommand.player, l10n.menuBarPlayer),
        line,
        go(MenuCommand.refresh, l10n.shortcutRefresh, key: 'r'),
        line,
        item(
          'fullScreen',
          l10n.menuBarFullScreen,
          key: 'f',
          mods: '⌃⌘',
          system: 'toggleFullScreen:',
        ),
      ]),
      menu('window', l10n.menuBarWindow, [
        item('close', l10n.commonClose, key: 'w', system: 'performClose:'),
        item(
          'minimise',
          l10n.menuBarMinimise,
          key: 'm',
          system: 'performMiniaturize:',
        ),
        item('zoom', l10n.menuBarZoom, system: 'performZoom:'),
        line,
        item('front', l10n.menuBarFront, system: 'arrangeInFront:'),
      ]),
      menu('help', l10n.menuBarHelp, [
        go(MenuCommand.shortcuts, l10n.shortcutsTitle, key: '/'),
      ]),
    ];
  }

  Future<void> _say(List<Map<String, Object?>> menus) async {
    final said = jsonEncode(menus);
    if (said == _said) return;
    _said = said;
    try {
      await _channel.invokeMethod<void>('show', menus);
    } catch (e, s) {
      ErrorReporter.reportOnce(e, s, source: 'menu-bar', key: 'menu-bar');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_mac) unawaited(_say(_menus(context)));
    return widget.child;
  }
}
