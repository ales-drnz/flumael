/// What a name is looked for and put in order by: small letters, without
/// their accents. "Perché" is found by "perche", and "È sera" stands among
/// the E.
///
/// It is stored beside the name (`title_key`, `name_key`): a change to it
/// needs a migration that writes them again.
String nameKey(String name) {
  final small = name.toLowerCase();
  if (_plain.hasMatch(small)) return small;
  final out = StringBuffer();
  for (final rune in small.runes) {
    // The accents of a name written in pieces, as macOS writes its files.
    if (rune >= 0x300 && rune <= 0x36f) continue;
    final base = _bases[rune];
    base == null ? out.writeCharCode(rune) : out.write(base);
  }
  return '$out';
}

final RegExp _plain = RegExp(r'^[\x00-\x7f]*$');

final Map<int, String> _bases = {
  for (final MapEntry(key: base, value: letters) in const {
    'a': 'àáâãäåāăąǎǟǡǻȁȃȧạảấầẩẫậắằẳẵặḁ',
    'ae': 'æǣǽ',
    'b': 'ḃḅḇ',
    'c': 'çćĉċčḉ',
    'd': 'ďđðḋḍḏḑḓ',
    'e': 'èéêëēĕėęěȅȇȩẹẻẽếềểễệḕḗḙḛḝ',
    'f': 'ḟ',
    'g': 'ĝğġģǥǧǵḡ',
    'h': 'ĥħȟḣḥḧḩḫẖ',
    'i': 'ìíîïĩīĭįıǐȉȋỉịḭḯ',
    'ij': 'ĳ',
    'j': 'ĵǰ',
    'k': 'ķǩḱḳḵ',
    'l': 'ĺļľŀłḷḹḻḽ',
    'm': 'ḿṁṃ',
    'n': 'ñńņňŉǹṅṇṉṋ',
    'o': 'òóôõöøōŏőơǒǫǭǿȍȏȫȭȯȱọỏốồổỗộớờởỡợṍṏṑṓ',
    'oe': 'œ',
    'p': 'ṕṗ',
    'r': 'ŕŗřȑȓṙṛṝṟ',
    's': 'śŝşšșſṡṣṥṧṩ',
    'ss': 'ß',
    't': 'ţťŧțṫṭṯṱẗ',
    'th': 'þ',
    'u': 'ùúûüũūŭůűųưǔǖǘǚǜȕȗụủứừửữựṳṵṷṹṻ',
    'v': 'ṽṿ',
    'w': 'ŵẁẃẅẇẉẘ',
    'x': 'ẋẍ',
    'y': 'ýÿŷȳẏỳỵỷỹẙ',
    'z': 'źżžẑẓẕ',
    'α': 'ά',
    'ε': 'έ',
    'η': 'ή',
    'ι': 'ίϊΐ',
    'ο': 'ό',
    'σ': 'ς',
    'υ': 'ύϋΰ',
    'ω': 'ώ',
    'е': 'ёѐ',
    "'": '’‘ʼ',
  }.entries)
    for (final letter in letters.runes) letter: base,
};
