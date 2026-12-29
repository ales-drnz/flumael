// Data that arrives while a page is opening waits for the page to land.
//
// A detail page's first fetch takes 20–100 ms on a LAN server: it would land in
// the middle of the opening transition and rebuild the whole page on some
// random frame of it, once for each fetch.

import 'dart:async';

import 'package:flumael/navigation/route_settled.dart';
import 'package:flumael/navigation/transitions/flumael_page_route.dart';
import 'package:flumael/shared/controllers/paged_data_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:infinite_scroll_pagination/infinite_scroll_pagination.dart';
import 'package:material_ui/material_ui.dart';

class _Page extends StatefulWidget {
  final void Function(List<int>?) onItems;
  const _Page(this.onItems);
  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  late final PagedDataController<int> pager;

  @override
  void initState() {
    super.initState();
    pager = PagedDataController<int>(
      holdFirstPageUntil: () => routeSettled(context),
      fetchPage: (start) async {
        await Future<void>.delayed(const Duration(milliseconds: 40));
        return start == 0 ? [1, 2, 3] : [];
      },
    );
    // No page yet is null: a loading state carries no items.
    pager.raw.addListener(() {
      final state = pager.raw.value;
      widget.onItems(state.hasFetched ? state.items : null);
    });
  }

  @override
  void dispose() {
    pager.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

void main() {
  testWidgets('the first page is held until the route has opened', (
    tester,
  ) async {
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        home: Navigator(
          key: nav,
          onGenerateRoute: (_) =>
              FlumaelPageRoute<void>.page(const SizedBox.expand()),
        ),
      ),
    );

    List<int>? items;
    final route = FlumaelPageRoute<void>.page(_Page((i) => items = i));
    nav.currentState!.push(route);
    await tester.pump();

    // The fetch has answered (40 ms) long before the page lands.
    var ms = 0;
    while (route.animation!.status != AnimationStatus.completed) {
      expect(items, isNull, reason: 'published mid-transition at $ms ms');
      await tester.pump(const Duration(milliseconds: 16));
      ms += 16;
    }
    expect(ms, greaterThan(60));
    await tester.pump();
    expect(items, [1, 2, 3]);
  });

  testWidgets('a page already open is not held at all', (tester) async {
    var settled = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            unawaited(routeSettled(context).then((_) => settled = true));
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.pump();
    expect(settled, isTrue);
  });
}
