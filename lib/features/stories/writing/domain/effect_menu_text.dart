// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../script/script.dart'
    show EffectEntry, EffectPlace, EffectSettingSpec, EffectVocabulary;

/// The longest text of the effect menu in a request, in characters (plan effects-round-2, T10):
/// past it, the writer hints of the later entries are left out, never the ids or settings. The
/// shipped definitions took about 1,215 without hints (1,044 before plan shadows added the four
/// shadow ids); with the looks and the family's material (the evals' largest requests about
/// 10,050 without the menu) the input stays within `maxStoryInputCharacters`, and the
/// instructions with that input within the gateway's 22,000 characters. 1,100 until plan
/// shadows (Decision 8), 1,250 until plan writer-lights (Decision 3: at most 150 more), whose
/// three light sources, two shapes, four settings and seven steady states took the menu to
/// 1,395; 1,470 since the stars' three settings (owner, 2026-12-30: `stars`, `shine`,
/// `starlight`, 69 characters), which take it to 1,464. At these caps no hint fits: the menu is
/// its ids and settings.
const effectMenuCap = 1470;

/// The categories as the menu names them, in this order; a category this version doesn't name
/// follows under its own id.
const _categoryTitles = {
  'weather': 'weather',
  'light': 'light',
  'time': 'time (steady states)',
  'dark': 'dark (steady states)',
  'transition': 'transition (changes of light)',
  'magic': 'magic',
  'shadow': 'shadow',
  'figure': 'figure (on a role)',
};

/// [vocabulary] as the request's effect menu (plan effects-round-2, T10; round 1's form S2, the
/// hierarchical ids with settings as plain words, written compactly): per category the words
/// below it (`storm`, `storm:rain`: the ids `weather:storm`, `weather:storm:rain`), a writer
/// hint while the text stays within [cap], and the settings its definitions declare with their
/// words. Empty when [vocabulary] has no entries.
String describeEffectMenu(EffectVocabulary vocabulary,
    {int cap = effectMenuCap}) {
  if (vocabulary.entries.isEmpty) return '';
  final byCategory = <String, List<EffectEntry>>{};
  for (final e in vocabulary.entries) {
    (byCategory[e.id.category] ??= []).add(e);
  }
  // A bare category id plays its default (the heading says so): listed only when the category
  // has nothing else.
  for (final list in byCategory.values) {
    if (list.any((e) => e.id.segments.length > 1)) {
      list.removeWhere((e) => e.id.segments.length == 1);
    }
  }
  final order = [
    for (final c in _categoryTitles.keys)
      if (byCategory.containsKey(c)) c,
    for (final c in byCategory.keys)
      if (!_categoryTitles.containsKey(c)) c,
  ];
  // The settings each category declares (the first declaration of a name wins), its own
  // definitions' and its bare id's.
  final settings = <String, Map<String, EffectSettingSpec>>{};
  for (final e in vocabulary.entries) {
    for (final MapEntry(:key, :value) in e.settings.entries) {
      (settings[e.id.category] ??= {}).putIfAbsent(key, () => value);
    }
  }
  const heading = 'Effects: an id is its category, then the words below it '
      '(weather:storm:rain; a bare category plays its default):';
  String settingText(String name, EffectSettingSpec spec) {
    if (spec.values.isNotEmpty) return '$name ${spec.values.join('/')}';
    if (spec.isNumber) return '$name ${spec.min ?? ''}-${spec.max ?? ''}';
    // A free setting says what its words mean (`from left/right/above`; plan writer-lights).
    final meanings = {...spec.words.values};
    if (meanings.isNotEmpty) return '$name ${meanings.join('/')}';
    return name;
  }

  // A setting a category declares as an earlier category did is named, not repeated.
  final firstOf = <String, String>{};
  String line(String category, List<String> items) {
    final s = settings[category];
    final title = _categoryTitles[category] ?? category;
    String described(String name, EffectSettingSpec spec) {
      final text = settingText(name, spec);
      final earlier = firstOf.putIfAbsent('$name=$text', () => category);
      return earlier == category ? text : '$name as for $earlier';
    }

    final settingsText = s == null || s.isEmpty
        ? ''
        : ' Settings: '
            '${[
            for (final e in s.entries) described(e.key, e.value)
          ].join('; ')}.';
    return '$title: ${items.join(', ')}.$settingsText';
  }

  // The text with every id and no hint, then the hints in order while they fit.
  final base = [
    for (final c in order) line(c, [for (final e in byCategory[c]!) _word(e)])
  ];
  firstOf.clear();
  var length =
      heading.length + base.fold<int>(0, (sum, l) => sum + 1 + l.length);
  var fits = true;
  final out = StringBuffer(heading);
  for (final c in order) {
    final items = <String>[];
    for (final e in byCategory[c]!) {
      // A steady state's hint is its time look's, which the looks already list.
      final hint = e.isState ? '' : ' (${e.writerHint.trim()})';
      if (hint.isEmpty) {
        items.add(_word(e));
        continue;
      }
      if (fits &&
          e.writerHint.trim().isNotEmpty &&
          length + hint.length <= cap) {
        length += hint.length;
        items.add('${_word(e)}$hint');
      } else {
        if (e.writerHint.trim().isNotEmpty) fits = false;
        items.add(_word(e));
      }
    }
    out
      ..writeln()
      ..write(line(c, items));
  }
  return out.toString();
}

/// An entry's words below its category (`storm:rain`); a figure effect in a category that isn't
/// `figure` says so.
String _word(EffectEntry e) {
  final word = e.id.segments.skip(1).join(':');
  final shown = word.isEmpty ? e.id.id : word;
  return e.on == EffectPlace.figure && e.id.category != 'figure'
      ? '$shown (on a role)'
      : shown;
}
