import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What this device is called, and what it is.
typedef DeviceName = ({
  /// The name its owner gave it, as the system's settings have it.
  String name,

  /// What it is, never who it is of: "iPhone", "MacBook Air", "Windows".
  String kind,
});

/// Read once, before the first frame ([readDeviceName]).
final deviceNameProvider = Provider<DeviceName>((ref) => deviceKindOnly);

/// For when the system does not say.
DeviceName get deviceKindOnly {
  final kind = switch (defaultTargetPlatform) {
    TargetPlatform.iOS => 'iPhone',
    TargetPlatform.android => 'Android',
    TargetPlatform.macOS => 'Mac',
    TargetPlatform.windows => 'Windows',
    TargetPlatform.linux => 'Linux',
    TargetPlatform.fuchsia => 'Flumael',
  };
  return (name: kind, kind: kind);
}

/// Never throws, and never holds the launch back for long.
Future<DeviceName> readDeviceName() async {
  try {
    return await _ask().timeout(
      const Duration(seconds: 1),
      onTimeout: () => deviceKindOnly,
    );
  } catch (e, s) {
    ErrorReporter.report(e, s, source: 'startup', context: 'the device name');
    return deviceKindOnly;
  }
}

Future<DeviceName> _ask() async {
  final plugin = DeviceInfoPlugin();
  switch (defaultTargetPlatform) {
    case TargetPlatform.iOS:
      final i = await plugin.iosInfo;
      return appleMobileName(name: i.name, kind: i.model, model: i.modelName);
    case TargetPlatform.android:
      final a = await plugin.androidInfo;
      return deviceNameOf([a.name, a.model], kind: 'Android');
    case TargetPlatform.macOS:
      final m = await plugin.macOsInfo;
      return deviceNameOf([
        m.computerName,
        m.modelName,
      ], kind: _isCode(m.modelName) ? 'Mac' : m.modelName);
    case TargetPlatform.windows:
      final w = await plugin.windowsInfo;
      // Comes with the domain it is in, a company's for one.
      return deviceNameOf([w.computerName.split('.').first], kind: 'Windows');
    case TargetPlatform.linux:
      final info = File('/etc/machine-info');
      return deviceNameOf([
        if (info.existsSync()) ?prettyHostname(await info.readAsString()),
        Platform.localHostname,
      ], kind: 'Linux');
    case TargetPlatform.fuchsia:
      return deviceKindOnly;
  }
}

/// From iOS 16 the system says only "iPhone" to an app without Apple's
/// permission: then the model says more.
@visibleForTesting
DeviceName appleMobileName({
  required String name,
  required String kind,
  required String model,
}) => deviceNameOf([
  if (name.trim() != kind) name,
  if (!_isCode(model)) model,
], kind: kind.isEmpty ? 'iPhone' : kind);

/// The first of [names] that is one; else its [kind].
@visibleForTesting
DeviceName deviceNameOf(List<String> names, {required String kind}) {
  final what = kind.trim().isEmpty ? deviceKindOnly.kind : kind.trim();
  for (final raw in names) {
    var name = raw.trim();
    for (final end in const ['.local', '.lan', '.localdomain', '.home']) {
      if (name.toLowerCase().endsWith(end)) {
        name = name.substring(0, name.length - end.length);
      }
    }
    // What a machine is called when nobody named it.
    if (name.isEmpty ||
        const {'localhost', 'unknown', 'null'}.contains(name.toLowerCase())) {
      continue;
    }
    return (name: name, kind: what);
  }
  return (name: what, kind: what);
}

/// `PRETTY_HOSTNAME` of a Linux `/etc/machine-info`: the name as it was
/// written, where the host name has no spaces or accents.
@visibleForTesting
String? prettyHostname(String machineInfo) {
  for (final line in machineInfo.split('\n')) {
    final [key, ...rest] = line.trim().split('=');
    if (key != 'PRETTY_HOSTNAME') continue;
    final value = rest.join('=').trim();
    final quote = value.isEmpty ? '' : value[0];
    final bare =
        value.length > 1 &&
            (quote == '"' || quote == "'") &&
            value.endsWith(quote)
        ? value.substring(1, value.length - 1)
        : value;
    return bare.replaceAllMapped(RegExp(r'\\(.)'), (m) => m[1]!);
  }
  return null;
}

/// What stands for a model without a name: its code ("iPhone19,2", "arm64"),
/// or the "Unknown device" of one too new.
bool _isCode(String model) =>
    model.trim().isEmpty ||
    RegExp(
      r'^\S*\d+,\d+$|^(arm64|x86_64|i386)$|^unknown\b',
      caseSensitive: false,
    ).hasMatch(model.trim());
