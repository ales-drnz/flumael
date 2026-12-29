# Contributing to Flumael

## Setup

You need Flutter 3.50 or later (`.github/actions/setup/action.yml` names the
version CI uses) and a C toolchain. Nothing else: every dependency comes from pub.dev,
and generated code is committed, so a clone builds as it is.

```bash
flutter pub get
flutter run
```

The first build downloads the prebuilt libmpv and libsmb2. On Linux you also need
the libraries listed in [building](doc/building.md#requirements).

## Before a pull request

```bash
dart analyze
```

```bash
dart format lib test tool
```

```bash
flutter test
```

Run `dart analyze` from the project root: `flutter analyze` and sub-directories
silently skip the riverpod_lint rules. After changing a provider, a Drift table
or a freezed class:

```bash
dart run build_runner build --delete-conflicting-outputs
```

After changing an `.arb` file: `flutter gen-l10n`. English and Italian must
both be complete.

The recordings of the README are scenes in `test/showcase/`, over an invented
library: [building](doc/building.md#recordings-and-figures) says how to render them.

## How the code is laid out

- `lib/views`: screens, by feature.
- `lib/infrastructure`: data and services. Imports nothing from `lib/player`
  or `lib/views`, with the exceptions listed in `test/layering_test.dart`.
- `lib/player`: audio, rooms and friends controllers.
- `lib/shared`: reusable widgets and providers. Imports nothing from
  `lib/views`.

Material comes from `package:material_ui/material_ui.dart`, never
`package:flutter/material.dart`.

Bugs in `dart_plex`, `dart_jellyfin`, `dart_smb2` or `mpv_audio_kit` belong in
those packages, not worked around here.

## The license of your work

Flumael is not open source: its [license](LICENSE) lets you change a copy only to
propose the change here. The change stays yours. By contributing you say that you
have the right to give it, and you grant Alessandro Di Ronza a perpetual,
worldwide, free and irrevocable right to use, change and publish it as part of
Flumael, under this license or another.
