import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show KeepAliveLink;

/// Keeps an auto-dispose provider's state for [grace] after its last
/// listener leaves, and disposes it after that. Call it at the top of
/// `build`, before the first `await`.
///
/// Riverpod has no built-in dispose delay, and the obvious way to write one
/// does not work: `ref.keepAlive()` is forbidden inside life-cycle callbacks
/// such as `onCancel` (an assertion in `Ref._throwIfInvalidUsage`), so the
/// link is taken here, in `build`, and a timer closes it.
///
/// The timer also runs from the start, so an entry that is only ever read
/// (never listened to, hence never cancelled) is still released. A new listener
/// cancels the *current* timer; it must be looked up at call time, since
/// `onCancel` replaces it: a tear-off would go on cancelling the first one.
///
/// The link it returns closes the grace early.
KeepAliveLink keepAliveFor(Ref ref, Duration grace) {
  final KeepAliveLink link = ref.keepAlive();
  var release = Timer(grace, link.close);
  ref.onAddListener(() => release.cancel());
  ref.onCancel(() {
    release.cancel();
    release = Timer(grace, link.close);
  });
  ref.onDispose(() => release.cancel());
  return link;
}
