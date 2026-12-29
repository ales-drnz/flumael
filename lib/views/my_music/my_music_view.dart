import 'dart:async' show unawaited;

import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/shared/providers/suggestions.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/views/my_music/music_wall.dart';
import 'package:flumael/views/my_music/my_music_store.dart';
import 'package:flumael/views/search/global_search.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The first section of the profile: the person's music as a wall. A sliver.
class MyMusicView extends ConsumerStatefulWidget {
  const MyMusicView({super.key});

  @override
  ConsumerState<MyMusicView> createState() => _MyMusicViewState();
}

class _MyMusicViewState extends ConsumerState<MyMusicView> {
  final GlobalKey<MusicWallState> _wall = GlobalKey();
  String? _open;
  List<MediaEntity> _with = const [];

  void _toggle(String? id) {
    setState(() {
      _open = id;
      _with = const [];
    });
    final piece = ref
        .read(myMusicProvider)
        ?.where((p) => p.id == id && id != songsBrick.id)
        .firstOrNull;
    if (piece != null) unawaited(_ask(piece));
  }

  Future<void> _ask(MediaEntity piece) async {
    final all = await ref.read(similarProvider(piece).future);
    if (!mounted || _open != piece.id) return;
    final now = ref.read(collectionProvider);
    // Those that are out now: one added stays, with its check.
    setState(
      () => _with = [
        for (final e in all)
          if (!now.holds(e) && !now.isSetAside(e)) e,
      ],
    );
  }

  void _add(MediaEntity piece, Rect from) {
    final there = [
      for (final p in ref.read(myMusicProvider) ?? const <MediaEntity>[]) p.id,
    ];
    final song = piece.type == MediaItemType.song;
    final into = song ? songsBrick.id : piece.id;
    if (!there.contains(into)) {
      _wall.currentState?.expect(into, from);
      if (_open case final beside?) {
        ref
            .read(wallOrderProvider.notifier)
            .place(into, beside: beside, there: there);
      }
    }
    unawaited(ref.read(collectionProvider.notifier).add(piece));
    if (song && there.contains(into)) {
      _wall.currentState?.landSong(piece, from);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pieces = ref.watch(myMusicProvider) ?? const [];
    return MusicWall(
      key: _wall,
      pieces: pieces,
      open: pieces.any((p) => p.id == _open) ? _open : null,
      companions: _with,
      onOpen: _toggle,
      onCompanion: _add,
      onOrder: ref.read(wallOrderProvider.notifier).set,
      onAdd: () => ref
          .read(globalSearchProvider.notifier)
          .open(write: !context.isPhoneWindow),
    );
  }
}
