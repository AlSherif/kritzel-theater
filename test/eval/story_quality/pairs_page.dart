// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'judges.dart';
import 'story_text.dart';

// The owner's blind pairs (plan quality-harness, T5; Decision 4: the owner's taste is the
// target). One self-contained HTML file: twelve pairs side by side, one tap each, and at the
// end a short code the owner pastes back. The page loads nothing (no network, no script, font
// or image from outside) and says nothing about where a story comes from: which side is which
// stays in the key, a local file beside the page. A page with only set M's stories may also be
// published as a private artifact; one with set R's stories stays a local file.
//
// Both sides of a pair get the same input (the owner, 2026-12-28: "when you give me comparisons
// they should be on the same inputs, otherwise it's random"): the page shows that input above
// each pair ([PairInput]), says at its top what differs between the sides and how many samples
// a side each input has, and names single-sample luck when it is one.

/// How many pairs the owner reads per round.
const ownerPairs = 12;

/// The first part of every result code.
const codePrefix = 'KT';

/// What stays with the harness: the pairs in the page's order, and which text stands left.
final class PairsKey {
  PairsKey(this.round, this.pairs);

  factory PairsKey.fromJson(Map<String, Object?> json) => PairsKey(
        json['round']! as String,
        [
          for (final pair in json['pairs']! as List)
            (
              pair: (pair as Map)['pair']! as String,
              left: pair['left']! as String,
              right: pair['right']! as String,
            ),
        ],
      );

  final String round;
  final List<({String pair, String left, String right})> pairs;

  Map<String, Object?> toJson() => {
        'round': round,
        'pairs': [
          for (final p in pairs)
            {'pair': p.pair, 'left': p.left, 'right': p.right},
        ],
      };
}

/// What both sides of a pair were given, as the page shows it above the pair: labelled values
/// in their order (the drawing, the request, the audience, the language, the tone, the genre,
/// the idea, the seed or the sample's number). Never anything that tells the sides apart.
final class PairInput {
  PairInput(List<(String label, String value)> rows)
      : rows = List.unmodifiable([
          for (final (label, value) in rows)
            if (value.trim().isNotEmpty) (label, value.trim()),
        ]);

  /// The input two judged texts share as far as the texts themselves say it: the audience,
  /// the language, and the cell and the order when both sides have the same. For the pages of
  /// the rounds before the rule; a new page lists its input itself.
  factory PairInput.ofTexts(JudgedText a, JudgedText b) => PairInput([
        if (a.audience == b.audience) ('Audience', a.audience),
        if (a.language == b.language) ('Language', a.language),
        if (a.cell != null && a.cell == b.cell) ('Cell', a.cell!),
        if (a.ordered != null && a.ordered == b.ordered)
          ('Ordered', a.ordered!),
      ]);

  /// The input of a job of the clean runs (plan eval-inputs): the drawing, the order as the
  /// judges are told it ([order], line by line: the audience, the language, the length, the
  /// wish or idea, the tone, the genre, the own lines with their speakers, the picture and
  /// who may speak).
  factory PairInput.ofOrder(String drawing, String order) => PairInput([
        ('Drawing', drawing),
        for (final line in order.split('\n'))
          if (line.indexOf(': ') case final at when at > 0)
            (line.substring(0, at), line.substring(at + 2))
          else
            ('Order', line),
      ]);

  final List<(String label, String value)> rows;
}

/// One of the owner's picks: the pair, the text picked and the other one.
typedef OwnerPick = ({String pair, String picked, String other});

/// The page and its key.
final class PairsPage {
  PairsPage(this.html, this.key);

  final String html;
  final PairsKey key;

  /// Writes `pairs-<round>.html` and `pairs-<round>.key.json` into [dir]. A key that is there
  /// already with other pairs or sides is not written over (a code the owner sent for the
  /// first page would be read against the wrong stories): the page goes to another folder,
  /// or [replace] says the first one was never handed out.
  ({File page, File key}) writeTo(String dir, {bool replace = false}) {
    Directory(dir).createSync(recursive: true);
    final keyFile = File('$dir/pairs-${key.round}.key.json');
    final text = const JsonEncoder.withIndent('  ').convert(key.toJson());
    if (!replace &&
        keyFile.existsSync() &&
        keyFile.readAsStringSync() != text) {
      throw StateError('${keyFile.path} holds another page\'s key: write to '
          'another folder, or replace it if that page was never handed out');
    }
    final page = File('$dir/pairs-${key.round}.html')..writeAsStringSync(html);
    keyFile.writeAsStringSync(text);
    return (page: page, key: keyFile);
  }
}

/// The check characters of a code's [body] (`<round>-<picks>`): two of base 36. The page's
/// script computes the same.
String checkOf(String body) {
  var h = 7;
  for (final unit in body.codeUnits) {
    h = (h * 31 + unit) % 1296;
  }
  return h.toRadixString(36).toUpperCase().padLeft(2, '0');
}

/// The code for [picks] (one `L` or `R` per pair, in the page's order) of [round].
String encodePicks(String round, String picks) {
  final body = '$round-$picks';
  return '$codePrefix-$body-${checkOf(body)}';
}

/// The owner's picks from the [code] they pasted back; throws a [FormatException] that says
/// what is wrong (a mistyped code, another round's code, a pair without a pick).
List<OwnerPick> decodePicks(String code, PairsKey key) {
  final text = code.trim().toUpperCase().replaceAll(RegExp(r'\s+'), '');
  final prefix = '$codePrefix-${key.round.toUpperCase()}-';
  if (!text.startsWith('$codePrefix-')) {
    throw const FormatException('not a result code of the pairs page');
  }
  if (!text.startsWith(prefix)) {
    throw FormatException('this code is not for round ${key.round}');
  }
  final rest = text.substring(prefix.length).split('-');
  if (rest.length != 2) {
    throw const FormatException('the code is incomplete');
  }
  final [picks, check] = rest;
  if (checkOf('${key.round}-$picks') != check) {
    throw const FormatException('the code was changed or mistyped');
  }
  if (picks.length != key.pairs.length || !RegExp(r'^[LR]+$').hasMatch(picks)) {
    throw FormatException(
        'the code holds ${picks.length} picks, the page has ${key.pairs.length} pairs');
  }
  return [
    for (final (i, p) in key.pairs.indexed)
      picks[i] == 'L'
          ? (pair: p.pair, picked: p.left, other: p.right)
          : (pair: p.pair, picked: p.right, other: p.left),
  ];
}

/// The share of [picks] in which [preferred] (pair id → the id the panel preferred) agrees
/// with the owner; pairs the panel has no answer for are left out. Null without any.
double? agreementOfPicks(List<OwnerPick> picks, Map<String, String> preferred) {
  final judged = picks.where((p) => preferred.containsKey(p.pair)).toList();
  if (judged.isEmpty) return null;
  return judged.where((p) => preferred[p.pair] == p.picked).length /
      judged.length;
}

const _escape = HtmlEscape(HtmlEscapeMode.element);

/// A line's speaker: up to three words of letters before the first colon (a role's name or the
/// narrator's label), so a sentence with a colon in it is not taken for a spoken line.
final _speaker =
    RegExp(r"^[\p{L}\p{N}.'’-]+( [\p{L}\p{N}.'’-]+){0,2}: ", unicode: true);

String _storyHtml(String text) {
  final lines = const LineSplitter().convert(text.trim());
  final out = StringBuffer();
  for (final (i, raw) in lines.indexed) {
    final line = raw.trim();
    if (i == 0) {
      out.writeln('<h3>${_escape.convert(line)}</h3>');
    } else if (line.isEmpty) {
      out.writeln('<div class="gap"></div>');
    } else if (line.startsWith('[') && line.endsWith(']')) {
      out.writeln('<p class="stage">${_escape.convert(line)}</p>');
    } else if (_speaker.firstMatch(line) case final speaker?) {
      final name = line.substring(0, speaker.end - 2);
      out.writeln('<p><b>${_escape.convert(name)}:</b> '
          '${_escape.convert(line.substring(speaker.end))}</p>');
    } else {
      out.writeln('<p>${_escape.convert(line)}</p>');
    }
  }
  return out.toString();
}

/// The page for [pairs] (exactly [count], [ownerPairs] unless a check shows more) of [round]
/// (letters, digits and dots, e.g. `r0`). The pair's `a` stands left on every other pair, so neither side is the newer writer
/// more often. With [staged] a pair shows its stage business when both sides have one.
///
/// [inputs] holds, per pair, what both of its sides were given; [differs] says in a sentence
/// what differs between the two sides of every pair (never which side is which); [samples] is
/// how many stories a side wrote for one input (with one the page says that a single pair can
/// be luck). A page without them is not built.
PairsPage pairsPage(
    {required String round,
    required List<StoryPair> pairs,
    required List<PairInput> inputs,
    required String differs,
    int samples = 1,
    bool staged = true,
    int count = ownerPairs}) {
  if (!RegExp(r'^[A-Za-z0-9.]+$').hasMatch(round)) {
    throw ArgumentError.value(round, 'round', 'letters, digits and dots only');
  }
  if (pairs.length != count) {
    throw ArgumentError('the page shows $count pairs, not ${pairs.length}');
  }
  if (inputs.length != pairs.length || inputs.any((i) => i.rows.isEmpty)) {
    throw ArgumentError('every pair shows the input both sides were given');
  }
  if (differs.trim().isEmpty) {
    throw ArgumentError.value(differs, 'differs', 'say what differs');
  }
  if (samples < 1) throw ArgumentError.value(samples, 'samples');
  String shown(StoryPair pair, JudgedText text) =>
      staged && pair.staged ? text.stageText! : text.text;
  final key = <({String pair, String left, String right})>[];
  final body = StringBuffer();
  for (final (i, pair) in pairs.indexed) {
    final left = i.isEven ? pair.a : pair.b;
    final right = i.isEven ? pair.b : pair.a;
    key.add((pair: pair.id, left: left.id, right: right.id));
    body.writeln('<section class="pair" data-n="$i">'
        '<h2><span data-t="pair"></span> ${i + 1} / $count</h2>'
        '<dl class="input"><dt data-t="same"></dt>'
        '${[
      for (final (label, value) in inputs[i].rows)
        '<dd><b>${_escape.convert(label)}:</b> ${_escape.convert(value)}</dd>',
    ].join()}</dl>'
        '<div class="sides">');
    for (final (side, text) in [('L', left), ('R', right)]) {
      body.writeln('<article class="side" lang="${text.language}">'
          '${_storyHtml(shown(pair, text))}'
          '<button type="button" class="pick" data-n="$i" data-side="$side" '
          'aria-pressed="false"><span data-t="pick"></span></button>'
          '</article>');
    }
    body.writeln('</div></section>');
  }
  final html = _template
      .replaceAll('{{round}}', round)
      .replaceAll('{{count}}', '$count')
      .replaceAll('{{prefix}}', codePrefix)
      .replaceAll('{{samples}}', '$samples')
      .replaceAll('{{differs}}', _escape.convert(differs.trim()))
      .replaceAll('{{pairs}}', body.toString());
  return PairsPage(html, PairsKey(round, key));
}

const _template = '''
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Story pairs {{round}}</title>
<style>
:root { color-scheme: light dark; --line: #8884; --accent: #b4532a; }
* { box-sizing: border-box; }
body { margin: 0 auto; max-width: 1100px; padding: 16px; font: 17px/1.5 system-ui, sans-serif; }
header { display: flex; justify-content: space-between; align-items: start; gap: 12px; }
h1 { font-size: 1.4rem; margin: 0 0 4px; }
h2 { font-size: 1rem; margin: 32px 0 8px; opacity: .7; }
h3 { font-size: 1.1rem; margin: 0 0 8px; }
p { margin: 0 0 6px; }
.gap { height: 10px; }
.input { margin: 0 0 10px; padding: 10px 14px; border-left: 4px solid var(--accent); background: #8881; border-radius: 6px; font-size: .9em; }
.input dt { font-weight: 600; margin-bottom: 4px; }
.input dd { margin: 0; }
#about { border: 2px solid var(--line); border-radius: 14px; padding: 10px 14px; margin-top: 12px; font-size: .95em; }
.stage { font-style: italic; opacity: .65; font-size: .9em; }
.sides { display: grid; grid-template-columns: 1fr 1fr; gap: 12px; }
.side { border: 2px solid var(--line); border-radius: 14px; padding: 14px; display: flex; flex-direction: column; }
.side.picked { border-color: var(--accent); }
button { font: inherit; border-radius: 999px; border: 2px solid var(--accent); background: none; color: inherit; padding: 12px 18px; min-height: 52px; cursor: pointer; }
.pick { margin-top: auto; }
.side.picked .pick, button.on { background: var(--accent); color: #fff; }
#lang button { min-height: 40px; padding: 4px 12px; }
#done { position: sticky; bottom: 0; background: Canvas; border-top: 2px solid var(--line); padding: 12px 0; margin-top: 32px; }
#code { font: 600 1.2rem ui-monospace, monospace; user-select: all; overflow-wrap: anywhere; }
@media (max-width: 700px) { .sides { grid-template-columns: 1fr; } body { padding: 10px; } }
</style>
</head>
<body>
<header>
<div><h1 data-t="title"></h1><p data-t="intro"></p></div>
<div id="lang"><button type="button" data-lang="de">DE</button> <button type="button" data-lang="en">EN</button></div>
</header>
<div id="about">
<p><b data-t="differs"></b> {{differs}}</p>
<p data-t="luck"></p>
</div>
{{pairs}}
<div id="done">
<p id="left"></p>
<p id="result" hidden><span data-t="code"></span> <span id="code"></span> <button type="button" id="copy"><span data-t="copy"></span></button></p>
</div>
<script>
(function () {
  var ROUND = '{{round}}', COUNT = {{count}}, PREFIX = '{{prefix}}', SAMPLES = {{samples}};
  var T = {
    en: { title: 'Which story would you rather hear again?', intro: COUNT + ' pairs. Read both, tap the one you would rather sit through again. You can change a pick. At the end, send back the code.', pair: 'Pair', same: 'Both sides were given the same:', differs: 'What differs between the two sides of a pair:', luck: SAMPLES > 1 ? 'Each side wrote ' + SAMPLES + ' stories for every input; each pair shows one of them a side.' : 'Each side wrote one story for every input: a single pair can be luck, the count over all pairs says more.', pick: 'This one', code: 'Your code:', copy: 'Copy', copied: 'Copied', left: function (n) { return n === 0 ? 'All pairs picked.' : n + ' of ' + COUNT + ' pairs still open.'; } },
    de: { title: 'Welche Geschichte würdest du lieber noch einmal hören?', intro: COUNT + ' Paare. Lies beide und tippe die an, die du lieber noch einmal hören würdest. Du kannst eine Wahl ändern. Am Ende schickst du den Code zurück.', pair: 'Paar', same: 'Beide Seiten bekamen dasselbe:', differs: 'Was die beiden Seiten eines Paars unterscheidet:', luck: SAMPLES > 1 ? 'Jede Seite hat zu jeder Vorgabe ' + SAMPLES + ' Geschichten geschrieben; jedes Paar zeigt je eine davon.' : 'Jede Seite hat zu jeder Vorgabe eine Geschichte geschrieben: ein einzelnes Paar kann Zufall sein, die Summe über alle Paare sagt mehr.', pick: 'Diese', code: 'Dein Code:', copy: 'Kopieren', copied: 'Kopiert', left: function (n) { return n === 0 ? 'Alle Paare gewählt.' : 'Noch ' + n + ' von ' + COUNT + ' Paaren offen.'; } }
  };
  var lang = (navigator.language || 'en').slice(0, 2) === 'de' ? 'de' : 'en';
  var picks = [];
  for (var i = 0; i < COUNT; i++) picks.push('');
  var store = 'pairs-' + ROUND;
  try {
    var saved = JSON.parse(localStorage.getItem(store) || 'null');
    if (saved && saved.length === COUNT) picks = saved;
  } catch (e) {}
  function check(body) {
    var h = 7;
    for (var i = 0; i < body.length; i++) h = (h * 31 + body.charCodeAt(i)) % 1296;
    var s = h.toString(36).toUpperCase();
    return s.length < 2 ? '0' + s : s;
  }
  function render() {
    document.documentElement.lang = lang;
    var texts = document.querySelectorAll('[data-t]');
    for (var i = 0; i < texts.length; i++) texts[i].textContent = T[lang][texts[i].getAttribute('data-t')];
    var langs = document.querySelectorAll('[data-lang]');
    for (var j = 0; j < langs.length; j++) langs[j].className = langs[j].getAttribute('data-lang') === lang ? 'on' : '';
    var buttons = document.querySelectorAll('.pick');
    for (var k = 0; k < buttons.length; k++) {
      var b = buttons[k], on = picks[+b.getAttribute('data-n')] === b.getAttribute('data-side');
      b.setAttribute('aria-pressed', on ? 'true' : 'false');
      b.parentNode.className = on ? 'side picked' : 'side';
    }
    var open = 0;
    for (var m = 0; m < COUNT; m++) if (!picks[m]) open++;
    document.getElementById('left').textContent = T[lang].left(open);
    var result = document.getElementById('result');
    result.hidden = open > 0;
    if (open === 0) {
      var body = ROUND + '-' + picks.join('');
      document.getElementById('code').textContent = PREFIX + '-' + body + '-' + check(body);
    }
  }
  document.addEventListener('click', function (event) {
    var el = event.target.closest ? event.target.closest('button') : null;
    if (!el) return;
    if (el.hasAttribute('data-lang')) lang = el.getAttribute('data-lang');
    if (el.className.indexOf('pick') >= 0 && el.hasAttribute('data-side')) {
      picks[+el.getAttribute('data-n')] = el.getAttribute('data-side');
      try { localStorage.setItem(store, JSON.stringify(picks)); } catch (e) {}
    }
    if (el.id === 'copy') {
      var code = document.getElementById('code').textContent;
      if (navigator.clipboard) navigator.clipboard.writeText(code).then(function () {
        el.firstChild.textContent = T[lang].copied;
      }, function () {});
      return;
    }
    render();
  });
  render();
})();
</script>
</body>
</html>
''';

// Three writers on the same input (the owner, 2026-12-29: "three choices for each story (same
// inputs)"): the input once above its three stories, the stories as A, B and C in an order
// that changes from input to input, one pick per input (the best of three), and at the end a
// code with its own prefix, checked like the pairs' code.

/// The first part of every result code of a trio page.
const trioCodePrefix = 'KT-trio';

/// The letters of a trio's places, left to right.
const trioLetters = ['A', 'B', 'C'];

/// What stays with the harness: per input, which text stands at A, B and C (or, on a page of
/// more writers, at each of its [letters]).
final class TrioKey {
  TrioKey(this.round, this.trios, {this.letters = trioLetters});

  final String round;
  final List<({String input, List<String> texts})> trios;
  final List<String> letters;

  Map<String, Object?> toJson() => {
        'round': round,
        'trios': [
          for (final t in trios)
            {
              'input': t.input,
              for (final (i, id) in t.texts.indexed) letters[i]: id,
            },
        ],
      };
}

/// The code for [picks] (one of `A`, `B`, `C` per input, in the page's order) of [round].
String encodeTrioPicks(String round, String picks) =>
    _encodeSetPicks(trioCodePrefix, round, picks);

String _encodeSetPicks(String prefix, String round, String picks) {
  final body = '$round-$picks';
  return '$prefix-$body-${checkOf(body)}';
}

/// The owner's picks from a trio page's [code]: per input the text picked; throws a
/// [FormatException] that says what is wrong.
List<({String input, String picked})> decodeTrioPicks(
        String code, TrioKey key) =>
    _decodeSetPicks(code, key, trioCodePrefix, 'trio');

List<({String input, String picked})> _decodeSetPicks(
    String code, TrioKey key, String codePrefix, String kind) {
  final text = code.trim().replaceAll(RegExp(r'\s+'), '');
  final prefix = '$codePrefix-${key.round}-';
  if (!text.toUpperCase().startsWith('${codePrefix.toUpperCase()}-')) {
    throw FormatException('not a result code of a $kind page');
  }
  if (!text.toUpperCase().startsWith(prefix.toUpperCase())) {
    throw FormatException('this code is not for round ${key.round}');
  }
  final rest = text.substring(prefix.length).toUpperCase().split('-');
  if (rest.length != 2) throw const FormatException('the code is incomplete');
  final [picks, check] = rest;
  if (checkOf('${key.round}-$picks') != check) {
    throw const FormatException('the code was changed or mistyped');
  }
  if (picks.length != key.trios.length ||
      !RegExp('^[${key.letters.join()}]+\$').hasMatch(picks)) {
    throw FormatException('the code holds ${picks.length} picks, the page has '
        '${key.trios.length} inputs');
  }
  return [
    for (final (i, t) in key.trios.indexed)
      (input: t.input, picked: t.texts[key.letters.indexOf(picks[i])]),
  ];
}

/// A trio page and its key.
final class TrioPage {
  TrioPage(this.html, this.key);

  final String html;
  final TrioKey key;
}

/// The page for [trios] of [round]: per input its three texts in the order they stand (A, B,
/// C; the caller shuffles them per input and keeps that in the key), [inputs] what all three
/// were given, [differs] what differs between them (never which is which), [samples] how many
/// stories each writer wrote for one input.
TrioPage trioPage(
        {required String round,
        required List<({String input, List<JudgedText> texts})> trios,
        required List<PairInput> inputs,
        required String differs,
        int samples = 1}) =>
    _setsPage(
        round: round,
        sets: trios,
        inputs: inputs,
        differs: differs,
        samples: samples,
        letters: trioLetters,
        prefix: trioCodePrefix,
        template: _trioTemplate);

/// The page of [letters].length stories per input: [trioPage]'s, for any number of writers.
TrioPage _setsPage(
    {required String round,
    required List<({String input, List<JudgedText> texts})> sets,
    required List<PairInput> inputs,
    required String differs,
    required int samples,
    required List<String> letters,
    required String prefix,
    required String template,
    FiveReveal? reveal}) {
  final trios = sets;
  if (reveal != null &&
      (reveal.writers.length != sets.length ||
          reveal.readings.length != sets.length ||
          reveal.writers.any((w) => w.length != letters.length))) {
    throw ArgumentError('the reveal names every story of every input');
  }
  final n = letters.length;
  if (!RegExp(r'^[A-Za-z0-9.]+$').hasMatch(round)) {
    throw ArgumentError.value(round, 'round', 'letters, digits and dots only');
  }
  if (trios.any((t) => t.texts.length != n)) {
    throw ArgumentError('every input shows $n stories');
  }
  if (inputs.length != trios.length || inputs.any((i) => i.rows.isEmpty)) {
    throw ArgumentError('every input shows what all $n were given');
  }
  if (differs.trim().isEmpty) {
    throw ArgumentError.value(differs, 'differs', 'say what differs');
  }
  final count = trios.length;
  final body = StringBuffer();
  for (final (i, trio) in trios.indexed) {
    body.writeln('<section class="pair" data-n="$i">'
        '<h2><span data-t="pair"></span> ${i + 1} / $count</h2>'
        '<dl class="input"><dt data-t="same"></dt>'
        '${[
      for (final (label, value) in inputs[i].rows)
        '<dd><b>${_escape.convert(label)}:</b> ${_escape.convert(value)}</dd>',
    ].join()}</dl>'
        '<div class="sides">');
    for (final (n, text) in trio.texts.indexed) {
      final letter = letters[n];
      final who = reveal?.writers[i][n];
      body.writeln('<article class="side" lang="${text.language}">'
          '<p class="letter">$letter${who == null ? '' : '<span class="wn"> · '
              '${_escape.convert(who.name)} · ${_escape.convert(who.cost)}</span>'}</p>'
          '${_storyHtml(text.stageText ?? text.text)}'
          '<button type="button" class="pick" data-n="$i" data-side="$letter" '
          'aria-pressed="false"><span data-t="pick"></span> $letter</button>'
          '</article>');
    }
    body.write('</div>');
    if (reveal != null) body.write(_revealHtml(i, reveal, letters));
    body.writeln('</section>');
  }
  final html = template
      .replaceAll('{{round}}', round)
      .replaceAll('{{count}}', '$count')
      .replaceAll('{{prefix}}', prefix)
      .replaceAll('{{samples}}', '$samples')
      .replaceAll('{{differs}}', _escape.convert(differs.trim()))
      .replaceAll('{{pairs}}', body.toString())
      .replaceAll(
          '{{overall}}',
          reveal == null
              ? ''
              : _overallHtml(reveal.overall, reveal.overallNote));
  return TrioPage(
      html,
      TrioKey(
          round,
          [
            for (final t in trios)
              (input: t.input, texts: [for (final text in t.texts) text.id]),
          ],
          letters: letters));
}

final _trioTemplate = _template
    .replaceFirst('<title>Story pairs {{round}}</title>',
        '<title>Story trios {{round}}</title>')
    .replaceFirst('max-width: 1100px;', 'max-width: 1500px;')
    .replaceFirst('.sides { display: grid; grid-template-columns: 1fr 1fr;',
        '.sides { display: grid; grid-template-columns: 1fr 1fr 1fr;')
    .replaceFirst(
        '@media (max-width: 700px)',
        '.letter { font-weight: 700; font-size: 1.3rem; margin: 0 0 4px; color: var(--accent); }\n'
            '@media (max-width: 1000px)')
    .replaceFirst('<p data-t="luck"></p>',
        '<p data-t="luck"></p>\n<p data-t="blind"></p>')
    .replaceFirst(
        "en: { title: 'Which story would you rather hear again?', intro: COUNT + ' pairs. Read both, tap the one you would rather sit through again. You can change a pick. At the end, send back the code.', pair: 'Pair', same: 'Both sides were given the same:', differs: 'What differs between the two sides of a pair:', luck: SAMPLES > 1 ? 'Each side wrote ' + SAMPLES + ' stories for every input; each pair shows one of them a side.' : 'Each side wrote one story for every input: a single pair can be luck, the count over all pairs says more.', pick: 'This one',",
        "en: { title: 'Which story would you rather hear again?', intro: COUNT + ' inputs, three stories for each. Read all three, tap the one you would rather sit through again. You can change a pick. At the end, send back the code.', pair: 'Input', same: 'All three were given the same:', differs: 'What differs between the three stories of an input:', luck: SAMPLES > 1 ? 'Each writer wrote ' + SAMPLES + ' stories for every input; each input shows one of them a writer.' : 'Each writer wrote one story for every input: a single pick can be luck, the count over all inputs says more.', blind: 'A, B and C are not the same writer from input to input: the order changes every time, and the writers are not named.', pick: 'This one:',")
    .replaceFirst(
        "de: { title: 'Welche Geschichte würdest du lieber noch einmal hören?', intro: COUNT + ' Paare. Lies beide und tippe die an, die du lieber noch einmal hören würdest. Du kannst eine Wahl ändern. Am Ende schickst du den Code zurück.', pair: 'Paar', same: 'Beide Seiten bekamen dasselbe:', differs: 'Was die beiden Seiten eines Paars unterscheidet:', luck: SAMPLES > 1 ? 'Jede Seite hat zu jeder Vorgabe ' + SAMPLES + ' Geschichten geschrieben; jedes Paar zeigt je eine davon.' : 'Jede Seite hat zu jeder Vorgabe eine Geschichte geschrieben: ein einzelnes Paar kann Zufall sein, die Summe über alle Paare sagt mehr.', pick: 'Diese',",
        "de: { title: 'Welche Geschichte würdest du lieber noch einmal hören?', intro: COUNT + ' Vorgaben mit je drei Geschichten. Lies alle drei und tippe die an, die du lieber noch einmal hören würdest. Du kannst eine Wahl ändern. Am Ende schickst du den Code zurück.', pair: 'Vorgabe', same: 'Alle drei bekamen dasselbe:', differs: 'Was die drei Geschichten einer Vorgabe unterscheidet:', luck: SAMPLES > 1 ? 'Jeder Schreiber hat zu jeder Vorgabe ' + SAMPLES + ' Geschichten geschrieben; jede Vorgabe zeigt je eine davon.' : 'Jeder Schreiber hat zu jeder Vorgabe eine Geschichte geschrieben: eine einzelne Wahl kann Zufall sein, die Summe über alle Vorgaben sagt mehr.', blind: 'A, B und C sind nicht bei jeder Vorgabe derselbe Schreiber: die Reihenfolge wechselt jedes Mal, und die Schreiber werden nicht genannt.', pick: 'Diese:',")
    .replaceFirst(
        "left: function (n) { return n === 0 ? 'All pairs picked.' : n + ' of ' + COUNT + ' pairs still open.'; }",
        "left: function (n) { return n === 0 ? 'All inputs picked.' : n + ' of ' + COUNT + ' inputs still open.'; }")
    .replaceFirst(
        "left: function (n) { return n === 0 ? 'Alle Paare gewählt.' : 'Noch ' + n + ' von ' + COUNT + ' Paaren offen.'; }",
        "left: function (n) { return n === 0 ? 'Alle Vorgaben gewählt.' : 'Noch ' + n + ' von ' + COUNT + ' Vorgaben offen.'; }")
    .replaceFirst(
        "var store = 'pairs-' + ROUND;", "var store = 'trios-' + ROUND;");

// Five writers on the same input (plan claude-judges, 2026-12-29): the trio page for five, the
// stories as A to E, one pick per input, its own code prefix.

/// The first part of every result code of a five-way page.
const fiveCodePrefix = 'KT-five';

/// The letters of a five-way page's places, left to right.
const fiveLetters = ['A', 'B', 'C', 'D', 'E'];

/// The code for [picks] (one of `A` to `E` per input) of [round].
String encodeFivePicks(String round, String picks) =>
    _encodeSetPicks(fiveCodePrefix, round, picks);

/// The owner's picks from a five-way page's [code].
List<({String input, String picked})> decodeFivePicks(
        String code, TrioKey key) =>
    _decodeSetPicks(code, key, fiveCodePrefix, 'five-way');

/// The page for [sets] of [round]: per input its five texts in the order they stand (A to E;
/// the caller shuffles them per input and keeps that in the key), as [trioPage].
///
/// With [play] (the ids, [playId], of the stories the web stage's bundle holds; plan
/// web-stage-spike, Decision 8) every such story gets a play button ([withPlayButtons]);
/// without it the page is the page it always was.
TrioPage fivePage(
    {required String round,
    required List<({String input, List<JudgedText> texts})> sets,
    required List<PairInput> inputs,
    required String differs,
    int samples = 1,
    FiveReveal? reveal,
    Set<String>? play}) {
  final page = _setsPage(
      round: round,
      sets: sets,
      inputs: inputs,
      differs: differs,
      samples: samples,
      letters: fiveLetters,
      prefix: fiveCodePrefix,
      template: _fiveTemplate,
      reveal: reveal);
  if (play == null) return page;
  return TrioPage(
      withPlayButtons(page.html, [for (final s in sets) s.input], play),
      page.key);
}

/// [html] (a five-way page) without its reveal (plan web-stage-spike, Decision 8): no writer
/// beside a letter, no "show writers" or ranking block per input, no overall table; the page a
/// five-way page without `reveal:` is. For sharing a page whose texts can't be made again.
String withoutReveal(String html) => html
    .replaceAll(RegExp(r'<span class="wn">[^<]*</span>'), '')
    .replaceAll(
        RegExp(r'<div class="reveals">.*?</div><div class="rank">.*?</div>',
            dotAll: true),
        '')
    .replaceAll(
        RegExp(r'<section id="overall">.*?</section>', dotAll: true), '');

// The web stage's play buttons (plan web-stage-spike, Decision 8): a story the web stage's
// bundle holds gets a button that opens the player on it in a layer over the page (an iframe of
// the player's own file, `player/index.html#story-<id>`), so the picks and the scroll place
// stay; the layer also offers the player in its own tab. Nothing names the writer: a story's
// id is its input and its letter, as on the page.

/// The id of the story at [letter] of [input] on a five-way page, as the web stage's bundle and
/// the player's address (`#story-<id>`) name it: lower case, letters, digits and hyphens only
/// (what an artifact host lets through an address's fragment).
String playId(String input, String letter) =>
    '${input.toLowerCase()}-${letter.toLowerCase()}'
        .replaceAll(RegExp(r'[^a-z0-9-]+'), '-');

final _pickButton = RegExp(
    r'<button type="button" class="pick" data-n="(\d+)" data-side="([A-E])" '
    r'aria-pressed="false"><span data-t="pick"></span> \2</button>');

/// [html] (a five-way page of [inputs], in the page's order) with a play button beside the pick
/// of every story whose [playId] is in [play], and the player's layer; [player] is the player
/// page's path relative to the page.
String withPlayButtons(String html, List<String> inputs, Set<String> play,
    {String player = 'player/index.html'}) {
  var buttons = 0;
  final out = html.replaceAllMapped(_pickButton, (m) {
    final n = int.parse(m[1]!);
    final letter = m[2]!;
    if (n >= inputs.length) return m[0]!;
    final id = playId(inputs[n], letter);
    if (!play.contains(id)) return m[0]!;
    buttons++;
    return '${m[0]}<button type="button" class="play" data-play="$id">'
        '<span data-pt="play"></span> $letter</button>';
  });
  if (buttons == 0 && play.isNotEmpty) {
    throw ArgumentError('none of the stories to play is on this page');
  }
  return out.replaceFirst('</style>', '$_playStyle</style>').replaceFirst(
      '</body>', '${_playLayer.replaceAll('{{player}}', player)}</body>');
}

const _playStyle = '''
.play { margin-top: 8px; border-style: dashed; }
#stage-layer { position: fixed; inset: 0; z-index: 10; background: #000c; display: flex; flex-direction: column; padding: 12px; gap: 8px; }
#stage-layer[hidden] { display: none; }
#stage-bar { display: flex; gap: 12px; align-items: center; justify-content: flex-end; color: #fff; }
#stage-bar a { color: #fff; }
#stage-bar button { color: #fff; border-color: #fff; min-height: 44px; }
#stage-frame { flex: 1; width: 100%; border: 0; border-radius: 10px; background: #000; }
''';

const _playLayer = r'''
<div id="stage-layer" hidden>
<div id="stage-bar"><a id="stage-tab" href="#" target="_blank" rel="noopener"><span data-pt="tab"></span></a> <button type="button" id="stage-close"><span data-pt="close"></span></button></div>
<iframe id="stage-frame" title="Story player" allow="autoplay"></iframe>
</div>
<script>
(function () {
  var PLAYER = '{{player}}';
  var T = {
    en: { play: 'Play on stage', tab: 'Open in its own tab', close: 'Close' },
    de: { play: 'Auf der Bühne spielen', tab: 'In eigenem Tab öffnen', close: 'Schließen' }
  };
  function texts() {
    var t = T[document.documentElement.lang === 'de' ? 'de' : 'en'];
    var all = document.querySelectorAll('[data-pt]');
    for (var i = 0; i < all.length; i++) all[i].textContent = t[all[i].getAttribute('data-pt')];
  }
  var layer = document.getElementById('stage-layer');
  var frame = document.getElementById('stage-frame');
  var tab = document.getElementById('stage-tab');
  function close() {
    layer.hidden = true;
    frame.src = 'about:blank';
  }
  document.addEventListener('click', function (event) {
    var el = event.target.closest ? event.target.closest('button, a') : null;
    if (!el) return;
    if (el.hasAttribute('data-lang')) { setTimeout(texts, 0); return; }
    if (el.hasAttribute('data-play')) {
      var src = PLAYER + '#story-' + el.getAttribute('data-play');
      frame.src = src;
      tab.href = src;
      layer.hidden = false;
      return;
    }
    if (el.id === 'stage-close') close();
  });
  document.addEventListener('keydown', function (event) {
    if (event.key === 'Escape' && !layer.hidden) close();
  });
  texts();
})();
</script>
''';

/// One reading of a judge on one input: its places best first (by letter) and its reason per
/// letter.
typedef FiveReading = ({
  int shuffle,
  List<String> ranking,
  Map<String, String> reasons
});

/// One row of the overall result: the writer, its mean rank, first places, cost per story and
/// quality per dollar, as shown.
typedef FiveOverallRow = ({
  String writer,
  String meanRank,
  String firstPlaces,
  String usdPerStory,
  String qualityPerUsd
});

/// What a five-way page unveils on request (the owner, 2026-12-29: "a button per input to
/// unveil the writers for that story input and another button to unveil the fable judges
/// ranking"): per input and letter the writer's name and the story's cost, per input the
/// judge's readings, and the overall result at the bottom. Hidden until its button is pressed;
/// the picks stay as they are.
final class FiveReveal {
  FiveReveal(
      {required this.writers,
      required this.readings,
      required this.overall,
      this.overallNote = ''});

  final List<List<({String name, String cost})>> writers;
  final List<List<FiveReading>> readings;
  final List<FiveOverallRow> overall;
  final String overallNote;
}

String _revealHtml(int i, FiveReveal reveal, List<String> letters) {
  final out = StringBuffer('<div class="reveals">'
      '<button type="button" class="reveal" data-n="$i" data-r="w">'
      '<span data-t="showWriters"></span></button> '
      '<button type="button" class="reveal" data-n="$i" data-r="r">'
      '<span data-t="showRanking"></span></button></div>'
      '<div class="rank"><h4 data-t="rankTitle"></h4>');
  final readings = reveal.readings[i];
  if (readings.isEmpty) out.write('<p data-t="noRanking"></p>');
  for (final reading in readings) {
    out.write('<p><b data-t="reading${reading.shuffle}"></b></p><ol>');
    for (final letter in reading.ranking) {
      final who = reveal.writers[i][letters.indexOf(letter)];
      out.write('<li><b>$letter</b><span class="wn"> '
          '(${_escape.convert(who.name)})</span>: '
          '${_escape.convert(reading.reasons[letter] ?? '')}</li>');
    }
    out.write('</ol>');
  }
  final firsts = {for (final r in readings) r.ranking.first};
  if (firsts.length > 1) out.write('<p class="note" data-t="disagree"></p>');
  out.write('</div>');
  return out.toString();
}

String _overallHtml(List<FiveOverallRow> rows, String note) =>
    '<section id="overall"><button type="button" id="showOverall">'
    '<span data-t="showOverall"></span></button>'
    '<div id="overallTable" hidden><table><thead><tr>'
    '<th data-t="colWriter"></th><th data-t="colMean"></th>'
    '<th data-t="colFirst"></th><th data-t="colUsd"></th>'
    '<th data-t="colPerUsd"></th></tr></thead><tbody>'
    '${[
      for (final r in rows)
        '<tr><td>${_escape.convert(r.writer)}</td>'
            '<td>${_escape.convert(r.meanRank)}</td>'
            '<td>${_escape.convert(r.firstPlaces)}</td>'
            '<td>${_escape.convert(r.usdPerStory)}</td>'
            '<td>${_escape.convert(r.qualityPerUsd)}</td></tr>',
    ].join()}</tbody></table>'
    '${note.isEmpty ? '' : '<p class="note">${_escape.convert(note)}</p>'}'
    '</div></section>';

final _fiveTemplate = _trioTemplate
    .replaceFirst(
        '<title>Story trios {{round}}</title>', '<title>Five stories {{round}}</title>')
    .replaceFirst('max-width: 1500px;', 'max-width: 1800px;')
    .replaceFirst('.sides { display: grid; grid-template-columns: 1fr 1fr 1fr;',
        '.sides { display: grid; grid-template-columns: repeat(auto-fit, minmax(300px, 1fr));')
    .replaceFirst("three stories for each. Read all three,",
        "five stories for each. Read all five,")
    .replaceFirst(
        "same: 'All three were given the same:'", "same: 'All five were given the same:'")
    .replaceFirst("'What differs between the three stories of an input:'",
        "'What differs between the five stories of an input:'")
    .replaceFirst("'A, B and C are not the same writer",
        "'A, B, C, D and E are not the same writer")
    .replaceFirst("Vorgaben mit je drei Geschichten. Lies alle drei",
        "Vorgaben mit je fünf Geschichten. Lies alle fünf")
    .replaceFirst(
        "same: 'Alle drei bekamen dasselbe:'", "same: 'Alle fünf bekamen dasselbe:'")
    .replaceFirst("'Was die drei Geschichten einer Vorgabe unterscheidet:'",
        "'Was die fünf Geschichten einer Vorgabe unterscheidet:'")
    .replaceFirst("'A, B und C sind nicht bei jeder Vorgabe",
        "'A, B, C, D und E sind nicht bei jeder Vorgabe")
    .replaceFirst("var store = 'trios-' + ROUND;",
        "var store = 'fives-' + ROUND;")
    .replaceFirst(
        '@media (max-width: 1000px)',
        '.wn, .rank { display: none; }\n'
            '.shown-w .wn { display: inline; font-weight: 400; font-size: .8em; }\n'
            '.shown-r .rank { display: block; }\n'
            '.reveals { margin-top: 10px; display: flex; gap: 8px; flex-wrap: wrap; }\n'
            '.reveal { min-height: 40px; padding: 6px 14px; }\n'
            '.rank { margin-top: 10px; padding: 10px 14px; border: 2px dashed var(--line); border-radius: 10px; font-size: .92em; }\n'
            '.note { font-style: italic; }\n'
            '#overall { margin-top: 32px; }\n'
            '#overall table { border-collapse: collapse; margin-top: 12px; }\n'
            '#overall th, #overall td { border-bottom: 1px solid var(--line); padding: 6px 10px; text-align: left; }\n'
            '@media (max-width: 1000px)')
    .replaceFirst('<div id="done">', '{{overall}}\n<div id="done">')
    .replaceFirst("pick: 'This one:',",
        "pick: 'This one:', showWriters: 'Show writers', showRanking: 'Show Fable\\'s ranking', rankTitle: 'Claude Fable 5.2\\'s ranking, best first (its reasons in English)', reading1: 'Reading 1', reading2: 'Reading 2 (the stories shown in reverse order)', reading3: 'Reading 3 (a third order)', disagree: 'The readings disagree on the first place.', noRanking: 'No ranking for this input.', showOverall: 'Show the overall result', colWriter: 'Writer', colMean: 'Mean rank (1 best)', colFirst: 'First places', colUsd: 'USD per story', colPerUsd: 'Quality per dollar',")
    .replaceFirst("pick: 'Diese:',",
        "pick: 'Diese:', showWriters: 'Schreiber zeigen', showRanking: 'Fables Rangfolge zeigen', rankTitle: 'Die Rangfolge von Claude Fable 5.2, die beste zuerst (Begründungen auf Englisch)', reading1: 'Lesung 1', reading2: 'Lesung 2 (die Geschichten in umgekehrter Reihenfolge)', reading3: 'Lesung 3 (eine dritte Reihenfolge)', disagree: 'Die Lesungen sind sich über den ersten Platz nicht einig.', noRanking: 'Keine Rangfolge für diese Vorgabe.', showOverall: 'Gesamtergebnis zeigen', colWriter: 'Schreiber', colMean: 'Mittlerer Rang (1 am besten)', colFirst: 'Erste Plätze', colUsd: 'USD pro Geschichte', colPerUsd: 'Qualität pro Dollar',")
    .replaceFirst("    if (el.id === 'copy') {",
        r"""    if (el.className.indexOf('reveal') >= 0) {
      var n = el.getAttribute('data-n'), r = el.getAttribute('data-r');
      revealed[n] = revealed[n] || {};
      revealed[n][r] = !revealed[n][r];
      try { localStorage.setItem(store + '-revealed', JSON.stringify(revealed)); } catch (e) {}
      showRevealed();
      return;
    }
    if (el.id === 'showOverall') {
      var t = document.getElementById('overallTable');
      t.hidden = !t.hidden;
      try { localStorage.setItem(store + '-overall', t.hidden ? '' : '1'); } catch (e) {}
      return;
    }
    if (el.id === 'copy') {""").replaceFirst(
        "  render();\n})();", r"""  var revealed = {};
  try { revealed = JSON.parse(localStorage.getItem(store + '-revealed') || '{}') || {}; } catch (e) { revealed = {}; }
  function showRevealed() {
    var sections = document.querySelectorAll('section.pair');
    for (var i = 0; i < sections.length; i++) {
      var r = revealed[sections[i].getAttribute('data-n')] || {};
      var c = 'pair' + (r.w ? ' shown-w' : '') + (r.r ? ' shown-r' : '');
      sections[i].className = c;
    }
    var buttons = document.querySelectorAll('.reveal');
    for (var k = 0; k < buttons.length; k++) {
      var b = buttons[k], on = !!(revealed[b.getAttribute('data-n')] || {})[b.getAttribute('data-r')];
      b.className = on ? 'reveal on' : 'reveal';
      b.setAttribute('aria-pressed', on ? 'true' : 'false');
    }
  }
  showRevealed();
  try {
    if (localStorage.getItem(store + '-overall') === '1') {
      var ot = document.getElementById('overallTable');
      if (ot) ot.hidden = false;
    }
  } catch (e) {}
  render();
})();""");
