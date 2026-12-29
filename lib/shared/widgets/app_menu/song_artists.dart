import 'package:flumael/infrastructure/domain/name_key.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/shared/providers/request_scope_ref.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/widgets/app_menu/menu_items.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The artists of a song that has several, each to be opened: beside "Go to
/// artist" in its menu, and under the player's line of names.
///
/// Only the first has an id with the song, and with some servers that is the
/// album's artist. The others are looked for in the catalogue by name: one
/// that is not there is left out.
class SongArtists extends ConsumerWidget {
  final MediaEntity song;

  /// The page's own, which outlives the menu.
  final BuildContext host;

  /// The artist whose page this is: not offered again.
  final String? currentPageId;

  const SongArtists({
    super.key,
    required this.song,
    required this.host,
    this.currentPageId,
  });

  /// More than these are a crowd, not a choice.
  static const int _most = 12;

  static List<String> _names(MediaEntity song) => [
    ...{
      for (final name in song.artistNames)
        if (name.trim().isNotEmpty) name,
    }.take(_most),
  ];

  /// Whether there is a choice to make.
  static bool several(MediaEntity song) =>
      song.type == MediaItemType.song && _names(song).length > 1;

  /// By their place among the names; null until the catalogue has answered.
  static final _found = FutureProvider.autoDispose
      .family<List<String?>, String>((ref, names) {
        final service = ref.watch(catalogueServiceProvider);
        Future<String?> find(String name) async {
          try {
            final key = nameKey(name);
            for (final a in await service.getArtists(
              searchTerm: name,
              limit: 20,
              enrich: false,
            )) {
              if (nameKey(a.name) == key) return a.id;
            }
          } catch (e, s) {
            if (!isRequestCancelled(e) && !isNetworkFailure(e)) {
              ErrorReporter.reportOnce(
                e,
                s,
                source: 'entity-menu',
                key: 'song artists',
              );
            }
          }
          return null;
        }

        return requestScopeOf(
          ref,
        ).run(() => Future.wait([for (final n in names.split('\n')) find(n)]));
      });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final names = _names(song);
    final found = ref.watch(_found(names.join('\n'))).value;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: FlumaelTokens.segmentGap,
      children: MenuItemPlace.group([
        for (final (i, name) in names.indexed)
          if (found?[i] ?? (i == 0 ? song.artistId : null) case final id
              when (id != null || found == null) &&
                  (id == null || id != currentPageId))
            AppMenuItem(
              icon: AppIcons.person,
              label: name,
              onPressed: id == null
                  ? null
                  : () {
                      if (!host.mounted) return;
                      openEntity(
                        host,
                        MediaEntity(
                          id: id,
                          name: name,
                          type: MediaItemType.artist,
                        ),
                      );
                    },
            ),
      ]),
    );
  }
}
