import 'dart:async';

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/shared/providers/track_selection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A page whose songs can be picked. The choice is one for the whole app: what
/// was picked elsewhere is let go as the page opens, and its own as it goes
/// out of sight.
mixin PicksTracks<W extends ConsumerStatefulWidget> on ConsumerState<W> {
  late final TrackSelectionController picks = ref.read(
    trackSelectionProvider.notifier,
  );

  /// Whether the page can be seen: only then is what is picked its own.
  bool _inSight = true;

  /// This page's list is now [list]. One read by a page that is closed or
  /// under another says nothing of what is picked in that other.
  void followPicks(List<MediaEntity> list) {
    if (mounted && _inSight) picks.follow(list);
  }

  // A provider cannot change while widgets are built.
  void _letGo() => scheduleMicrotask(picks.clear);

  @override
  void initState() {
    super.initState();
    _letGo();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _inSight = TickerMode.valuesOf(context).enabled;
    if (!_inSight) _letGo();
  }

  @override
  void dispose() {
    _letGo();
    super.dispose();
  }

  /// Whether something is picked here.
  bool watchPicking() =>
      TickerMode.valuesOf(context).enabled &&
      ref.watch(trackSelectionProvider.select((s) => !s.isEmpty));
}
