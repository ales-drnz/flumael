import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A queue the user had made up by hand, as it stood when Play put another in
/// its place.
@immutable
class ReplacedQueue {
  final List<PlayableTrack> tracks;
  final int index;
  final Duration position;
  final List<String>? startOrder;
  final bool shuffle;
  final bool playing;
  final QueueSource? source;

  const ReplacedQueue({
    required this.tracks,
    required this.index,
    required this.position,
    required this.startOrder,
    required this.shuffle,
    required this.playing,
    required this.source,
  });
}

/// The last one replaced, for the message that can put it back. The shell
/// says it.
class ReplacedQueueNotifier extends Notifier<ReplacedQueue?> {
  @override
  ReplacedQueue? build() => null;

  void say(ReplacedQueue queue) => state = queue;
  void said() => state = null;
}

final replacedQueueProvider =
    NotifierProvider<ReplacedQueueNotifier, ReplacedQueue?>(
      ReplacedQueueNotifier.new,
    );
