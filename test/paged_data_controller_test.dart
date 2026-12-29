// A fetch that a refresh overtook must leave nothing behind: not its page
// (the paging controller drops that), not `isLastPage`, not a cache entry —
// and a cache entry goes under the key the fetch started with.

import 'dart:async';

import 'package:flumael/shared/controllers/paged_data_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:infinite_scroll_pagination/infinite_scroll_pagination.dart';

void main() {
  testWidgets('a page that lands after a refresh writes nothing', (
    tester,
  ) async {
    final pending = <Completer<List<int>>>[];
    final cached = <(String, List<int>)>[];
    final updated = <List<int>>[];
    var key = 'sort:name';
    final pager = PagedDataController<int>(
      pageSize: 3,
      fetchPage: (_) {
        final c = Completer<List<int>>();
        pending.add(c);
        return c.future;
      },
      onItemsUpdated: updated.add,
      cacheKey: () => key,
      onCacheUpdate: (k, items) => cached.add((k, items)),
    );
    addTearDown(pager.dispose);
    // The first fetch starts after a frame.
    tester.binding.scheduleFrame();
    await tester.pump();
    expect(pending, hasLength(1));

    // The sort changes while the first page is on its way.
    key = 'sort:year';
    pager.refresh();
    expect(pending, hasLength(2));

    // The old page lands late: a short page, which would have said "last".
    pending[0].complete([1]);
    await tester.pump();
    expect(updated, isEmpty);
    expect(cached, isEmpty);
    expect(pager.isLastPage, isFalse);
    expect(pager.raw.value.hasFetched, isFalse);

    pending[1].complete([7, 8, 9]);
    await tester.pump();
    expect(pager.raw.value.items, [7, 8, 9]);
    expect(updated, [
      [7, 8, 9],
    ]);
    expect(cached.map((c) => c.$1), ['sort:year']);
    expect(cached.single.$2, [7, 8, 9]);
  });

  testWidgets('the cache key is the one read when the fetch started', (
    tester,
  ) async {
    final pending = <Completer<List<int>>>[];
    final cached = <String>[];
    var key = 'albums';
    final pager = PagedDataController<int>(
      pageSize: 2,
      fetchPage: (_) {
        final c = Completer<List<int>>();
        pending.add(c);
        return c.future;
      },
      cacheKey: () => key,
      onCacheUpdate: (k, _) => cached.add(k),
    );
    addTearDown(pager.dispose);
    tester.binding.scheduleFrame();
    await tester.pump();
    key = 'albums|favorites';
    pending.single.complete([1, 2]);
    await tester.pump();
    expect(cached, ['albums']);
  });

  testWidgets('a page that lands after dispose writes nothing', (tester) async {
    final pending = <Completer<List<int>>>[];
    var writes = 0;
    final pager = PagedDataController<int>(
      fetchPage: (_) {
        final c = Completer<List<int>>();
        pending.add(c);
        return c.future;
      },
      onItemsUpdated: (_) => writes++,
    );
    tester.binding.scheduleFrame();
    await tester.pump();
    pager.dispose();
    pending.single.complete([1]);
    await tester.pump();
    expect(writes, 0);
  });
}
