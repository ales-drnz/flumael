import 'package:flutter/widgets.dart';

/// The corners of the app, from a list's inner ones to a pane's. What is
/// held tightens; what is chosen or on goes from round to squared.
///
/// Two shapes one in the other are concentric: the outer corner is the inner
/// one plus the gap between them, and the gap is the same on every side.
abstract final class FlumaelShape {
  /// The inner corners of a list's segments and of a menu's items.
  static const double xs = 4;

  /// The inner corners of a button group, a held button, a small cover.
  static const double s = 8;

  /// A button that is on, the outer items of a menu.
  static const double m = 12;

  /// The outer corners of a list, a menu, a tile.
  static const double l = 16;

  /// A card, a tile.
  static const double lPlus = 20;

  /// Every cover that is not in a row: on a shelf, in a grid, a page's own,
  /// the player's. The small ones take theirs from `artworkBorderRadius`.
  static const double cover = lPlus;

  /// What rounds under a finger, the edge of a phone's sheet.
  static const double xl = 28;

  /// A phone's player, a friend's card.
  static const double xlPlus = 32;

  /// A pane, a group of settings, a card with a button: what is round and
  /// [FlumaelTokens.controlM] tall stands 16 inside it.
  static const double pane = 36;

  /// A sheet, whose buttons are 24 inside it.
  static const double sheet = 44;
}

/// Where a segment stands in its list. The list is one shape in slices: its
/// outer corners go round what stands in them, those between two segments are
/// [FlumaelShape.xs].
enum RowPlace {
  only,
  first,
  middle,
  last;

  /// The place of segment [index] of [count].
  factory RowPlace.of(int index, int count) => count <= 1
      ? only
      : index == 0
      ? first
      : index == count - 1
      ? last
      : middle;

  bool get isFirst => this == only || this == first;
  bool get isLast => this == only || this == last;

  /// Its corners in a list whose outer ones are [outer].
  BorderRadius corners(double outer) => BorderRadius.vertical(
    top: Radius.circular(isFirst ? outer : FlumaelShape.xs),
    bottom: Radius.circular(isLast ? outer : FlumaelShape.xs),
  );
}
