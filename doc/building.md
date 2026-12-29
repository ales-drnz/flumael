# Building from source

## Requirements

- **Flutter** 3.50 or newer.
- The toolchain for your target: Xcode for Apple, the Android SDK and NDK, or the desktop build tools for Linux and Windows.
- **Linux**: the libraries below, with the names Ubuntu gives them. To run, the app needs GTK 3, libsecret and ALSA, and a keyring to save your sign-ins.

```bash
sudo apt-get install clang cmake ninja-build pkg-config libgtk-3-dev libsecret-1-dev libjsoncpp-dev libasound2-dev liblzma-dev
```

## Run

```bash
flutter pub get
flutter run -d linux        # or macos, windows, <android-device>, <ios-device>
```

Build a release with `flutter build <platform>`. The first build downloads libmpv and libsmb2.

## Discord

Showing what plays on Discord takes the Discord Social SDK, which may ship inside an app but not in a public repository. Without it the app builds all the same, and its settings have no Discord.

To have it, accept Discord's terms in its [developer portal](https://discord.com/developers/applications), download the C++ archive and run:

```bash
tool/discord_sdk.sh path/to/DiscordSocialSdk.zip
```

git ignores both places it is copied to.

## Recordings and figures

`tool/showcase/render.sh` makes the recordings of the README from scenes in `test/showcase/`, over an invented library. It needs ffmpeg and ImageMagick. `tool/store/render.sh` makes the pictures for the stores in the same way.

## Continuous integration

Every push to `main` and every pull request is analysed, checked for format and tested. A version tag builds every platform and puts the files in a GitHub release. The Linux builds are made on Ubuntu 22.04, so that they also run on older systems, and `tool/appimage.sh` makes an AppImage of one.
