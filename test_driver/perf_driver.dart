import 'package:integration_test/integration_test_driver.dart';

/// Host side of `integration_test/perf_test.dart`. The measurements are
/// written by the app itself (see `PERF_OUT`); this only runs the test.
Future<void> main() => integrationDriver();
