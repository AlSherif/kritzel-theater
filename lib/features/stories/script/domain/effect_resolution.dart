// SPDX-License-Identifier: AGPL-3.0-or-later

import 'effect_id.dart';
import 'effect_vocabulary.dart';
import 'look_id.dart';

/// How [resolveEffect] reached its definition, from the closest to the loosest match.
enum ResolvedHow {
  /// Every segment of the id named a definition by its own word.
  exact,

  /// The most specific known id is shorter than the written one; the rest was read as details,
  /// settings or kept as an unknown tail.
  trimmed,

  /// A category alias, a child's alias or an alias phrase named it.
  alias,

  /// The first segment was the second-level word of exactly one category (`storm:rain` →
  /// `weather:storm:rain`).
  categoryRepaired,

  /// An unknown segment contained a known word of its category (`weather:sandstorm` →
  /// `weather:storm`).
  stem,

  /// Nothing below the category matched: the category's default plays.
  categoryDefault,

  /// The category is unknown: the id is kept and reported, nothing plays.
  unknownCategory,
}

/// What [resolveEffect] read: the [id] as written (form-repaired; for an alias phrase, the id it
/// names), the definition that plays ([entry]; null for an unknown category), the [settings]
/// the words set (the unread words under [EffectSettings.more]), the [unknownTail] (reported as an
/// AI wish), [how] it matched, a detail's renderer [variant], the [strength] (a strength word's,
/// else a detail's), and the speed factor (2 = slowly, 0.5 = quickly) and place (`left`,
/// `right`, `top`, `bottom`, `middle`) the plain words named.
final class ResolvedEffect {
  ResolvedEffect(
    this.id, {
    required this.entry,
    required this.settings,
    required List<String> unknownTail,
    required this.how,
    this.variant,
    this.strength,
    this.speed,
    this.place,
  }) : unknownTail = List.unmodifiable(unknownTail);

  final EffectId id;
  final EffectEntry? entry;
  final EffectSettings settings;
  final List<String> unknownTail;
  final ResolvedHow how;
  final LookId? variant;
  final double? strength;
  final double? speed;
  final String? place;

  /// Whether something plays (the category is known).
  bool get plays => entry != null;
}

/// Plain words that carry no meaning for an effect (articles, prepositions, "starts"): skipped,
/// not reported.
const _fillers = {
  'a', 'an', 'the', 'of', 'and', 'with', 'in', 'on', 'at', 'to', 'from', //
  'is', 'are', 'it', 'its', 'some', 'now', 'then', 'again', 'very',
  'starts', 'start', 'begins', 'begin', 'comes', 'appears', 'plays',
  'ein', 'eine', 'einen', 'einem', 'einer', 'der', 'die', 'das', 'den',
  'dem', 'des', 'mit', 'und', 'im', 'am', 'auf', 'zu', 'vom', 'von', 'es',
  'beginnt', 'kommt', 'fängt', 'setzt', 'jetzt', 'dann', 'wieder', 'sehr',
};

/// Strength words: soft 0.3, strong 0.9 (the writer's strength words, ADR-0030).
const _strengthWords = {
  'soft': 0.3, 'softly': 0.3, 'gentle': 0.3, 'gently': 0.3, //
  'little': 0.3, 'few': 0.3, 'faint': 0.3, 'weak': 0.3, 'slight': 0.3,
  'sanft': 0.3, 'leicht': 0.3, 'leise': 0.3, 'wenig': 0.3, 'wenige': 0.3,
  'schwach': 0.3, 'zart': 0.3, 'sachte': 0.3, 'kleine': 0.3, 'klein': 0.3,
  'strong': 0.9, 'strongly': 0.9, 'bright': 0.9, 'heavy': 0.9,
  'heavily': 0.9, 'big': 0.9, 'many': 0.9, 'lots': 0.9, 'wild': 0.9,
  'intense': 0.9, 'stark': 0.9, 'starker': 0.9, 'starke': 0.9,
  'starken': 0.9, 'hell': 0.9, 'helle': 0.9, 'heftig': 0.9,
  'heftiger': 0.9, 'viel': 0.9, 'viele': 0.9, 'groß': 0.9, 'große': 0.9,
  'großer': 0.9, 'kräftig': 0.9,
};

const _placeWords = {
  'left': 'left', 'links': 'left', 'right': 'right', 'rechts': 'right', //
  'top': 'top', 'above': 'top', 'oben': 'top', 'bottom': 'bottom',
  'below': 'bottom', 'unten': 'bottom', 'middle': 'middle',
  'center': 'middle', 'centre': 'middle', 'mitte': 'middle',
};

const _speedWords = {
  'slowly': 2.0, 'slow': 2.0, 'gradually': 2.0, 'langsam': 2.0, //
  'allmählich': 2.0, 'quick': 0.5, 'quickly': 0.5, 'fast': 0.5,
  'suddenly': 0.5, 'schnell': 0.5, 'plötzlich': 0.5,
};

/// The name of a figure's light source tag; `lightsource:<word>` after a light id names its
/// source (setting `source`).
const _sourceTag = 'lightsource';
const _sourceSetting = 'source';

/// Reads an effect text by the theater's [vocabulary] (ADR-0030; the writer's mapper reports
/// with it, the stage plays with it, so there is one rule and one word list):
///
/// 1. the id is the first token with a `:` that is no setting (`shape:pool`), or else the first
///    words an alias names (`night falls`, `thunderstorm`, `rain`);
/// 2. its category is the first segment or a category alias; a first segment that is the
///    second-level word of exactly one category is prefixed with it; otherwise the category is
///    unknown (kept, not played);
/// 3. it descends segment by segment while the next segment is a child's word or alias;
/// 4. the remaining segments, an alias phrase's words that are details of the definition it
///    names (`starry sky`), then the other words, are read in order as a detail of the reached
///    definition or an ancestor, a plain word of exactly one declared setting, `name:value` of a
///    declared setting, `lightsource:<word>`, or a strength, place or speed word; anything else
///    is the unknown tail (and [EffectSettings.more]);
/// 5. when nothing below the category matched, a known word inside the unknown segment
///    (`sandstorm` → `storm`) or else the category's default plays.
///
/// An explicit `name:value` wins over a plain word or a detail for the same setting, a
/// setting's plain word over a detail's preset ("a few shining stars"), and a strength word over
/// a detail's strength (`drizzle` plays at 0.3, `strong drizzle` at 0.9). Returns null when
/// nothing in [words] names an effect.
ResolvedEffect? resolveEffect(String words, EffectVocabulary vocabulary) {
  // A camel-case id (`transition:nightToDay`) is kebab case before the words are lowercased.
  final kebab = words.replaceAllMapped(
      RegExp(r'\S*:\S*'),
      (m) => m[0]!.replaceAllMapped(
          RegExp(r'([a-z0-9])([A-Z])'), (c) => '${c[1]}-${c[2]}'));
  final tokens = normalizeEffectWords(kebab)
      .split(' ')
      .where((t) => t.isNotEmpty)
      .toList();
  if (tokens.isEmpty) return null;
  final settingNames = _settingNames(vocabulary);

  // 1. The id: a colon token that names an effect (its first word a category, a category's
  // alias or a word below a category, or the whole token an alias); else an alias phrase among
  // the words (`rain strength:strong`: the rain); else the first colon token, kept as an unknown
  // category.
  bool colonWord(String t) =>
      t.contains(':') &&
      !settingNames.contains(t.split(':').first) &&
      t.split(':').first.isNotEmpty;
  bool namesEffect(String t) {
    final head = t.split(':').first;
    return vocabulary.aliasIndex[t] != null ||
        vocabulary.categoryOf(head) != null ||
        vocabulary.categories
            .any((c) => _child(vocabulary, EffectId(c.id), head) != null);
  }

  var idAt = tokens.indexWhere((t) => colonWord(t) && namesEffect(t));
  if (idAt < 0 &&
      tokens.any(colonWord) &&
      _aliasPhrase(tokens, vocabulary) == null) {
    idAt = tokens.indexWhere(colonWord);
  }
  List<String> segments;
  final rest = <String>[];
  var alias = false;
  if (idAt >= 0) {
    final token = tokens[idAt];
    rest
      ..addAll(tokens.take(idAt))
      ..addAll(tokens.skip(idAt + 1));
    final named = vocabulary.aliasIndex[token];
    if (named != null) {
      segments = named.segments;
      alias = true;
    } else {
      final repaired =
          token.split(':').map((s) => EffectId.repaired(s)?.id ?? '').toList();
      if (repaired.any((s) => s.isEmpty || s.contains(':'))) {
        return ResolvedEffect(EffectId(token),
            entry: null,
            settings: EffectSettings(),
            unknownTail: [token, ...rest],
            how: ResolvedHow.unknownCategory);
      }
      segments = repaired;
      if (segments.length > EffectId.maxSegments) {
        rest.insertAll(0, segments.sublist(EffectId.maxSegments));
        segments = segments.sublist(0, EffectId.maxSegments);
      }
    }
  } else {
    final found = _aliasPhrase(tokens, vocabulary);
    if (found == null) return null;
    segments = found.id.segments;
    alias = found.alias;
    // An alias phrase's own words that are details of the definition it names still count
    // (`starry sky`, `funkelnde Sterne`: the stars, and how they are).
    final own = vocabulary.entry(found.id)?.details ?? const {};
    rest
      ..addAll(tokens
          .sublist(found.at, found.at + found.length)
          .where(own.containsKey))
      ..addAll(tokens.take(found.at))
      ..addAll(tokens.skip(found.at + found.length));
  }

  // 2. The category.
  var repairedCategory = false;
  final category = vocabulary.categoryOf(segments.first);
  if (category == null) {
    final owners = [
      for (final c in vocabulary.categories)
        if (_child(vocabulary, EffectId(c.id), segments.first) != null) c.id,
    ];
    if (owners.length != 1) {
      final written = EffectId(segments.join(':'));
      return ResolvedEffect(written,
          entry: null,
          settings: _withMore(EffectSettings(), rest),
          unknownTail: rest,
          how: ResolvedHow.unknownCategory);
    }
    segments = [owners.single, ...segments];
    repairedCategory = true;
  } else if (category != segments.first) {
    segments = [category, ...segments.skip(1)];
    alias = true;
  }
  final written = EffectId(segments.take(EffectId.maxSegments).join(':'));

  // 3. Descend.
  var node = EffectId(segments.first);
  var at = 1;
  while (at < segments.length) {
    final child = _child(vocabulary, node, segments[at]);
    if (child == null) break;
    if (child.alias) alias = true;
    node = child.id;
    at++;
  }
  final tail = [...segments.skip(at), ...rest];

  // 5. Nothing below the category: a stem, or the category's default.
  var how = ResolvedHow.exact;
  final unknown = <String>[];
  final categoryOwn = vocabulary.category(node.id);
  if (node.segments.length == 1) {
    final readable = at < segments.length &&
        _readsAsTail(vocabulary, node, segments[at], settingNames);
    if (at < segments.length && !readable) {
      unknown.add(segments[at]);
      tail.remove(segments[at]);
      if (_stem(vocabulary, node, segments[at]) case final stem?) {
        node = stem;
        how = ResolvedHow.stem;
      }
    }
    if (how != ResolvedHow.stem &&
        categoryOwn != null &&
        categoryOwn.defaultId != node) {
      node = categoryOwn.defaultId;
      how = ResolvedHow.categoryDefault;
    }
  }

  // 4. The tail.
  final read = _readTail(vocabulary, node, tail, settingNames);
  unknown.addAll(read.unknown);
  if (how == ResolvedHow.exact) {
    how = repairedCategory
        ? ResolvedHow.categoryRepaired
        : alias
            ? ResolvedHow.alias
            : at < segments.length
                ? ResolvedHow.trimmed
                : ResolvedHow.exact;
  }
  return ResolvedEffect(written,
      entry: vocabulary.entry(node),
      settings: _withMore(EffectSettings(read.settings), unknown),
      unknownTail: unknown,
      how: how,
      variant: read.variant,
      strength: read.strength,
      speed: read.speed,
      place: read.place);
}

final _settingNamesCache = Expando<Set<String>>();

Set<String> _settingNames(EffectVocabulary vocabulary) =>
    _settingNamesCache[vocabulary] ??= {
      _sourceTag,
      for (final e in vocabulary.entries) ...e.settings.keys,
    };

EffectSettings _withMore(EffectSettings settings, List<String> unknown) {
  if (unknown.isEmpty) return settings;
  var more = '';
  for (final word in unknown) {
    final next = more.isEmpty ? word : '$more $word';
    if (next.length > EffectSettings.maxMoreLength) break;
    more = next;
  }
  return more.isEmpty
      ? settings
      : settings.merged(EffectSettings({EffectSettings.more: more}));
}

/// The child of [node] whose word or alias is [segment].
({EffectId id, bool alias})? _child(
    EffectVocabulary vocabulary, EffectId node, String segment) {
  final children = vocabulary.children(node);
  for (final c in children) {
    if (c.id.word == segment) return (id: c.id, alias: false);
  }
  for (final c in children) {
    for (final words in c.aliases.values) {
      for (final word in words) {
        if (normalizeEffectWords(word).replaceAll(' ', '-') == segment) {
          return (id: c.id, alias: true);
        }
      }
    }
  }
  return null;
}

/// A definition below [category] whose word or alias is inside [segment], the longest first.
EffectId? _stem(
    EffectVocabulary vocabulary, EffectId category, String segment) {
  EffectId? best;
  var bestLength = 2;
  for (final e in vocabulary.entries) {
    if (e.id.segments.length < 2 || e.id.category != category.id) continue;
    for (final word in [
      e.id.word,
      for (final words in e.aliases.values)
        for (final w in words) normalizeEffectWords(w).replaceAll(' ', '-'),
    ]) {
      if (word.length > bestLength && segment.contains(word)) {
        best = e.id;
        bestLength = word.length;
      }
    }
  }
  return best;
}

/// Whether [word] reads as a detail or a setting of [node] (so it is no unknown segment).
bool _readsAsTail(EffectVocabulary vocabulary, EffectId node, String word,
    Set<String> settingNames) {
  final read = _readTail(vocabulary, node, [word], settingNames);
  return read.unknown.isEmpty;
}

typedef _Read = ({
  Map<String, Object> settings,
  List<String> unknown,
  LookId? variant,
  double? strength,
  double? speed,
  String? place,
});

_Read _readTail(EffectVocabulary vocabulary, EffectId node, List<String> tail,
    Set<String> settingNames) {
  final lineage = vocabulary.lineage(node);
  final specs = <String, EffectSettingSpec>{};
  for (final e in lineage) {
    for (final MapEntry(:key, :value) in e.settings.entries) {
      specs.putIfAbsent(key, () => value);
    }
  }
  final settings = <String, Object>{};
  final explicit = <String>{};
  final unknown = <String>[];
  LookId? variant;
  double? strength, detailStrength, speed;
  String? place;

  // What holds against what, wherever it stands: `name:value` against a plain word, a plain
  // word against a detail's preset.
  final named = <String>{};
  void set(String name, Object value,
      {bool isExplicit = false, bool isNamed = false}) {
    if (explicit.contains(name) && !isExplicit) return;
    if (named.contains(name) && !isExplicit && !isNamed) return;
    settings[name] = value;
    if (isExplicit) explicit.add(name);
    if (isNamed) named.add(name);
  }

  // A declared setting's name written as a word before its value (`tint red`, `source lamp`)
  // reads as `name:value` (round 3: writers wrote the menu's names that way).
  final words = <String>[];
  for (var i = 0; i < tail.length; i++) {
    final word = tail[i], next = i + 1 < tail.length ? tail[i + 1] : null;
    final name = word == _sourceTag ? _sourceSetting : word;
    final spec = specs[name];
    if (spec != null &&
        next != null &&
        !next.contains(':') &&
        (name == _sourceSetting ||
            spec.values.contains(next) ||
            spec.words.containsKey(next) ||
            (spec.isNumber && num.tryParse(next) != null))) {
      words.add('$word:$next');
      i++;
    } else {
      words.add(word);
    }
  }

  String? sourceJustSet;
  for (final word in words) {
    if (_fillers.contains(word)) continue;
    // A number right after `lightsource:<word>` is the source's place among those of that word
    // (`lightsource:lamp 2`, the request's own form).
    if (sourceJustSet != null && RegExp(r'^[1-9]\d?$').hasMatch(word)) {
      set(_sourceSetting, '$sourceJustSet $word', isExplicit: true);
      sourceJustSet = null;
      continue;
    }
    sourceJustSet = null;
    // A detail of the node or an ancestor.
    final detail = [
      for (final e in lineage)
        if (e.details[word] case final d?) d,
    ].firstOrNull;
    if (detail != null) {
      for (final MapEntry(:key, :value) in detail.settings.entries) {
        set(key, value);
      }
      variant = detail.variant ?? variant;
      detailStrength = detail.strength ?? detailStrength;
      continue;
    }
    // A plain word of exactly one declared setting.
    final byWord = <String, String>{
      for (final MapEntry(key: name, value: spec) in specs.entries)
        if (spec.words[word] case final value?)
          name: value
        else if (spec.values.contains(word) &&
            !_strengthWords.containsKey(word))
          name: word,
    };
    if (byWord.length == 1) {
      // Named, so it holds against a detail's preset wherever the detail stands ("a few
      // shining stars": few, though `shining` brings many).
      set(byWord.keys.single, byWord.values.single, isNamed: true);
      continue;
    }
    // name:value.
    final colon = word.indexOf(':');
    if (colon > 0) {
      final name = word.substring(0, colon);
      final value = word.substring(colon + 1);
      final settingName = name == _sourceTag ? _sourceSetting : name;
      final spec = specs[settingName];
      if (spec != null && value.isNotEmpty) {
        if (spec.isNumber) {
          final number = num.tryParse(value);
          if (number != null && number.isFinite) {
            set(settingName, number, isExplicit: true);
            continue;
          }
        } else if (value.length <= EffectSettings.maxWordLength) {
          set(settingName, spec.words[value] ?? value, isExplicit: true);
          if (settingName == _sourceSetting) sourceJustSet = value;
          continue;
        }
      }
      unknown.add(word);
      continue;
    }
    if (_strengthWords[word] case final s?) {
      strength = s;
    } else if (_speedWords[word] case final s?) {
      speed = s;
    } else if (_placeWords[word] case final p?) {
      place = p;
    } else {
      unknown.add(word);
    }
  }
  return (
    settings: settings,
    unknown: unknown,
    variant: variant,
    // A strength word wins over a detail's strength, wherever it stands (owner, 2026-12-31).
    strength: strength ?? detailStrength,
    speed: speed,
    place: place,
  );
}

/// The first alias phrase in [tokens] (at the earliest position, the longest there), or a bare
/// category word whose category has its own definition.
({EffectId id, int at, int length, bool alias})? _aliasPhrase(
    List<String> tokens, EffectVocabulary vocabulary) {
  final longest = vocabulary.longestAlias;
  for (var at = 0; at < tokens.length; at++) {
    for (var length = longest; length >= 1; length--) {
      if (at + length > tokens.length) continue;
      final phrase = tokens.sublist(at, at + length).join(' ');
      if (vocabulary.aliasIndex[phrase] case final id?) {
        return (id: id, at: at, length: length, alias: phrase != id.id);
      }
    }
    final category = vocabulary.categoryOf(tokens[at]);
    if (category != null) {
      return (
        id: EffectId(category),
        at: at,
        length: 1,
        alias: category != tokens[at],
      );
    }
  }
  return null;
}
