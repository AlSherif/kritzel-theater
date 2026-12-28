// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

// The names check's counts (plan new-cards, the birthday drawing): what a written story did
// with its figures' names and with the plot the picture offers, counted from the play's text
// and the stored cast. No judging: every count can be checked by reading the play.

/// The words of the plot the made-up drawing `birthday-table` offers by itself, by mark: a
/// play that has four or five of them tells the story anyone would write from the picture.
const birthdayPlotMarks = <String, List<String>>{
  'dog': ['dog', 'hund'],
  'cake': ['cake', 'torte', 'kuchen'],
  'candles': ['candle', 'kerze'],
  'underTheTable': ['under the table', 'unter dem tisch', 'unter den tisch'],
  'blowingOut': ['blow', 'blew', 'pust', 'ausblas', 'bläst'],
};

/// One role of a stored story: its name and the listed name of the figure that plays it.
typedef CastName = ({String name, String listed});

/// What a story did with its figures' names.
final class NameCounts {
  NameCounts({
    required this.roles,
    required this.kept,
    required this.given,
    required this.said,
    required this.wrongFigure,
    required this.unsaid,
    required this.listedInSpeech,
    required this.labelsNotCast,
    required this.plotMarks,
    required this.speakers,
    required this.topSpeaker,
    this.namesAlone = 0,
  });

  /// Names that stand alone in stage business (`[Mila:]`): a speech the play reader could not
  /// give its speaker, so its words were kept as stage business and are not spoken.
  final int namesAlone;

  /// The roles played by a figure (the narrator is none).
  final int roles;

  /// Roles whose name is the listed one, unchanged.
  final int kept;

  /// Roles with a given name: one word with a capital, no article, not the listed name.
  final int given;

  /// Roles with another name than the listed one whose stage business says who it is, with
  /// the listed name of the figure that plays it.
  final int said;

  /// Roles with another name whose stage business names another figure than the one cast.
  final int wrongFigure;

  /// Roles with another name that no stage business explains.
  final int unsaid;

  /// How many listed names stand in the spoken lines (a description read aloud).
  final int listedInSpeech;

  /// Speakers of the play that are no role's name (the stager cast them under another).
  final int labelsNotCast;

  /// The marks of [birthdayPlotMarks] the play has.
  final List<String> plotMarks;
  final int speakers;

  /// The speaker with the most lines (not the narrator), or empty.
  final String topSpeaker;

  int get renamed => roles - kept;

  Map<String, Object?> toJson() => {
        'roles': roles,
        'kept': kept,
        'renamed': renamed,
        'given': given,
        'said': said,
        'wrongFigure': wrongFigure,
        'unsaid': unsaid,
        'listedInSpeech': listedInSpeech,
        'labelsNotCast': labelsNotCast,
        'plotMarks': plotMarks,
        'speakers': speakers,
        'topSpeaker': topSpeaker,
        'namesAlone': namesAlone,
      };
}

final _spoken = RegExp(r'^([^\[\]:]{1,60}):\s*(.+)$');
final _article = RegExp(
    r'^(the|a|an|der|die|das|ein|eine)\s|\s(in|of|von|mit|with)\s',
    caseSensitive: false);

bool _isGiven(String name) =>
    !name.contains(' ') &&
    !_article.hasMatch(name) &&
    name.isNotEmpty &&
    name[0] == name[0].toUpperCase() &&
    name[0] != name[0].toLowerCase();

/// The counts of a story whose play is [play] (its lines as written), whose roles are [cast]
/// and whose drawing lists the figures as [listed] (every listed name, the silent ones too).
NameCounts countNames({
  required List<String> play,
  required List<CastName> cast,
  required Iterable<String> listed,
  String narrator = 'Narrator',
}) {
  final business = <String>[], speech = <String>[];
  final lines = <String, int>{};
  for (final raw in play) {
    final line = raw.trim();
    if (line.startsWith('[')) {
      business.add(line);
    } else if (_spoken.firstMatch(line) case final m?
        when m[1]!.trim().toUpperCase() != 'TITLE') {
      speech.add(m[2]!);
      final who = m[1]!.trim();
      if (who.toLowerCase() != narrator.toLowerCase()) {
        lines.update(who, (n) => n + 1, ifAbsent: () => 1);
      }
    }
  }
  final names = {for (final name in listed) name.toLowerCase()};
  var kept = 0, given = 0, said = 0, wrong = 0, unsaid = 0;
  for (final role in cast) {
    final name = role.name.trim();
    if (name.toLowerCase() == role.listed.toLowerCase()) {
      kept++;
      continue;
    }
    if (_isGiven(name) && !names.contains(name.toLowerCase())) given++;
    // The stage business that says who the role is: its name with a listed name in quotes.
    final quoted = <String>{
      for (final b in business)
        if (b.toLowerCase().contains(name.toLowerCase()))
          for (final m in RegExp('["„“]([^"“”]+)["“”]').allMatches(b))
            if (names.contains(m[1]!.trim().toLowerCase()))
              m[1]!.trim().toLowerCase(),
    };
    if (quoted.contains(role.listed.toLowerCase())) {
      said++;
    } else if (quoted.isNotEmpty) {
      wrong++;
    } else {
      unsaid++;
    }
  }
  final spoken = speech.join('\n').toLowerCase();
  final all = play.join('\n').toLowerCase();
  final roleNames = {for (final role in cast) role.name.trim().toLowerCase()};
  final top = lines.entries.fold<MapEntry<String, int>?>(
      null, (best, e) => best == null || e.value > best.value ? e : best);
  return NameCounts(
    roles: cast.length,
    kept: kept,
    given: given,
    said: said,
    wrongFigure: wrong,
    unsaid: unsaid,
    listedInSpeech:
        names.where((n) => n.contains(' ') && spoken.contains(n)).length,
    labelsNotCast: lines.keys
        .where((who) => !roleNames.contains(who.toLowerCase()))
        .length,
    plotMarks: [
      for (final MapEntry(key: mark, value: words) in birthdayPlotMarks.entries)
        if (words.any(all.contains)) mark,
    ],
    speakers: lines.length,
    topSpeaker: top?.key ?? '',
    namesAlone: business
        .where((b) => RegExp(r'^\[[^\[\]]{1,40}:\]$').hasMatch(b))
        .length,
  );
}

/// The sums of [counts] for a table: how many stories, and each count over them.
Map<String, Object?> sumNames(Iterable<NameCounts> counts) {
  final list = counts.toList();
  int sum(int Function(NameCounts) of) => list.fold(0, (n, c) => n + of(c));
  final marks = <String, int>{};
  for (final c in list) {
    for (final mark in c.plotMarks) {
      marks.update(mark, (n) => n + 1, ifAbsent: () => 1);
    }
  }
  return {
    'stories': list.length,
    'roles': sum((c) => c.roles),
    'kept': sum((c) => c.kept),
    'renamed': sum((c) => c.renamed),
    'given': sum((c) => c.given),
    'said': sum((c) => c.said),
    'wrongFigure': sum((c) => c.wrongFigure),
    'unsaid': sum((c) => c.unsaid),
    'storiesWithListedInSpeech': list.where((c) => c.listedInSpeech > 0).length,
    'labelsNotCast': sum((c) => c.labelsNotCast),
    'storiesWithLostSpeeches': list.where((c) => c.namesAlone > 0).length,
    'lostSpeeches': sum((c) => c.namesAlone),
    'storiesWithFourPlotMarks':
        list.where((c) => c.plotMarks.length >= 4).length,
    'plotMarks': marks,
    'topSpeakers': () {
      final tops = <String, int>{};
      for (final c in list) {
        if (c.topSpeaker.isNotEmpty) {
          tops.update(c.topSpeaker, (n) => n + 1, ifAbsent: () => 1);
        }
      }
      return tops;
    }(),
  };
}

/// [json] with two spaces, for the files below build/.
String pretty(Object? json) => const JsonEncoder.withIndent('  ').convert(json);
