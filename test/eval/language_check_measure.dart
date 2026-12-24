// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:kritzel_theater/features/ai_access/safety/data/asset_word_lists.dart';
import 'package:kritzel_theater/features/ai_access/safety/safety.dart';

// The language check's offline measurement (plan language-check, T5; 0 USD, no request): the
// word check with the bundled lists over every text of the stored AI answers and stories, for
// young children and for teens. Answers made from the owner's real drawings live only in the
// local, git-ignored folders (`samples/eval-records/`, the eval data checkout); the report
// written to `build/language_check/` names, for each hit, only the flagged word, its list and
// the corpus place (corpus, file number, JSON path); the text around it goes to a separate local
// file for judging (`context.txt`), never committed (CLAUDE.md, "No real drawings").

/// The bundled lists, read from the files (as the app reads them from its assets).
WordLists bundledWordLists() {
  String read(String name) =>
      File('${AssetWordLists.folder}/$name').readAsStringSync();
  return WordLists(lists: [
    for (final language in AssetWordLists.languages)
      parseWordList(language, read('$language.txt')),
  ], allow: parseAllowList(read('allow.txt')));
}

/// One text of a corpus: its file's number in the corpus (sorted by path), its JSON path and
/// the text.
typedef CorpusText = ({int file, String path, String text});

/// Keys whose values are never prose (ids, models, references, enums of the formats).
const _skipKeys = {
  'id',
  'model',
  'figure',
  'place',
  'role',
  'voice',
  'looks',
  'action',
  'side',
  'transition',
  'look',
  'mood',
  'kind',
  'who',
  'screen',
  'drawing',
  'ref',
  'sha256',
  'url',
  'path',
  'file',
  'image',
  'mime',
  'provider',
  'slot',
  'language',
  'formatVersion',
  'createdAt',
  'updatedAt',
  'at',
};

/// Every prose text in the JSON files (`.json`, `.jsonl`) under [dir], files sorted by path.
List<CorpusText> corpusTexts(String dir) {
  final files = Directory(dir)
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.json') || f.path.endsWith('.jsonl'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  final out = <CorpusText>[];
  for (final (i, file) in files.indexed) {
    void walk(Object? value, String path) {
      switch (value) {
        case String text:
          // Base64 and other long tokens without spaces are no prose.
          if (text.length > 120 && !text.contains(' ')) return;
          if (text.trim().isEmpty) return;
          out.add((file: i, path: path, text: text));
        case List<Object?> list:
          for (final (j, item) in list.indexed) {
            walk(item, '$path[$j]');
          }
        case Map<String, Object?> map:
          for (final MapEntry(:key, :value) in map.entries) {
            if (_skipKeys.contains(key)) continue;
            walk(value, path.isEmpty ? key : '$path.$key');
          }
        default:
          break;
      }
    }

    final content = file.readAsStringSync();
    final lines = file.path.endsWith('.jsonl')
        ? content.split('\n').where((l) => l.trim().isNotEmpty)
        : [content];
    for (final (j, line) in lines.indexed) {
      try {
        walk(jsonDecode(line), file.path.endsWith('.jsonl') ? 'line$j' : '');
      } on FormatException {
        // Not JSON (a partial record): skipped and counted as no text.
      }
    }
  }
  return out;
}

/// One hit: the corpus place, the audience it blocks for, the word, its list and level.
typedef MeasuredHit = ({
  String corpus,
  int file,
  String path,
  String audience,
  String word,
  String list,
  String level,
});

/// What the measurement found in one corpus: how many texts and characters, and the hits.
typedef CorpusMeasure = ({
  String corpus,
  int files,
  int texts,
  int characters,
  List<MeasuredHit> hits,
});

/// Measures [texts] of [corpus] with [check] for young children and for teens.
CorpusMeasure measureCorpus(
    String corpus, List<CorpusText> texts, WordCheck check) {
  final hits = <MeasuredHit>[];
  for (final t in texts) {
    for (final audience in const [AiAudience.child, AiAudience.teen]) {
      for (final hit in check.check(t.text, audience)) {
        hits.add((
          corpus: corpus,
          file: t.file,
          path: t.path,
          audience: audience.id,
          word: hit.word,
          list: hit.language,
          level: hit.level.name,
        ));
      }
    }
  }
  return (
    corpus: corpus,
    files: {for (final t in texts) t.file}.length,
    texts: texts.length,
    characters: texts.fold(0, (n, t) => n + t.text.length),
    hits: hits,
  );
}

/// The report's JSON: per corpus its counts and its hits (word, list, level, place); no text.
Map<String, Object?> measureReport(List<CorpusMeasure> measures) => {
      'corpora': [
        for (final m in measures)
          {
            'corpus': m.corpus,
            'files': m.files,
            'texts': m.texts,
            'characters': m.characters,
            'hitsChild': m.hits.where((h) => h.audience == 'child').length,
            'hitsTeen': m.hits.where((h) => h.audience == 'teen').length,
            'hits': [
              for (final h in m.hits)
                {
                  'audience': h.audience,
                  'word': h.word,
                  'list': h.list,
                  'level': h.level,
                  'place': '${h.corpus}:${h.file}:${h.path}',
                },
            ],
          },
      ],
    };
