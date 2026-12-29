import 'dart:ui';

import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/shared/providers/cover_color_provider.dart';
import 'package:flumael/shared/providers/theme_controller.dart';
import 'package:flumael/theme/field_color.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The playing track's cover, or null with nothing playing.
final playingArtworkProvider = Provider.autoDispose<ArtworkRef?>((ref) {
  final track = ref.watch(currentTrackProvider.select((s) => s.value));
  final serverId = ref.watch(currentServerIdProvider);
  return track?.track.toArtworkRef(track.sourceServerId(serverId));
});

/// The colour the player has while the cover of [ArtworkRef] plays, or null
/// while it is being read. [neutralField] when the cover has none to give, and
/// with "Colours from the cover" off.
final fieldColorOfProvider = Provider.autoDispose.family<Color?, ArtworkRef?>((
  ref,
  artwork,
) {
  final fromCover = ref.watch(
    themeControllerProvider.select((s) => s.coverField),
  );
  if (!fromCover || artwork == null) return neutralField;
  final color = ref.watch(coverColorProvider(artwork));
  if (color.isLoading && !color.hasValue) return null;
  return color.value ?? neutralField;
});

/// The colour of the player: the playing cover's, or [neutralField] while
/// nothing plays, when the cover has none to give, and with "Colours from
/// the cover" off.
///
/// While the next cover's colour is being read the last one stays: the
/// player goes from one track's colour to the next's, never through a third.
class PlayerFieldColor extends Notifier<Color> {
  @override
  Color build() =>
      ref.watch(fieldColorOfProvider(ref.watch(playingArtworkProvider))) ??
      stateOrNull ??
      neutralField;
}

final playerFieldColorProvider =
    NotifierProvider.autoDispose<PlayerFieldColor, Color>(PlayerFieldColor.new);
