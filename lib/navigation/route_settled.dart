import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Completes once the route [context] belongs to has finished opening (or
/// at once, if it already has, or is not in a route).
///
/// Data that arrives in the middle of a page transition rebuilds the whole
/// page on a random frame of it — two or three times on a detail page, one
/// fetch after another. Holding the result until the page has landed turns
/// that into one rebuild on the first quiet frame; the fetch itself still
/// starts at once, so nothing arrives later than it would have.
Future<void> routeSettled(BuildContext context) {
  if (!context.mounted) return Future.value();
  final animation = ModalRoute.of(context)?.animation;
  if (animation == null || !animation.isAnimating) return Future.value();
  final done = Completer<void>();
  late final AnimationStatusListener listener;
  listener = (status) {
    if (status.isAnimating) return;
    animation.removeStatusListener(listener);
    if (!done.isCompleted) done.complete();
  };
  animation.addStatusListener(listener);
  return done.future;
}
