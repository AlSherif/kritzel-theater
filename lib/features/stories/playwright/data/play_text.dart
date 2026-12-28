// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import '../domain/play.dart';

// The play as the playwright writes it (ADR-0038; grown from the story-quality rig's
// `pipeline/play_text.dart`): plain text, a title, lines with their speakers, stage business
// in square brackets, `---` between scenes. Read leniently: nothing a model wrote is dropped.

/// The line that separates the plan (or an edit's findings) from the play in one answer.
const playMarker = '=== PLAY ===';

final _speech = RegExp(r'^([^:\[\]]{1,40}):\s*(\S.*)$');
final _heading = RegExp(
    r'^[#*\s]*(?:scene|szene|act|akt|place|ort|setting|schauplatz|cast|figuren|characters)\b[^:]{0,20}(?::|$)',
    caseSensitive: false);
final _name = RegExp(r'^([^:\[\]]{1,40}):$');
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
/// the model's). A speaker named as the narrator (`Narrator`, `Erzähler`) is the narrator.
///
/// A line without a speaker and without brackets is read by where it stands (the live check of
/// plan writer-pipeline: half of a rhyme's lines and all of one play's speeches stood so):
/// - right below a spoken line, it is that speaker's next line (a verse runs on);
/// - below a speaker alone on its line (`Name:`), it is that speaker's line, and so are the
///   lines right below it; stage business between the name and its line stays where it is
///   and the name still waits for the line;
/// - anywhere else (after an empty line, stage business or a scene break) it is kept as stage
///   business, as is a speaker's name that no line follows.
///
/// [ranOn] collects the lines of the first kind: a guess (it could be stage business without
/// its brackets), so the playwright asks for the play once more with every line marked.
Play? readPlay(String text, {List<String>? ranOn}) {
  String? title;
  final scenes = <List<PlayItem>>[[]];
  var spoken = 0;
  // Who speaks the next line without a speaker of its own; [named] until a name alone on its
  // line got its first line.
  ({String? speaker})? open;
  String? named;
  String? speakerOf(String name) =>
      narratorNames.contains(name.toLowerCase()) ? null : name;
  void close() {
    // A name alone that no line followed: kept, as written.
    if (named case final name?) scenes.last.add(StageBusiness('$name:'));
    named = null;
    open = null;
  }

  for (var line in const LineSplitter().convert(text)) {
    line = line.trim().replaceAll(_emphasis, '').trim();
    if (line.startsWith('```')) continue;
    if (line.isEmpty) {
      // An empty line ends a speech that runs on; a name alone still waits for its line.
      if (named == null) open = null;
      continue;
    }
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
      close();
      // A break before the first line or twice in a row starts no empty scene.
      if (scenes.last.any((item) => item is PlayLine)) scenes.add([]);
    } else if (line.startsWith('[')) {
      // What a figure does between its name alone on a line and its speech: the name still
      // waits for its line (the names check of plan new-cards: a playwright that says who a
      // figure is at its first speech writes the name, the business, then the words).
      if (named == null) close();
      final business = line.replaceAll(RegExp(r'^\[|\]$'), '').trim();
      if (business.isNotEmpty) scenes.last.add(StageBusiness(business));
    } else if (_heading.hasMatch(line)) {
      // A heading without brackets ("Scene 2: At the pond") is stage business, never spoken.
      close();
      final business = line
          .replaceAll(_emphasis, '')
          .replaceAll(RegExp(r'^#+\s*'), '')
          .trim();
      if (business.isNotEmpty) scenes.last.add(StageBusiness(business));
    } else if (_speech.firstMatch(line) case final match?) {
      close();
      final name = match[1]!.trim().replaceAll(_emphasis, '').trim();
      final said = match[2]!.trim().replaceAll(RegExp(r'^\*{1,2}'), '').trim();
      scenes.last.add(PlayLine(speakerOf(name), said));
      spoken++;
      open = (speaker: speakerOf(name));
    } else if (_name.firstMatch(line) case final match?) {
      close();
      named = match[1]!.trim().replaceAll(_emphasis, '').trim();
      open = (speaker: speakerOf(named!));
    } else if (open case (:final speaker)) {
      if (named == null) ranOn?.add(line);
      scenes.last.add(PlayLine(speaker, line));
      spoken++;
      named = null;
    } else {
      scenes.last.add(StageBusiness(line));
    }
  }
  close();
  if (title == null || title.isEmpty || spoken == 0) return null;
  // Business after the last scene break without a line joins the scene before it.
  if (scenes.length > 1 && !scenes.last.any((item) => item is PlayLine)) {
    final tail = scenes.removeLast();
    scenes.last.addAll(tail);
  }
  return Play(title, scenes);
}

/// What the playwright is told about [ranOn] lines ([readPlay]); null without any.
String? ranOnProblem(List<String> ranOn) => ranOn.isEmpty
    ? null
    : '${ranOn.length == 1 ? 'a line has' : '${ranOn.length} lines have'} '
        'neither a speaker nor square brackets (the first: "${ranOn.first}"): '
        'begin every spoken line with its speaker and a colon, each line of a '
        'verse too, and put stage business in square brackets';
