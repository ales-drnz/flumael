// What the profiling tests share: frame times, stalls of the UI isolate,
// requests, decodes and CPU samples of one scenario at a time.
import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:isolate';
import 'dart:ui';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vm_service/vm_service.dart' as vms;
import 'package:vm_service/vm_service_io.dart';

const perfOut = String.fromEnvironment('PERF_OUT');

/// Comma-separated scenario names whose full VM timeline (Dart, Embedder,
/// GC) is written next to [perfOut] as `<name>.timeline.json`.
const _trace = String.fromEnvironment('PERF_TRACE');

/// Comma-separated scenario names: the others are left out.
const _only = String.fromEnvironment('PERF_ONLY');

/// DevTools "Enhance tracing": per-widget build / paint / layout events.
/// Inflates frame times, so never combine with a baseline run.
const enhanceTracing = bool.fromEnvironment('PERF_ENHANCE');

/// When set, the VM service URI is written to `<dir>/vmuri` and the run
/// waits for `<dir>/go` to exist, so DevTools can attach first.
const waitForGo = bool.fromEnvironment('PERF_WAIT');

final _results = <String, Object?>{};

// ── Frame timings ────────────────────────────────────────────────────────

class PerfFrames {
  final _timings = <FrameTiming>[];
  void start() => SchedulerBinding.instance.addTimingsCallback(_timings.addAll);

  Future<Map<String, Object?>> stop() async {
    // The engine batches FrameTimings (up to ~1 s); wait for the tail.
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    SchedulerBinding.instance.removeTimingsCallback(_timings.addAll);
    double ms(Duration d) => d.inMicroseconds / 1000;
    Map<String, Object?> stats(List<double> v) {
      if (v.isEmpty) return {'n': 0};
      v.sort();
      double p(double q) => v[((v.length - 1) * q).round()];
      return {
        'avg': double.parse(
          (v.reduce((a, b) => a + b) / v.length).toStringAsFixed(2),
        ),
        'p50': p(0.5),
        'p90': p(0.9),
        'p99': p(0.99),
        'max': v.last,
      };
    }

    final build = _timings.map((t) => ms(t.buildDuration)).toList();
    final raster = _timings.map((t) => ms(t.rasterDuration)).toList();
    final over = _timings
        .where(
          (t) =>
              t.buildDuration.inMicroseconds > 16667 ||
              t.rasterDuration.inMicroseconds > 16667,
        )
        .length;
    return {
      'frames': _timings.length,
      'over16ms': over,
      'build_ms': stats(build),
      'raster_ms': stats(raster),
    };
  }
}

// ── UI-isolate stall ─────────────────────────────────────────────────────

class PerfStall {
  Timer? _timer;
  final _sw = Stopwatch();
  int _last = 0;
  int _maxGapUs = 0;
  int _gapsOver16 = 0;
  int _stalledUs = 0;

  void start() {
    _sw.start();
    _last = 0;
    _timer = Timer.periodic(const Duration(milliseconds: 1), (_) {
      final now = _sw.elapsedMicroseconds;
      final gap = now - _last - 1000;
      _last = now;
      if (gap > _maxGapUs) _maxGapUs = gap;
      if (gap > 16000) {
        _gapsOver16++;
        _stalledUs += gap;
      }
    });
  }

  Map<String, Object?> stop() {
    _timer?.cancel();
    return {
      'max_stall_ms': _maxGapUs / 1000,
      'stalls_over16ms': _gapsOver16,
      'stalled_total_ms': _stalledUs / 1000,
    };
  }
}

// ── HTTP profile (own isolate, via the VM service) ───────────────────────

class PerfVm {
  vms.VmService? _svc;
  String? _iso;

  Future<void> connect() async {
    final info = await developer.Service.getInfo();
    final ws = info.serverWebSocketUri;
    if (ws == null) return;
    _svc = await vmServiceConnectUri(ws.toString());
    _iso = developer.Service.getIsolateId(Isolate.current);
  }

  /// Image decodes: the miss path of `ImageCache.putIfAbsent` is the only
  /// one that opens a nested `listener` timeline task (image_cache.dart);
  /// hits finish as 'pending' / 'keepAlive' without one.
  String? _dumpTo;
  int _t0 = 0;

  Future<void> timelineStart({String? dumpTo}) async {
    _dumpTo = dumpTo;
    await _svc?.setVMTimelineFlags(
      dumpTo == null ? ['Dart'] : ['Dart', 'Embedder', 'GC'],
    );
    // The profiler is off in a bundle started by hand rather than by `flutter
    // run`, and only the CPU samples need it.
    if (dumpTo != null) await _svc?.setFlag('profiler', 'true');
    await _svc?.clearVMTimeline();
    final svc = _svc;
    if (svc != null) _t0 = (await svc.getVMTimelineMicros()).timestamp!;
  }

  /// CPU profiler samples of our isolate over the scenario, reduced to the
  /// top functions by self (top-of-stack) and inclusive sample counts —
  /// what DevTools' CPU profiler shows as "Bottom up" / "Call tree".
  Future<void> _dumpCpu(String path) async {
    final svc = _svc!;
    final now = (await svc.getVMTimelineMicros()).timestamp!;
    final p = await svc.getCpuSamples(_iso!, _t0, now - _t0);
    final fns = p.functions ?? const <vms.ProfileFunction>[];
    String url(int i) => fns[i].resolvedUrl ?? '';
    String name(int i) {
      final fn = fns[i].function;
      final n = fn is vms.FuncRef ? fn.name : (fn?.toString() ?? '?');
      final owner = fn is vms.FuncRef ? fn.owner : null;
      final cls = owner is vms.ClassRef ? '${owner.name}.' : '';
      final u = url(i);
      final m = RegExp(
        r'(package:[^/]+|lib/[^/]+/[^/]+\.dart|/lib/src/[^/]+/[^/]+\.dart|[^/]+\.dart)$',
      ).firstMatch(u);
      return '$cls$n  [${m?.group(0) ?? u}]';
    }

    // SDK = dart:, the framework and the engine. Everything else is the app
    // or a dependency, and is where a fix could go.
    bool isSdk(String u) =>
        u.isEmpty ||
        u.startsWith('dart:') ||
        u.contains('/packages/flutter/lib/') ||
        u.contains('/dart-sdk/') ||
        u.startsWith('org-dartlang-sdk');
    bool isHarness(String u) =>
        u.contains('vm_service') || u.contains('integration_test');

    final self = <String, int>{};
    final incl = <String, int>{};
    final owner = <String, int>{};
    var harness = 0;
    for (final sm in p.samples ?? const <vms.CpuSample>[]) {
      final stack = sm.stack ?? const <int>[];
      if (stack.isEmpty) continue;
      if (stack.any((i) => isHarness(url(i)))) {
        harness++;
        continue;
      }
      final top = name(stack.first);
      self[top] = (self[top] ?? 0) + 1;
      for (final n in {for (final i in stack) name(i)}) {
        incl[n] = (incl[n] ?? 0) + 1;
      }
      final firstApp = stack.firstWhere(
        (i) => !isSdk(url(i)),
        orElse: () => -1,
      );
      final o = firstApp < 0 ? '(sdk/engine only)' : name(firstApp);
      owner[o] = (owner[o] ?? 0) + 1;
    }
    List<String> top(Map<String, int> m) {
      final e = m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
      return [for (final x in e.take(40)) '${x.value}  ${x.key}'];
    }

    File(path).writeAsStringSync(
      const JsonEncoder.withIndent(' ').convert({
        'samples': p.sampleCount,
        'harness_samples_dropped': harness,
        'innermost_non_sdk_frame': top(owner),
        'period_us': p.samplePeriod,
        'self': top(self),
        'inclusive': top(incl),
      }),
    );
  }

  Future<Map<String, Object?>> timelineRead() async {
    final svc = _svc;
    if (svc == null) return {};
    final t = await svc.getVMTimeline();
    final dump = _dumpTo;
    if (dump != null) {
      await _dumpCpu(dump.replaceFirst('.timeline.json', '.cpu.json'));
      File(dump).writeAsStringSync(
        jsonEncode([for (final e in t.traceEvents ?? []) e.json]),
      );
    }
    var lookups = 0, decodes = 0;
    for (final e in t.traceEvents ?? const <vms.TimelineEvent>[]) {
      final j = e.json!;
      final ph = j['ph'];
      if (ph != 'b' && ph != 'B') continue;
      if (j['name'] == 'ImageCache.putIfAbsent') lookups++;
      if (j['name'] == 'listener') decodes++;
    }
    return {'image_lookups': lookups, 'image_decodes': decodes};
  }

  Future<void> clear() async {
    await _svc?.callServiceExtension(
      'ext.dart.io.clearHttpProfile',
      isolateId: _iso,
    );
  }

  Future<Map<String, Object?>> read() async {
    final svc = _svc;
    if (svc == null) return {'error': 'no vm service'};
    final r = await svc.callServiceExtension(
      'ext.dart.io.getHttpProfile',
      isolateId: _iso,
      args: {'updatedSince': 0},
    );
    final reqs = (r.json!['requests'] as List).cast<Map<String, dynamic>>();
    final byPath = <String, int>{};
    final bytesByPath = <String, int>{};
    final maxBytesByPath = <String, int>{};
    var firstStart = 1 << 62, lastEnd = 0;
    for (final q in reqs) {
      final uri = Uri.parse(q['uri'] as String);
      final key = uri.path.replaceAll(RegExp(r'/[0-9a-f-]{6,}|/\d+'), '/#');
      byPath[key] = (byPath[key] ?? 0) + 1;
      final resp = q['response'] as Map<String, dynamic>?;
      final len = (resp?['contentLength'] as int?) ?? -1;
      if (len > 0) {
        bytesByPath[key] = (bytesByPath[key] ?? 0) + len;
        if (len > (maxBytesByPath[key] ?? 0)) maxBytesByPath[key] = len;
      }
      final st = q['startTime'] as int;
      final en = q['endTime'] as int?;
      if (st < firstStart) firstStart = st;
      if (en != null && en > lastEnd) lastEnd = en;
    }
    final sorted = byPath.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    await clear();
    return {
      'requests': reqs.length,
      'span_ms': reqs.isEmpty ? 0 : (lastEnd - firstStart) / 1000,
      'by_path': {for (final e in sorted.take(12)) e.key: e.value},
      'kib_by_path': {
        for (final e in sorted.take(12))
          e.key:
              '${((bytesByPath[e.key] ?? 0) / 1024).round()} '
              '(max ${((maxBytesByPath[e.key] ?? 0) / 1024).round()})',
      },
    };
  }
}

// ── Helpers ──────────────────────────────────────────────────────────────

Future<void> settle([int ms = 1500]) =>
    Future<void>.delayed(Duration(milliseconds: ms));

/// The largest on-screen vertical Scrollable.
Rect _mainScrollableRect(WidgetTester tester) {
  Rect? best;
  for (final e in find.byType(Scrollable).evaluate()) {
    final s = e.widget as Scrollable;
    if (axisDirectionToAxis(s.axisDirection) != Axis.vertical) continue;
    final box = e.renderObject as RenderBox?;
    if (box == null || !box.hasSize || !box.attached) continue;
    final r = box.localToGlobal(Offset.zero) & box.size;
    if (best == null || r.width * r.height > best.width * best.height) {
      best = r;
    }
  }
  return best ?? (Offset.zero & tester.view.physicalSize);
}

/// Mouse-wheel scrolling, the way a desktop user scrolls: [step] logical
/// pixels per event, one event every ~16 ms.
Future<void> wheel(
  WidgetTester tester,
  double total, {
  double step = 60,
}) async {
  final rect = _mainScrollableRect(tester);
  final at = Offset(rect.center.dx, rect.top + rect.height * 0.6);
  final pointer = TestPointer(7, PointerDeviceKind.mouse);
  await tester.sendEventToBinding(pointer.hover(at));
  final n = (total.abs() / step).ceil();
  for (var i = 0; i < n; i++) {
    await tester.sendEventToBinding(
      pointer.scroll(Offset(0, total.sign * step)),
    );
    await Future<void>.delayed(const Duration(milliseconds: 16));
  }
}

Future<void> scenario(
  String name,
  PerfVm http,
  Future<Map<String, Object?>?> Function() body,
) async {
  if (_only.isNotEmpty && !_only.split(',').contains(name)) return;
  await http.clear();
  await http.timelineStart(
    dumpTo: _trace.split(',').contains(name)
        ? '${File(perfOut).parent.path}/$name.timeline.json'
        : null,
  );
  final frames = PerfFrames()..start();
  final stall = PerfStall()..start();
  final cacheBefore = PaintingBinding.instance.imageCache.currentSize;
  final sw = Stopwatch()..start();
  final extra = await body();
  sw.stop();
  final stallStats = stall.stop();
  final cache = PaintingBinding.instance.imageCache;
  _results[name] = {
    'wall_ms': sw.elapsedMilliseconds,
    ...stallStats,
    ...await http.timelineRead(),
    'imagecache_new_entries': cache.currentSize - cacheBefore,
    'imagecache_entries': cache.currentSize,
    'imagecache_mib': (cache.currentSizeBytes / (1 << 20)).toStringAsFixed(1),
    'http': await http.read(),
    ...await frames.stop(),
    ...?extra,
  };
  flush();
}

void flush() {
  if (perfOut.isEmpty) return;
  File(
    perfOut,
  ).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(_results));
}
