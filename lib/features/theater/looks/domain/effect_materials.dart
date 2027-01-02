// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories_model.dart'
    show EffectId;

import 'look_definition.dart';

// The effect materials and their forms (plan effect-forms; ADR-0030, amendment "Materials and
// forms"): `effects.json` lists the twelve materials (fire, hearts, water …) and the five forms
// (it stays, comes once, bursts, hits, trails) with their words, and [crossMaterials] makes one
// ordinary effect definition per pair, `<form>:<material>`. A pair whose effect has its own
// definition already (`"is"` at the material's cell, or the pair's own id) keeps it and only
// gains the pair's words. Pure Dart.

/// One form as `effects.json` declares it: the id ([id], the first segment of its effects), the
/// material the bare form plays ([defaultMaterial]), the patterns its effects' labels, hints and
/// phrases are made from, and what its effects share (`on`, `lasting`, `seconds`).
final class EffectFormDefinition {
  const EffectFormDefinition._(this.id, this.defaultMaterial, this.json);

  final String id;
  final String defaultMaterial;
  final Map<String, Object?> json;

  /// What the form does, in a few words (the writer's list of forms).
  String get writerHint => json['writerHint']! as String;

  /// The form [raw] declares; null when it is broken.
  static EffectFormDefinition? from(Object? raw) {
    if (raw is! Map<String, Object?>) return null;
    final id = raw['id'], defaultMaterial = raw['default'];
    if (!_word(id) || !_word(defaultMaterial)) return null;
    if (!_labelled(raw)) return null;
    if (raw['lasting'] is! bool) return null;
    return EffectFormDefinition._(
        id! as String, defaultMaterial! as String, raw);
  }
}

/// One material as `effects.json` declares it: its [id], its words per language, the settings
/// its effects take and what is special to a pair ([cell]).
final class EffectMaterialDefinition {
  const EffectMaterialDefinition._(this.id, this.json);

  final String id;
  final Map<String, Object?> json;

  /// What it is good for, in a few words (the writer's list of materials).
  String get writerHint => json['writerHint']! as String;

  /// The words of [language]: `one` (also a compound's first half), `many` and `of` (after a
  /// preposition; default `many`).
  Map<String, String> words(String language) {
    final all = _map(_map(json['words'])[language]);
    final many = all['many'] as String? ?? id;
    return {
      'one': all['one'] as String? ?? many,
      'many': many,
      'of': all['of'] as String? ?? many,
    };
  }

  /// What the pair with [form] has of its own: `is` (the id that plays it already), `aliases`,
  /// `labels`, `writerHint`.
  Map<String, Object?> cell(String form) => _map(_map(json['cells'])[form]);

  /// The material [raw] declares; null when it is broken.
  static EffectMaterialDefinition? from(Object? raw) {
    if (raw is! Map<String, Object?>) return null;
    if (!_word(raw['id']) || !_labelled(raw)) return null;
    return EffectMaterialDefinition._(raw['id']! as String, raw);
  }
}

bool _word(Object? id) =>
    id is String && !id.contains(':') && EffectId(id).wellFormed;

bool _labelled(Map<String, Object?> raw) {
  final labels = raw['labels'];
  return labels is Map &&
      labels['de'] is String &&
      labels['en'] is String &&
      raw['writerHint'] is String;
}

/// The key under which [crossMaterials] gives a written definition the words of its pair: the
/// stage knows them, the writer's vocabulary doesn't (its words mean what they meant).
const String pairAliasesKey = 'pairAliases';

/// The effect definitions [written] with every pair of [materials] and [forms] in them: a pair
/// without a definition gets one (`<form>:<material>`, not offered to the writer), and every
/// pair's words (`hearts:trail`, "trail of hearts", „Spur aus Herzen") name it, unless a
/// definition has that word already. A form without its own bare definition gets that, too: it
/// plays the form's default material. What doesn't fit goes to [notes].
Map<String, LookDefinition> crossMaterials(
    List<EffectFormDefinition> forms,
    List<EffectMaterialDefinition> materials,
    Map<String, LookDefinition> written,
    {List<String>? notes}) {
  final out = {...written};
  // Every word a written definition has stays that definition's; a pair's own words come before
  // the ones its form's patterns make.
  final taken = <String>{
    for (final d in written.values) ...[
      d.id,
      for (final words in _map(d.json['aliases']).values) ..._list(words),
    ],
  };
  final own = <(String, String, String), List<String>>{};
  for (final material in materials) {
    for (final form in forms) {
      final cell = _map(material.cell(form.id)['aliases']);
      for (final language in _languages) {
        own[(form.id, material.id, language)] = [
          for (final word in _list(cell[language]))
            if (taken.add(word))
              word
            else if (language == _languages.first ||
                !_list(cell[_languages.first]).contains(word))
              ...?_noted(notes,
                  'material ${material.id}: "$word" names another effect'),
        ];
      }
    }
  }
  for (final form in forms) {
    if (!out.containsKey(form.id)) {
      final material =
          materials.where((m) => m.id == form.defaultMaterial).firstOrNull;
      if (material == null) {
        notes?.add('form ${form.id}: no material ${form.defaultMaterial}');
      } else {
        out[form.id] = _definition(form.id, form, material, out,
            labels: _map(form.json['labels']), aliases: const {});
      }
    }
    for (final material in materials) {
      final pair = '${form.id}:${material.id}';
      final id = material.cell(form.id)['is'] as String? ?? pair;
      final known = out[id];
      final words = {
        for (final language in _languages)
          language: [
            ...?own[(form.id, material.id, language)],
            if (id != pair && taken.add(pair)) pair,
            for (final word in _phrases(form, material, language,
                few: known == null && material.json['few'] != false))
              if (word != pair && taken.add(word)) word,
          ],
      };
      if (known != null) {
        out[id] = known.withJson({...known.json, pairAliasesKey: words});
      } else if (id != pair) {
        notes?.add('material ${material.id}: $pair is $id, which is not '
            'defined');
      } else {
        out[id] = _definition(id, form, material, out, aliases: words);
      }
    }
  }
  return out;
}

const _languages = ['en', 'de'];

List<String>? _noted(List<String>? notes, String note) {
  notes?.add(note);
  return null;
}

/// The phrases of the pair in [language]: both orders of its words as an id, and the form's
/// patterns filled.
List<String> _phrases(EffectFormDefinition form,
    EffectMaterialDefinition material, String language,
    {required bool few}) {
  final words = material.words(language);
  return {
    for (final word in {material.id, ...words.values}) ...[
      '${form.id}:$word',
      '$word:${form.id}',
    ],
    for (final pattern in _list(_map(form.json['phrases'])[language]))
      _fill(pattern, words),
    if (few)
      for (final pattern in _list(_map(form.json['few'])[language]))
        _fill(pattern, words),
  }.toList();
}

String _fill(String pattern, Map<String, String> words) =>
    pattern.replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) {
      final name = m[1]!;
      final word = words[name.toLowerCase()] ?? '';
      return name[0] == name[0].toUpperCase() && word.isNotEmpty
          ? '${word[0].toUpperCase()}${word.substring(1)}'
          : word;
    });

LookDefinition _definition(String id, EffectFormDefinition form,
    EffectMaterialDefinition material, Map<String, LookDefinition> known,
    {Map<String, Object?>? labels,
    required Map<String, List<String>> aliases}) {
  final cell = material.cell(form.id);
  final own = _map(cell['labels']);
  String label(String language) =>
      (labels ?? own)[language] as String? ??
      _fill(_map(form.json['pattern'])[language] as String? ?? '{Many}',
          material.words(language));
  final j = <String, Object?>{
    'id': id,
    'axis': DefinitionAxis.effect.name,
    'labels': {'de': label('de'), 'en': label('en')},
    'writerHint': labels == null && cell['writerHint'] is String
        ? cell['writerHint']
        : '${_map(material.json['labels'])['en']}: ${form.writerHint}.',
    'offered': false,
    'aliases': aliases,
    // A setting is declared once, at the definition the material names.
    'settings': {
      for (final MapEntry(:key, :value)
          in _map(material.json['settings']).entries)
        if (_map(known[value]?.json['settings'])[key] case final spec?)
          key: spec,
    },
    if (form.json['on'] == 'figure') 'on': 'figure',
    'plays': [
      {'renderer': 'material', 'material': material.id, 'form': form.id},
    ],
    'lasting': form.json['lasting'],
    if (form.json['seconds'] case final num s) 'seconds': s,
  };
  return LookDefinition(
    id: id,
    axis: DefinitionAxis.effect,
    labels: {'de': label('de'), 'en': label('en')},
    writerHint: j['writerHint']! as String,
    json: j,
  );
}

Map<String, Object?> _map(Object? raw) =>
    raw is Map<String, Object?> ? raw : const {};

List<String> _list(Object? raw) => [
      for (final w in raw is List ? raw : const [])
        if (w is String) w,
    ];
