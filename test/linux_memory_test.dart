import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Without this the C library keeps what each track's reading freed: hundreds
/// of megabytes after a dozen tracks, and nothing on screen says so.
void main() {
  test('the Linux runner has two heaps, set before the app starts', () {
    final runner = File('linux/runner/main.cc').readAsStringSync();
    final body = runner.substring(runner.indexOf('int main('));
    expect(runner, contains('malloc_trim(0)'));
    expect(
      runner.indexOf('mallopt(M_ARENA_MAX, 2)'),
      inExclusiveRange(0, runner.indexOf('g_thread_new(')),
      reason: 'a thread started before has its heap already',
    );
    expect(
      body.indexOf('keep_memory_low()'),
      inExclusiveRange(0, body.indexOf('my_application_new()')),
    );
  });
}
