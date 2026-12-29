import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/dialogs/error_dialog.dart';
import 'package:flumael/shared/widgets/flumael/flumael_loading.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/friends/friend_widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Picks an image file and reads it; null when the user cancelled. Throws
/// [MyAvatarEditor.tooLarge] for a file over [MyAvatarEditor.maxPickBytes].
typedef ProfileImagePicker = Future<Uint8List?> Function();

Future<Uint8List?> _pickWithSystem() async {
  final file = await FilePicker.pickFile(type: FileType.image);
  if (file == null) return null;
  final length = await file.length();
  if (length != null && length > MyAvatarEditor.maxPickBytes) {
    throw MyAvatarEditor.tooLarge;
  }
  final bytes = await file.readAsBytes();
  if (bytes.length > MyAvatarEditor.maxPickBytes) {
    throw MyAvatarEditor.tooLarge;
  }
  return bytes;
}

/// The user's own picture with a pencil on it. All of it is the button: it
/// picks a picture, and once there is one, asks whether to change or remove
/// it.
class MyAvatarEditor extends ConsumerStatefulWidget {
  final String name;
  final int color;
  final double size;

  /// Picks the picture; null: the system's file picker.
  final ProfileImagePicker? pickImage;

  const MyAvatarEditor({
    super.key,
    required this.name,
    required this.color,
    required this.size,
    this.pickImage,
  });

  /// The largest file accepted as a picture (it is cut down to 256 px).
  static const int maxPickBytes = 25 * 1024 * 1024;

  /// What [ProfileImagePicker] throws for a file over [maxPickBytes].
  static const Object tooLarge = 'too large';

  @override
  ConsumerState<MyAvatarEditor> createState() => _MyAvatarEditorState();
}

class _MyAvatarEditorState extends ConsumerState<MyAvatarEditor> {
  /// A picture is being picked or made.
  bool _picking = false;

  Future<void> _pick() async {
    if (_picking) return;
    final l10n = AppLocalizations.of(context);
    final friends = ref.read(friendsControllerProvider.notifier);
    setState(() => _picking = true);
    String? failure;
    try {
      final bytes = await (widget.pickImage ?? _pickWithSystem)();
      if (bytes != null) await friends.setMyAvatar(bytes);
    } on FormatException {
      failure = l10n.profilePictureNotAnImage;
    } catch (e, s) {
      if (identical(e, MyAvatarEditor.tooLarge)) {
        failure = l10n.profilePictureTooLarge;
      } else {
        ErrorReporter.report(e, s, source: 'friends', context: 'avatar');
        failure = l10n.profilePictureNotAnImage;
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
    if (failure != null && mounted) {
      await ErrorDialog.show(context, l10n.profilePictureUnchanged, failure);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final hasPicture = ref.watch(
      friendsControllerProvider.select((s) => s.data.myAvatarKey != null),
    );
    final label = hasPicture
        ? l10n.profilePictureChange
        : l10n.profilePictureChoose;
    return MenuDrop(
      menuBuilder: (context) => [
        AppMenuItem(
          key: const ValueKey('profile_picture_change'),
          icon: AppIcons.add_photo_alternate,
          label: l10n.profilePictureChange,
          onPressed: () => unawaited(_pick()),
        ),
        AppMenuItem(
          key: const ValueKey('profile_picture_remove'),
          icon: AppIcons.delete,
          label: l10n.profilePictureRemove,
          isDestructive: true,
          onPressed: () => unawaited(
            ref.read(friendsControllerProvider.notifier).removeMyAvatar(),
          ),
        ),
      ],
      builder: (context, toggle) => Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: Pressable(
          key: const ValueKey('profile_picture_edit'),
          semanticLabel: label,
          shape: const ControlShape.pill(),
          overlayColor: t.onSurface,
          onTap: _picking ? null : (hasPicture ? toggle : _pick),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              MyAvatar(
                name: widget.name,
                color: widget.color,
                size: widget.size,
              ),
              // On the circle's own edge, cut out of it by the page's colour.
              Positioned(
                right: -_ring,
                bottom: -_ring,
                child: Container(
                  width: _badge + 2 * _ring,
                  height: _badge + 2 * _ring,
                  padding: const EdgeInsets.all(_ring),
                  decoration: BoxDecoration(
                    color: t.surface,
                    shape: BoxShape.circle,
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: t.secondaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: _picking
                          ? const FlumaelLoading(size: 20)
                          : Icon(
                              AppIcons.edit,
                              size: 16,
                              color: t.onSecondaryContainer,
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Smaller on the phone's avatar, clear of its initial.
  double get _badge => widget.size < 96 ? 24 : 28;
  static const double _ring = 4;
}
