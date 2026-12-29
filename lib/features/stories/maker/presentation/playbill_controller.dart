// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../playwright/playwright.dart'
    show
        CraftCard,
        FactCard,
        ProgressDealt,
        ProgressEdited,
        ProgressPlanned,
        ProgressPlayed,
        ProgressStaged,
        WriteProgress;
import '../../writing/writing.dart' show StoryRequest;

/// What the playbill knows of a story before the writer answers (plan playbill): the family's
/// own material, as the request holds it. The [names] of the figures the family gave the story
/// (every figure may be given lines, so every named one is on the bill), the [tone] and
/// [genre] it was given and the family's [wish] in their words. The idea card is never here:
/// it would give the story away (Decision 3).
final class PlaybillBrief {
  const PlaybillBrief(
      {this.names = const [], this.tone, this.genre, this.wish});

  /// Of [request]: the figures the family picked or that stand on its stage sets (not the
  /// ones the library only offers), by the family's names for them, each once.
  factory PlaybillBrief.of(StoryRequest request) {
    final names = <String>[];
    for (final figure in request.figures) {
      final name = figure.facts?.name?.trim();
      if (figure.optional || name == null || name.isEmpty) continue;
      if (!names.contains(name)) names.add(name);
    }
    final wish = request.brief.prompt?.trim();
    return PlaybillBrief(
        names: names,
        tone: request.tone,
        genre: request.genre,
        wish: wish == null || wish.isEmpty ? null : wish);
  }

  /// Nothing known (yet).
  static const none = PlaybillBrief();

  final List<String> names;
  final CraftCard? tone;
  final CraftCard? genre;
  final String? wish;
}

/// What a text of the playbill is.
enum PlaybillKind {
  /// The story's title, in the heading style.
  title,

  /// The story's first line, with its speaker.
  firstLine,

  /// "You asked for: …".
  wish,

  /// "Did you know? …": a fact the story was dealt.
  fact,

  /// "Now the stage is being set …".
  stage,
}

/// One text of the playbill: it starts to appear at [at] and is complete [writing] later
/// (zero for a text that is simply there). [text] is the story's or the family's own words
/// (null for [PlaybillKind.stage], which is a fixed text, and for a fact, which is [fact] in
/// the screen's language); [speaker] who says the first line (null: the narrator).
final class PlaybillEntry {
  const PlaybillEntry(this.kind,
      {required this.at,
      this.writing = Duration.zero,
      this.text,
      this.speaker,
      this.fact});

  final PlaybillKind kind;
  final Duration at;
  final Duration writing;
  final String? text;
  final String? speaker;
  final FactCard? fact;

  /// When the text is complete.
  Duration get done => at + writing;

  @override
  String toString() => 'PlaybillEntry(${kind.name}, $at + $writing, $text)';
}

/// The timing of the playbill (plan playbill, T1): which text is due when, from the writer's
/// steps and the time each arrived. Pure: the widget gives it the time (its own clock, a test
/// a made-up one), so every state is a function of what happened and when.
///
/// The rules: the title is written out when the story is planned, the first line when the play
/// is written and the title is complete. Whenever the playbill has been quiet for [quiet] and
/// the story still isn't there, one more fitting text follows, each once, in this order: the
/// family's wish, a fact the story was dealt, "Now the stage is being set …" (once the play is
/// written). A writer without steps (the fallback) gets only those. Once the story is staged
/// or the wait is [end]ed, nothing new starts. A change round ([PlaybillController.changing])
/// shows the title the story already has and nothing else.
final class PlaybillController {
  /// For a story being written; [wish] is the family's wish in their words (null: none).
  PlaybillController({String? wish})
      : _wish = _textOrNull(wish),
        _changingTitle = null,
        _changing = false;

  /// The family's wish, once the request is read (it may come a moment after the wait began).
  set wish(String? wish) => _wish = _changing ? null : _textOrNull(wish);

  /// For a change round: [title] is the title the story has (null for a round that only
  /// restages: it shows no text of the story).
  PlaybillController.changing({String? title})
      : _wish = null,
        _changingTitle = _textOrNull(title),
        _changing = true;

  /// How fast a text is written out (Decision 6; the owner's device check may change it).
  static const charactersPerSecond = 12;

  /// How long the playbill is quiet before one more text follows (Decision 6).
  static const quiet = Duration(seconds: 8);

  /// The longest a title takes: the theme writes a heading within its own limit (design
  /// system section 6, a first visit's 5 s).
  static const longestTitle = Duration(seconds: 5);

  /// The most characters of the family's wish that are shown.
  static const wishCharacters = 120;

  String? _wish;
  final String? _changingTitle;
  final bool _changing;

  /// Texts appear whole (reduced motion): nothing takes time to write.
  bool still = false;

  ({String text, Duration at})? _title;
  ({String text, String? speaker, Duration at})? _firstLine;
  ({FactCard fact, Duration at})? _fact;
  Duration? _played;
  Duration? _ended;

  /// The writer's [step] arrived at [at]. A step that comes twice counts the first time; one
  /// after the end counts for nothing.
  void add(WriteProgress step, Duration at) {
    if (_changing || _ended != null) return;
    switch (step) {
      case ProgressDealt(:final cards):
        final fact = cards.facts.firstOrNull;
        if (fact != null) _fact ??= (fact: fact, at: at);
      case ProgressPlanned(:final title):
        final text = _textOrNull(title);
        if (text != null) _title ??= (text: text, at: at);
      case ProgressPlayed(:final firstLine, :final speaker):
        _played ??= at;
        final text = _textOrNull(firstLine);
        if (text != null) {
          _firstLine ??= (text: text, speaker: _textOrNull(speaker), at: at);
        }
      case ProgressEdited():
        _played ??= at;
      case ProgressStaged():
        end(at);
    }
  }

  /// The story is there or the family stopped waiting, at [at]: nothing new starts.
  void end(Duration at) => _ended ??= at;

  /// How long writing [text] out takes; a [heading] at most [longestTitle].
  Duration writingTime(String text, {bool heading = false}) {
    if (still) return Duration.zero;
    final time = Duration(
        milliseconds: (text.runes.length * 1000 / charactersPerSecond).round());
    return heading && time > longestTitle ? longestTitle : time;
  }

  /// The texts that have started by [now], in the order the playbill shows them: the title,
  /// the first line, then the extra texts as they came.
  List<PlaybillEntry> entries(Duration now) {
    if (_changing) {
      return [
        if (_changingTitle case final title?)
          PlaybillEntry(PlaybillKind.title, at: Duration.zero, text: title),
      ];
    }
    final main = <PlaybillEntry>[];
    if (_title case (:final text, :final at)?) {
      main.add(PlaybillEntry(PlaybillKind.title,
          at: at, writing: writingTime(text, heading: true), text: text));
    }
    if (_firstLine case (:final text, :final speaker, :final at)?) {
      // It waits for a title that came before it (never for one that comes late).
      final titleDone =
          main.isEmpty || main.first.at > at ? Duration.zero : main.first.done;
      main.add(PlaybillEntry(PlaybillKind.firstLine,
          at: at > titleDone ? at : titleDone,
          writing: writingTime(text),
          text: text,
          speaker: speaker));
    }
    // Nothing starts after the end, and nothing later than now has started.
    final until = switch (_ended) {
      final ended? when ended < now => ended,
      _ => now,
    };
    final extras = <PlaybillEntry>[];
    var last = Duration.zero;
    for (final (kind, from) in [
      if (_wish != null) (PlaybillKind.wish, Duration.zero),
      if (_fact case (fact: _, :final at)?) (PlaybillKind.fact, at),
      // The stage follows the play: not before what the playbill shows of it is written.
      (
        PlaybillKind.stage,
        main.fold(
            _played, (from, e) => from != null && e.done > from ? e.done : from)
      ),
    ]) {
      // A text waits for what it is about, and the ones behind it wait with it.
      if (from == null) break;
      var due = last + quiet;
      if (due < from) due = from;
      // Never into the title or the first line, nor into the quiet after them.
      for (var moved = true; moved;) {
        moved = false;
        for (final entry in main) {
          if (entry.at < due && due < entry.done + quiet) {
            due = entry.done + quiet;
            moved = true;
          }
        }
      }
      if (due > until) break;
      extras.add(PlaybillEntry(kind,
          at: due,
          text: kind == PlaybillKind.wish ? wishShown(_wish!) : null,
          fact: kind == PlaybillKind.fact ? _fact!.fact : null));
      last = due;
    }
    return [
      for (final entry in main)
        if (entry.at <= until) entry,
      ...extras,
    ];
  }

  /// [wish] as the playbill shows it: whole up to [wishCharacters] characters, else cut at a
  /// word with "…".
  static String wishShown(String wish) {
    final text = wish.trim().replaceAll(RegExp(r'\s+'), ' ');
    final runes = text.runes.toList();
    if (runes.length <= wishCharacters) return text;
    final head = String.fromCharCodes(runes.take(wishCharacters));
    final space = head.lastIndexOf(' ');
    // One long word: cut where the room ends.
    final cut = space < wishCharacters ~/ 2 ? head : head.substring(0, space);
    return '${cut.replaceAll(RegExp(r'[\s,;:.!?…-]+$'), '')}…';
  }

  static String? _textOrNull(String? text) {
    final trimmed = text?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}
