import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'home_settings_provider.g.dart';

/// The sections of Home, in the order they come in.
enum HomeSection {
  /// The day's mixes, on the stage.
  forYou('for_you'),

  /// What was played lately, the playlists and the favourites, as tiles.
  shortcuts('shortcuts'),

  /// What friends are listening to; hides itself while there are none.
  friends('friends'),

  /// Music beside what the user is fond of: one here, one at the end of Home.
  because('because'),
  recentlyAdded('recently_added'),

  /// The artists listened to most, and the favourite ones.
  artists('artists'),

  /// Of a room host's library alone (`HomeScreen.roomHomeSections`).
  genres('genres'),
  mostPlayed('most_played');

  /// Those of the user's own Home, which they put in order.
  static const own = [
    forYou,
    shortcuts,
    friends,
    because,
    recentlyAdded,
    artists,
  ];

  /// Persisted discriminator, written to `home_order` /
  /// `home_sections_disabled`. **Never localize this** — it is what
  /// [fromId] reads back, so translating it would orphan every saved layout.
  final String id;
  const HomeSection(this.id);

  /// Display title, resolved at render time. A method rather than a field
  /// because an enum constant cannot hold a localized value.
  String label(AppLocalizations l10n) => switch (this) {
    HomeSection.shortcuts => l10n.homeShortcuts,
    HomeSection.friends => l10n.navFriends,
    HomeSection.recentlyAdded => l10n.homeRecentlyAdded,
    HomeSection.forYou => l10n.commonForYou,
    HomeSection.because => l10n.homeSuggestions,
    HomeSection.artists => l10n.homeYourArtists,
    HomeSection.mostPlayed => l10n.homeMostPlayed,
    HomeSection.genres => l10n.commonGenres,
  };

  static HomeSection? fromId(String id) {
    for (final section in HomeSection.values) {
      if (section.id == id) return section;
    }
    return null;
  }
}

class HomeSettings {
  final List<HomeSection> sections;
  final Set<HomeSection> disabledSections;

  HomeSettings({required this.sections, required this.disabledSections});

  HomeSettings copyWith({
    List<HomeSection>? sections,
    Set<HomeSection>? disabledSections,
  }) {
    return HomeSettings(
      sections: sections ?? this.sections,
      disabledSections: disabledSections ?? this.disabledSections,
    );
  }

  List<HomeSection> get enabledSections =>
      sections.where((s) => !disabledSections.contains(s)).toList();
}

@riverpod
class HomeSettingsController extends _$HomeSettingsController {
  static const _sectionsKey = 'home_order';
  static const _disabledKey = 'home_sections_disabled';

  @override
  HomeSettings build() {
    final prefs = ref.read(sharedPreferencesProvider);

    // A saved id the enum does not know is dropped, and a section the saved
    // order does not have yet goes last.
    final sections = {
      for (final id in prefs.getStringList(_sectionsKey) ?? const <String>[])
        ?HomeSection.fromId(id),
      ...HomeSection.own,
    }.toList();
    final disabledJson = prefs.getStringList(_disabledKey) ?? const <String>[];

    final disabledSections = disabledJson
        .map((id) => HomeSection.fromId(id))
        .whereType<HomeSection>()
        .toSet();

    return HomeSettings(sections: sections, disabledSections: disabledSections);
  }

  void reorderSections(int oldIndex, int newIndex) {
    if (oldIndex == newIndex) return;

    final newSections = List<HomeSection>.from(state.sections);
    if (oldIndex < newIndex) {
      newIndex -= 1;
    }
    final item = newSections.removeAt(oldIndex);
    newSections.insert(newIndex, item);

    state = state.copyWith(sections: newSections);
    _save();
  }

  Future<void> toggleSection(HomeSection section) async {
    final newDisabled = Set<HomeSection>.from(state.disabledSections);
    if (newDisabled.contains(section)) {
      newDisabled.remove(section);
    } else {
      newDisabled.add(section);
    }

    state = state.copyWith(disabledSections: newDisabled);
    await _save();
  }

  Future<void> _save() async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setStringList(
      _sectionsKey,
      state.sections.map((e) => e.id).toList(),
    );
    await prefs.setStringList(
      _disabledKey,
      state.disabledSections.map((e) => e.id).toList(),
    );
  }
}
