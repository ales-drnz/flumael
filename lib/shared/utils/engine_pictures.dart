import 'dart:io';

import 'package:flutter/widgets.dart';

/// Whether the engine can be asked for a decoded picture now.
///
/// It decodes on the graphics processor, which a phone's system takes away from
/// an app nobody sees: on iOS a picture asked for then comes only when the app
/// is opened. What has to come meanwhile, for the home screen's widget and the
/// friends, is decoded in Dart.
bool get engineDecodes {
  final forced = debugEngineDecodes;
  if (forced != null) return forced;
  if (!Platform.isIOS && !Platform.isAndroid) return true;
  final now = WidgetsBinding.instance.lifecycleState;
  return now == null ||
      now == AppLifecycleState.resumed ||
      now == AppLifecycleState.inactive;
}

@visibleForTesting
bool? debugEngineDecodes;
