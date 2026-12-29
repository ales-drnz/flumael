import 'package:material_ui/material_ui.dart';

/// People's colours, by the index a device announces (`RoomMember.color`).
/// The first `roomFingerprintColors` keep their place.
const List<Color> _personColors = [
  Color(0xFFF6E7A6),
  Color(0xFFBFEFD6),
  Color(0xFFCDBBFF),
  Color(0xFFFFBFD6),
  Color(0xFFBFE3FF),
  Color(0xFFFFCFAE),
  Color(0xFFD5EBA0),
  Color(0xFFA9E8E6),
  Color(0xFFF3C0F4),
  Color(0xFFFFC2BA),
  Color(0xFFC3CEFF),
  Color(0xFFE3D3BC),
];

/// What is written or drawn on a person's colour.
const Color onPerson = Color(0xFF131214);

/// The colour of the person whose index is [index].
Color personColor(int index) => _personColors[index % _personColors.length];
