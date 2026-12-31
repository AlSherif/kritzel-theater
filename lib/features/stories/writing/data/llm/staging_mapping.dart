// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show LightTags;

import '../../../ai_wishes/ai_wishes_model.dart' show AiWishKind;
import '../../../script/script.dart';
import '../../../playwright/playwright_model.dart' show moodLooks;
import '../../domain/story_request.dart';
import 'staging_format.dart';
import 'effect_mapping.dart' show stateOf;
import 'story_llm_format.dart' show variantEffectIds;

// The staging part of the writer's answer (plan writer-looks, Decisions 2 and 8): read as
// written, mapped to format v5 (the story's and the scenes' looks, transitions, lighting steps,
// targets and toolkit specs) and written back for a change round. What the format can't hold is
// played the nearest valid way and counted as a need; a target or look id the answer gets wrong
// is a hint for the repair round, never a reason to drop the story: a well-formed id the
// definitions don't know is kept and plays as its axis's neutral look.

// ---------------------------------------------------------------------------------------------
// Reading.

/// A transition object as written.
final class DraftTransition {
  const DraftTransition(
      {this.kind,
      this.pace,
      this.colour,
      this.edge,
      this.toward,
      this.unknown = const []});

  final String? kind, pace, colour, edge, toward;

  /// Words of a transition's text that name nothing (the mapping reports them).
  final List<String> unknown;

  /// An older answer's one word (`fade`, `cut`, `pan`): nothing but the kind.
  bool get olderWord =>
      pace == null &&
      colour == null &&
      edge == null &&
      toward == null &&
      unknown.isEmpty &&
      const {'fade', 'cut', 'pan'}.contains(kind);
}

/// A scene's look as written.
final class DraftLook {
  DraftLook(
      {this.weather = '',
      this.time = '',
      this.timeStrength,
      this.mood = '',
      this.season = '',
      this.lightOn = '',
      this.lightSources,
      this.skyBodies,
      List<String> variants = const [],
      List<String> plain = const []})
      : variants = List.unmodifiable(variants),
        plain = List.unmodifiable(plain);

  final String weather, time, mood, season, lightOn;
  final String? timeStrength, lightSources, skyBodies;
  final List<String> variants;

  /// Ids of the look's words without an axis; the request's looks say which axis each is.
  final List<String> plain;
}

/// A colour wash of the toolkit as written.
final class DraftWash {
  DraftWash(this.json);

  final Map<Object?, Object?> json;
  String get name => _str(json['name']);
}

/// Custom particles of the toolkit as written.
final class DraftParticles {
  DraftParticles(this.json);

  final Map<Object?, Object?> json;
  String get name => _str(json['name']);
}

/// The story's staging as written: its mood look, season, opening and closing.
final class DraftStaging {
  const DraftStaging(
      {this.moodLook = '',
      this.season = '',
      this.opening,
      this.closing,
      this.staged = false});

  final String moodLook, season;
  final DraftTransition? opening, closing;

  /// Whether the answer has the staging fields at all (format 2), even blank: an older
  /// answer has none, and a change round then keeps the story's.
  final bool staged;
}

String _str(Object? v) => v is String ? v.trim() : '';

/// [value] as a transition: its words ("iris slow night dreamy", "paperWipe quick paper
/// crisp left"; the kind first, the others in any order), an object of them, or an older
/// answer's one word (`fade`, `cut`, `pan`).
DraftTransition? readTransition(Object? value) => switch (value) {
      final String text => _transitionOfWords(text),
      final Map<Object?, Object?> m => () {
          final r = AnswerReader(
              {for (final MapEntry(:key, :value) in m.entries) '$key': value});
          return DraftTransition(
            kind: r.text('kind'),
            pace: r.text('pace'),
            colour: r.text('colour'),
            edge: r.text('edge'),
            toward: r.text('toward'),
          );
        }(),
      _ => null,
    };

const _transitionFillers = {'from', 'to', 'toward', 'towards'};
const _oppositeSides = {
  'left': 'right',
  'right': 'left',
  'top': 'bottom',
  'bottom': 'top',
};

DraftTransition? _transitionOfWords(String text) {
  final words = text.trim().split(RegExp(r'[\s,;/]+'))
    ..removeWhere((w) => w.isEmpty);
  if (words.isEmpty) return null;
  // "from right" is a wipe toward the left; "to", "toward" and "from" are no words of their
  // own (plan writer-lights, round 1: a model wrote "paperWipe normal night soft from right").
  for (var i = 1; i < words.length; i++) {
    if (!_transitionFillers.contains(words[i])) continue;
    final from = words[i] == 'from';
    words.removeAt(i);
    if (from && i < words.length) {
      words[i] = _oppositeSides[words[i]] ?? words[i];
    }
    i--;
  }
  String? of(List<String> names) =>
      words.skip(1).where(names.contains).firstOrNull;
  final known = {
    ...transitionPaces,
    ...transitionColours,
    ...transitionEdges,
    ...transitionSides,
  };
  return DraftTransition(
    kind: words.first,
    pace: of(transitionPaces),
    colour: of(transitionColours),
    edge: of(transitionEdges),
    toward: of(transitionSides),
    unknown: [
      for (final w in words.skip(1))
        if (!known.contains(w)) w
    ],
  );
}

/// The settings text of a toolkit entry ("colours #FFD1F0 #C9B8FF; motion cycle; speed 2")
/// as the entry's fields; a word it doesn't know is kept under its own key, so the mapping
/// reports it.
Map<String, Object?> settingsOf(String text) {
  const aliases = {
    'colors': 'colours',
    'colour': 'colours',
    'color': 'colours',
    'angle': 'angleDeg',
    'direction': 'directionDeg',
  };
  final out = <String, Object?>{};
  for (final part in text.split(';')) {
    final words = part.trim().split(RegExp(r'[\s=:,]+'))
      ..removeWhere((w) => w.isEmpty);
    if (words.isEmpty) continue;
    final key = aliases[words.first] ?? words.first;
    final values = words.skip(1).toList();
    out[key] = switch (key) {
      'colours' => values,
      'burst' =>
        values.isEmpty || const {'yes', 'true', 'on'}.contains(values.first),
      _ when values.length == 1 => num.tryParse(values.first) ?? values.first,
      _ => values.join(' '),
    };
  }
  return out;
}

Map<Object?, Object?> _entry(Map<Object?, Object?> json) => {
      ...json,
      if (json['settings'] case final String text) ...settingsOf(text),
    };

/// [value] as a scene's look: its words ("clear moonlitNight soft lightOn:mimi"), or an object
/// of its fields; null when the answer has none (an older answer).
DraftLook? readLook(Object? value) {
  if (value is String) return _lookOfWords(value);
  if (value is! Map) return null;
  String s(String key) => _str(value[key]);
  return DraftLook(
    weather: s('weather'),
    time: s('time'),
    timeStrength: s('timeStrength'),
    mood: s('mood'),
    season: s('season'),
    lightOn: s('lightOn'),
    lightSources: s('lightSources'),
    skyBodies: s('skyBodies'),
    variants: [
      if (value['variants'] case final List list)
        for (final v in list)
          if (_str(v) case final id when id.isNotEmpty) id,
    ],
  );
}

DraftLook? _lookOfWords(String text) {
  var weather = '', time = '', mood = '', season = '', lightOn = '';
  String? strength, lightSources, skyBodies;
  final variants = <String>[], plain = <String>[];
  for (final token in text.trim().split(RegExp(r'[\s,;]+'))) {
    if (token.isEmpty) continue;
    final colon = token.indexOf(':');
    final key = colon < 0 ? null : token.substring(0, colon);
    final value = colon < 0 ? token : token.substring(colon + 1);
    switch ((key, value)) {
      case (null, 'lightsOff'):
        lightSources = 'off';
      case (null, 'lightsOn'):
        lightSources = 'auto';
      case (null, 'asDrawn'):
        skyBodies = 'asDrawn';
      case (null, 'soft' || 'normal' || 'strong'):
        strength = value;
      case ('weather', _):
        weather = value;
      case ('time', _):
        time = value;
      case ('mood', _):
        mood = value;
      case ('season', _):
        season = value;
      case ('timeStrength' || 'strength', _):
        strength = value;
      case ('lightOn', _):
        lightOn = value;
      case ('lightSources', _):
        lightSources = value;
      case ('skyBodies', _):
        skyBodies = value;
      case ('variant' || 'variants', _):
        variants.add(value);
      case (null, _) when value.contains('.'):
        variants.add(value);
      case _:
        plain.add(key == null ? value : token);
    }
  }
  return DraftLook(
      weather: weather,
      time: time,
      timeStrength: strength,
      mood: mood,
      season: season,
      lightOn: lightOn,
      lightSources: lightSources,
      skyBodies: skyBodies,
      variants: variants,
      plain: plain);
}

/// The toolkit lists of a scene.
List<DraftWash> readWashes(Object? value) => [
      if (value is List)
        for (final w in value)
          if (w is Map) DraftWash(_entry(w)),
    ];
List<DraftParticles> readParticles(Object? value) => [
      if (value is List)
        for (final p in value)
          if (p is Map) DraftParticles(_entry(p)),
    ];

/// The story's staging fields of [json].
DraftStaging readStaging(Map<String, Object?> json) => DraftStaging(
      moodLook: _str(json['moodLook']),
      season: _str(json['season']),
      opening: readTransition(json['opening']),
      closing: readTransition(json['closing']),
      staged: const ['moodLook', 'season', 'opening', 'closing']
          .any(json.containsKey),
    );

// ---------------------------------------------------------------------------------------------
// Mapping.

/// What the staging mapping reports: format needs (played the nearest valid way) and hints for
/// the repair round (a target the scene doesn't have, a malformed id), neither blocking; and
/// what the AI asked for that the app lacks ([wish]: a kind and the word as written, filtered
/// later by the writer; plan ai-wishes-and-test-stories).
final class StagingReport {
  StagingReport(this.need, this.hint, [this.wish = _noWish]);

  final void Function(String) need;
  final void Function(String) hint;
  final void Function(AiWishKind kind, String? word) wish;

  static void _noWish(AiWishKind kind, String? word) {}
}

/// A look id as written, tidied (`Sunny` → `sunny`, `moonlit night` → `moonlitNight`); null
/// when blank or when it can't be one ([report]ed as a hint).
LookId? lookIdOf(String written, String what, StagingReport report) {
  final text = written.trim();
  if (text.isEmpty) return null;
  final parts = text.split('.');
  String camel(String p) {
    final words = p.trim().split(RegExp(r'[\s_-]+'));
    final joined = [
      for (final (i, w) in words.indexed)
        if (w.isNotEmpty)
          i == 0
              ? w.toLowerCase() == w
                  ? w
                  : '${w[0].toLowerCase()}${w.substring(1)}'
              : '${w[0].toUpperCase()}${w.substring(1)}',
    ].join();
    return joined;
  }

  final id = parts.map(camel).join('.');
  if (LookId.isWellFormed(id)) return LookId(id);
  report.hint('"$written" is not a $what id: use one of the listed ids');
  return null;
}

/// The story's look from [staging]: its mood look (the answer's, else the tone's, else the
/// story mood's) and season.
StoryLook storyLookOf(DraftStaging staging, StoryRequest request,
    StoryMood mood, StagingReport report) {
  final moodLook = lookIdOf(staging.moodLook, 'mood look', report) ??
      request.startLooks?.mood ??
      moodLooks[mood] ??
      LookIds.noMood;
  final season = lookIdOf(staging.season, 'season', report) ?? LookIds.noSeason;
  return StoryLook(mood: moodLook, season: season);
}

StageDirection? _side(String? word) => switch (word) {
      'left' => StageDirection.left,
      'right' => StageDirection.right,
      'top' => StageDirection.up,
      'bottom' => StageDirection.down,
      _ => null,
    };

T _named<T extends Enum>(List<T> values, String? word, T fallback, String what,
    StagingReport report, AiWishKind wish) {
  if (word == null || word.isEmpty) return fallback;
  for (final v in values) {
    if (v.name == word) return v;
  }
  report.need('a $what "$word"');
  report.wish(wish, word);
  return fallback;
}

/// The [Change] a transition object names, from [fallback]'s values where it says nothing;
/// a cut or pan (only a scene's transition) is [fallback] with a need.
Change changeOf(DraftTransition? t, Change fallback, StagingReport report,
    {bool between = true}) {
  if (t == null) return fallback;
  for (final word in t.unknown) {
    report.need('a transition word "$word"');
    report.wish(AiWishKind.transition, word);
  }
  final kind = switch (t.kind) {
    'cut' || 'pan' => null,
    final k => _named(ChangeKind.values, k, fallback.kind, 'change', report,
        AiWishKind.transition),
  };
  if (kind == null) {
    report.need('a ${t.kind} as the opening or closing');
    return fallback;
  }
  if (kind == ChangeKind.crossFade && !between) {
    report.need('a cross-fade as the opening or closing');
  }
  return Change(
    kind: kind == ChangeKind.crossFade && !between ? fallback.kind : kind,
    pace: _named(ChangePace.values, t.pace, fallback.pace, 'pace', report,
        AiWishKind.transition),
    colour: _named(ChangeColour.values, t.colour, fallback.colour, 'colour',
        report, AiWishKind.transition),
    edge: _named(ChangeEdge.values, t.edge, fallback.edge, 'edge', report,
        AiWishKind.transition),
    toward: kind == ChangeKind.paperWipe ? _side(t.toward) : null,
  );
}

/// A scene's transition: a cut, a pan (toward the place's way in) or a change.
SceneTransition sceneTransitionOf(DraftTransition? t, StagingReport report,
    {required StageDirection? wayIn,
    required SceneTransition Function() older}) {
  if (t == null || t.olderWord) return older();
  return switch (t.kind) {
    'cut' => const Cut(),
    'pan' => Pan(toward: wayIn ?? _side(t.toward) ?? StageDirection.right),
    _ => changeOf(t, Change.between, report),
  };
}

/// A scene's look from [look]; a look without a time takes [defaultTime] (what the place's
/// drawn sky bodies suggest, owner 2026-12-31), else the day; [roleOf] names the role the light falls on, [isRole] says
/// whether a word is one of the cast's roles (a `lightOn` that names none is a hint and left
/// out: an unknown role would block the story).
SceneLook sceneLookOf(DraftLook? look, StoryRequest request,
    RoleId? Function(String) roleOf, StagingReport report,
    {required bool Function(String) isRole, LookId? defaultTime}) {
  if (look == null) return SceneLook.plain;
  // Words without an axis: the request's looks say which one; an unknown first word is the
  // weather (kept; `unknownLookIds` names it for the repair round).
  var (weatherWord, timeWord, moodWord, seasonWord) =
      (look.weather, look.time, look.mood, look.season);
  for (final word in look.plain) {
    // A steady state's id or word (`dark:room`, `time:evening`, `evening`; plan
    // effects-round-2) names the time.
    final state =
        _knowsTime(request, word) ? null : stateOf(word, request.effects);
    if (state != null) {
      if (timeWord.isEmpty) timeWord = state.id;
      continue;
    }
    final id = lookIdOf(word, 'look', report);
    if (id == null) continue;
    final axis = [
      LookAxis.weather,
      LookAxis.time,
      LookAxis.mood,
      LookAxis.season
    ].where((a) => request.looks.knows(a, id)).firstOrNull;
    switch (axis) {
      case LookAxis.weather when weatherWord.isEmpty:
        weatherWord = id.id;
      case LookAxis.time when timeWord.isEmpty:
        timeWord = id.id;
      case LookAxis.mood when moodWord.isEmpty:
        moodWord = id.id;
      case LookAxis.season when seasonWord.isEmpty:
        seasonWord = id.id;
      case null when weatherWord.isEmpty:
        weatherWord = id.id;
      default:
        report.hint('the look word "$word" is no weather, time, mood look or '
            'season of the list, or a second one');
    }
  }
  final variants = <String, LookId>{};
  for (final v in look.variants) {
    final id = lookIdOf(v, 'variant', report);
    if (id == null) continue;
    final renderer = id.id.split('.').first;
    if (!id.id.contains('.')) {
      report.hint('variant "$v": name it with its effect, e.g. "rain.drizzle"');
      continue;
    }
    variants[renderer] = id;
  }
  // A time word that is no time look but a state (`evening` → sunset, plan effects-round-2).
  if (timeWord.isNotEmpty && !_knowsTime(request, timeWord)) {
    if (stateOf('time:$timeWord', request.effects) case final state?) {
      timeWord = state.id;
    }
  }
  final weather = lookIdOf(weatherWord, 'weather', report);
  if (weather == null) report.need('a scene without a weather');
  return SceneLook(
    weather: weather ?? request.startLooks?.weather ?? LookIds.clear,
    // The picture's night holds only where the look says no time and no sunshine: a `sunny`
    // scene is a day (sunshine and night exclude each other).
    time: lookIdOf(timeWord, 'time', report) ??
        (weather?.id == 'sunny' ? null : defaultTime) ??
        LookIds.day,
    nightStrength: _named(TimeStrength.values, look.timeStrength,
        TimeStrength.normal, 'time strength', report, AiWishKind.time),
    lightOn: switch (look.lightOn) {
      '' => null,
      final who when isRole(who) => roleOf(who),
      final who => () {
          report.hint('look: "lightOn:$who" names no role of the cast');
          return null;
        }(),
    },
    lightSources:
        look.lightSources == 'off' ? LightSources.off : LightSources.auto,
    skyBodies: look.skyBodies == 'asDrawn' ? SkyBodies.asDrawn : SkyBodies.auto,
    variants: variants,
    mood: lookIdOf(moodWord, 'mood look', report),
    season: lookIdOf(seasonWord, 'season', report),
  );
}

/// Whether [word] is a time look of the request's (exactly, as the writer is asked to write
/// ids).
bool _knowsTime(StoryRequest request, String word) =>
    LookId.isWellFormed(word) &&
    request.looks.knows(LookAxis.time, LookId(word));

/// What a scene's lighting steps resolve against.
final class StagingScene {
  StagingScene({
    required this.request,
    required this.place,
    required this.isRole,
    required this.roleOf,
    required this.figureOfRole,
    required this.washes,
    required this.particles,
    required this.report,
    required this.number,
  });

  final StoryRequest request;
  final StoryPlace? place;

  /// Whether [who] names a role of the cast.
  final bool Function(String who) isRole;

  /// The role [who] names (null: one over the cast's cap, played by nobody).
  final RoleId? Function(String who) roleOf;

  /// The figure a role plays in the scene.
  final FigureRef? Function(RoleId role) figureOfRole;
  final List<DraftWash> washes;
  final List<DraftParticles> particles;
  final StagingReport report;

  /// The scene's number in the answer.
  final int number;

  /// The light sources' kinds of the scene's place.
  late final Set<String> lightKinds = {
    for (final l in place?.lights ?? const <LightTags>[]) lightKindWord(l.kind),
  };
}

/// A light kind as the answer writes it, in lower camel case (`other light`, `Window` →
/// `otherLight`, `window`); a word outside the theater's kinds stays as written, so it is
/// named in a hint.
String _lightWordOfAnswer(String word) {
  final parts = word.trim().split(RegExp(r'[_\s]+'));
  return [
    for (final (i, p) in parts.indexed)
      if (p.isNotEmpty)
        i == 0 ? p.toLowerCase() : '${p[0].toUpperCase()}${p.substring(1)}',
  ].join();
}

final _numbered = RegExp(r'^([A-Za-z_ ]*[A-Za-z_])\s*(\d+)?$');
final _point = RegExp(r'^point(?:\s+(-?[\d.]+)\s*,?\s+(-?[\d.]+))?$');

/// The target [who] names in [scene] (x, y for a bare `point`); null for none (`stage`, "").
LightTarget? targetOf(String who, double x, double y, StagingScene scene,
    {required String where}) {
  final text = who.trim();
  if (text.isEmpty || text == 'stage' || text == 'narrator') return null;
  if (scene.isRole(text)) {
    final role = scene.roleOf(text);
    return role == null ? null : RoleTarget(role);
  }
  if (scene.request.figure(text) case final figure?) {
    return FigureTarget(figure.ref);
  }
  if (_point.firstMatch(text.toLowerCase()) case final m?) {
    final px = double.tryParse(m.group(1) ?? '') ?? x;
    final py = double.tryParse(m.group(2) ?? '') ?? y;
    return PointTarget(StagePoint(
        px.clamp(0.0, 1.0).toDouble(), py.clamp(0.0, 1.0).toDouble()));
  }
  if (_numbered.firstMatch(text) case final m?) {
    final kind = _lightWordOfAnswer(m.group(1)!);
    final n = int.tryParse(m.group(2) ?? '') ?? 1;
    if (LookId.isWellFormed(kind)) {
      if (!lightKindWords.contains(kind) && !scene.lightKinds.contains(kind)) {
        scene.report.hint('scene ${scene.number}, $where: "$who" is no role, '
            'figure, light of the place or point');
      } else if (kind != 'sun' &&
          kind != 'moon' &&
          !scene.lightKinds.contains(kind)) {
        scene.report.hint('scene ${scene.number}, $where: the place has no '
            'light "$kind"');
      }
      return LightSourceTarget(LookId(kind), index: n < 1 ? 0 : n - 1);
    }
  }
  scene.report.hint('scene ${scene.number}, $where: "$who" is no role, '
      'figure, light of the place or point');
  return null;
}

LookStrength _strength(String? word) => switch (word) {
      'soft' => LookStrength.soft,
      'strong' => LookStrength.strong,
      'off' => LookStrength.off,
      _ => LookStrength.normal,
    };

/// A colour id as written (`glow.warm` and `warm` alike); null for "".
LookId? colourOf(String written, StagingReport report) {
  final id = lookIdOf(written, 'colour', report);
  if (id == null) return null;
  final parts = id.id.split('.');
  return LookId(parts.last);
}

/// The [ChangePace] nearest to [seconds] (0: normal).
ChangePace paceOf(double seconds) => seconds <= 0
    ? ChangePace.normal
    : ChangePace.nearest(Duration(milliseconds: (seconds * 1000).round()));

/// A look step's text (`night rainy`, `season:winter`, `lightsOff`) as a [LookStep]; null when
/// it changes nothing.
LookStep? lookStepOf(
    String text, String? strength, double seconds, StagingScene scene,
    {required String where}) {
  final looks = scene.request.looks;
  LookId? weather, time, season, mood;
  LightSources? lights;
  for (final token in text.split(RegExp(r'[\s,;]+'))) {
    if (token.isEmpty) continue;
    if (token == 'lightsOff') {
      lights = LightSources.off;
      continue;
    }
    if (token == 'lightsOn') {
      lights = LightSources.auto;
      continue;
    }
    final colon = token.indexOf(':');
    final axisWord = colon < 0 ? null : token.substring(0, colon);
    final id = lookIdOf(
        colon < 0 ? token : token.substring(colon + 1), 'look', scene.report);
    if (id == null) continue;
    LookAxis? axis = switch (axisWord) {
      'weather' => LookAxis.weather,
      'time' => LookAxis.time,
      'season' => LookAxis.season,
      'mood' => LookAxis.mood,
      _ => null,
    };
    axis ??= [LookAxis.weather, LookAxis.time, LookAxis.mood, LookAxis.season]
        .where((a) => looks.knows(a, id))
        .firstOrNull;
    switch (axis) {
      case LookAxis.weather:
        weather = id;
      case LookAxis.time:
        time = id;
      case LookAxis.season:
        season = id;
      case LookAxis.mood:
        mood = id;
      default:
        scene.report.hint('scene ${scene.number}, $where: "$token" is no '
            'weather, time, mood look or season of the list');
    }
  }
  final strong = _named(TimeStrength.values, strength, TimeStrength.normal,
      'time strength', scene.report, AiWishKind.time);
  final step = LookStep(
    weather: weather,
    time: time,
    nightStrength:
        time != null || strong != TimeStrength.normal ? strong : null,
    season: season,
    mood: mood,
    lightSources: lights,
    pace: paceOf(seconds),
  );
  return step.changesSomething ? step : null;
}

double _num(Map<Object?, Object?> json, String key, double fallback) =>
    switch (json[key]) {
      final num n when n.isFinite => n.toDouble(),
      _ => fallback,
    };

int? _argb(String hex) {
  final m =
      RegExp(r'^#?([0-9a-fA-F]{6})([0-9a-fA-F]{2})?$').firstMatch(hex.trim());
  if (m == null) return null;
  final rgb = int.parse(m.group(1)!, radix: 16);
  final alpha = m.group(2) == null ? 0xFF : int.parse(m.group(2)!, radix: 16);
  return (alpha << 24) | rgb;
}

List<int> _colours(Object? value, StagingReport report) => [
      if (value is List)
        for (final c in value)
          if (_argb(_str(c)) case final argb?)
            argb
          else
            ...() {
              report.need('a colour that is not "#RRGGBB"');
              return const <int>[];
            }(),
    ];

double _clamped(
    double v, double lo, double hi, String what, StagingReport report) {
  if (v < lo || v > hi) report.need('$what outside $lo-$hi');
  return v.clamp(lo, hi).toDouble();
}

/// The wash of a scene's toolkit entry [w] (its preset id or its values).
/// A toolkit entry with a [preset] plays the preset's values (`WashSpec`, `ParticleSpec`):
/// settings beside it are kept in the spec but don't show, counted as a need.
void _presetSettings(
    Map<Object?, Object?> json, LookId? preset, StagingReport report) {
  if (preset != null && _str(json['settings']).isNotEmpty) {
    report.need('toolkit settings beside a preset (the preset plays)');
  }
}

WashSpec washSpecOf(DraftWash w, LightTarget? target, StagingReport report) {
  final json = w.json;
  final preset = lookIdOf(_str(json['preset']), 'wash preset', report);
  _presetSettings(json, preset, report);
  var colours = _colours(json['colours'], report);
  if (colours.length > 5) {
    report.need('a wash with more than 5 colours');
    colours = colours.sublist(0, 5);
  }
  if (colours.length < 2) {
    if (preset == null) report.need('a wash with fewer than 2 colours');
    colours = WashSpec().colours;
  }
  var region = _named(WashRegion.values, _str(json['region']), WashRegion.stage,
      'wash region', report, AiWishKind.wash);
  if (region == WashRegion.target && target == null) {
    report.need('a wash around no target');
    region = WashRegion.stage;
  }
  return WashSpec(
    preset: preset,
    colours: colours,
    region: target != null ? WashRegion.target : region,
    target: target,
    motion: _named(WashMotion.values, _str(json['motion']), WashMotion.still,
        'wash motion', report, AiWishKind.wash),
    blend: _named(WashBlend.values, _str(json['blend']), WashBlend.tint,
        'blend', report, AiWishKind.wash),
    speed: _clamped(_num(json, 'speed', 3), 0, 12, 'a wash speed', report),
    angleDeg: _num(json, 'angleDeg', 0),
  );
}

/// The custom particles of a scene's toolkit entry [p]; a sprite is the figure of [from].
ParticleSpec particleSpecOf(
    DraftParticles p, FigureRef? sprite, StagingReport report) {
  final json = p.json;
  final preset = lookIdOf(_str(json['preset']), 'particle preset', report);
  _presetSettings(json, preset, report);
  var shape = _named(ParticleShape.values, _str(json['shape']),
      ParticleShape.star, 'particle shape', report, AiWishKind.particles);
  if (shape == ParticleShape.sprite && sprite == null) {
    report.need('sprite particles without a figure');
    shape = ParticleShape.star;
  }
  var colours = _colours(json['colours'], report);
  if (colours.length > 5) {
    report.need('particles with more than 5 colours');
    colours = colours.sublist(0, 5);
  }
  final direction = _num(json, 'directionDeg', -1);
  final lifetime = _num(json, 'lifetime', 0);
  final seconds = _num(json, 'seconds', 0);
  final maxSize = shape == ParticleShape.sprite ? 90.0 : 140.0;
  return ParticleSpec(
    preset: preset,
    shape: shape,
    sprite: shape == ParticleShape.sprite ? sprite : null,
    colours: colours,
    source: _named(ParticleSource.values, _str(json['source']),
        ParticleSource.target, 'particle source', report, AiWishKind.particles),
    speed:
        _clamped(_num(json, 'speed', 160), 10, 900, 'a particle speed', report),
    directionDeg: direction < 0 ? null : direction % 360,
    rate: _clamped(_num(json, 'rate', 20), 1, 60, 'a particle rate', report),
    reach: _clamped(_num(json, 'reach', 400), 40, 2400, 'a reach', report),
    lifetime: lifetime <= 0
        ? null
        : _clamped(lifetime, 0.4, 10, 'a particle lifetime', report),
    spread: _clamped(_num(json, 'spread', 30), 0, 360, 'a spread', report),
    gravity:
        _clamped(_num(json, 'gravity', 0), -600, 1200, 'a gravity', report),
    size: _clamped(
        _num(json, 'size', 36), 10, maxSize, 'a particle size', report),
    spin: _clamped(_num(json, 'spin', 1), 0, 8, 'a spin', report),
    burst: json['burst'] == true,
    duration: seconds <= 0
        ? null
        : Duration(
            milliseconds:
                (_clamped(seconds, 0.5, 60, 'a stream length', report) * 1000)
                    .round()),
  );
}

/// The lighting step a staging action names; empty when it can't play (a need or hint says
/// why).
List<TimelineStep> lightingStepOf(
    {required String action,
    required String who,
    required String to,
    required String text,
    required double x,
    required double y,
    required double seconds,
    required double amount,
    required String? strength,
    required StagingScene scene,
    required String where}) {
  final report = scene.report;
  LightTarget? target(String w) => targetOf(w, x, y, scene, where: where);
  switch (action) {
    case 'look':
      return [
        if (lookStepOf(text, strength, seconds, scene, where: where)
            case final step?)
          step,
      ];
    case 'glow':
      final t = target(who);
      if (t == null) {
        report.need('a glow on nothing');
        return const [];
      }
      final off = strength == 'off' || text.trim().toLowerCase() == 'off';
      return [
        GlowStep(t,
            strength: off ? LookStrength.off : _strength(strength),
            colour: off ? null : colourOf(text, report)),
      ];
    case 'focus':
      final t = target(who);
      if (t == null) {
        report.need('a focus on nothing');
        return const [];
      }
      final hint =
          FocusKind.values.where((f) => f.name == text.trim()).firstOrNull ??
              FocusKind.glow;
      return [
        FocusStep(t,
            hint: hint,
            strength:
                strength == 'off' ? LookStrength.normal : _strength(strength)),
      ];
    case 'light':
      final onto = target(to);
      if (onto == null) {
        report.need('a directed light onto nothing');
        return const [];
      }
      final from = target(who) ?? const LightSourceTarget(LookId('moon'));
      return [
        LightStep(from, onto,
            colour: colourOf(text, report) ?? LookIds.warm,
            strength:
                strength == 'off' ? LookStrength.normal : _strength(strength)),
      ];
    case 'particles':
      final from = target(who);
      final onto = target(to);
      final word = text.trim();
      final s = strength == 'off' ? LookStrength.normal : _strength(strength);
      if (builtInParticles.contains(word)) {
        final kind = ParticlesKind.values.byName(word);
        if (from == null || (kind == ParticlesKind.magic && onto == null)) {
          report.need('$word particles without their targets');
          return const [];
        }
        return [ParticlesStep(kind, from: from, to: onto, strength: s)];
      }
      final entry = scene.particles.where((p) => p.name == word).firstOrNull;
      final FigureRef? sprite = switch (from) {
        RoleTarget(:final role) => scene.figureOfRole(role),
        FigureTarget(:final figure) => figure,
        _ => null,
      };
      final ParticleSpec spec;
      if (entry != null) {
        spec = particleSpecOf(entry, sprite, report);
      } else if (lookIdOf(word, 'particle preset', report) case final id?) {
        spec = ParticleSpec(preset: id);
      } else {
        report.need('particles without a kind');
        return const [];
      }
      if (spec.preset == null &&
          spec.source == ParticleSource.target &&
          from == null) {
        report.need('custom particles from no target');
        return const [];
      }
      return [
        ParticlesStep(ParticlesKind.custom,
            from: from, to: onto, strength: s, spec: spec),
      ];
    case 'wash':
      final t = target(who);
      final word = text.trim();
      final entry = scene.washes.where((w) => w.name == word).firstOrNull;
      final WashSpec spec;
      if (entry != null) {
        spec = washSpecOf(entry, t, report);
      } else if (lookIdOf(word, 'wash preset', report) case final id?) {
        spec = WashSpec(
            preset: id,
            region: t == null ? WashRegion.stage : WashRegion.target,
            target: t);
      } else {
        report.need('a wash without colours');
        return const [];
      }
      final most = WashSpec.maxStrength(spec.blend);
      final wanted = amount <= 0 ? 0.35 : amount;
      if (wanted > most) report.need('a wash stronger than $most');
      return [WashStep(spec, strength: wanted.clamp(0.0, most).toDouble())];
    default:
      return const [];
  }
}

/// An `end` step's lighting end (the kind of lighting [text] names on [who]); null when [text]
/// names a stage effect instead.
LightingEnd? lightingEndOf(
    String who, String text, double x, double y, StagingScene scene,
    {required String where}) {
  final word = text.trim().toLowerCase();
  final onTarget = !(who.trim().isEmpty ||
      who.trim() == 'stage' ||
      who.trim() == 'narrator');
  final LightingKind? kind;
  switch (word) {
    case 'lighting' || 'all lighting' || 'lights' || 'all lights':
      kind = null;
    case 'directed light' || 'beam':
      kind = LightingKind.light;
    case 'light' when onTarget:
      kind = LightingKind.light;
    case 'glow' || 'focus' || 'wash' || 'particles':
      kind = LightingKind.values.byName(word);
    default:
      return null;
  }
  return LightingEnd(
      kind: kind,
      target: onTarget ? targetOf(who, x, y, scene, where: where) : null);
}

/// The stage effect a variant id names (`lightning.forked` → thunder with that variant); null
/// for a text that is no variant id.
(EffectId, LookId)? variantEffectOf(String text, LookChoices looks) {
  final word = text.trim();
  if (!word.contains('.') || !LookId.isWellFormed(word)) return null;
  final id = LookId(word);
  final listed = looks.entries(LookAxis.variant).where((e) => e.id == id);
  final kindName = listed.firstOrNull?.effectKind ??
      switch (word.split('.').first) {
        'lightning' => 'thunder',
        final renderer => renderer,
      };
  final effect = variantEffectIds[kindName];
  return effect == null ? null : (effect, id);
}

// ---------------------------------------------------------------------------------------------
// Writing back (a change round sends the current story).

/// A transition in the answer's words.
String transitionAsAnswer(SceneTransition t) => switch (t) {
      Cut() => 'cut',
      Pan() => 'pan',
      Change(
        :final kind,
        :final pace,
        :final colour,
        :final edge,
        :final toward
      ) =>
        [
          kind.name,
          pace.name,
          colour.name,
          edge.name,
          if (toward != null)
            switch (toward) {
              StageDirection.up => 'top',
              StageDirection.down => 'bottom',
              _ => toward.name,
            },
        ].join(' '),
    };

/// A scene's look in the answer's words (what is at its placeholder left out).
String lookAsAnswer(SceneLook look) => [
      look.weather.id,
      look.time.id,
      if (look.nightStrength != TimeStrength.normal) look.nightStrength.name,
      if (look.mood case final m?) 'mood:${m.id}',
      if (look.season case final s?) 'season:${s.id}',
      if (look.lightOn case final r?) 'lightOn:${r.value}',
      if (look.lightSources == LightSources.off) 'lightsOff',
      if (look.skyBodies == SkyBodies.asDrawn) 'asDrawn',
      for (final v in look.variants.values) v.id,
    ].join(' ');

String _hex(int argb) {
  final rgb = (argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0');
  final alpha = (argb >> 24) & 0xFF;
  return '#${rgb.toUpperCase()}${alpha == 0xFF ? '' : alpha.toRadixString(16).padLeft(2, '0').toUpperCase()}';
}

String _num2(num v) =>
    v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(2);

/// A toolkit wash in the answer's shape, named [name].
Map<String, Object?> washAsAnswer(String name, WashSpec spec) => {
      'name': name,
      'preset': spec.preset?.id ?? '',
      'settings': [
        'colours ${[for (final c in spec.colours) _hex(c)].join(' ')}',
        'region ${spec.region.name}',
        'motion ${spec.motion.name}',
        'blend ${spec.blend.name}',
        'speed ${_num2(spec.speed)}',
        'angle ${_num2(spec.angleDeg)}',
      ].join('; '),
    };

/// Toolkit particles in the answer's shape, named [name].
Map<String, Object?> particlesAsAnswer(String name, ParticleSpec spec) => {
      'name': name,
      'preset': spec.preset?.id ?? '',
      'settings': [
        'shape ${spec.shape.name}',
        if (spec.colours.isNotEmpty)
          'colours ${[for (final c in spec.colours) _hex(c)].join(' ')}',
        'source ${spec.source.name}',
        'speed ${_num2(spec.speed)}',
        'direction ${_num2(spec.directionDeg ?? -1)}',
        'rate ${_num2(spec.rate)}',
        'reach ${_num2(spec.reach)}',
        'lifetime ${_num2(spec.lifetime ?? 0)}',
        'spread ${_num2(spec.spread)}',
        'gravity ${_num2(spec.gravity)}',
        'size ${_num2(spec.size)}',
        'spin ${_num2(spec.spin)}',
        'burst ${spec.burst ? 'yes' : 'no'}',
        'seconds ${_num2((spec.duration?.inMilliseconds ?? 0) / 1000)}',
      ].join('; '),
    };

/// A target in the answer's words: a role id, a figure's alias, a light by kind and number, a
/// point, or a virtual source (`scene`, `sky`).
String targetAsAnswer(LightTarget target, String Function(FigureRef) aliasOf) =>
    switch (target) {
      RoleTarget(:final role) => role.value,
      FigureTarget(:final figure) => aliasOf(figure),
      LightSourceTarget(:final kind, :final index) =>
        index == 0 ? kind.id : '${kind.id} ${index + 1}',
      PointTarget(:final at) =>
        'point ${at.x.toStringAsFixed(2)} ${at.y.toStringAsFixed(2)}',
      AmbientSource(:final id) => id.id,
    };

String _strengthWord(LookStrength s) => s.name;

/// A lighting step in the answer's shape; washes and custom particles with their own values get
/// a toolkit entry through [wash] and [particles] (which return the entry's name).
Map<String, Object?>? lightingAsAnswer(
  TimelineStep step, {
  required String Function(FigureRef) aliasOf,
  required String Function(WashSpec) wash,
  required String Function(ParticleSpec) particles,
}) {
  String t(LightTarget target) => targetAsAnswer(target, aliasOf);
  Map<String, Object?> strengthOf(LookStrength s) =>
      s == LookStrength.normal ? const {} : {'strength': _strengthWord(s)};
  return switch (step) {
    LookStep() => {
        'action': 'look',
        'text': [
          if (step.weather case final w?) 'weather:${w.id}',
          if (step.time case final w?) 'time:${w.id}',
          if (step.season case final w?) 'season:${w.id}',
          if (step.mood case final w?) 'mood:${w.id}',
          if (step.lightSources == LightSources.off) 'lightsOff',
          if (step.lightSources == LightSources.auto) 'lightsOn',
        ].join(' '),
        if (step.nightStrength case final n? when n != TimeStrength.normal)
          'strength': n.name,
        if (step.pace != ChangePace.normal)
          'seconds': step.pace.duration.inMilliseconds / 1000,
      },
    GlowStep(:final target, :final strength, :final colour) => {
        'action': 'glow',
        'who': t(target),
        if (colour != null) 'text': colour.id,
        ...strengthOf(strength),
      },
    FocusStep(:final target, :final hint, :final strength) => {
        'action': 'focus',
        'who': t(target),
        'text': hint.name,
        ...strengthOf(strength),
      },
    LightStep(:final from, :final to, :final colour, :final strength) => {
        'action': 'light',
        'who': t(from),
        'to': t(to),
        'text': colour.id,
        ...strengthOf(strength),
      },
    ParticlesStep(
      :final kind,
      :final from,
      :final to,
      :final strength,
      :final spec
    ) =>
      {
        'action': 'particles',
        if (from != null) 'who': t(from),
        if (to != null) 'to': t(to),
        'text': switch (spec) {
          null => kind.name,
          ParticleSpec(:final preset?)
              when spec == ParticleSpec(preset: preset) =>
            preset.id,
          final spec => particles(spec),
        },
        ...strengthOf(strength),
      },
    WashStep(:final spec, :final strength) => {
        'action': 'wash',
        if (spec.target case final target?) 'who': t(target),
        'text': switch (spec) {
          WashSpec(:final preset?)
              when spec ==
                  WashSpec(
                      preset: preset,
                      region: spec.region,
                      target: spec.target) =>
            preset.id,
          final spec => wash(spec),
        },
        'amount': strength,
      },
    LightingEnd(:final kind, :final target) => {
        'action': 'end',
        'who': target == null ? 'stage' : t(target),
        'text': switch (kind) {
          null => 'lighting',
          LightingKind.light => 'directed light',
          final k => k.name,
        },
      },
    _ => null,
  };
}
