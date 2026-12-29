// Build hook: puts the Discord Social SDK in the build, when it is there.
//
// The SDK is Discord's: it may ship inside the app, but not be handed out by
// itself, so it is not in this repository. Download it (C++, "standalone") from
// Discord's developer portal and unpack it here, as `discord_social_sdk/`,
// which git ignores. Without it the app builds all the same, and its settings
// have no Discord.
//
// On Android the library comes with the SDK's own archive, which Gradle adds
// (android/app/build.gradle.kts): here it is only given its name.

import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';

const _name = 'discord_partner_sdk';

void main(List<String> args) => build(args, (input, output) async {
  if (!input.config.buildCodeAssets) return;
  final code = input.config.code;
  final sdk = input.packageRoot.resolve('discord_social_sdk/');

  final path = switch ((code.targetOS, code.targetArchitecture)) {
    (OS.linux, Architecture.x64) => 'lib/release/lib$_name.so',
    (OS.windows, Architecture.x64) => 'bin/release/$_name.dll',
    (OS.windows, Architecture.arm64) => 'bin/release/arm64/$_name.dll',
    (OS.macOS, _) => 'lib/release/lib$_name.dylib',
    (OS.iOS, Architecture.arm64) =>
      'lib/release/$_name.xcframework/'
          '${code.iOS.targetSdk == IOSSdk.iPhoneSimulator ? 'ios-arm64-simulator' : 'ios-arm64'}'
          '/$_name.framework/$_name',
    (OS.android, _) => 'lib/release/$_name.aar',
    // Discord makes none for Linux on Arm, nor for 32-bit computers.
    _ => null,
  };
  if (path == null) return;

  final source = sdk.resolve(path);
  // Also when it is missing: the hook runs again once it is there.
  output.dependencies.add(source);
  if (!File.fromUri(source).existsSync()) {
    stderr.writeln(
      'Flumael: no ${source.toFilePath()}, building without Discord.',
    );
    return;
  }

  if (code.targetOS == OS.android) {
    output.assets.code.add(
      CodeAsset(
        package: input.packageName,
        name: _name,
        linkMode: DynamicLoadingSystem(Uri.file('lib$_name.so')),
      ),
    );
    return;
  }

  final apple = code.targetOS == OS.macOS || code.targetOS == OS.iOS;
  final file = input.outputDirectory.resolve(
    // On Apple it names the framework Flutter makes: Discord's own name for it.
    apple ? _name : code.targetOS.dylibFileName(_name),
  );
  if (code.targetOS == OS.macOS) {
    // One file for both processors, where Flutter asks for one at a time.
    final arch = code.targetArchitecture == Architecture.x64
        ? 'x86_64'
        : 'arm64';
    final result = await Process.run('lipo', [
      source.toFilePath(),
      '-thin',
      arch,
      '-output',
      file.toFilePath(),
    ]);
    if (result.exitCode != 0) throw StateError('lipo: ${result.stderr}');
  } else {
    await File.fromUri(source).copy(file.toFilePath());
  }
  output.assets.code.add(
    CodeAsset(
      package: input.packageName,
      name: _name,
      linkMode: DynamicLoadingBundled(),
      file: file,
    ),
  );
});
