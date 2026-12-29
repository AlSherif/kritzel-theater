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

/// What stays with the harness: per input, which text stands at A, B and C.
final class TrioKey {
  TrioKey(this.round, this.trios);

  final String round;
  final List<({String input, List<String> texts})> trios;

  Map<String, Object?> toJson() => {
        'round': round,
        'trios': [
          for (final t in trios)
            {
              'input': t.input,
              for (final (i, id) in t.texts.indexed) trioLetters[i]: id,
            },
        ],
      };
}

/// The code for [picks] (one of `A`, `B`, `C` per input, in the page's order) of [round].
String encodeTrioPicks(String round, String picks) {
  final body = '$round-$picks';
  return '$trioCodePrefix-$body-${checkOf(body)}';
}

/// The owner's picks from a trio page's [code]: per input the text picked; throws a
/// [FormatException] that says what is wrong.
List<({String input, String picked})> decodeTrioPicks(
    String code, TrioKey key) {
  final text = code.trim().replaceAll(RegExp(r'\s+'), '');
  final prefix = '$trioCodePrefix-${key.round}-';
  if (!text.toUpperCase().startsWith('${trioCodePrefix.toUpperCase()}-')) {
    throw const FormatException('not a result code of a trio page');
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
      !RegExp(r'^[ABC]+$').hasMatch(picks)) {
    throw FormatException('the code holds ${picks.length} picks, the page has '
        '${key.trios.length} inputs');
  }
  return [
    for (final (i, t) in key.trios.indexed)
      (input: t.input, picked: t.texts[trioLetters.indexOf(picks[i])]),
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
    int samples = 1}) {
  if (!RegExp(r'^[A-Za-z0-9.]+$').hasMatch(round)) {
    throw ArgumentError.value(round, 'round', 'letters, digits and dots only');
  }
  if (trios.any((t) => t.texts.length != 3)) {
    throw ArgumentError('every input shows three stories');
  }
  if (inputs.length != trios.length || inputs.any((i) => i.rows.isEmpty)) {
    throw ArgumentError('every input shows what all three were given');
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
      final letter = trioLetters[n];
      body.writeln('<article class="side" lang="${text.language}">'
          '<p class="letter">$letter</p>'
          '${_storyHtml(text.stageText ?? text.text)}'
          '<button type="button" class="pick" data-n="$i" data-side="$letter" '
          'aria-pressed="false"><span data-t="pick"></span> $letter</button>'
          '</article>');
    }
    body.writeln('</div></section>');
  }
  final html = _trioTemplate
      .replaceAll('{{round}}', round)
      .replaceAll('{{count}}', '$count')
      .replaceAll('{{prefix}}', trioCodePrefix)
      .replaceAll('{{samples}}', '$samples')
      .replaceAll('{{differs}}', _escape.convert(differs.trim()))
      .replaceAll('{{pairs}}', body.toString());
  return TrioPage(
      html,
      TrioKey(round, [
        for (final t in trios)
          (input: t.input, texts: [for (final text in t.texts) text.id]),
      ]));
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
