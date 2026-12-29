import 'package:flumael/infrastructure/domain/sort_field.dart';
import 'package:flutter/foundation.dart';

/// What a `MusicService` can do — read instead of asking what it *is*.
///
/// Asking for the runtime type (`is DbMusicService` for "the files are
/// local") would encode a fact about a backend at a call site that has no
/// business knowing backends, and a new backend (or a fake in a test) would
/// have to be one of those types to get the behaviour. A capability is
/// stated once, by the backend.
///
/// Behaviour that needs an API beyond the contract (indexing, an SMB file
/// copy, Plex's transcode sessions) is a *role* interface instead — see
/// `service_roles.dart`.
@immutable
class ServiceCapabilities {
  const ServiceCapabilities({
    this.readOnly = false,
    this.favourites = true,
    this.playlistEdit = true,
    this.playlistReorder = false,
    this.playlistDuplicates = false,
    this.radio = false,
    this.serverTranscode = false,
    this.preScaledArtwork = false,
    this.indexed = false,
    this.downloads = true,
    this.loudnessOnItemOnly = false,
    this.sorts,
  });

  /// Nothing can be changed: favourites, playlists and play state are not
  /// the user's to write (a listening room's host library).
  final bool readOnly;

  /// The library keeps the user's favourites (read and written, and a
  /// favourites filter on its lists).
  final bool favourites;

  /// Playlists can be created, added to, removed from, renamed, deleted.
  final bool playlistEdit;

  /// A playlist's order can be changed (`movePlaylistItem`).
  final bool playlistReorder;

  /// A playlist may hold one track twice, each copy its own entry
  /// (`MediaEntity.playlistItemId`). No backend can today: the indexed
  /// ones key an entry on (playlist, track), PMS 1.43.2 refuses to add a
  /// track a playlist already has, and Jellyfin 12.2 gives both copies the
  /// item id as entry id (a removal takes both).
  final bool playlistDuplicates;

  /// `getRadio` works.
  final bool radio;

  /// The server can transcode a stream or a download to a bitrate and
  /// codec (Plex, Jellyfin). Without it every file is the original, and a
  /// quality setting means nothing for it.
  final bool serverTranscode;

  /// `fetchArtworkBytes` returns covers already scaled and compressed to
  /// the cache's size (the server transcodes them), so the client-side
  /// re-encode is skipped.
  final bool preScaledArtwork;

  /// The library is an index this app builds from files it reads itself —
  /// an SMB share or a local folder. Their tags and technical details come
  /// from the files, and the files are never a transcode.
  final bool indexed;

  /// Tracks can be downloaded to this device for offline listening.
  final bool downloads;

  /// The server's loudness analysis (`MediaEntity.trackGain`, `albumGain`,
  /// the peaks) comes only with the full item (`getItem`), never in a
  /// list — Plex, whose stream `gain` / `albumGain` are on the full
  /// metadata only. A download asks for the item before saving its row,
  /// so the offline copy (a transcode carries no ReplayGain tags) still
  /// plays normalised. Jellyfin sends `NormalizationGain` in its lists.
  final bool loudnessOnItemOnly;

  /// The orders each list honours. Null: not known (a room host older
  /// than the field) — every field is offered and the host falls back to
  /// the name for one it cannot honour.
  final Map<SortScope, Set<SortField>>? sorts;

  /// Whether [field] orders [scope] here.
  bool sortsBy(SortScope scope, SortField field) {
    final all = sorts;
    if (all == null) return true;
    if (field == SortField.name) return true;
    return all[scope]?.contains(field) ?? false;
  }

  /// What a library with no backend can do: nothing.
  static const none = ServiceCapabilities(
    readOnly: true,
    favourites: false,
    playlistEdit: false,
    downloads: false,
    sorts: {},
  );

  /// [sorts] as the room protocol sends it (`caps`): scope → wire names.
  static Map<String, List<String>>? sortsToWire(
    Map<SortScope, Set<SortField>>? sorts,
  ) => sorts == null
      ? null
      : {
          for (final e in sorts.entries)
            e.key.wire: [for (final f in e.value) f.wire],
        };

  /// The inverse of [sortsToWire]; null for anything that is not a map.
  static Map<SortScope, Set<SortField>>? sortsFromWire(Object? json) {
    if (json is! Map) return null;
    return {
      for (final e in json.entries)
        ?SortScope.fromWire('${e.key}'): {
          if (e.value is List)
            for (final f in e.value as List) ?SortField.fromWire('$f'),
        },
    };
  }

  @override
  bool operator ==(Object other) =>
      other is ServiceCapabilities &&
      other.readOnly == readOnly &&
      other.favourites == favourites &&
      other.playlistEdit == playlistEdit &&
      other.playlistReorder == playlistReorder &&
      other.playlistDuplicates == playlistDuplicates &&
      other.radio == radio &&
      other.serverTranscode == serverTranscode &&
      other.preScaledArtwork == preScaledArtwork &&
      other.indexed == indexed &&
      other.downloads == downloads &&
      other.loudnessOnItemOnly == loudnessOnItemOnly &&
      _sameSorts(other.sorts, sorts);

  static bool _sameSorts(
    Map<SortScope, Set<SortField>>? a,
    Map<SortScope, Set<SortField>>? b,
  ) {
    if (a == null || b == null) return a == b;
    if (a.length != b.length) return false;
    for (final e in a.entries) {
      if (!setEquals(e.value, b[e.key])) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    readOnly,
    favourites,
    playlistEdit,
    playlistReorder,
    playlistDuplicates,
    radio,
    serverTranscode,
    preScaledArtwork,
    indexed,
    downloads,
    loudnessOnItemOnly,
    sorts?.length,
  );
}
