import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/models/queue_source.dart';

/// A player that plays nothing and writes down what it was asked to play:
/// the ids of the queue, and the index it starts at (null: a Play button).
class RecordingPlayer extends PlayerController {
  RecordingPlayer([List<(List<String>, int?)>? plays]) : _plays = plays ?? [];

  final List<(List<String>, int?)> _plays;

  @override
  Stream<PlaybackSnapshot> build() =>
      Stream<PlaybackSnapshot>.value(const PlaybackSnapshot());

  @override
  Future<void> playTrack(
    MediaEntity track, {
    bool own = false,
    int? ask,
  }) async => _plays.add(([track.id], null));

  @override
  Future<void> playAlbum(
    List<MediaEntity> tracks, {
    int? initialIndex,
    bool own = false,
    QueueSource? from,
    int? ask,
  }) async => _plays.add(([for (final t in tracks) t.id], initialIndex));
}
