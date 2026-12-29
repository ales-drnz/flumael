import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/widgets.dart';

/// The horizontal inset the content of the surrounding page lines up on.
///
/// A page is built from parts (a detail header, a track list, a grid) that must
/// stand on one line: the page provides its inset once, and grids, rows and
/// headers read it here. Without a provider it is the page gutter.
/// read it here. Without a provider it is the page gutter.
class PageInset extends InheritedWidget {
  final double inset;

  const PageInset({super.key, required this.inset, required super.child});

  /// The inset to line content up on: the nearest [PageInset], else
  /// [FlumaelTokens.gutter].
  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PageInset>()?.inset ??
      FlumaelTokens.gutter(context);

  @override
  bool updateShouldNotify(PageInset oldWidget) => oldWidget.inset != inset;
}
