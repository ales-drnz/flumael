import 'dart:async';

import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the rules of sharing were accepted on this device: once, for Friends
/// and for the rooms. Until then Friends stays off.
final sharingRulesProvider = NotifierProvider<SharingRules, bool>(
  SharingRules.new,
);

class SharingRules extends Notifier<bool> {
  static const String prefKey = 'sharing_rules_accepted';

  @override
  bool build() => ref.read(sharedPreferencesProvider).getBool(prefKey) ?? false;

  void accept() {
    if (state) return;
    state = true;
    unawaited(ref.read(sharedPreferencesProvider).setBool(prefKey, true));
  }
}
