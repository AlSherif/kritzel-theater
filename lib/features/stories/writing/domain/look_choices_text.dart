// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../script/script.dart' show LookAxis, LookChoices, LookEntry;

/// The longest text of the looks in a request, in characters (plan writer-looks, Decision 1;
/// review G4): past it, the writer hints of the later entries are left out, never the ids.
/// 2,600 rather than the planned 3,000: with the staging instructions, instructions and input
/// share the gateway's 22,000 characters. 2,400 until plan effects-round-2 (T7), whose new glow,
/// rain and particle presets and the time `darkRoom` take the shipped ids to about 1,270; 2,600
/// kept a doubled set's ids within the cap. Unchanged by plan writer-lights: its seven new
/// times and pitch black take the ids to about 1,355 (a doubled set's ids are past the cap
/// now), and the time and weather hints were shortened so every time keeps its line (pitch
/// black's "only when" included) within the same cap; the evals' largest request leaves no
/// room for more.
const lookChoicesCap = 2600;

/// The stage effects whose variants the writer may name, in the order the text lists them
/// (`thunder` is the lightning's).
const _variantKinds = [
  'thunder',
  'clouds',
  'rain',
  'snow',
  'rainbow',
  'sun',
  'moon',
  'stars',
];

/// [choices] as the request's text (plan writer-looks, Decision 1): per axis its ids, each with
/// its writer hint while the text stays within [cap]; the glow variants as the glow and light
/// colours. Empty when [choices] has none.
String describeLookChoices(LookChoices choices, {int cap = lookChoicesCap}) {
  if (choices.isEmpty) return '';
  final glow = choices.variantsOf('glow');
  final sections = <(String, List<LookEntry>, String Function(LookEntry))>[
    ('Weather', choices.entries(LookAxis.weather), _id),
    ('Time of day', choices.entries(LookAxis.time), _id),
    ('Mood look', choices.entries(LookAxis.mood), _id),
    ('Season', choices.entries(LookAxis.season), _id),
    ('Colour wash presets', choices.entries(LookAxis.wash), _id),
    ('Particle presets', choices.entries(LookAxis.particles), _id),
    ('Glow and light colours', glow, (e) => e.id.id.split('.').last),
    for (final kind in _variantKinds)
      if (choices.variantsOf(kind) case final list when list.isNotEmpty)
        ('Variants of $kind', list, _id),
    // Variants of a stage effect this version doesn't list (a newer definition) still show.
    if ([
      for (final e in choices.entries(LookAxis.variant))
        if (e.effectKind != 'glow' && !_variantKinds.contains(e.effectKind)) e
    ]
        case final rest when rest.isNotEmpty)
      ('Other variants', rest, _id),
  ];
  const heading = 'Looks (use only these ids):';
  String line(String title, List<String> items) =>
      '$title: ${items.join('; ')}.';
  // The text with every id and no hint, then the hints in order while they fit.
  var length = heading.length +
      sections.fold<int>(
          0,
          (sum, s) =>
              sum + 1 + line(s.$1, [for (final e in s.$2) s.$3(e)]).length);
  var fits = true;
  final out = StringBuffer(heading);
  for (final (title, entries, name) in sections) {
    final items = <String>[];
    for (final e in entries) {
      final hint = ' (${e.writerHint.trim()})';
      if (fits &&
          e.writerHint.trim().isNotEmpty &&
          length + hint.length <= cap) {
        length += hint.length;
        items.add('${name(e)}$hint');
      } else {
        if (e.writerHint.trim().isNotEmpty) fits = false;
        items.add(name(e));
      }
    }
    out
      ..writeln()
      ..write(line(title, items));
  }
  return out.toString();
}

String _id(LookEntry e) => e.id.id;
