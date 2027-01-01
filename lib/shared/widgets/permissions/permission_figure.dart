import 'package:flumael/shared/services/permissions/permission_backend.dart';
import 'package:flumael/shared/widgets/flumael/fill_level.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/custom_icons.dart';
import 'package:flumael/shared/widgets/permissions/permission_pass.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// This device, what it wants to reach, and the way between them: to be
/// opened, open, or cut. A picture: the words beside it say the same.
class PermissionFigure extends StatelessWidget {
  static const double height = 168;

  final PassStage stage;
  final SystemPermission what;

  /// The kind of source.
  final String type;

  /// On its own surface; false where it stands on one already.
  final bool boxed;

  /// In a low place, beside its words.
  final bool flat;

  const PermissionFigure({
    super.key,
    required this.stage,
    required this.what,
    required this.type,
    this.boxed = true,
    this.flat = false,
  });

  static const double _tile = 80;

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final cut = stage == PassStage.refused;
    final network = what == SystemPermission.localNetwork;
    final ink = t.onSecondaryContainer;
    Widget tile(Widget child, {bool off = false}) => AnimatedContainer(
      duration: FlumaelMotion.state,
      width: _tile,
      height: _tile,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: off ? t.surfaceContainerHighest : t.secondaryContainer,
        borderRadius: BorderRadius.circular(FlumaelShape.xl),
      ),
      child: child,
    );
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: FlumaelTokens.controlGap,
      children: [
        tile(_Device(color: ink)),
        _Way(stage: stage, near: true),
        AnimatedContainer(
          duration: FlumaelMotion.state,
          width: FlumaelTokens.controlL,
          height: FlumaelTokens.controlL,
          decoration: BoxDecoration(
            color: cut ? t.errorContainer : t.primary,
            shape: BoxShape.circle,
          ),
          child: Icon(
            switch ((network, cut)) {
              (true, false) => AppIcons.wifi,
              (true, true) => AppIcons.wifi_off,
              (false, false) => AppIcons.audio_file,
              (false, true) => AppIcons.lock,
            },
            size: 24,
            color: cut ? t.onErrorContainer : t.onPrimary,
          ),
        ),
        _Way(stage: stage, near: false),
        tile(
          Icon(
            switch (type) {
              'plex' => CustomIcons.plex,
              'jellyfin' => CustomIcons.jellyfin,
              'samba' => AppIcons.dns,
              _ => AppIcons.folder,
            },
            size: 36,
            color: cut ? t.inkMuted : ink,
          ),
          off: cut,
        ),
      ],
    );
    return ExcludeSemantics(
      child: Container(
        height: flat ? 56 : height,
        padding: EdgeInsets.symmetric(
          horizontal: flat ? 0 : FlumaelTokens.itemGap,
        ),
        decoration: boxed
            ? BoxDecoration(
                color: FillLevel.segment(context),
                borderRadius: BorderRadius.circular(FlumaelShape.xl),
              )
            : null,
        child: FittedBox(fit: BoxFit.scaleDown, child: row),
      ),
    );
  }
}

/// Three dots: fainter the further they are, while the way is not open yet.
class _Way extends StatelessWidget {
  final PassStage stage;

  /// On this device's side.
  final bool near;

  const _Way({required this.stage, required this.near});

  static const _nears = [1.0, 0.7, 0.4];
  static const _fars = [0.4, 0.3, 0.2];

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        for (var i = 0; i < 3; i++)
          AnimatedContainer(
            duration: FlumaelMotion.state,
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: switch (stage) {
                PassStage.open => t.primary,
                PassStage.refused => t.outlineVariant,
                _ => t.primary.withValues(alpha: (near ? _nears : _fars)[i]),
              },
              shape: BoxShape.circle,
            ),
          ),
      ],
    );
  }
}

/// A phone, or a computer, with its music.
class _Device extends StatelessWidget {
  final Color color;

  const _Device({required this.color});

  @override
  Widget build(BuildContext context) {
    final computer = defaultTargetPlatform == TargetPlatform.macOS;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: computer ? 48 : 30,
          height: computer ? 32 : 48,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(FlumaelShape.s),
            border: Border.all(color: color, width: 3),
          ),
          child: Icon(AppIcons.music_note, size: 18, color: color),
        ),
        if (computer) Container(width: 20, height: 5, color: color),
      ],
    );
  }
}
