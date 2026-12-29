import 'dart:async';

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/providers/player_collapse_provider.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_library.dart';
import 'package:flumael/shared/utils/duration_utils.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/flumael/flumael_text_field.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/library/loading.dart';
import 'package:flumael/shared/widgets/people/room_widgets.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// "Add tracks" as a guest. In room mode the host's library is the whole
/// app: the player closes and the Library opens on it (the host's library
/// picked in the switch, if it was not). With a host older than room mode,
/// or browsing turned off, the add sheet below.
void openRoomAdd(BuildContext context, WidgetRef ref) {
  if (ref.read(roomBrowseProvider) == null) {
    unawaited(showRoomAddSheet(context));
    return;
  }
  ref.read(roomLibraryModeProvider.notifier).select(LibrarySource.host);
  ref.read(playerCollapseProvider).collapse();
  GoRouter.of(context).go('/library');
}

/// A guest adding to the room: a search of the *host's* library (the
/// guest's own tracks could not be played by the host), songs to add one
/// by one and albums to add whole. Labelled with whose library it is —
/// two libraries side by side are easy to mix up.
Future<void> showRoomAddSheet(BuildContext context) =>
    showFlumaelSheet<void>(context, builder: (_) => const _AddSheet());

class _AddSheet extends ConsumerStatefulWidget {
  const _AddSheet();

  @override
  ConsumerState<_AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends ConsumerState<_AddSheet> {
  final _query = TextEditingController();
  Timer? _debounce;
  bool _loading = false;
  bool _failed = false;

  /// A search was answered, so an empty list means nothing was found.
  bool _searched = false;
  List<MediaEntity> _songs = const [];
  List<MediaEntity> _albums = const [];

  /// Item ids added from this sheet, so their buttons say so.
  final Set<String> _added = {};
  int _generation = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => _search(q));
  }

  Future<void> _search(String q) async {
    final query = q.trim();
    final gen = ++_generation;
    if (query.isEmpty) {
      setState(() {
        _songs = const [];
        _albums = const [];
        _failed = false;
        _loading = false;
        _searched = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final r = await ref.read(roomGuestProvider.notifier).search(query);
      if (!mounted || gen != _generation) return;
      setState(() {
        _songs = r.songs;
        _albums = r.albums;
        _loading = false;
        _searched = true;
      });
    } catch (_) {
      if (!mounted || gen != _generation) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  void _addSongs(List<MediaEntity> songs) {
    if (songs.isEmpty) return;
    ref
        .read(roomGuestProvider.notifier)
        .send(RoomAdd([for (final s in songs) s.id]));
    setState(() => _added.addAll(songs.map((s) => s.id)));
  }

  Future<void> _addAlbum(MediaEntity album) async {
    setState(() => _added.add(album.id));
    try {
      final tracks = await ref
          .read(roomGuestProvider.notifier)
          .albumTracks(album.id);
      _addSongs(tracks);
    } catch (_) {
      if (mounted) setState(() => _added.remove(album.id));
    }
  }

  Widget _row(MediaEntity e, {required bool album}) {
    final l10n = AppLocalizations.of(context);
    final done = _added.contains(e.id);
    return PersonRow(
      avatar: CommonImage(
        artwork: e.toArtworkRef(
          ref.read(roomGuestProvider.notifier).artworkNamespace,
        ),
        placeholderIcon: album ? AppIcons.album : AppIcons.music_note,
        width: 44,
        height: 44,
      ),
      title: e.name,
      subtitle: [
        e.artist ?? '',
        if (!album && e.durationTicks != null)
          formatDuration(Duration(microseconds: e.durationTicks! ~/ 10)),
      ].where((s) => s.isNotEmpty).join(', '),
      end: [
        FlumaelIconButton(
          icon: done ? AppIcons.check : AppIcons.add,
          style: FlumaelButtonStyle.soft,
          tooltip: done
              ? l10n.roomAdded
              : album
              ? l10n.roomAddAlbum(e.name)
              : l10n.roomAddSong(e.name),
          onTap: done ? null : () => album ? _addAlbum(e) : _addSongs([e]),
        ),
      ],
    );
  }

  Widget _group(String title, List<MediaEntity> items, {required bool album}) =>
      Padding(
        padding: const EdgeInsets.only(top: FlumaelTokens.titleGap),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(title, role: TitleRole.group),
            const SizedBox(height: FlumaelTokens.inlineGap),
            RowGroup(children: [for (final e in items) _row(e, album: album)]),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    // Unknown until the host's state arrives: a generic wording meanwhile.
    final host = ref.watch(roomGuestProvider.select((s) => s?.host?.name));
    final known = host != null && host.isNotEmpty;

    return FlumaelSheetBody(
      title: l10n.roomAddTracks,
      message: known ? l10n.roomLibraryOf(host) : l10n.roomHostLibrary,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FlumaelTextField(
            label: known
                ? l10n.roomSearchHostLibrary(host)
                : l10n.roomSearchHostLibraryGeneric,
            controller: _query,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onChanged: _onChanged,
            onSubmitted: _search,
          ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.only(top: FlumaelTokens.titleGap),
              child: LoadingRows(count: 3),
            )
          else if (_failed || (_searched && _songs.isEmpty && _albums.isEmpty))
            Padding(
              padding: const EdgeInsets.only(top: FlumaelTokens.titleGap),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  _failed ? l10n.roomSearchFailed : l10n.roomSearchNothing,
                  style: FlumaelTokens.body(
                    color: _failed ? t.danger : t.inkMuted,
                  ),
                ),
              ),
            )
          else ...[
            if (_songs.isNotEmpty)
              _group(l10n.commonSongs, _songs, album: false),
            if (_albums.isNotEmpty)
              _group(l10n.commonAlbums, _albums, album: true),
          ],
        ],
      ),
    );
  }
}
