import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Gets the open player out of the way, from outside the shell (opening a
/// page from the track info, a guest's "add tracks"). The shell installs
/// [close].
class PlayerCollapse {
  VoidCallback? close;

  void collapse() => close?.call();
}

final playerCollapseProvider = Provider((_) => PlayerCollapse());
