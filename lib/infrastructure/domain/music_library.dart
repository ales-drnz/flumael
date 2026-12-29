import 'package:freezed_annotation/freezed_annotation.dart';

part 'music_library.freezed.dart';

/// Type of a library entry returned by the server.
///
/// Only [music] libraries can be selected by the user as the active
/// library — the other kinds are still shown in the picker but with
/// reduced opacity, so it's clear they exist on the server even though
/// Flumael doesn't play them.
enum MusicLibraryType { music, movies, tvShows, photos, books, other }

/// One library (section in Plex terms, view in Jellyfin terms) discovered
/// on a remote server.
///
/// The library picker of the server settings lists them, and the choice is
/// saved per server (`MusicServer.libraryId`).
@freezed
abstract class MusicLibrary with _$MusicLibrary {
  const factory MusicLibrary({
    required String id,
    required String name,
    required MusicLibraryType type,
  }) = _MusicLibrary;
}
