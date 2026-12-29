import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The labelled [Pressable]s on screen that hide a control from screen
/// readers: a `semanticLabel` replaces the whole subtree, so any focusable
/// control inside one (a card's Play, a friend's Join, a slider) does not
/// exist for TalkBack / VoiceOver while Tab still reaches it.
///
/// Returns each offender's label; an empty list is the pass.
List<String> labelledPressablesHidingControls(WidgetTester tester) {
  final offenders = <String>[];
  for (final element in find.byType(Pressable).evaluate()) {
    final pressable = element.widget as Pressable;
    final label = pressable.semanticLabel;
    if (label == null) continue;
    // The first Focus under a Pressable is its own (FocusableActionDetector);
    // any other one that can take focus is a nested control.
    final focuses = find
        .descendant(of: find.byWidget(pressable), matching: find.byType(Focus))
        .evaluate()
        .map((e) => e.widget as Focus)
        .skip(1)
        .where((f) => f.canRequestFocus);
    if (focuses.isNotEmpty) offenders.add(label);
  }
  return offenders;
}
