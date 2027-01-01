// What is picked belongs to the page in sight: one that is covered, or closed,
// and reads its list late has no say in it.
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/shared/providers/track_selection.dart';
import 'package:flumael/views/library/utils/picks_tracks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _a = MediaEntity(id: 'a', name: 'A', type: MediaItemType.song);
const _b = MediaEntity(id: 'b', name: 'B', type: MediaItemType.song);

class _Page extends ConsumerStatefulWidget {
  const _Page({super.key});

  @override
  ConsumerState<_Page> createState() => _PageState();
}

class _PageState extends ConsumerState<_Page> with PicksTracks<_Page> {
  @override
  Future<Iterable<(int, MediaEntity)>> everySong() async => const [];

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

void main() {
  testWidgets('a list read late by a page out of sight, or closed, leaves the '
      'songs picked in another', (tester) async {
    final key = GlobalKey<_PageState>();
    Future<void> show({required bool page, bool seen = true}) =>
        tester.pumpWidget(
          ProviderScope(
            child: TickerMode(
              enabled: seen,
              child: page ? _Page(key: key) : const SizedBox.shrink(),
            ),
          ),
        );
    await show(page: true);
    await tester.pump();
    final state = key.currentState!;
    final container = ProviderScope.containerOf(key.currentContext!);
    List<String> picked() => [
      for (final t in container.read(trackSelectionProvider).tracks) t.id,
    ];
    void pick() =>
        container.read(trackSelectionProvider.notifier).toggle(_b, 1);

    pick();
    state.followPicks(const [_a, _b]);
    expect(picked(), ['b']);

    await show(page: true, seen: false);
    await tester.pump();
    expect(picked(), isEmpty);
    pick();
    state.followPicks(const [_a]);
    expect(picked(), ['b']);

    await show(page: false, seen: false);
    await tester.pump();
    if (picked().isEmpty) pick();
    state.followPicks(const [_a]);
    expect(picked(), ['b']);
  });
}
