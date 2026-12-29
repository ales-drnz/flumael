import 'package:flutter/widgets.dart';

/// A screen the stores show the app on: its size in logical pixels and the
/// pixels it is captured at, which are those the store asks for.
class StoreDevice {
  const StoreDevice(
    this.name,
    this.size,
    this.scale, {
    this.platform = TargetPlatform.android,
    this.bars = const EdgeInsets.only(top: 24, bottom: 20),
    this.shots = const [1, 3, 4, 5, 6],
  });

  /// The start of its pictures' names, after the store's folder.
  final String name;
  final Size size;
  final double scale;
  final TargetPlatform platform;

  /// What the system keeps for itself, on a touch device.
  final EdgeInsets bars;

  /// The screens it shows, out of store_test.dart's six.
  final List<int> shots;

  bool get touch =>
      platform == TargetPlatform.android || platform == TargetPlatform.iOS;

  /// Whether the app has its columns here, as `AppNavigation.twoPane` says.
  bool get columns => size.width >= 1040;
}

const _all = [1, 2, 3, 4, 5, 6];

/// An iPhone 18 Pro's.
const _iPhoneBars = EdgeInsets.only(top: 62, bottom: 34);

/// Every screen that has pictures. The sizes are in tool/store/README.md.
const storeDevices = [
  StoreDevice(
    // A Pixel 10 Pro XL: 1344×2992 at 480 dpi.
    'google-play_phone',
    Size(448, 2992 / 3),
    3,
    bars: EdgeInsets.only(top: 53, bottom: 24),
    shots: _all,
  ),
  StoreDevice('google-play_tablet-7', Size(675, 1200), 2),
  // A Pixel Tablet: 2560×1600 at 320 dpi.
  StoreDevice(
    'google-play_tablet-10',
    Size(1280, 800),
    2,
    bars: EdgeInsets.only(top: 24, bottom: 32),
  ),
  StoreDevice('google-play_foldable-outer', Size(440, 704), 3, shots: [1, 2]),
  StoreDevice('google-play_foldable-square', Size(840, 840), 2, shots: [1, 5]),
  StoreDevice('google-play_foldable-wide', Size(920, 690), 2, shots: [4, 6]),
  StoreDevice(
    // An iPhone 18 Pro: 1206×2622.
    'app-store_iphone',
    Size(402, 874),
    3,
    platform: TargetPlatform.iOS,
    bars: _iPhoneBars,
    shots: _all,
  ),
  StoreDevice(
    'app-store_iphone-duo-outer',
    Size(466, 678),
    3,
    platform: TargetPlatform.iOS,
    shots: [1, 2, 3],
  ),
  StoreDevice(
    'app-store_iphone-duo-inner',
    Size(669, 951),
    3,
    platform: TargetPlatform.iOS,
    shots: [1, 5, 6],
  ),
  StoreDevice(
    'app-store_ipad',
    // An iPad Pro of 13 inches.
    Size(1376, 1032),
    2,
    platform: TargetPlatform.iOS,
    bars: EdgeInsets.only(top: 32, bottom: 20),
  ),
  // The whole screen, one set for macOS, Windows and Linux.
  StoreDevice(
    'desktop_screen',
    Size(1440, 900),
    2,
    platform: TargetPlatform.linux,
  ),
];

/// The screens that have a video, each at the size a store takes: an
/// iPhone's, an iPad's, and a desktop's under the keys of its own system.
const videoDevices = [
  StoreDevice(
    'phone',
    Size(443, 960),
    2,
    platform: TargetPlatform.iOS,
    bars: _iPhoneBars,
  ),
  // Its own: the open player of an iPhone has AirPlay, which Android has not.
  StoreDevice('android', Size(443, 960), 2, bars: _iPhoneBars),
  StoreDevice('tablet', Size(1280, 960), 1.25, platform: TargetPlatform.iOS),
  StoreDevice('mac', Size(1280, 720), 1.5, platform: TargetPlatform.macOS),
  StoreDevice(
    'windows',
    Size(1280, 720),
    1.5,
    platform: TargetPlatform.windows,
  ),
];
