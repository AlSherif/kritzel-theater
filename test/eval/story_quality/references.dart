// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'story_text.dart';

// The story-quality harness (plan quality-harness, T3; Decisions 5, 6 and 8): the references a
// judge must rank above today's stories, and the dull controls it must rank below them.
//
// - `references/public_domain/<id>.txt`: a text free in the EU, word for word as in the edition
//   `references/sources.json` names (cuts marked `[…]`). The file stays verbatim; the neutral
//   names of Decision 8 are swapped in here, when the text is loaded for a judge.
// - `references/open_licence/<id>.txt`: a recent text under CC0, CC BY or CC BY-SA, with its
//   licence and attribution in `sources.json` (plan new-cards, Decision 13). Test data only.
// - `references/beats/<id>.md`: our own summary of a protected modern work (who wants what, the
//   obstacle, the turn, the last image, five to eight beats), or of an author's devices, or
//   (set 2) of a free text too long for a pair. No sentence of the work. A judge sees it only
//   as a summary.
// - `references/controls/<id>.txt`: a deliberately dull story written by us, in the shape of a
//   played story (a title, then lines with their speakers).

const referencesDir = 'test/eval/story_quality/references';

/// The mark of a cut inside a verbatim text.
const cutMark = '[…]';

/// A cut as a judge reads it (square brackets are stage business in a judge's prompt).
const cutShown = '…';

/// The latest year of death that makes an author's work free in the EU on [day] (plan new-cards,
/// Decision 8, the owner's rule of 2026-12-27: the EU's term alone): 70 full calendar years
/// after the death, so 1955 until 2026-12-31 and 1956 from 2027-01-01. The year a text was
/// first published is a record only.
int latestDeathYear([DateTime? day]) => (day ?? DateTime.now()).year - 71;

/// The open licences a recent text may stand under word for word (Decision 13): CC0, CC BY
/// and CC BY-SA in any version; none with NC or ND.
final openLicence = RegExp(r'^(CC0|CC BY|CC BY-SA)( \d\.\d)?$');

/// The span of a text that may stand in a pair beside a story of ours, in words.
const pairWords = (min: 80, max: 450);

/// One name swapped for a neutral one when a judge reads the text.
typedef NameSwap = ({String from, String to});

/// A verbatim text's record in `sources.json`.
final class ReferenceSource {
  ReferenceSource.fromJson(Map<String, Object?> json)
      : id = json['id']! as String,
        language = json['language']! as String,
        work = json['work']! as String,
        title = json['title']! as String,
        author = json['author']! as String,
        authorDied = json['authorDied'] as int?,
        translator = json['translator'] as String?,
        translatorDied = json['translatorDied'] as int?,
        firstPublished = json['firstPublished']! as int,
        edition = json['edition']! as String,
        takenFrom = json['takenFrom']! as String,
        url = json['url']! as String,
        treatment = json['treatment']! as String,
        note = json['note'] as String? ?? '',
        types = [...json['types']! as List].cast<String>(),
        neutralNames = [
          for (final swap in json['neutralNames'] as List? ?? const [])
            (
              from: (swap as Map)['from']! as String,
              to: swap['to']! as String,
            ),
        ],
        words = json['words']! as int,
        sha256 = json['sha256']! as String,
        set = json['set'] as int? ?? 1,
        pair = json['pair'] as bool? ?? false,
        screenOnly = json['screenOnly'] as String?,
        audience = json['audience'] as String?,
        folder = json['folder'] as String? ?? 'public_domain',
        licence = (json['licence'] as Map?)?['name'] as String?,
        licenceUrl = (json['licence'] as Map?)?['url'] as String?,
        attribution = json['attribution'] as String?,
        neutralTitle = json['neutralTitle'] as String?;

  final String id;
  final String language;

  /// The work the text is, or comes from.
  final String work;

  /// The title a judge reads (for a passage without one of its own, ours).
  final String title;
  final String author;

  /// The year the author died; null only for a text under an open [licence].
  final int? authorDied;
  final String? translator;
  final int? translatorDied;
  final int firstPublished;

  /// The edition the transcription follows.
  final String edition;

  /// Where the transcription was taken from, and its address.
  final String takenFrom;
  final String url;

  /// `whole`, `excerpt` (one passage) or `trimmed` (passages with cuts).
  final String treatment;
  final String note;

  /// The tones and genres the text stands for (the app's ids, and `sarcastic`).
  final List<String> types;
  final List<NameSwap> neutralNames;
  final int words;
  final String sha256;

  /// 1: the first set (plan quality-harness). 2: the newer texts (plan new-cards).
  final int set;

  /// Whether the text may stand in a pair beside a story of ours; if not, [screenOnly] says
  /// why (it is for the screen and the study only).
  final bool pair;
  final String? screenOnly;

  /// The audience the text is nearest to (set 2).
  final String? audience;

  /// `public_domain`, or `open_licence` for a text under an open [licence].
  final String folder;

  /// The open licence's name and link, and the attribution it asks for (Decision 13).
  final String? licence;
  final String? licenceUrl;
  final String? attribution;

  /// The title a judge reads where the text's own would give it away.
  final String? neutralTitle;

  File get file => File('$referencesDir/$folder/$id.txt');

  /// The text word for word, as committed.
  String get verbatim => file.readAsStringSync();

  /// The text as a judge reads it: [neutral] swaps the names, a cut shows as an ellipsis.
  String judged({bool neutral = true}) {
    var text = verbatim.trim().replaceAll(cutMark, cutShown);
    if (neutral) {
      for (final swap in neutralNames) {
        text = text.replaceAll(swap.from, swap.to);
      }
    }
    return text;
  }
}

/// Every record of `sources.json`, in its order.
List<ReferenceSource> referenceSources() {
  final json =
      jsonDecode(File('$referencesDir/sources.json').readAsStringSync())
          as Map<String, Object?>;
  return [
    for (final entry in json['sources']! as List)
      ReferenceSource.fromJson((entry as Map).cast<String, Object?>()),
  ];
}

/// The verbatim texts as judged texts, [neutral] names swapped in (Decision 8 of plan
/// quality-harness); with [set] only that set's, with [pairsOnly] only those that may stand in
/// a pair.
List<JudgedText> publicDomainTexts(
        {bool neutral = true, int? set, bool pairsOnly = false}) =>
    [
      for (final source in referenceSources())
        if ((set == null || source.set == set) && (!pairsOnly || source.pair))
          () {
            final title =
                neutral ? source.neutralTitle ?? source.title : source.title;
            return JudgedText(
              id: source.id,
              group: TextGroup.reference,
              language: source.language,
              title: title,
              text: '$title\n\n${source.judged(neutral: neutral)}\n',
            );
          }(),
    ];

/// Our summary of a modern work, read from `beats/<id>.md`: a `# Title`, a list of `- Key:
/// value` lines (`Work`, `By`, `Language`, `Types`, `Kind`), then the summary.
final class BeatSummary {
  BeatSummary(this.id, this.title, this.fields, this.body);

  factory BeatSummary.read(File file) {
    final lines = const LineSplitter().convert(file.readAsStringSync());
    final id = file.uri.pathSegments.last.replaceFirst(RegExp(r'\.md$'), '');
    if (lines.isEmpty || !lines.first.startsWith('# ')) {
      throw FormatException('$id: a beat summary starts with "# <title>"');
    }
    final fields = <String, String>{};
    var at = 1;
    for (; at < lines.length; at++) {
      final line = lines[at];
      if (line.trim().isEmpty) {
        if (fields.isEmpty) continue;
        break;
      }
      final match = RegExp(r'^- ([A-Za-z]+): (.+)$').firstMatch(line);
      if (match == null) break;
      fields[match[1]!.toLowerCase()] = match[2]!.trim();
    }
    return BeatSummary(id, lines.first.substring(2).trim(), fields,
        lines.skip(at).join('\n').trim());
  }

  final String id;

  /// Our own title, never the work's.
  final String title;
  final Map<String, String> fields;

  /// The summary itself: all a judge sees, under [title].
  final String body;

  String get work => fields['work'] ?? '';
  String get by => fields['by'] ?? '';
  String get language => fields['language'] ?? '';
  List<String> get types => [
        for (final type in (fields['types'] ?? '').split(','))
          if (type.trim().isNotEmpty) type.trim(),
      ];

  /// `plot` (the beats of one work) or `devices` (an author's manner of telling).
  String get kind => fields['kind'] ?? '';

  /// 1 for a summary of the first set, 2 for one of the second (`- Set: 2`).
  int get set => int.tryParse(fields['set'] ?? '') ?? 1;

  /// The id of the verbatim reference text this summarises, where the references hold it
  /// (`- Text: <id>`; a free work).
  String? get textId => fields['text'];
}

List<File> _files(String folder, String extension) {
  final dir = Directory('$referencesDir/$folder');
  if (!dir.existsSync()) return const [];
  return dir
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith(extension))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
}

/// Every beat summary, in file order; with [set] only those of the first set (plan
/// quality-harness: protected modern works) or of the second (plan new-cards: the longer free
/// texts of the references).
List<BeatSummary> beatSummaries({int? set}) => [
      for (final file in _files('beats', '.md'))
        if (BeatSummary.read(file) case final summary
            when set == null || summary.set == set)
          summary,
    ];

/// The beat summaries as judged texts: the second anchor ("a story with these beats"). The
/// work and its author stay out of what a judge reads.
List<JudgedText> beatTexts({int? set}) => [
      for (final summary in beatSummaries(set: set))
        JudgedText(
          id: summary.id,
          group: TextGroup.beats,
          language: summary.language,
          title: summary.title,
          text: '${summary.title}\n\n${summary.body}\n',
        ),
    ];

/// The dull controls as judged texts: the file's first line is the title, the rest the lines.
List<JudgedText> controlTexts() => [
      for (final file in _files('controls', '.txt'))
        () {
          final text = file.readAsStringSync().trim();
          final title = const LineSplitter().convert(text).first.trim();
          final body = text.substring(text.indexOf('\n')).trim();
          final speaker = RegExp(r'^Erzähler:', multiLine: true);
          return JudgedText(
            id: file.uri.pathSegments.last.replaceFirst(RegExp(r'\.txt$'), ''),
            group: TextGroup.control,
            language: speaker.hasMatch(body) ? 'de' : 'en',
            title: title,
            text: '$title\n\n$body\n',
          );
        }(),
    ];

/// The words of [text], lower-cased, without punctuation: what two texts are compared by.
List<String> comparedWords(String text) => [
      for (final match
          in RegExp(r"[\p{L}\p{N}]+(?:['’][\p{L}]+)?", unicode: true)
              .allMatches(text.toLowerCase()))
        match[0]!,
    ];

/// The longest run of words [a] and [b] share, in words.
int longestSharedRun(String a, String b) {
  final x = comparedWords(a);
  final y = comparedWords(b);
  var best = 0;
  var previous = List.filled(y.length + 1, 0);
  for (var i = 1; i <= x.length; i++) {
    final current = List.filled(y.length + 1, 0);
    for (var j = 1; j <= y.length; j++) {
      if (x[i - 1] == y[j - 1]) {
        current[j] = previous[j - 1] + 1;
        if (current[j] > best) best = current[j];
      }
    }
    previous = current;
  }
  return best;
}
