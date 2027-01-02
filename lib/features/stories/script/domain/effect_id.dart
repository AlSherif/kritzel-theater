// SPDX-License-Identifier: AGPL-3.0-or-later

/// The id of a stage or figure effect (format v6, ADR-0030): segments from general to specific
/// joined by `:` (`weather`, `weather:storm`, `weather:storm:rain`, `light:lamp:cold`), the first
/// segment its category. Each segment is lower case with hyphens between words
/// (`transition:day-to-night`); one to [maxSegments] segments, at most [maxLength] characters. A
/// one-segment id is the category's own definition (`light`: a light without a preset).
///
/// Unlike a `LookId` (one renderer variant, lower camel with one dot) an effect id is a path: a
/// deeper id than the theater defines still means its nearest defined ancestor, the rest is read
/// as details or settings (`resolveEffect`). Open: a new effect is a definition, not a format
/// change; the script checks only the form ([wellFormed]).
extension type const EffectId(String id) {
  /// At most this many segments.
  static const maxSegments = 5;

  /// At most this many characters.
  static const maxLength = 80;

  static final _segment = RegExp(r'^[a-z][a-z0-9]*(-[a-z0-9]+)*$');

  /// Whether [id] has the form of an effect id.
  static bool isWellFormed(String id) {
    if (id.isEmpty || id.length > maxLength) return false;
    final segments = id.split(':');
    return segments.length <= maxSegments && segments.every(_segment.hasMatch);
  }

  /// [text] repaired in form only (case, camel case, spaces and underscores to hyphens, stray
  /// spaces around the colons), or null when even that is no effect id. `dayToNight` →
  /// `day-to-night`, `Weather : Rain` → `weather:rain`.
  static EffectId? repaired(String text) {
    final segments = text.trim().split(':').map((segment) {
      final kebab = segment
          .trim()
          .replaceAllMapped(RegExp(r'(?<=[a-z0-9])([A-Z])'), (m) => '-${m[1]}')
          .toLowerCase()
          .replaceAll(RegExp(r'[\s_]+'), '-')
          .replaceAll(RegExp(r'-{2,}'), '-');
      return kebab.replaceAll(RegExp(r'^-|-$'), '');
    }).toList();
    final id = segments.join(':');
    return isWellFormed(id) ? EffectId(id) : null;
  }

  /// Whether this id has the form of an effect id.
  bool get wellFormed => isWellFormed(id);

  /// The segments, general to specific.
  List<String> get segments => id.split(':');

  /// The first segment.
  String get category => segments.first;

  /// The last segment.
  String get word => segments.last;

  /// This id without its last segment; null for a one-segment id.
  EffectId? get parent {
    final at = id.lastIndexOf(':');
    return at < 0 ? null : EffectId(id.substring(0, at));
  }

  /// Whether [other] is this id or one of its ancestors.
  bool startsWith(EffectId other) =>
      id == other.id || id.startsWith('${other.id}:');
}

/// The effect ids the script itself names: the ids the v5 → v6 migration writes, and the bursts
/// whose timeline length the script knows. Every other id is the theater's definitions'.
abstract final class EffectIds {
  static const magicSparkle = EffectId('magic:sparkle');
  static const light = EffectId('light');
  static const lightWarm = EffectId('light:warm');
  static const dayToNight = EffectId('transition:day-to-night');
  static const nightToDay = EffectId('transition:night-to-day');
  static const weatherRain = EffectId('weather:rain');
  static const weatherWind = EffectId('weather:wind');
  static const weatherClouds = EffectId('weather:clouds');
  static const weatherSnow = EffectId('weather:snow');
  static const weatherThunder = EffectId('weather:thunder');
  static const weatherRainbow = EffectId('weather:rainbow');

  /// A shape or silhouette sweeping across the stage (plan shadows): a burst.
  static const shadowPassing = EffectId('shadow:passing');

  /// Fire's bursts and the materials' (plan effect-looks): a breath, a ball of flame, a cloud
  /// of dust, flung sparks and an impact of any material.
  static const fireBreath = EffectId('fire:breath');
  static const fireBurst = EffectId('fire:burst');
  static const dustCloud = EffectId(dust);
  static const flungSparks = EffectId(sparks);
  static const anImpact = EffectId(impact);

  /// The forms that end by themselves (plan effect-forms): any material bursts, or comes once.
  static const aBurst = EffectId(burst);
  static const comesOnce = EffectId(once);

  /// The figure effects of format v5, as the migration writes them, with their own lengths.
  static const figureBow = EffectId('figure:bow');
  static const figureStretch = EffectId('figure:stretch');
  static const figureSquash = EffectId('figure:squash');
  static const figureTilt = EffectId('figure:tilt');
  static const figureShake = EffectId('figure:shake');
  static const figureWobble = EffectId('figure:wobble');
  static const figureHop = EffectId('figure:hop');
  static const figureFallOver = EffectId('figure:fall-over');
  static const figureGrow = EffectId('figure:grow');
  static const figureShrink = EffectId('figure:shrink');
  static const figureRest = EffectId('figure:rest');
  static const figureFloat = EffectId('figure:float');

  /// The categories the script names.
  static const weather = 'weather';
  static const transition = 'transition';
  static const figure = 'figure';

  /// Shadows (plan shadows): their target may be a cast role off stage.
  static const shadow = 'shadow';

  /// Fire, the materials, an impact and a trail (plan effect-looks).
  static const fire = 'fire';
  static const dust = 'dust';
  static const smoke = 'smoke';
  static const sparks = 'sparks';
  static const impact = 'impact';
  static const trail = 'trail';

  /// The forms of a material (plan effect-forms) beside [impact] and [trail].
  static const lasting = 'lasting';
  static const once = 'once';
  static const burst = 'burst';
}

/// Named settings of an effect beyond the step's own fields (format v6): a name (lower camel, at
/// most 40 characters) → a word (at most 40 characters) or a finite number. Open: the theater
/// reads the names its definition declares and ignores the rest; [more] keeps the writer's words
/// nothing could read (never dropped, ADR-0026).
final class EffectSettings {
  EffectSettings([Map<String, Object> values = const {}])
      : values = Map.unmodifiable(values);

  const EffectSettings._none() : values = const {};

  /// No settings.
  static const empty = EffectSettings._none();

  /// The name that keeps the writer's unread words.
  static const more = 'more';

  /// At most this many settings on one step.
  static const maxCount = 12;

  /// At most this many characters in a word value ([more]: [maxMoreLength]).
  static const maxWordLength = 40;
  static const maxMoreLength = 200;

  static final _name = RegExp(r'^[a-z][A-Za-z0-9]{0,39}$');

  final Map<String, Object> values;

  bool get isEmpty => values.isEmpty;

  /// The word of [name], when it is one.
  String? word(String name) => switch (values[name]) {
        final String w => w,
        _ => null,
      };

  /// The number of [name], when it is one.
  double? number(String name) => switch (values[name]) {
        final num n => n.toDouble(),
        _ => null,
      };

  /// Whether [name] has the form of a setting's name.
  static bool isWellFormedName(String name) => _name.hasMatch(name);

  /// Whether [value] is a well-formed value for [name].
  static bool isWellFormedValue(String name, Object value) => switch (value) {
        final String w => w.isNotEmpty &&
            w.length <= (name == more ? maxMoreLength : maxWordLength),
        final num n => n.isFinite,
        _ => false,
      };

  /// These settings with [other]'s on top.
  EffectSettings merged(EffectSettings other) =>
      other.isEmpty ? this : EffectSettings({...values, ...other.values});

  @override
  bool operator ==(Object other) =>
      other is EffectSettings &&
      other.values.length == values.length &&
      values.entries.every((e) => other.values[e.key] == e.value);

  @override
  int get hashCode => Object.hashAllUnordered(
      values.entries.map((e) => Object.hash(e.key, e.value)));

  @override
  String toString() => 'EffectSettings($values)';
}
