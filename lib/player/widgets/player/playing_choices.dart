import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/navigation/settings_pages.dart';
import 'package:flumael/player/providers/playback_settings_provider.dart';
import 'package:flumael/player/providers/sleep_timer_provider.dart';
import 'package:flumael/player/room/room_controls.dart';
import 'package:flumael/player/widgets/player/room_line.dart';
import 'package:flumael/shared/utils/playback_labels.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The last group of the player's ⋯: when to stop, how one is listening, how
/// fast. They are about this device, whatever plays and in a room too.
List<Widget> playingChoices(BuildContext context, {required bool inRoom}) {
  final l10n = AppLocalizations.of(context);
  return [
    AppMenuItem.choice(
      icon: AppIcons.bedtime,
      label: l10n.sleepTitle,
      submenu: (_) => const SleepChoices(),
    ),
    AppMenuItem.choice(
      icon: AppIcons.headphones,
      label: l10n.situationMenu,
      // The page's own context, which outlives the menu.
      submenu: (_) => SituationChoices(
        onAll: () {
          if (context.mounted) openPage(context, soundSettings());
        },
      ),
    ),
    if (inRoom)
      AppMenuItem(
        icon: AppIcons.speed,
        label: l10n.speedTitle,
        subtitle: l10n.speedInRoom,
        onPressed: null,
      )
    else
      AppMenuItem.choice(
        icon: AppIcons.speed,
        label: l10n.speedTitle,
        submenu: (_) => const SpeedChoices(),
      ),
  ];
}

/// The rows of a panel, as a menu's own.
class _Choices extends StatelessWidget {
  final List<Widget> children;

  const _Choices(this.children);

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: FlumaelTokens.segmentGap,
    children: MenuItemPlace.group(children),
  );
}

/// When the music stops by itself.
class SleepChoices extends ConsumerWidget {
  const SleepChoices({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final now = ref.watch(sleepTimerProvider);
    final timer = ref.read(sleepTimerProvider.notifier);
    return _Choices([
      for (final minutes in SleepTimerController.choices)
        AppMenuItem(
          label: minutes == 60 ? l10n.sleepInHour : l10n.sleepIn(minutes),
          selected: now?.of == minutes,
          onPressed: () => timer.after(minutes),
        ),
      AppMenuItem(
        label: l10n.sleepAtEnd,
        selected: now?.atEnd ?? false,
        onPressed: timer.atEndOfTrack,
      ),
      if (now != null) ...[
        const AppMenuDivider(),
        AppMenuItem(label: l10n.sleepOff, onPressed: timer.cancel),
      ],
    ]);
  }
}

/// How one is listening, and the way to every setting.
class SituationChoices extends ConsumerWidget {
  final VoidCallback onAll;

  const SituationChoices({super.key, required this.onAll});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final now = ref.watch(
      playbackSettingsControllerProvider.select((s) => s.situation),
    );
    final settings = ref.read(playbackSettingsControllerProvider.notifier);
    return _Choices([
      for (final situation in ListeningSituation.values)
        AppMenuItem(
          icon: situationIcon(situation),
          label: situationLabel(l10n, situation),
          selected: situation == now,
          onPressed: () => settings.setSituation(situation),
        ),
      const AppMenuDivider(),
      AppMenuItem(
        icon: AppIcons.tune,
        label: l10n.situationAll,
        onPressed: onAll,
      ),
    ]);
  }
}

/// How fast it plays. One set by hand on the settings' page has a row too.
class SpeedChoices extends ConsumerWidget {
  const SpeedChoices({super.key});

  static const List<double> usual = [0.75, 1, 1.25, 1.5, 2];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final now = ref.watch(
      playbackSettingsControllerProvider.select((s) => s.playbackRate),
    );
    final settings = ref.read(playbackSettingsControllerProvider.notifier);
    final all = {...usual, now}.toList()..sort();
    return _Choices([
      for (final speed in all)
        AppMenuItem(
          label: speedLabel(l10n.localeName, speed),
          selected: speed == now,
          onPressed: () => settings.setPlaybackRate(speed),
        ),
    ]);
  }
}

/// Whether [UnderNames] has a line.
final underNamesProvider = Provider<bool>((ref) {
  if (ref.watch(roomControlsProvider.select((c) => c.inRoom))) return true;
  return ref.watch(sleepTimerProvider.select((s) => s != null)) ||
      ref.watch(
        playbackSettingsControllerProvider.select((s) => s.playbackRate != 1),
      );
});

/// The line under the artist: the room, or what is not as usual, when the
/// music stops and how fast it goes. A press opens their choices.
class UnderNames extends ConsumerWidget {
  const UnderNames({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inRoom = ref.watch(roomControlsProvider.select((c) => c.inRoom));
    if (inRoom || !ref.watch(underNamesProvider)) return const RoomLine();
    final l10n = AppLocalizations.of(context);
    final sleep = ref.watch(sleepTimerProvider);
    final rate = ref.watch(
      playbackSettingsControllerProvider.select((s) => s.playbackRate),
    );
    final stops = switch (sleep) {
      null => null,
      SleepTimer(:final minutes?) => l10n.sleepStopsIn(minutes),
      _ => l10n.sleepStopsAtEnd,
    };
    final speed = speedLabel(l10n.localeName, rate);
    final words = rate == 1
        ? stops!
        : stops == null
        ? l10n.speedNow(speed)
        : l10n.sleepAndSpeed(stops, speed);
    return SizedBox(
      height: RoomLine.heightOf(context),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: MenuDrop(
          menuBuilder: (_) => [
            if (stops != null) const SleepChoices() else const SpeedChoices(),
          ],
          builder: (context, toggle) => Pressable(
            onTap: toggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: RoomLine.pad),
              child: Text(
                words,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: FlumaelTokens.meta(
                  color: FlumaelTokens.of(context).inkMuted,
                  height: 20 / 14,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
