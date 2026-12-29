import 'dart:async';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/widgets/dialogs/error_dialog.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/flumael/on_edge.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/sheets/picker_body.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// "Add tracks" on a playlist's page: the most played songs, and a field that
/// searches the library's; each result adds itself with its + and turns into a
/// tick. The sheet stays open, so a playlist is filled in one go.
///
/// Resolves to whether anything was added.
abstract final class AddTracksSheet {
  static Future<bool> show(
    BuildContext context, {
    required MediaEntity playlist,
  }) async {
    final added = await showFlumaelSheet<bool>(
      context,
      builder: (context) => _AddTracks(playlist: playlist),
    );
    return added ?? false;
  }
}

class _AddTracks extends ConsumerStatefulWidget {
  final MediaEntity playlist;

  const _AddTracks({required this.playlist});

  @override
  ConsumerState<_AddTracks> createState() => _AddTracksState();
}

class _AddTracksState extends ConsumerState<_AddTracks> {
  final _query = TextEditingController();
  Timer? _debounce;
  List<MediaEntity> _results = const [];
  final Set<String> _added = {};
  final Set<String> _adding = {};
  int _generation = 0;
  bool _loading = true;

  /// What [_results] answer: empty for the most played.
  String _asked = '';

  /// Why the last search has no answer.
  Object? _error;

  /// The last song that could not be added.
  MediaEntity? _failed;

  @override
  void initState() {
    super.initState();
    unawaited(_search(''));
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => _search(value));
  }

  Future<void> _search(String value) async {
    final query = value.trim();
    final generation = ++_generation;
    try {
      final songs = await ref
          // What is looked for by name may be anywhere on the server.
          .read(query.isEmpty ? musicServiceProvider : catalogueServiceProvider)
          .getSongs(
            searchTerm: query.isEmpty ? null : query,
            sortBy: query.isEmpty ? SortField.playCount : null,
            descending: query.isEmpty,
            limit: 30,
          );
      // A newer query may have answered first.
      if (mounted && generation == _generation) {
        setState(() {
          _results = songs;
          _asked = query;
          _error = null;
        });
      }
    } catch (e, s) {
      if (!isRequestCancelled(e)) {
        ErrorReporter.report(e, s, source: 'playlist-add-tracks');
      }
      if (mounted && generation == _generation) {
        setState(() {
          _results = const [];
          _error = e;
        });
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
      }
    }
  }

  void _again() {
    setState(() => _loading = true);
    unawaited(_search(_query.text));
  }

  Future<void> _add(MediaEntity track) async {
    if (_added.contains(track.id) || _adding.contains(track.id)) return;
    setState(() {
      _adding.add(track.id);
      if (_failed?.id == track.id) _failed = null;
    });
    try {
      await ref.read(musicServiceProvider).addToPlaylist(widget.playlist.id, [
        track.id,
      ]);
      if (mounted) setState(() => _added.add(track.id));
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'playlist-add-tracks');
      if (mounted) setState(() => _failed = track);
    } finally {
      if (mounted) setState(() => _adding.remove(track.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PickerBody(
      title: l10n.libraryAddTracks,
      hint: l10n.libraryAddTracksHint,
      controller: _query,
      onChanged: _onChanged,
      loading: _loading,
      items: _results,
      empty: switch (_error) {
        final error? => failureWords(l10n, error),
        null when _asked.isEmpty => l10n.libraryAddTracksEmpty,
        null => l10n.libraryAddTracksNone(_asked),
      },
      onRetry: _error == null ? null : _again,
      note: switch (_failed) {
        final track? => _NotAdded(track: track, onRetry: () => _add(track)),
        null => null,
      },
      onPick: _add,
      trailing: (track) {
        final added = _added.contains(track.id);
        return OnEdge.glyph(
          child: FlumaelIconButton(
            icon: added ? AppIcons.check : AppIcons.add,
            tooltip: added
                ? l10n.libraryTrackAdded(widget.playlist.name)
                : l10n.libraryAddTracks,
            loading: _adding.contains(track.id),
            onTap: () => _add(track),
          ),
        );
      },
      actions: [
        FlumaelButton(
          label: l10n.commonDone,
          onTap: () => Navigator.of(context).pop(_added.isNotEmpty),
        ),
      ],
    );
  }
}

/// A song that did not reach the playlist, and the way to try again.
class _NotAdded extends StatelessWidget {
  final MediaEntity track;
  final VoidCallback onRetry;

  const _NotAdded({required this.track, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      spacing: FlumaelTokens.controlGap,
      children: [
        Expanded(
          child: Semantics(
            liveRegion: true,
            child: Text(
              l10n.libraryAddTrackFailed(track.name),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: FlumaelTokens.body(
                color: FlumaelTokens.of(context).danger,
              ),
            ),
          ),
        ),
        FlumaelButton(
          label: l10n.commonTryAgain,
          style: FlumaelButtonStyle.soft,
          onTap: onRetry,
        ),
      ],
    );
  }
}
