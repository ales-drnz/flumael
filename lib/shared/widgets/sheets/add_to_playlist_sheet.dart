import 'dart:async';

import 'package:flumael/infrastructure/domain/playlist_groups.dart';
import 'package:flumael/infrastructure/downloads/kept_playlists.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/library_data_providers.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/widgets/app_menu/entity_tracks.dart';
import 'package:flumael/shared/widgets/dialogs/create_playlist_dialog.dart';
import 'package:flumael/shared/widgets/dialogs/error_dialog.dart';
import 'package:flumael/shared/widgets/flumael/app_message.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/sheets/cover_wall.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Picks the playlists to add [entity] to — a track, or every track of an
/// album, an artist or a playlist.
class AddToPlaylistSheet extends ConsumerStatefulWidget {
  final MediaEntity entity;

  /// The songs themselves, where they are not all of [entity].
  final List<MediaEntity>? tracks;

  const AddToPlaylistSheet({super.key, required this.entity, this.tracks});

  static void show(
    BuildContext context,
    MediaEntity entity, {
    List<MediaEntity>? tracks,
  }) {
    unawaited(
      showFlumaelSheet<void>(
        context,
        maxWidth: CoverWall.maxWidth,
        builder: (_) => AddToPlaylistSheet(entity: entity, tracks: tracks),
      ),
    );
  }

  @override
  ConsumerState<AddToPlaylistSheet> createState() => _AddToPlaylistSheetState();
}

class _AddToPlaylistSheetState extends ConsumerState<AddToPlaylistSheet> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  String _currentQuery = '';
  bool _isLoading = true;
  Object? _error;
  List<MediaEntity> _playlists = [];

  /// Kept through a search, by id.
  final Map<String, MediaEntity> _chosen = {};

  /// Made from this sheet, the last one first.
  final List<MediaEntity> _made = [];

  @override
  void initState() {
    super.initState();
    _loadPlaylists();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    _debounce?.cancel();
    _debounce = Timer(
      query.isEmpty ? Duration.zero : const Duration(milliseconds: 300),
      () {
        setState(() {
          _currentQuery = query;
          _isLoading = true;
        });
        _loadPlaylists();
      },
    );
  }

  Future<void> _loadPlaylists() async {
    try {
      final musicService = ref.read(musicServiceProvider);
      final pl = await musicService.getPlaylists(
        limit: 100,
        searchTerm: _currentQuery.isEmpty ? null : _currentQuery,
      );
      if (mounted) {
        setState(() {
          _playlists = _newestFirst([
            for (final p in pl)
              if (!p.smart) p,
          ]);
          _error = null;
          _isLoading = false;
        });
      }
    } catch (e, s) {
      // Said in place of the list: "no playlists" would be a lie.
      ErrorReporter.report(e, s, source: 'add-to-playlist');
      if (mounted) {
        setState(() {
          _error = e;
          _isLoading = false;
        });
      }
    }
  }

  /// The playlists made here stand first, and are there even if the server's
  /// list does not have them yet.
  List<MediaEntity> _newestFirst(List<MediaEntity> all) =>
      _currentQuery.isNotEmpty
      ? all
      : [
          for (final m in _made)
            all.firstWhere((p) => p.id == m.id, orElse: () => m),
          for (final p in all)
            if (!_made.any((m) => m.id == p.id)) p,
        ];

  /// A playlist made while adding is made for what is being added.
  Future<void> _create() async {
    final made = await CreatePlaylistDialog.show(context, ref);
    if (!mounted || made == null) return;
    setState(() {
      _made.insert(0, made);
      _chosen[made.id] = made;
      _playlists = _newestFirst(_playlists);
    });
    unawaited(_loadPlaylists());
  }

  void _add() {
    final chosen = [..._chosen.values];
    addToPlaylists(context, ref, widget.entity, chosen, tracks: widget.tracks);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return CoverWall(
      title: l10n.menuAddToPlaylist,
      hint: l10n.commonSearchPlaylistHint,
      controller: _searchController,
      onChanged: _onSearchChanged,
      loading: _isLoading,
      items: _playlists,
      empty: _error != null
          ? failureWords(l10n, _error!)
          : _currentQuery.isEmpty
          ? l10n.commonNoPlaylistsFound
          : l10n.commonNoPlaylistsMatching(_currentQuery),
      chosen: (p) => _chosen.containsKey(p.id),
      onTap: (p) => setState(
        () => _chosen.containsKey(p.id)
            ? _chosen.remove(p.id)
            : _chosen[p.id] = p,
      ),
      // While searching the wall is what was found, or says there is nothing.
      first: _currentQuery.isEmpty && _error == null
          ? CoverWallAdd(label: l10n.libraryCreatePlaylist, onTap: _create)
          : null,
      actions: [
        FlumaelButton(
          label: l10n.commonCancel,
          style: FlumaelButtonStyle.soft,
          onTap: () => Navigator.pop(context),
        ),
        FlumaelButton(
          label: l10n.commonAdd,
          onTap: _chosen.isEmpty ? null : _add,
        ),
      ],
    );
  }
}

/// Adds [entity], a track or every track of it, to each of [playlists].
///
/// Everything it needs is taken before the first wait: the menu or the sheet
/// it was asked from closes at once, and its context and `ref` with it.
Future<void> addToPlaylists(
  BuildContext context,
  WidgetRef ref,
  MediaEntity entity,
  List<MediaEntity> playlists, {
  List<MediaEntity>? tracks,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final rootNavigator = Navigator.of(context, rootNavigator: true);
  final container = ProviderScope.containerOf(context);
  final service = ref.read(musicServiceProvider);
  List<String>? ids;
  // How many playlists are done, and how many songs of the next one are in:
  // tried again, it goes on from there.
  var done = 0;
  var inside = 0;

  Future<void> add() async {
    final all = ids ??= [
      for (final t in tracks ?? await entityTracks(service, entity)) t.id,
    ];
    if (all.isEmpty) return;
    final songs = all.length;
    while (done < playlists.length) {
      final playlist = playlists[done];
      try {
        await service.addToPlaylist(playlist.id, all.sublist(inside));
      } on PartlyAdded catch (e) {
        inside += e.added;
        rethrow;
      } finally {
        // Also after a failure: the first songs may be in.
        container.invalidate(playlistTracksProvider(playlist.id));
        container.invalidate(serverItemProvider(playlist.id));
        container.read(keptPlaylistsProvider).changed(playlist.id);
      }
      done++;
      inside = 0;
    }
    if (playlists.isNotEmpty) {
      showAppMessage(
        messenger,
        playlists.length == 1
            ? songs == 1
                  ? l10n.commonAddedToPlaylist(playlists.single.name)
                  : l10n.commonSongsAddedToPlaylist(
                      songs,
                      playlists.single.name,
                    )
            : l10n.commonAddedToPlaylists(playlists.length),
      );
    }
  }

  Future<void> attempt() async {
    try {
      await add();
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'add-to-playlist');
      if (!rootNavigator.mounted) return;
      unawaited(
        ErrorDialog.failure(
          rootNavigator.context,
          done == 0 && inside == 0
              ? l10n.menuAddToPlaylistFailed
              : l10n.menuAddToPlaylistPartly(
                  inside,
                  ids!.length,
                  playlists[done].name,
                ),
          e is PartlyAdded ? e.cause : e,
          onRetry: () => unawaited(attempt()),
        ),
      );
    }
  }

  await attempt();
}
