import 'package:flumael/infrastructure/favourites/unsent_hearts.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';

/// Keeps nothing: for a widget test, whose clock a database does not follow.
class NoUnsentHearts implements UnsentHeartStore {
  @override
  Stream<bool> get answers => const Stream.empty();
  @override
  bool waits(String serverId, String id) => false;
  @override
  Future<List<UnsentHeart>> of(String serverId) async => const [];
  @override
  Future<UnsentHeart?> one(String serverId, String id) async => null;
  @override
  Future<void> keep(
    String serverId,
    MediaEntity item, {
    required bool favourite,
  }) async {}
  @override
  Future<void> told(String serverId, String id) async {}
  @override
  Future<T> inTurn<T>(String serverId, String id, Future<T> Function() tell) =>
      tell();
}
