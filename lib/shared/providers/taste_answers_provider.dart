import 'package:flumael/infrastructure/for_you/taste_answers.dart';
import 'package:flumael/infrastructure/for_you/taste_answers_store.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'taste_answers_provider.g.dart';

/// What the listener said they like on their own server, asked by the first
/// run and again from the settings. The suggestions are made from it until
/// there are listens to go by.
@Riverpod(keepAlive: true)
class TasteAnswersController extends _$TasteAnswersController {
  @override
  Future<TasteAnswers> build() async {
    final serverId = ref.watch(ownServerIdProvider);
    if (serverId == null) return TasteAnswers.none;
    return TasteAnswersStore.load(serverId);
  }

  /// Keeps [answers] for [serverId], the server they were asked on: another
  /// may be in use by now.
  Future<void> keep(String serverId, TasteAnswers answers) async {
    // What is still being read would come in over them.
    await future;
    if (serverId == ref.read(ownServerIdProvider)) state = AsyncData(answers);
    await TasteAnswersStore.save(serverId, answers);
  }
}
