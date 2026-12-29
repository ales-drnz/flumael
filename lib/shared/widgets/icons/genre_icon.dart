import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:material_ui/material_ui.dart';

/// The icon of a genre alone, from its name: genres are free text, in the
/// language of whoever tagged the files. Where several stand together,
/// [genreIcons] tells them apart.
IconData genreIcon(String name) => _iconsFor(name).first;

/// The icons of genres shown together, in their order: none comes twice while
/// there is another left, so each takes the next that says the same, or one
/// that only says music. What comes later never changes those before, since a
/// list is read a page at a time.
List<IconData> genreIcons(Iterable<String> names) {
  final lastAt = <IconData, int>{};
  return [
    for (final (i, name) in names.indexed)
      () {
        final icon = _pick([..._iconsFor(name), ..._any], lastAt);
        lastAt[icon] = i;
        return icon;
      }(),
  ];
}

/// The first of [icons] not taken yet, else the one seen longest ago.
IconData _pick(List<IconData> icons, Map<IconData, int> lastAt) {
  var best = icons.first;
  for (final icon in icons) {
    final at = lastAt[icon];
    if (at == null) return icon;
    if (at < lastAt[best]!) best = icon;
  }
  return best;
}

final Map<String, List<IconData>> _known = {};

/// Every icon that says something of [name], the most precise first.
List<IconData> _iconsFor(String name) {
  final known = _known[name];
  if (known != null) return known;
  if (_known.length > 4096) _known.clear();
  final genre = name.toLowerCase();
  final icons = {
    for (final (words, icons) in _icons)
      if (words.hasMatch(genre)) ...icons,
  };
  return _known[name] = icons.isEmpty
      ? const [AppIcons.music_note]
      : [...icons];
}

/// For a genre whose own are taken, or that no line knows.
const List<IconData> _any = [
  AppIcons.music_note,
  AppIcons.genres,
  AppIcons.album,
  AppIcons.equalizer,
  AppIcons.lyrics,
  AppIcons.artist,
  AppIcons.interests,
  AppIcons.stars_2,
  AppIcons.explore,
  AppIcons.sound_sampler,
  AppIcons.kid_star,
  AppIcons.radio,
  AppIcons.instant_mix,
  AppIcons.cable,
  AppIcons.hive,
  AppIcons.flare,
  AppIcons.extension,
  AppIcons.texture,
  AppIcons.motion_photos_on,
  AppIcons.confirmation_number,
];

/// What is said more precisely comes first ("K-Pop" before "Pop"). No two
/// drawings here are nearly the same, whatever their names: look at a new one
/// before choosing it.
final List<(RegExp, List<IconData>)> _icons = [
  (r'alternativ\w* rock|rock alternativ', [AppIcons.speaker]),
  (r'alternativ\w* pop|pop alternativ', [AppIcons.bubble_chart]),
  (r'alternativ\w* dance', [AppIcons.blur_on]),
  (r'alternativ\w* (hip|rap)', [AppIcons.mic_double]),
  (r'alternativ\w* r\s?&?\s?n?b\b', [AppIcons.wine_bar]),
  (r'alternativ\w* metal', [AppIcons.flare]),
  (r'indie rock|rock indie', [AppIcons.skateboarding]),
  (r'indie pop|pop indie|bedroom', [AppIcons.local_florist]),
  (r'indie folk', [AppIcons.cottage]),
  // Two genres in one: an icon of its own, or it would take that of the first.
  (r'art (pop|rock)', [AppIcons.draw]),
  (r'pop[ /-]rock|rock[ /-]pop', [AppIcons.stars_2]),
  (r'pop[ -]punk', [AppIcons.mood]),
  (r'folk[ -]rock', [AppIcons.fireplace]),
  (r'folk[ -]pop', [AppIcons.pets]),
  (r'blues[ -]rock', [AppIcons.wb_twilight]),
  (r'country[ -](rock|pop)', [AppIcons.grass]),
  (r'dance[ -]pop', [AppIcons.festival]),
  (r'latin[ -](pop|rock)', [AppIcons.sunny]),
  (r'electro[ -]?pop', [AppIcons.electrical_services]),
  (r'k-?pop|korean|corean', [AppIcons.auto_awesome]),
  (
    r'j-?pop|j-?rock|japan|giappon|anime|vocaloid|idol',
    [AppIcons.ramen_dining],
  ),
  (r'bolly|filmi|indian|hindi|bhangra', [AppIcons.temple_hindu]),
  (r'arab|turk|persian|\brai\b|middle east|mediorient', [AppIcons.mosque]),
  (r'chinese|cinese|mandopop|cantopop|c-?pop', [AppIcons.temple_buddhist]),
  (r'klezmer|jewish|ebraic', [AppIcons.synagogue]),
  (r'\btv\b|televis|cartoon|cartoni', [AppIcons.tv]),
  (
    r'soundtrack|colonn[ae] sonor|\bost\b|\bscore\b|film|movie|cinema',
    [AppIcons.movie, AppIcons.theaters],
  ),
  (r'chiptune|8-?bit|bitpop', [AppIcons.joystick]),
  (r'game|videogioc', [AppIcons.sports_esports]),
  (r'christmas|natal|holiday|xmas', [AppIcons.ac_unit]),
  (r'gospel|christian|cristian|worship|sacr|liturg|hymn', [AppIcons.church]),
  (
    r'child|kids|bambin|lullab|ninna|nursery',
    [AppIcons.toys, AppIcons.child_care],
  ),
  (r'audiobook|audiolibr|literat', [AppIcons.menu_book]),
  (r'podcast', [AppIcons.podcasts]),
  (r'spoken|speech|poetry|poesia|parlat', [AppIcons.record_voice_over]),
  (r'comedy|comic|parod|novelty', [AppIcons.sentiment_very_satisfied]),
  (r'musical|show tunes|broadway|cabaret|vaudeville', [AppIcons.curtains]),
  (r'opera|theat|teatr', [AppIcons.theater_comedy]),
  (
    r'baroque|barocc|renaissance|rinasciment|medieval|early music',
    [AppIcons.castle],
  ),
  (
    r'orchestr|symphon(y|ic\b(?! metal))|sinfoni|chamber|choral|\bcor[oi]\b|choir|a cappella',
    [AppIcons.groups],
  ),
  (r'classic(al|a)\b|piano', [AppIcons.piano, AppIcons.history_edu]),
  (r'lo-?fi|study', [AppIcons.local_cafe]),
  (r'downtempo|trip-?\s?hop', [AppIcons.pool]),
  (r'chill|lounge|easy listening', [AppIcons.weekend]),
  (r'new age|meditat|relax|healing', [AppIcons.self_improvement]),
  (r'ambient|drone', [AppIcons.spa, AppIcons.waves]),
  (
    r"drum ?(and|&|n|'n'|\s) ?bass|\bdnb\b|jungle|breakbeat|breakcore",
    [AppIcons.speed],
  ),
  (r'dubstep|\bbass\b|riddim', [AppIcons.subwoofer]),
  (r'trap|drill|grime|gangsta|street', [AppIcons.apartment]),
  (r'boom bap|old.?school|turntabl', [AppIcons.radio]),
  (r'\brap\b', [AppIcons.mic_external_on]),
  (r'hip-?\s?hop', [AppIcons.mic, AppIcons.mic_external_on, AppIcons.lyrics]),
  (r'black metal|death metal|grind|goregrind', [AppIcons.skull]),
  (r'power metal|symphonic metal|epic', [AppIcons.swords]),
  (r'folk metal|viking|pagan|sea shant|celtic punk', [AppIcons.sailing]),
  (r'thrash|speed metal', [AppIcons.thunderstorm]),
  (r'metalcore|deathcore|post-hardcore|screamo', [AppIcons.volcano]),
  (r'industrial', [AppIcons.factory]),
  (r'hardcore|hardstyle|gabber', [AppIcons.fitness_center]),
  (r'doom|sludge|stoner|desert', [AppIcons.local_fire_department]),
  (
    r'metal',
    [AppIcons.local_fire_department, AppIcons.shield, AppIcons.volcano],
  ),
  (r'grunge|slowcore|sadcore', [AppIcons.rainy]),
  (r'\bemo\b', [AppIcons.heart_broken]),
  (r'post-?punk|new wave|no wave', [AppIcons.contrast]),
  (r'garage', [AppIcons.garage_home]),
  (r'punk', [AppIcons.flash_on, AppIcons.campaign]),
  (r'goth|dark\s?wave|cold\s?wave|dark', [AppIcons.dark_mode]),
  (r'shoegaz|dream|ethereal', [AppIcons.cloud]),
  (r'psych|psico|acid', [AppIcons.cyclone]),
  (r'progress|\bprog\b|krautrock', [AppIcons.change_history]),
  (r'post-?rock', [AppIcons.landscape]),
  (r'math', [AppIcons.calculate]),
  (
    r'experiment|sperimental|avant|avanguard|noise|glitch|\bidm\b',
    [AppIcons.science],
  ),
  (r'surf', [AppIcons.surfing]),
  (
    r"rockabilly|rock (and|&|n|'n') roll|rock'n'roll|doo.?wop",
    [AppIcons.directions_car],
  ),
  (r'hard rock|arena rock|glam|hair metal', [AppIcons.diamond]),
  (r'soft rock|\baor\b|yacht|adult', [AppIcons.sailing]),
  (r'classic rock|oldies|retro|vintage', [AppIcons.album, AppIcons.radio]),
  (
    r'r\s?&\s?b|\brnb\b|rhythm (and|&) blues',
    [AppIcons.favorite, AppIcons.water_drop],
  ),
  (r'soul|motown', [AppIcons.water_drop, AppIcons.favorite]),
  (r'funk|boogie', [AppIcons.barefoot]),
  (r'disco(?!very)', [AppIcons.blur_circular]),
  (r'house', [AppIcons.chair]),
  (r'techno|\bebm\b', [AppIcons.memory]),
  (r'trance|\bgoa\b|rave', [AppIcons.all_inclusive]),
  (r'synth|vaporwave|retrowave|electroclash', [AppIcons.tune]),
  (r'\bedm\b|big room|festival', [AppIcons.festival]),
  (
    r'electro|elettro',
    [AppIcons.graphic_eq, AppIcons.equalizer, AppIcons.cable],
  ),
  (r'dancehall', [AppIcons.campaign]),
  (r'dance|club', [AppIcons.nightlife, AppIcons.blur_on, AppIcons.celebration]),
  (r'smooth jazz|bossa', [AppIcons.wb_twilight]),
  (r'swing|big band|ragtime|dixie', [AppIcons.genres]),
  (r'bebop|bop\b|free jazz|fusion', [AppIcons.liquor]),
  (r'jazz', [AppIcons.local_bar, AppIcons.genres]),
  (r'blues', [AppIcons.train]),
  (r'bluegrass|americana|roots', [AppIcons.agriculture]),
  (r'country|western', [AppIcons.agriculture, AppIcons.landscape]),
  (r'celtic|celtica|irish|irland|scottish', [AppIcons.eco]),
  (r'acoustic|acustic|unplugged', [AppIcons.nature]),
  (r'folk|tradition|tradizional|popolare', [AppIcons.forest]),
  (r'reggae(?!ton)|\bska\b|\bdub\b|calypso|caribb', [AppIcons.beach_access]),
  (r'reggaeton|urbano|latin trap', [AppIcons.celebration]),
  (r'tango|flamenco|spanish|spagnol', [AppIcons.local_fire_department]),
  (
    r'samba|brazil|brasil|\bmpb\b|forr|tropical|exotica|hawai',
    [AppIcons.sunny],
  ),
  (r'salsa|bachata|merengue|cumbia|mambo|latin', [AppIcons.celebration]),
  (r'afro|africa|highlife', [AppIcons.public]),
  (r'world|ethnic|etnic|mondo', [AppIcons.public, AppIcons.language]),
  (r'songwriter|cantautor|chanson|canzone d', [AppIcons.edit_note]),
  (r'napol|italian|italo|sanremo', [AppIcons.local_pizza]),
  (r'french|franc|german|europ|schlager|polka|brit', [AppIcons.flag]),
  (r'instrument|strumental', [AppIcons.sound_sampler]),
  (r'vocal|singer|crooner|ballad', [AppIcons.artist, AppIcons.lyrics]),
  (r'live\b|concert', [AppIcons.confirmation_number]),
  (r'workout|fitness|sport', [AppIcons.fitness_center]),
  (r'sleep|sonno|nature|natura', [AppIcons.owl]),
  (r'indie', [AppIcons.earbuds]),
  (r'alternativ', [AppIcons.headphones]),
  (r'rock', [AppIcons.bolt, AppIcons.speaker]),
  (r'pop', [AppIcons.star, AppIcons.kid_star, AppIcons.bubble_chart]),
].map((e) => (RegExp(e.$1), e.$2)).toList();
