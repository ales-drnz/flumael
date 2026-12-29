import 'dart:async';
import 'dart:io';

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/providers/air_play_provider.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Where the sound goes, on an iPhone or an iPad: a circle among the player's
/// tools, and long, with the name of the output, while something else plays.
///
/// The button is Apple's own, over a shape of ours: nothing public opens the
/// system's list from another button.
class AirPlayButton extends ConsumerWidget {
  /// Filled as the buttons over a cover are.
  final bool overCover;

  /// The most the name adds to the circle; less than [leastName] and it is
  /// left out.
  final double nameRoom;

  const AirPlayButton({
    super.key,
    this.overCover = false,
    this.nameRoom = mostName,
  });

  static const double size = FlumaelTokens.controlL;
  static const double mostName = 160;
  static const double leastName = 64;

  /// After the name, as far as the glyph is from its own side.
  static const double _end = 12;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final output = ref.watch(airPlayOutputProvider);
    final on = output != null;
    final fill = on
        ? t.primary
        : overCover
        ? t.secondaryContainer
        : t.secondaryContainer.withValues(alpha: 0);
    final ink = on
        ? t.onPrimary
        : overCover
        ? t.onSecondaryContainer
        : t.onSurfaceVariant;
    final label = AppLocalizations.of(context).playerAirPlay;
    return LayoutBuilder(
      builder: (context, c) {
        final free = (c.maxWidth - size).clamp(0.0, nameRoom);
        final named = on && free >= leastName;
        return SpringTo.number(
          value: on ? ControlSize.near(size).squared : size / 2,
          builder: (context, corner, child) => DecoratedBox(
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(corner),
            ),
            child: child,
          ),
          child: SizedBox(
            height: size,
            child: Stack(
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox.square(dimension: size),
                    if (named)
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: free),
                        child: Padding(
                          padding: const EdgeInsets.only(right: _end),
                          child: ExcludeSemantics(
                            child: MediaQuery.withClampedTextScaling(
                              maxScaleFactor: 1.3,
                              child: Text(
                                output,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: FlumaelTokens.labelM(color: ink),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                Positioned.fill(
                  // Off the device, in a test or a store's picture, there is
                  // no view of the system to show.
                  child: Platform.isIOS
                      ? _SystemButton(ink: ink, label: label, output: output)
                      : _Drawn(ink: ink, label: label, output: output),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Apple's button (ios/Runner/AirPlay.swift), its glyph in [ink]. It answers
/// over the whole shape, and tells a screen reader [label] and [output].
class _SystemButton extends StatefulWidget {
  final Color ink;
  final String label;
  final String? output;

  const _SystemButton({required this.ink, required this.label, this.output});

  @override
  State<_SystemButton> createState() => _SystemButtonState();
}

class _SystemButtonState extends State<_SystemButton> {
  MethodChannel? _channel;

  Map<String, Object?> get _look => {
    'ink': widget.ink.toARGB32(),
    'label': widget.label,
    'output': widget.output,
  };

  void _tell() => unawaited(_channel?.invokeMethod<void>('look', _look));

  @override
  void didUpdateWidget(_SystemButton old) {
    super.didUpdateWidget(old);
    if (old.ink != widget.ink ||
        old.label != widget.label ||
        old.output != widget.output) {
      _tell();
    }
  }

  @override
  Widget build(BuildContext context) => UiKitView(
    viewType: 'flumael/air_play_button',
    creationParams: _look,
    creationParamsCodec: const StandardMessageCodec(),
    onPlatformViewCreated: (id) {
      if (!mounted) return;
      _channel = MethodChannel('flumael/air_play_button/$id');
      // The colours may have turned while it was being made.
      _tell();
    },
  );
}

class _Drawn extends StatelessWidget {
  final Color ink;
  final String label;
  final String? output;

  const _Drawn({required this.ink, required this.label, this.output});

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    value: output,
    child: Align(
      alignment: Alignment.centerLeft,
      child: SizedBox.square(
        dimension: AirPlayButton.size,
        child: Icon(AppIcons.airplay, size: 24, color: ink),
      ),
    ),
  );
}
