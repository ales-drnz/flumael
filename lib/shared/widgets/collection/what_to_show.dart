import 'dart:async';

import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/app_message.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Turns the Library to everything there is, or to what was chosen. Nothing is
/// lost either way, and it says so.
void showWhat(BuildContext context, WidgetRef ref, {required bool chosen}) {
  if (ref.read(collectionProvider).on == chosen) return;
  unawaited(ref.read(collectionProvider.notifier).turn(on: chosen));
  if (!chosen && ref.read(collectionProvider).pieces.isNotEmpty) {
    showAppMessage(
      ScaffoldMessenger.maybeOf(context),
      AppLocalizations.of(context).collectionTurnedOff,
    );
  }
}
