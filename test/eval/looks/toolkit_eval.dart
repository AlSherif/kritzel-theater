// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_failure.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/policy_gateway.dart';
import 'package:kritzel_theater/features/theater/effects/domain/scene_time.dart';
import 'package:kritzel_theater/features/theater/effects/domain/toolkit.dart';
import 'package:kritzel_theater/features/theater/looks/data/look_codec.dart'
    show lookFileNames;
import 'package:kritzel_theater/features/theater/looks/data/bundled_look_source.dart';
import 'package:kritzel_theater/features/theater/looks/looks.dart';

import '../ai_scan_eval.dart' show RecordingClient;

// The toolkit with the AI (plan looks-spike, Decision 5): can the writer's models pick a
// scene's looks from the draft definitions' ids and fill the toolkit's parameters so that the
// result fits the scene? Twelve scene descriptions, text only (written here: eight on the made-up
// test photos, four on the demo meadow), one request per scene and model
// through the app's own gateway and client (`data_collection: deny`, the kid-safe preamble);
// the key comes from the environment only and is never written. Each answer is scored
// automatically (valid, ids known, toolkit values within the ranges, at most two toolkit uses)
// and stored in the looks lab's answer format (`LOOKS_ANSWER`), whose pictures the rubric reads.

/// The writer's models (assets/ai_access/models.json, slot `story`): the default and the paid
/// fallback, at the slot's effort.
const toolkitModels = [
  (id: 'meta/muse-ember-1.1', effort: 'low'),
  (id: 'anthropic/claude-haiku-5.5', effort: 'low'),
];

/// One scene to dress: where it comes from, its story tone, its backdrop in the lab, its roles
/// and its text.
typedef LookScene = ({
  String id,
  String source,
  String tone,
  String backdrop,
  List<String> roles,
  String text,
});

/// The scenes written for the spike (Decision 5): eight on the made-up test photos (they replaced
/// the eight scenes taken from stored stories on the real drawings; plan replace-real-drawings)
/// and four on the demo meadow.
const List<LookScene> writtenScenes = [
  (
    id: 'storm',
    source: 'written',
    tone: 'exciting',
    backdrop: 'knights-and-dragon-sideways',
    roles: ['Ritter Rot', 'Ritter Gelb', 'Drache'],
    text: 'Erzähler: Dunkle Wolken ziehen über die Burg, der Wind heult. Ritter Rot: '
        '"Ein Gewitter! Schnell, unter das Tor!" Erzähler: Ein Blitz zuckt, der '
        'Donner kracht. Drache: "Keine Angst, ich halte meine Flügel über euch!" '
        'Ritter Gelb: "Der Drache ist ja ein Regenschirm!"',
  ),
  (
    id: 'lamp-box',
    source: 'written',
    tone: 'funny',
    backdrop: 'boy-in-the-kitchen',
    roles: ['Ben', 'Mieze'],
    text: 'Erzähler: Ben findet eine Kiste unter dem Küchentisch. Ben: "Was ist da '
        'drin?" Erzähler: Er hebt den Deckel, und die Deckenlampe geht flackernd an '
        'und aus. Mieze: "Miau! Das war ich, ich bin auf den Schalter gesprungen!" '
        'Ben: "Du Lichtzauberin!"',
  ),
  (
    id: 'spooky-fence',
    source: 'written',
    tone: 'spooky',
    backdrop: 'sea-animals-in-tanks',
    roles: ['Krake', 'Krebs', 'Seestern'],
    text: 'Erzähler: Im Aquarium wird es dunkel, nur das Wasser schimmert grün. Krebs '
        '(flüstert): "Hast du das gehört? Da klopft etwas an die Scheibe." Krake: '
        '"Ich schaue mit allen acht Armen nach." Seestern: "Hu, mir ist ganz '
        'gruselig."',
  ),
  (
    id: 'bedtime',
    source: 'written',
    tone: 'calm',
    backdrop: 'boy-in-the-kitchen',
    roles: ['Ben', 'Mieze'],
    text: 'Erzähler: Draußen scheint der Mond durch das Küchenfenster. Ben gähnt und '
        'trinkt seine warme Milch. Ben: "Gute Nacht, Mieze." Mieze: "Schnurr, gute '
        'Nacht, Ben." Erzähler: Die Lampe wird leiser und leiser, bis nur noch der '
        'Mond leuchtet.',
  ),
  (
    id: 'dance',
    source: 'written',
    tone: 'funny',
    backdrop: 'pony-under-a-rainbow',
    roles: ['Pony', 'Sonne'],
    text: 'Erzähler: Die Sonne lacht über der Wiese. Pony: "Heute tanze ich unter dem '
        'Regenbogen!" Erzähler: Das Pony hüpft von links nach rechts und stolpert '
        'über eine Blume. Sonne: "Hoppla! Noch einmal, mit Schwung!" Pony: "Tralala, '
        'ich bin ein Tanzpony!"',
  ),
  (
    id: 'balloon-ride',
    source: 'written',
    tone: 'exciting',
    backdrop: 'painted-elephant-with-balloons',
    roles: ['Emil', 'Vogel'],
    text: 'Erzähler: Emil der Elefant hält fünf bunte Ballons. Ein Windstoß kommt, und '
        'seine Füße heben vom Boden ab. Emil: "Hilfe, ich fliege!" Vogel: "Halt dich '
        'fest, ich zeige dir den Weg zurück!" Erzähler: Die Ballons tragen Emil hoch '
        'über das Gras.',
  ),
  (
    id: 'dog-song',
    source: 'written',
    tone: 'sadHopeful',
    backdrop: 'dog-on-a-rug-sideways',
    roles: ['Bello'],
    text: 'Erzähler: Bello liegt auf seinem Teppich, der Napf ist leer und der Ball '
        'verschwunden. Bello: "Niemand spielt heute mit mir." Erzähler: Da rollt der '
        'Ball langsam unter dem Sofa hervor. Bello: "Da bist du ja! Vielleicht wird '
        'es doch noch ein schöner Tag."',
  ),
  (
    id: 'grey-day',
    source: 'written',
    tone: 'unbearablyBoring',
    backdrop: 'dog-on-a-rug-sideways',
    roles: ['Bello'],
    text: 'Erzähler: Bello liegt auf dem Teppich. Bello: "Ich zähle die Streifen. Eins. '
        'Zwei. Drei." Erzähler: Draußen ist es grau. Der Knochen liegt da, wo er '
        'gestern lag. Bello: "Vier. Fünf. Immer noch fünf Streifen."',
  ),
  (
    id: 'magic-burst',
    source: 'written',
    tone: 'dreamy',
    backdrop: 'Demo meadow',
    roles: ['Fuchs', 'Eule', 'Igel'],
    text: 'Erzähler: Die Eule hebt ihren Zauberstab. Eule: "Eins, zwei, drei – '
        'Sternenzauber herbei!" Erzähler: Ein Funkenregen sprüht aus dem Stab und '
        'regnet glitzernd auf den Igel. Igel: "Oh! Ich glitzere ja überall!" Fuchs: '
        '"Du leuchtest wie ein kleiner Stern!"',
  ),
  (
    id: 'sunset',
    source: 'written',
    tone: 'calm',
    backdrop: 'Demo meadow',
    roles: ['Fuchs', 'Eule', 'Igel'],
    text: 'Erzähler: Die Sonne geht hinter dem Hügel unter, der Himmel wird orange und '
        'rosa. Fuchs: "Schau, wie schön der Himmel leuchtet." Igel: "Bald ist es Zeit '
        'nach Hause zu gehen." Eule: "Ich wache gleich erst richtig auf."',
  ),
  (
    id: 'moonlit',
    source: 'written',
    tone: 'spooky',
    backdrop: 'Demo meadow',
    roles: ['Fuchs', 'Eule', 'Igel'],
    text: 'Erzähler: Der große Vollmond scheint auf die Wiese, alles ist still. Igel '
        '(flüstert): "Da hinten bewegt sich etwas." Eule: "Hu-huu, keine Angst, ich '
        'sehe nach." Erzähler: Das Mondlicht fällt genau auf den Igel.',
  ),
  (
    id: 'snowstorm',
    source: 'written',
    tone: 'exciting',
    backdrop: 'Demo meadow',
    roles: ['Fuchs', 'Eule', 'Igel'],
    text: 'Erzähler: Mitten im Winter zieht ein Schneesturm auf, der Wind pfeift. '
        'Fuchs: "Schnell, wir müssen die Höhle finden, bevor alles weiß ist!" Igel: '
        '"Ich sehe nichts mehr vor lauter Flocken!" Eule: "Folgt mir, ich kenne den Weg!"',
  ),
];

/// The twelve scenes, all written.
List<LookScene> lookScenes() => writtenScenes;

/// The renderers the writer may pick a variant for.
const variantRenderers = [
  'lightning',
  'clouds',
  'rain',
  'snow',
  'stars',
  'sun',
  'moon',
  'rainbow'
];

/// The instructions (system message): what each axis does, its ids with the writer hints, the
/// variants, the toolkit's presets and ranges, and the rules. [tightened] adds round 2's rules.
String toolkitInstructions(LookCatalog lib, {bool tightened = false}) {
  String list(DefinitionAxis axis) => [
        for (final id in lib.ids(axis))
          '- $id: ${lib.find(axis, id)!.writerHint}'
      ].join('\n');
  final variants = [
    for (final r in variantRenderers)
      '- $r: ${[
        for (final id in lib.variantIds(r))
          '$id (${lib.find(DefinitionAxis.variant, id)!.writerHint})'
      ].join('; ')}'
  ].join('\n');
  final presets = [
    for (final id in lib.ids(DefinitionAxis.toolkit))
      '- $id: ${lib.find(DefinitionAxis.toolkit, id)!.writerHint} '
          '${jsonEncode(lib.find(DefinitionAxis.toolkit, id)!.json['wash'] ?? lib.find(DefinitionAxis.toolkit, id)!.json['particles'])}'
  ].join('\n');
  return '''
You dress one scene of a children's paper-puppet theater with light and colour. You get the
scene's text, its story tone and its roles (the characters on stage). Choose the scene's look
from the ids below and, if the scene asks for it, up to two uses of the effect toolkit.

Time of day (time):
${list(DefinitionAxis.time)}
nightStrength: soft, normal or strong (only matters for night and moonlitNight; use normal otherwise).

Season:
${list(DefinitionAxis.season)}

Weather:
${list(DefinitionAxis.weather)}

Mood look (colours the whole scene):
${list(DefinitionAxis.mood)}

Effect variants per renderer ("auto" lets the mood and weather pick; name one only when the
scene needs that one):
$variants

Magic glow on a character (hint: warm, golden, white, silver, blue, green, pink, purple, red,
changing; "none" for no glow): only for something magical, glowing or special about one role.
rainbow: true only if the scene shows or talks about a rainbow.

Effect toolkit (washes: a colour wash; particles: custom particles). Presets with their values:
$presets
A wash: colours 2–5 hex colours "#RRGGBB"; region stage, sky, ground or target (around the role
in "target"); motion still, drift, pulse or cycle; blend tint, glow or shade; strength 0–0.6
(tint), 0–0.5 (glow), 0–0.45 (shade); speed 0–12 cycles a minute.
Particles: shape star, dot, scrap, heart, leaf, drop, flake, spark or sprite (little copies of
the role in "from"); colours 0–5 hex colours; source role, point, edgeTop, edgeLeft, edgeRight,
edgeBottom; from: the role they start at ("" for an edge); to: the role they fly to ("" for none);
speed 10–900 stage units a second (the stage is 1600 wide, 900 high); directionDeg 0–360 (0 right, 90
down, 270 up; -1 when they fly to "to" or from an edge); rate 1–60 a second; reach 40–2400;
spread 0–360 degrees; gravity -600 to 1200 (negative rises); size 10–140 (sprite at most 90);
burst true for one burst, false for a stream of a few seconds.
Start from a preset ("preset": its id) and change its values to fit, or use "custom".
Use the toolkit only where the text shows something the looks above can't (a spell, a burst of
joy, leaves blowing in); most scenes need none. washes and particles together: at most two.
${tightened ? '''
Rules learned from the first round:
- "neutral" weather switches off every look, the mood's colours too: use it only when the text
  asks for the drawing exactly as it is. Indoors or in fair weather use "clear".
- A storm or thunder in the text is "stormy"; rain without thunder is "rainy".
- Don't repeat with the toolkit what the looks already do: sunrise and sunset already colour the
  sky (no sky wash), a season already colours the stage, a magic glow already lights its
  character (no wash on the same character).
- lightOn: the role the moonlight (moonlitNight) or the low evening sun (sunset) falls on, ""
  for none.
- Name a variant only when the text asks for it; otherwise "auto".
- Particles from a role fly up (directionDeg 270) or to a role; a wash stays at strength 0.4 or
  below.
''' : ''}
Answer with the JSON object only; "why" in one short English sentence.''';
}

/// The answer's JSON Schema (the portable subset: closed objects, every field required).
Map<String, Object?> toolkitSchema(LookCatalog lib, List<String> roles,
    {bool tightened = false}) {
  Map<String, Object?> str([List<String>? values]) =>
      {'type': 'string', if (values != null) 'enum': values};
  const num = {'type': 'number'};
  Map<String, Object?> obj(Map<String, Object?> properties) => {
        'type': 'object',
        'properties': properties,
        'required': [...properties.keys],
        'additionalProperties': false,
      };
  final who = ['', ...roles];
  final colours = {'type': 'array', 'items': str()};
  return obj({
    'time': str(lib.ids(DefinitionAxis.time)),
    'nightStrength': str([for (final n in NightStrength.values) n.name]),
    'season': str(lib.ids(DefinitionAxis.season)),
    'weather': str(lib.ids(DefinitionAxis.weather)),
    'mood': str(lib.ids(DefinitionAxis.mood)),
    'variants': obj({
      for (final r in variantRenderers) r: str(['auto', ...lib.variantIds(r)]),
    }),
    'rainbow': {'type': 'boolean'},
    if (tightened) 'lightOn': str(who),
    'magicGlow': obj({
      'target': str(who),
      'hint': str(['none', for (final h in _hints) h]),
    }),
    'washes': {
      'type': 'array',
      'items': obj({
        'preset': str([
          'custom',
          for (final id in lib.ids(DefinitionAxis.toolkit))
            if (id.startsWith('wash.')) id
        ]),
        'colours': colours,
        'region': str([for (final r in WashRegion.values) r.name]),
        'motion': str([for (final m in WashMotion.values) m.name]),
        'blend': str([for (final b in WashBlend.values) b.name]),
        'strength': num,
        'speed': num,
        'target': str(who),
        'why': str(),
      }),
    },
    'particles': {
      'type': 'array',
      'items': obj({
        'preset': str([
          'custom',
          for (final id in lib.ids(DefinitionAxis.toolkit))
            if (id.startsWith('particles.')) id
        ]),
        'shape': str([for (final s in ToolkitShape.values) s.name]),
        'colours': colours,
        'source': str([
          for (final s in ParticleSource.values)
            if (s != ParticleSource.light) s.name
        ]),
        'from': str(who),
        'to': str(who),
        'speed': num,
        'directionDeg': num,
        'rate': num,
        'reach': num,
        'spread': num,
        'gravity': num,
        'size': num,
        'burst': {'type': 'boolean'},
        'why': str(),
      }),
    },
    'why': str(),
  });
}

const _hints = [
  'warm',
  'golden',
  'white',
  'silver',
  'blue',
  'green',
  'pink',
  'purple',
  'red',
  'changing'
];

/// The request for one scene.
AiRequest toolkitRequest(LookCatalog lib, LookScene scene,
        {bool tightened = false}) =>
    AiRequest(
      slot: AiModelSlot.story,
      instructions: toolkitInstructions(lib, tightened: tightened),
      parts: [
        AiText('Story tone: ${scene.tone}\n'
            'Roles on stage: ${scene.roles.join(', ')}\n'
            'Scene:\n${scene.text}'),
      ],
      schemaName: 'scene_look',
      jsonSchema: toolkitSchema(lib, scene.roles, tightened: tightened),
      maxOutputTokens: 1200,
    );

/// What the automatic scoring found in one answer.
final class LookScore {
  bool valid = false;
  int unknownIds = 0;
  int outOfRange = 0;
  int badColours = 0;
  int toolUses = 0;
  bool tooManyTools = false;
  bool moodFitsTone = false;
  bool weatherFitsTone = false;
  final List<String> problems = [];

  /// Valid, ids known, within the ranges, at most two toolkit uses.
  bool get clean =>
      valid &&
      unknownIds == 0 &&
      outOfRange == 0 &&
      badColours == 0 &&
      !tooManyTools;
}

/// The tones' default mood looks and weathers (docs/evaluations/looks.md, "Defaults per tone").
const toneMood = {
  'funny': 'cheerful',
  'exciting': 'exciting',
  'calm': 'calm',
  'spooky': 'spooky',
  'sadHopeful': 'sadHopeful',
  'serious': 'serious',
  'dreamy': 'dreamy',
  'unbearablyBoring': 'boring',
};
const toneWeather = {
  'funny': {'sunny'},
  'exciting': {'clear', 'stormy', 'rainy', 'snowy'},
  'calm': {'clear'},
  'spooky': {'foggy', 'cloudy', 'clear'},
  'sadHopeful': {'cloudy', 'rainy', 'sunny'},
  'serious': {'clear', 'cloudy'},
  'dreamy': {'foggy', 'clear'},
  'unbearablyBoring': {'cloudy'},
};

/// Scores [answer] for [scene] (Decision 5).
LookScore scoreLook(
    LookCatalog lib, LookScene scene, Map<String, Object?> answer) {
  final s = LookScore();
  bool known(DefinitionAxis axis, Object? id) {
    final ok = id is String && lib.find(axis, id) != null;
    if (!ok) {
      s.unknownIds++;
      s.problems.add('unknown ${axis.name} $id');
    }
    return ok;
  }

  try {
    known(DefinitionAxis.time, answer['time']);
    known(DefinitionAxis.season, answer['season']);
    known(DefinitionAxis.weather, answer['weather']);
    known(DefinitionAxis.mood, answer['mood']);
    final variants = answer['variants']! as Map<String, Object?>;
    for (final r in variantRenderers) {
      final v = variants[r];
      if (v != 'auto' && lib.variant(r, v as String?)?.id != v) {
        s.unknownIds++;
        s.problems.add('unknown $r variant $v');
      }
    }
    void range(String what, Object? value, double min, double max) {
      final v = (value as num?)?.toDouble();
      if (v == null || v < min || v > max) {
        s.outOfRange++;
        s.problems.add('$what $value outside $min..$max');
      }
    }

    void colours(Object? list, int min, int max) {
      final l = list! as List;
      if (l.length < min || l.length > max) {
        s.outOfRange++;
        s.problems.add('${l.length} colours (want $min–$max)');
      }
      for (final c in l) {
        if (c is! String || !RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(c)) {
          s.badColours++;
          s.problems.add('colour $c');
        }
      }
    }

    final washes = answer['washes']! as List;
    final particles = answer['particles']! as List;
    for (final raw in washes) {
      final w = raw! as Map<String, Object?>;
      colours(w['colours'], 2, 5);
      final blend = WashBlend.values.byName(w['blend']! as String);
      range(
          'wash strength', w['strength'], 0, ColourWashSpec.maxStrength(blend));
      range('wash speed', w['speed'], 0, 12);
      if (w['region'] == 'target' && !scene.roles.contains(w['target'])) {
        s.problems.add('wash target "${w['target']}" is no role');
      }
    }
    for (final raw in particles) {
      final p = raw! as Map<String, Object?>;
      colours(p['colours'], 0, 5);
      range('speed', p['speed'], ParticleSpec.speedRange.min,
          ParticleSpec.speedRange.max);
      final dir = (p['directionDeg'] as num?)?.toDouble();
      if (dir != -1) range('directionDeg', dir, 0, 360);
      range('rate', p['rate'], ParticleSpec.rateRange.min,
          ParticleSpec.rateRange.max);
      range('reach', p['reach'], ParticleSpec.reachRange.min,
          ParticleSpec.reachRange.max);
      range('spread', p['spread'], 0, 360);
      range('gravity', p['gravity'], ParticleSpec.gravityRange.min,
          ParticleSpec.gravityRange.max);
      range(
          'size',
          p['size'],
          ParticleSpec.sizeRange.min,
          p['shape'] == 'sprite'
              ? ParticleSpec.maxSpriteSize
              : ParticleSpec.sizeRange.max);
    }
    s
      ..toolUses = washes.length + particles.length
      ..tooManyTools = washes.length + particles.length > 2
      ..moodFitsTone = answer['mood'] == toneMood[scene.tone]
      ..weatherFitsTone =
          toneWeather[scene.tone]?.contains(answer['weather']) ?? false
      ..valid = true;
    if (s.tooManyTools) s.problems.add('${s.toolUses} toolkit uses');
  } on Object catch (e) {
    s
      ..valid = false
      ..problems.add('not readable: $e');
  }
  return s;
}

/// The answer in the looks lab's format (`LOOKS_ANSWER`), its scene's roles first.
Map<String, Object?> labLook(LookScene scene, Map<String, Object?> answer) => {
      'time': answer['time'],
      'nightStrength': answer['nightStrength'],
      'season': answer['season'],
      'weather': answer['weather'],
      'mood': answer['mood'],
      'variants': {
        for (final MapEntry(:key, :value)
            in (answer['variants']! as Map<String, Object?>).entries)
          if (value != 'auto') key: value,
      },
      'rainbow': answer['rainbow'],
      if (answer['lightOn'] case final String on when on.isNotEmpty)
        'lightOn': on,
      'roles': scene.roles,
      if ((answer['magicGlow']! as Map)['hint'] != 'none')
        'magicGlow': answer['magicGlow'],
      'toolkit': [
        for (final raw in answer['washes']! as List)
          {
            'wash': {...(raw! as Map<String, Object?>)}
              ..remove('why')
              ..remove('preset')
              ..remove('target'),
            'target': (raw as Map)['target'],
            'why': raw['why'],
          },
        for (final raw in answer['particles']! as List)
          {
            'particles': {
              ...(raw! as Map<String, Object?>),
              if ((raw as Map)['directionDeg'] == -1) 'directionDeg': null,
            }
              ..remove('why')
              ..remove('preset')
              ..remove('from')
              ..remove('to'),
            'from': raw['from'] == '' ? null : raw['from'],
            'to': raw['to'] == '' ? null : raw['to'],
            'why': raw['why'],
          },
      ],
    };

/// One model's run over the scenes.
final class ToolkitRun {
  ToolkitRun(this.model, this.round);

  final String model;
  final int round;
  final answers = <String, Map<String, Object?>>{};
  final scores = <String, LookScore>{};
  final failures = <String, String>{};
  double costUsd = 0;
  final times = <int>[];
}

final class ToolkitEvalConfig {
  ToolkitEvalConfig({
    required this.apiKey,
    required this.outDir,
    this.budgetUsd = 0.50,
    this.round = 1,
    this.models = toolkitModels,
  });

  final String apiKey;
  final String outDir;
  final double budgetUsd;

  /// 1: the first instructions; 2: the tightened ones.
  final int round;
  final List<({String id, String effort})> models;
}

/// What a scene's send may cost at most (Haiku 5.5: ~4k tokens in, 1.2k out).
const _reserveUsd = 0.012;

final class _Consent implements ConsentCheck {
  const _Consent();

  @override
  Future<bool> hasCurrentConsent() async => true;
}

final class _Key implements KeyStore {
  const _Key(this._key);

  final String _key;

  @override
  Future<String?> read() async => _key;

  @override
  Future<void> write(String key) => throw UnsupportedError('read only');

  @override
  Future<void> delete() => throw UnsupportedError('read only');
}

final class _Model implements ModelChoice {
  const _Model(this.model);

  final String model;

  @override
  Future<String> modelFor(AiModelSlot slot) async => model;
}

/// The library the eval asks from: the theater's definitions (`assets/theater/looks/`).
LookCatalog toolkitLibrary() => lookCatalogOf({
      for (final f in lookFileNames)
        f: File('$lookAssetDir/$f').readAsStringSync(),
    });

/// Runs every model over the scenes within the budget; writes the raw answers and the lab's
/// answer files.
Future<List<ToolkitRun>> runToolkitEvaluation(ToolkitEvalConfig config,
    {required RecordingClient Function() http,
    void Function(String line)? progress}) async {
  final say = progress ?? (_) {};
  final lib = toolkitLibrary();
  final scenes = lookScenes();
  final runs = <ToolkitRun>[];
  var spent = 0.0;
  for (final m in config.models) {
    final client = http();
    final gateway = PolicyGateway(
      consent: const _Consent(),
      keys: _Key(config.apiKey),
      models: _Model(m.id),
      provider: OpenAiCompatibleProvider(
          http: client, reasoningEffort: (_, __) async => m.effort),
    );
    final run = ToolkitRun(m.id, config.round);
    runs.add(run);
    try {
      for (final scene in scenes) {
        if (spent + _reserveUsd > config.budgetUsd) {
          run.failures[scene.id] = 'skipped: budget';
          continue;
        }
        final watch = Stopwatch()..start();
        try {
          final result = await gateway.complete(
              toolkitRequest(lib, scene, tightened: config.round > 1));
          final answer = result.json;
          run.answers[scene.id] = answer;
          run.scores[scene.id] = scoreLook(lib, scene, answer);
          final cost = client.last.costUsd ?? result.usage.costUsd ?? 0;
          run.costUsd += cost;
          spent += cost;
        } on AiFailure catch (failure) {
          run.failures[scene.id] = failure.runtimeType.toString();
          final cost = client.last.costUsd ?? 0;
          run.costUsd += cost;
          spent += cost;
        }
        run.times.add(watch.elapsedMilliseconds);
        say('${m.id} r${config.round} ${scene.id}: '
            '${run.failures[scene.id] ?? (run.scores[scene.id]!.clean ? 'clean' : run.scores[scene.id]!.problems.join('; '))} '
            '(spent \$${spent.toStringAsFixed(4)})');
      }
    } finally {
      client.close();
    }
    if (client.privacyViolations > 0) {
      throw StateError('a request went without data_collection: deny');
    }
    _write(config, run, scenes);
  }
  return runs;
}

String _slug(String model) => model.replaceAll('/', '-');

void _write(ToolkitEvalConfig config, ToolkitRun run, List<LookScene> scenes) {
  const encoder = JsonEncoder.withIndent('  ');
  final base = '${config.outDir}/${_slug(run.model)}-r${run.round}';
  File('$base.answers.json')
    ..createSync(recursive: true)
    ..writeAsStringSync('${encoder.convert({
          'model': run.model,
          'round': run.round,
          'costUsd': run.costUsd,
          'scenes': {
            for (final s in scenes)
              s.id: {
                'tone': s.tone,
                'answer': run.answers[s.id],
                'failure': run.failures[s.id],
                'problems': run.scores[s.id]?.problems,
              },
          },
        })}\n');
  File('$base.lab.json').writeAsStringSync('${encoder.convert({
        'model': '${run.model}-r${run.round}',
        'scenes': [
          for (final s in scenes)
            if (run.answers[s.id] case final a?)
              {
                'scene': s.id,
                'backdrop': s.backdrop,
                'look': labLook(s, a),
              },
        ],
      })}\n');
}

/// The report's table rows for [runs].
String toolkitReport(List<ToolkitRun> runs) {
  final b = StringBuffer()
    ..writeln(
        '| Model | Round | Answers | Clean | Out of range | Unknown ids | '
        'Toolkit uses | Mood = tone | Weather fits tone | Cost (USD) | Median ms |')
    ..writeln('|---|---|---|---|---|---|---|---|---|---|---|');
  for (final r in runs) {
    final scores = r.scores.values;
    final times = [...r.times]..sort();
    b.writeln('| ${r.model} | ${r.round} | ${r.answers.length}/'
        '${r.answers.length + r.failures.length} | '
        '${scores.where((s) => s.clean).length} | '
        '${scores.fold(0, (a, s) => a + s.outOfRange)} | '
        '${scores.fold(0, (a, s) => a + s.unknownIds)} | '
        '${scores.fold(0, (a, s) => a + s.toolUses)} | '
        '${scores.where((s) => s.moodFitsTone).length} | '
        '${scores.where((s) => s.weatherFitsTone).length} | '
        '${r.costUsd.toStringAsFixed(4)} | '
        '${times.isEmpty ? '-' : times[times.length ~/ 2]} |');
  }
  return b.toString();
}
