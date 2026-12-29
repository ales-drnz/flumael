import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The Linux title bar is a widget the runner makes. GTK does not show it
/// together with the window, and nothing in Dart does either: left out, the
/// app opens with no title and no window buttons.
void main() {
  test('the Linux runner shows the title bar it creates', () {
    final runner = File('linux/runner/my_application.cc').readAsStringSync();
    expect(runner, contains('gtk_window_set_titlebar(window'));
    expect(runner, contains('gtk_widget_show(GTK_WIDGET(header_bar))'));
  });
}
