import 'package:flutter/foundation.dart';

/// What Discord shows on the user's profile: a listening activity.
@immutable
class DiscordActivity {
  DiscordActivity({
    required String details,
    required String state,
    required this.start,
    this.end,
    this.largeImage,
    String? largeText,
    this.smallImage,
    String? smallText,
    List<({String label, String url})> buttons = const [],
  }) : details = fitField(details),
       state = fitField(state),
       largeText = largeText == null ? null : fitField(largeText),
       smallText = smallText == null ? null : fitField(smallText),
       buttons = [
         for (final b in buttons.take(2))
           (
             label: String.fromCharCodes(b.label.runes.take(buttonLabelMax)),
             url: b.url,
           ),
       ];

  final String details;

  /// What the short status shows ("Listening to …" in the list of members),
  /// in place of the app's name.
  final String state;
  final DateTime start;
  final DateTime? end;

  /// The picture beside the activity, the key of an art asset of the
  /// application, and the text on hover.
  final String? largeImage;
  final String? largeText;

  /// The badge on the large image's corner: the key of an art asset of the
  /// application, and the text on hover.
  final String? smallImage;
  final String? smallText;

  /// At most two, `https` links only. Others see them; the user does not.
  final List<({String label, String url})> buttons;

  /// The same without its pictures.
  DiscordActivity withoutImages() => DiscordActivity(
    details: details,
    state: state,
    start: start,
    end: end,
    buttons: buttons,
  );

  /// Whether Discord would show the same for both: a start worked out again from
  /// the position is never the same to the millisecond.
  bool showsSameAs(DiscordActivity other) =>
      details == other.details &&
      state == other.state &&
      largeImage == other.largeImage &&
      largeText == other.largeText &&
      smallImage == other.smallImage &&
      smallText == other.smallText &&
      listEquals(buttons, other.buttons) &&
      (end == null) == (other.end == null) &&
      start.difference(other.start).abs() < const Duration(seconds: 2);

  /// Discord's limit on a button's label.
  static const int buttonLabelMax = 32;

  /// Discord refuses the *whole* activity when a text is shorter than 2 or
  /// longer than 128 characters, so a one-letter title would show nothing.
  /// Short values are padded with U+2800 (braille blank), which Discord does
  /// not trim.
  @visibleForTesting
  static String fitField(String value) {
    final runes = value.runes.toList();
    if (runes.length > 128) {
      return '${String.fromCharCodes(runes.take(127))}…';
    }
    if (runes.length < 2) return value + '\u2800' * (2 - runes.length);
    return value;
  }
}
