// SPDX-License-Identifier: AGPL-3.0-or-later

// The theater's look definitions (plan scene-looks, Decisions 1–4; ADR-0028 "Looks are data"):
// what the files in `assets/theater/looks/` hold, one definition per look. The renderers and
// their parameter types stay code in `effects`; a definition picks one by name and gives its
// parameters. Pure Dart.

/// The axes of the definition files (`axis` of a definition). A toolkit definition is a colour
/// wash or a particle preset; stories' `LookAxis` names those two apart. An effect definition
/// (plan effects-round-2, T7) has an effect id (`weather:storm:rain`) and plays renderer parts
/// (`effect_definitions.dart`).
enum DefinitionAxis { time, season, weather, mood, variant, toolkit, effect }

/// The neutral entry of each axis: what an unknown id of that axis plays (ADR-0028). Variants
/// fall back to their renderer's default instead; the toolkit has none (an unknown preset plays
/// nothing). A missing or unknown time plays `noon`, a clear day (plan light-rig, Decision 11;
/// the script's `day` is an alias of it).
const Map<DefinitionAxis, String> neutralIds = {
  DefinitionAxis.time: 'noon',
  DefinitionAxis.season: 'none',
  DefinitionAxis.weather: 'neutral',
  DefinitionAxis.mood: 'none',
};

/// The renderers a variant may name (Decision 4): a definition naming another is skipped.
const Set<String> variantRenderers = {
  'lightning',
  'clouds',
  'rain',
  'snow',
  'stars',
  'sun',
  'moon',
  'rainbow',
  'glow',
};

/// The keys every definition has.
const Set<String> commonKeys = {'id', 'axis', 'labels', 'writerHint'};

/// The keys each axis knows; any other key is kept with its definition and ignored (ADR-0026).
const Map<DefinitionAxis, Set<String>> axisKeys = {
  DefinitionAxis.time: {
    // Looks version 2 (plan light-rig): the rig definition, its place in the day, whether the
    // writer is offered it, and an alias's time.
    'ambient',
    'key',
    'glow',
    'order',
    'offered',
    'aliasOf',
    'drawnMoon',
    'night',
    'sky',
    'glows',
    'bodies',
    // Version 1, read through `rigFromVersion1`.
    'nightColour',
    'grade',
    'light',
    // Accepted and unused since plan lights-quick-wins (the stage adds no sky bodies).
    'corner',
    // The time's steady-state ids and words (plan effects-round-2, T7; isaqb H1).
    'tags',
    'aliases',
    // Darkness with a source and the young children's counterpart (plan
    // light-sources-and-shapes: the dark room and pitch black).
    'dark',
    'scary',
    'gentle',
    'gentleStrength',
  },
  DefinitionAxis.season: _styleKeys,
  DefinitionAxis.mood: _styleKeys,
  DefinitionAxis.weather: {
    // Looks version 2 (plan light-rig): what the weather does to the rig.
    'ambientMul',
    'groundMul',
    'keyMul',
    'saturation',
    'contrast',
    'shadows',
    'fog',
    'skyBand',
    'edgeGlow',
    // Plan weather-renderers: the rainbow that comes by itself after rain.
    'afterRain',
    // Plan drawn-clouds: what the weather does to the drawn clouds.
    'cloudDark',
    'cloudDrift',
    'neutral',
    // Version 1, read through `weatherFromVersion1`.
    'grade',
    'nightGrade',
    'nightFog',
    'shimmer',
    'nightShimmer',
    'glow',
    'nightGlow',
    'sunGlow',
    'stars',
    'streams',
    'clouds',
    'thunder',
    'variants',
  },
  DefinitionAxis.variant: {
    'renderer',
    'default',
    'scary',
    'gentle',
    'lightning',
    'clouds',
    'rain',
    'snow',
    'bodies',
    'rainbow',
    'glow',
    // A sky body's variant that only scales a drawn body (plan light-sources-and-shapes).
    'drawnOnly',
  },
  DefinitionAxis.toolkit: {'wash', 'particles'},
  DefinitionAxis.effect: {
    'aliases',
    'on',
    'lasting',
    'seconds',
    'settings',
    'details',
    'replaces',
    'plays',
    // Whether the writer is offered it (plan light-sources-and-shapes).
    'offered',
  },
};

const Set<String> _styleKeys = {
  'grade',
  'glow',
  'particles',
  'pace',
  'nightDarken',
  'bodies',
  'variants',
  'motion',
  'tones',
};

/// One look definition: its [id] on its [axis], what the family sees ([labels], `de` and `en`),
/// one English sentence for the writer ([writerHint]), the whole JSON object as read ([json]:
/// known and unknown keys alike, so nothing is lost; ADR-0026) and the keys this version doesn't
/// know ([unknownKeys], ignored). The typed values are read from [json] by `look_values.dart`.
final class LookDefinition {
  LookDefinition({
    required this.id,
    required this.axis,
    required Map<String, String> labels,
    required this.writerHint,
    required Map<String, Object?> json,
    List<String> unknownKeys = const [],
    this.version = 2,
  })  : labels = Map.unmodifiable(labels),
        json = Map.unmodifiable(json),
        unknownKeys = List.unmodifiable(unknownKeys);

  final String id;
  final DefinitionAxis axis;
  final Map<String, String> labels;
  final String writerHint;
  final Map<String, Object?> json;
  final List<String> unknownKeys;

  /// The looks version of the file it came from: a time or weather below 2 is read through
  /// the version 1 mapping (plan light-rig, Decision 4), whatever keys it has.
  final int version;

  /// This definition with [json] as its object (the effect materials' crossing adds words).
  LookDefinition withJson(Map<String, Object?> json) => LookDefinition(
      id: id,
      axis: axis,
      labels: labels,
      writerHint: writerHint,
      json: json,
      unknownKeys: unknownKeys,
      version: version);

  /// The renderer of a variant (`lightning`, `clouds` …); null on the other axes.
  String? get renderer => json['renderer'] as String?;

  /// Whether a variant is its renderer's default.
  bool get isDefault => json['default'] == true;

  /// Whether a variant reads as scary for young children (input for the audience limits of a
  /// later batch; no limit is built here).
  bool get scary => json['scary'] == true;

  /// A scary variant's gentle counterpart.
  String? get gentle => json['gentle'] as String?;

  /// Whether the writer and the editor are offered it (`offered`, default true; plan light-rig,
  /// Decision 9: the seven new times stay unoffered until plan writer-lights). An unoffered
  /// definition still plays where a story names it.
  bool get offered => json['offered'] != false;

  /// The label in [language] (`de`, `en`), else the English one.
  String label(String language) => labels[language] ?? labels['en'] ?? id;
}
