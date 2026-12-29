import 'package:material_ui/material_ui.dart';

/// Every duration and curve an animation of the app uses, named by what it
/// does, and the one reduce-motion switch: under reduce motion a movement
/// takes no time ([move]) and a swap becomes a plain [micro] fade ([swap]);
/// colour changes stay, they move nothing.
abstract final class FlumaelMotion {
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  static const Duration micro = Duration(milliseconds: 150);

  /// Fill and colour changes between states, one track replacing another.
  static const Duration state = Duration(milliseconds: 180);

  /// One content replacing another in place: in, and out.
  static const Duration swapIn = Duration(milliseconds: 240);
  static const Duration swapOut = Duration(milliseconds: 200);

  /// One section taking the place of another of its level, all of it
  /// (`SectionRun` has its parts).
  static const Duration section = Duration(milliseconds: 260);

  /// A page or a list moving to a place in it.
  static const Duration surfaceIn = Duration(milliseconds: 300);

  /// A sheet arriving in the middle of the window.
  static const Duration sheet = Duration(milliseconds: 220);

  /// A menu going away.
  static const Duration panelOut = Duration(milliseconds: 90);

  /// A press going down, and its release.
  static const Duration press = Duration(milliseconds: 90);
  static const Duration release = Duration(milliseconds: 220);

  /// How long a control pressed with a key stays down.
  static const Duration keyPress = Duration(milliseconds: 110);

  /// The player's field turning to the next cover's colour.
  static const Duration field = Duration(milliseconds: 500);

  /// A cover's first paint fading in (`ArtworkImage`).
  static const Duration artFade = Duration(milliseconds: 300);

  static const Curve curve = Curves.easeOutCubic;
  static const Curve reverseCurve = Curves.easeInCubic;

  /// A press, and a surface that fades as it arrives or leaves.
  static const Curve fadeCurve = Curves.easeOut;

  /// [artFade]'s: the shape under the cover shows first.
  static const Curve artCurve = Curves.easeIn;

  /// How large a panel or a desktop sheet starts before it settles.
  static const double settleFrom = 0.97;

  static Duration move(BuildContext context, Duration d) =>
      reduced(context) ? Duration.zero : d;

  static Duration swap(BuildContext context, Duration d) =>
      reduced(context) ? micro : d;
}
