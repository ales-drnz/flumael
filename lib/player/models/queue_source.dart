import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the queue was started from: an album, a playlist, an artist, a genre
/// or a mix. Kept with the queue and saved with it. A queue made of anything
/// else (a search, the whole library, a radio) has none.
@immutable
class QueueSource {
  final String id;
  final String name;

  /// Null for a For You mix, which is no item of the server.
  final MediaItemType? type;

  /// The own server [id] belongs to: another one can have an item of the same
  /// id. The player stamps it ([on]).
  final String? serverId;

  const QueueSource.mix({required this.id, required this.name, this.serverId})
    : type = null;

  const QueueSource._(this.id, this.name, this.type, [this.serverId]);

  QueueSource on(String? serverId) => QueueSource._(id, name, type, serverId);

  /// Null for what has no page to go back to, a song, and while the name is
  /// still to come.
  static QueueSource? of(MediaEntity? entity) => switch (entity?.type) {
    _ when entity?.name.isEmpty ?? true => null,
    MediaItemType.album ||
    MediaItemType.playlist ||
    MediaItemType.artist ||
    MediaItemType.genre => QueueSource._(entity!.id, entity.name, entity.type),
    _ => null,
  };

  bool get isMix => type == null;

  MediaEntity get entity => MediaEntity(id: id, name: name, type: type!);

  /// Without the server, which is that of the queue it is saved with.
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'type': type?.name};

  /// Null for anything that is not one: the queue comes back without it.
  static QueueSource? fromJson(Object? json) {
    if (json is! Map) return null;
    final (id, name, type) = (json['id'], json['name'], json['type']);
    if (id is! String || name is! String || name.isEmpty) return null;
    if (type == null) return QueueSource.mix(id: id, name: name);
    final kind = MediaItemType.values.asNameMap()[type];
    return kind == null
        ? null
        : of(MediaEntity(id: id, name: name, type: kind));
  }

  @override
  bool operator ==(Object other) =>
      other is QueueSource &&
      other.id == id &&
      other.name == name &&
      other.type == type &&
      other.serverId == serverId;

  @override
  int get hashCode => Object.hash(id, name, type, serverId);
}

/// The [QueueSource] of the queue in the player.
final queueSourceProvider = NotifierProvider<QueueSourceNotifier, QueueSource?>(
  QueueSourceNotifier.new,
);

class QueueSourceNotifier extends Notifier<QueueSource?> {
  @override
  QueueSource? build() => null;

  void set(QueueSource? source) => state = source;
}
