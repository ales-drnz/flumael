import 'package:flumael/infrastructure/for_you/candidate_harvester.dart';
import 'package:flumael/infrastructure/for_you/day_draw.dart';
import 'package:flumael/infrastructure/for_you/for_you_feed.dart';
import 'package:flumael/infrastructure/for_you/mix_builder.dart';
import 'package:flumael/infrastructure/for_you/mix_spec.dart';
import 'package:flumael/infrastructure/for_you/taste_answers.dart';
import 'package:flumael/infrastructure/for_you/taste_profile.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/play_event.dart';

/// Builds the whole feed in one pass: a mix can only stay clear of the others
/// if it sees what they took. All its requests go through [harvester].
Future<List<ForYouMixResult>> buildMixes({
  required CandidateHarvester harvester,
  required List<PlayEvent> events,
  required String serverId,
  required int day,
  required DateTime now,
  TasteAnswers answers = TasteAnswers.none,
}) async {
  // Asked at once with what follows: a first build is waited for on Home.
  final allGenres = harvester.genres();
  final taste = TasteProfile.fromEvents(
    events,
    now: now,
    answers: answers,
    serverHistory: events.length < TasteProfile.youngLog
        ? await harvester.harvest(const TopPlayedSource())
        : const [],
  );

  final genres = await allGenres;
  // Little known of the listener: what is known is the library.
  final sample = taste.fewListens
      ? await harvester.harvest(const LibrarySampleSource())
      : const <MediaEntity>[];
  List<MixSpec> specsFor(TasteProfile profile) => MixCatalog.forProfile(
    profile,
    genres: genres,
    sample: sample,
    draw: DayDraw(serverId, day),
    now: now,
  );

  final ledger = MixLedger();
  final built = <String, ForYouMixResult>{};
  Future<void> buildAll(List<MixSpec> specs) async {
    // The mixes with the fewest tracks to choose from choose first; the Daily
    // Mixes and the genres have the whole of their artists left.
    final byChoice = [...specs]
      ..sort((a, b) => _choosesAt(a.kind).compareTo(_choosesAt(b.kind)));
    // All asked for together, in the order they are used.
    final asked = [
      for (final spec in byChoice)
        Future.wait([
          for (final source in spec.sources) harvester.harvest(source),
        ]),
    ];
    for (final (i, spec) in byChoice.indexed) {
      final candidates = [for (final tracks in await asked[i]) ...tracks];
      final mix = MixBuilder(
        profile: taste,
        ledger: ledger,
        draw: DayDraw(serverId, day, spec.id),
        now: now,
      ).build(spec, candidates);
      if (mix == null) continue;
      ledger.add([for (final t in mix.tracks) t.id]);
      built[spec.id] = ForYouMixResult.fromBuilt(mix);
    }
  }

  final specs = specsFor(taste);
  await buildAll(specs);
  // A small library, or one without genres, may have nothing like what was
  // picked: whoever answered is not to find less than whoever did not.
  if (taste.fewListens && !taste.isColdStart && built.length < 2) {
    final others = [
      for (final spec in specsFor(TasteProfile.empty))
        if (!built.containsKey(spec.id)) spec,
    ];
    await buildAll(others);
    specs
      ..removeWhere((s) => !built.containsKey(s.id))
      ..addAll([
        for (final spec in others)
          if (specs.every((s) => s.id != spec.id)) spec,
      ]);
  }
  return [for (final spec in specs) ?built[spec.id]];
}

int _choosesAt(MixKind kind) => switch (kind) {
  MixKind.heavyRotation => 0,
  MixKind.rediscover => 1,
  MixKind.freshFinds => 2,
  MixKind.deepCuts => 3,
  MixKind.dailyMix => 4,
  MixKind.genre => 5,
};
