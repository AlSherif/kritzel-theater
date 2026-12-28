// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import '../domain/play.dart';

// The play as the playwright writes it (ADR-0038; grown from the story-quality rig's
// `pipeline/play_text.dart`): plain text, a title, lines with their speakers, stage business
// in square brackets, `---` between scenes. Read leniently: nothing a model wrote is dropped.

/// The line that separates the plan (or an edit's findings) from the play in one answer.
const playMarker = '=== PLAY ===';

final _speech = RegExp(r'^([^:\[\]]{1,40}):\s*(\S.*)$');
final _title =
    RegExp(r'^[#*\s]*(?:TITLE|TITEL):\s*(.+)$', caseSensitive: false);
final _titles =
    RegExp(r'^[#*\s]*(?:TITLE|TITEL):', multiLine: true, caseSensitive: false);
final _break = RegExp(r'^[-–—]{3,}$');
final _emphasis = RegExp(r'^\*{1,2}|\*{1,2}$');

/// What follows [playMarker] in [answer] (the whole answer without one), and what stands
/// before it (the plan, the findings). An answer without the marker is split at its last
/// title line when it has more than one: a plan ends on its own title label, and the play's
/// title line comes after it.
({String before, String play}) splitAtMarker(String answer) {
  var at = answer.lastIndexOf(playMarker);
  var skip = playMarker.length;
  if (at < 0) {
    final titles = _titles.allMatches(answer).toList();
    if (titles.length > 1) {
      at = titles.last.start;
      skip = 0;
    }
  }
  if (at < 0) return (before: '', play: answer.trim());
  return (
    before: answer.substring(0, at).trim(),
    play: answer.substring(at + skip).trim(),
  );
}

/// Reads a play from [text]: null when it has no title line or no spoken line. Markdown fences,
/// emphasis marks and empty lines are dropped; a line before the title is left out (a note of
/// the model's); a line that is neither a speech, stage business nor a scene break is kept as
/// stage business. A speaker named as the narrator (`Narrator`, `Erzähler`) is the narrator.
Play? readPlay(String text) {
  String? title;
  final scenes = <List<PlayItem>>[[]];
  var spoken = 0;
  for (var line in const LineSplitter().convert(text)) {
    line = line.trim().replaceAll(_emphasis, '').trim();
    if (line.isEmpty || line.startsWith('```')) continue;
    if (title == null) {
      final match = _title.firstMatch(line);
      if (match == null) continue;
      title = match[1]!
          .trim()
          .replaceAll(_emphasis, '')
          .replaceAll(RegExp(r'^["„“»]|["“”«]$'), '')
          .trim();
      continue;
    }
    if (_break.hasMatch(line)) {
      // A break before the first line or twice in a row starts no empty scene.
      if (scenes.last.any((item) => item is PlayLine)) scenes.add([]);
    } else if (line.startsWith('[')) {
      final business = line.replaceAll(RegExp(r'^\[|\]$'), '').trim();
      if (business.isNotEmpty) scenes.last.add(StageBusiness(business));
    } else if (_speech.firstMatch(line) case final match?) {
      final name = match[1]!.trim().replaceAll(_emphasis, '').trim();
      final said = match[2]!.trim().replaceAll(RegExp(r'^\*{1,2}'), '').trim();
      scenes.last.add(PlayLine(
          narratorNames.contains(name.toLowerCase()) ? null : name, said));
      spoken++;
    } else {
      scenes.last.add(StageBusiness(line));
    }
  }
  if (title == null || title.isEmpty || spoken == 0) return null;
  // Business after the last scene break without a line joins the scene before it.
  if (scenes.length > 1 && !scenes.last.any((item) => item is PlayLine)) {
    final tail = scenes.removeLast();
    scenes.last.addAll(tail);
  }
  return Play(title, scenes);
}
