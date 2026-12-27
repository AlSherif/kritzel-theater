// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import '../references.dart' show comparedWords, longestSharedRun;

// The play as the creative steps of pipelines C and D write it (plan round-1-variants): plain
// text, a title, lines with their speakers, stage business in square brackets, `---` between
// scenes. Read here, compared with what the stager made of it (the changed-lines check) and
// with the exemplar it was shown (the leak check, Decision 8).

/// The line that separates the plan (or the edit's findings) from the play in one answer.
const playMarker = '=== PLAY ===';

/// One spoken line of a play.
typedef PlayLine = ({String speaker, String text});

/// A play read from a creative step's answer.
final class Play {
  Play(this.title, this.lines, this.business, this.scenes, this.text);

  final String title;
  final List<PlayLine> lines;

  /// The stage business lines (without their brackets).
  final List<String> business;
  final int scenes;

  /// The play as it is handed to the next step: from its title on, fences and notes dropped.
  final String text;

  int get words =>
      lines.fold(0, (sum, line) => sum + comparedWords(line.text).length);
}

final _speech = RegExp(r'^([^:\[\]]{1,40}):\s*(\S.*)$');

/// What follows [playMarker] in [answer] (the whole answer without one); with [before], what
/// stands before it (the plan, the findings). With [lastTitle], an answer without the marker
/// is split at its last `TITLE:` line: a plan ends on its own title label, and the play's
/// title line comes after it.
({String before, String play}) splitAtMarker(String answer,
    {bool lastTitle = false}) {
  var at = answer.lastIndexOf(playMarker);
  var skip = playMarker.length;
  if (at < 0 && lastTitle) {
    final titles =
        RegExp(r'^[#*\s]*TITLE:', multiLine: true, caseSensitive: false)
            .allMatches(answer);
    if (titles.length > 1) {
      at = titles.last.start;
      skip = 0;
    }
  }
  if (at < 0) return (before: '', play: answer.trim());
  return (
    before: answer.substring(0, at).trim(),
    play: answer.substring(at + skip).trim()
  );
}

/// Reads a play from [text]: null when it has no title line or no spoken line. Markdown
/// fences, emphasis marks and empty lines are dropped; a line that is neither a speech, stage
/// business nor a scene break is kept as stage business (nothing a model wrote is dropped).
Play? readPlay(String text) {
  String? title;
  final lines = <PlayLine>[];
  final business = <String>[];
  final kept = <String>[];
  var scenes = 1;
  for (var line in const LineSplitter().convert(text)) {
    line = line.trim().replaceAll(RegExp(r'^\*\*|\*\*$'), '').trim();
    if (line.isEmpty || line.startsWith('```')) continue;
    if (title == null) {
      final match = RegExp(r'^#*\s*TITLE:\s*(.+)$', caseSensitive: false)
          .firstMatch(line);
      if (match == null) continue;
      title = match[1]!.trim().replaceAll(RegExp(r'^"|"$'), '');
      kept.add('TITLE: $title');
      continue;
    }
    if (RegExp(r'^-{3,}$').hasMatch(line)) {
      if (lines.isNotEmpty) scenes++;
      kept.add('---');
    } else if (line.startsWith('[')) {
      business.add(line.replaceAll(RegExp(r'^\[|\]$'), '').trim());
      kept.add(line);
    } else if (_speech.firstMatch(line) case final match?) {
      final said = match[2]!.trim();
      lines.add((speaker: match[1]!.trim(), text: said));
      kept.add('${match[1]!.trim()}: $said');
    } else {
      business.add(line);
      kept.add('[$line]');
    }
  }
  if (title == null || lines.isEmpty) return null;
  return Play(title, lines, business, scenes, kept.join('\n'));
}

String _folded(String text) => comparedWords(text).join(' ');

/// What the stager did to a play's spoken lines.
typedef StagedLines = ({
  int play,
  int staged,
  int changed,
  int dropped,
  int added
});

/// Compares the [play]'s spoken lines with the [staged] story's (their words, lower-cased,
/// without punctuation; the speakers are not compared, the stager names them its own way): a
/// play line that is not said word for word is `dropped` when the staged story has fewer lines
/// than the play has left, else `changed`; a staged line no play line has is `added` beyond
/// the changed ones.
StagedLines stagedLines(List<String> play, List<String> staged) {
  final left = <String, int>{};
  for (final line in staged) {
    left.update(_folded(line), (n) => n + 1, ifAbsent: () => 1);
  }
  var missing = 0;
  for (final line in play) {
    final key = _folded(line);
    if ((left[key] ?? 0) > 0) {
      left[key] = left[key]! - 1;
    } else {
      missing++;
    }
  }
  final extra = left.values.fold(0, (a, b) => a + b);
  final changed = missing < extra ? missing : extra;
  return (
    play: play.length,
    staged: staged.length,
    changed: changed,
    dropped: missing - changed,
    added: extra - changed,
  );
}

/// The longest run of words a written text may share with the exemplar it was shown
/// (Decision 8: five words in a row are a leak).
const leakRun = 5;

/// What of an exemplar came through into a story: the longest shared run of words, and the
/// exemplar's names the story uses.
typedef ExemplarLeak = ({int run, List<String> names});

/// The leak of [exemplar] into [story]; [names] are the exemplar's names (its list's, without
/// the ones the story's own request holds).
ExemplarLeak exemplarLeak(String exemplar, String story,
    {Set<String> names = const {}}) {
  final words = comparedWords(story).toSet();
  return (
    run: longestSharedRun(exemplar, story),
    names: [
      for (final name in names)
        if (words.contains(name.toLowerCase())) name,
    ]..sort(),
  );
}

/// Whether [leak] breaks Decision 8.
bool leaks(ExemplarLeak leak) => leak.run >= leakRun || leak.names.isNotEmpty;
