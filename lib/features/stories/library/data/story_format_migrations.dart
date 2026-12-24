// SPDX-License-Identifier: AGPL-3.0-or-later

/// The migrations of the story storage format (ADR-0006, ADR-0022): each upgrades a document of
/// one version to the next, on a copy, before the reader reads it.
library;

import 'story_format_json.dart';

/// Upgrades a document of an older [version] to [storyFormatVersion], one step per version.
Map<String, Object?> migrateStory(Map<String, Object?> document, int version) {
  var migrated = document;
  if (version < 2) migrated = _V1ToV2().document(migrated);
  if (version < 3) migrated = _V2ToV3().document(migrated);
  // v3 → v4 (ADR-0026) changes only the version: v4 adds no key, it keeps unknown ones.
  if (version < 4) migrated = {...migrated, 'version': 4};
  if (version < 5) migrated = _V4ToV5(strict: version < 4).document(migrated);
  if (version < 6) migrated = _V5ToV6(strict: version < 4).document(migrated);
  return migrated;
}

// ---------------------------------------------------------------------------------------------
// Migration v1 → v2

/// Turns a version 1 document into a version 2 one (ADR-0022), on a copy:
/// - the story gets `sources: []` and `origin: "madeHere"`, its script `mood: "cheerful"` and
///   `style: "paper"`;
/// - each scene gets `stageWish: null`, each placement `scale: 1.0` and `figure: null`;
/// - each travel gets `travellers`: the roles placed in its scene (version 1 kept every role at
///   its screen position during a travel, so all of them journey);
/// - directions, facings and every other value stay as they were.
///
/// What version 1 couldn't hold is rejected at its path as the version 1 decoder rejected it: a
/// key or a step, backdrop or direction value that only version 2 knows. Anything else that is
/// wrong is left as it is for the decoder to report.
final class _V1ToV2 {
  static const _v1Steps = {
    'say',
    'enter',
    'exit',
    'move',
    'wait',
    'bounce',
    'wiggle',
    'spin',
    'flip',
    'scale',
    'together',
  };

  Map<String, Object?> document(Map<String, Object?> json) {
    final doc = {...json, 'version': 2};
    final story = _copy(doc['story']);
    if (story == null) return doc;
    doc['story'] = story;
    _add(story, r'$.story', {'sources': <Object?>[], 'origin': 'madeHere'});
    final content = _copy(story['content']);
    if (content == null || content['type'] != 'scripted') return doc;
    story['content'] = content;
    const scriptPath = r'$.story.content.script';
    final script = _copy(content['script']);
    if (script == null) return doc;
    content['script'] = script;
    _add(script, scriptPath, {'mood': 'cheerful', 'style': 'paper'});
    _list(script, 'scenes', (scene, path) => _scene(scene, path),
        '$scriptPath.scenes');
    return doc;
  }

  void _scene(Map<String, Object?> scene, String path) {
    _add(scene, path, {'stageWish': null});
    final roles = <Object?>[];
    _list(scene, 'onStage', (placement, path) {
      _add(placement, path, {'scale': 1.0, 'figure': null});
      _side(placement['facing'], '$path.facing');
      roles.add(placement['role']);
    }, '$path.onStage');
    _transition(scene, path);
    _backdrop(scene, 'backdrop', '$path.backdrop');
    final travel = _copy(scene['travel']);
    if (travel != null) {
      scene['travel'] = travel;
      final at = '$path.travel';
      _add(travel, at,
          {'travellers': roles.whereType<String>().toSet().toList()});
      _side(travel['toward'], '$at.toward');
      _backdrop(travel, 'tile', '$at.tile');
      _steps(travel, 'during', '$at.during');
    }
    _steps(scene, 'timeline', '$path.timeline');
  }

  void _transition(Map<String, Object?> scene, String path) {
    final transition = scene['transition'];
    if (transition is Map<String, Object?> && transition['type'] == 'pan') {
      _side(transition['toward'], '$path.transition.toward');
    }
  }

  void _backdrop(Map<String, Object?> parent, String key, String path) {
    final backdrop = parent[key];
    if (backdrop is! Map<String, Object?>) return;
    if (backdrop['type'] == 'screen') invalidAt('$path.type', 'unknown type');
    if (backdrop['type'] != 'canvas') return;
    final items = backdrop['items'];
    if (items is! List<Object?>) return;
    for (final (i, item) in items.indexed) {
      if (item is Map<String, Object?>) {
        _side(item['facing'], '$path.items[$i].facing');
      }
    }
  }

  void _steps(Map<String, Object?> parent, String key, String path) =>
      _list(parent, key, (step, path) {
        final type = step['type'];
        if (type is String && !_v1Steps.contains(type)) {
          invalidAt('$path.type', 'unknown type');
        }
        if (type == 'together') _steps(step, 'steps', '$path.steps');
      }, path);
}

// ---------------------------------------------------------------------------------------------
// Migration v2 → v3

/// Turns a version 2 document into a version 3 one (ADR-0022, amendment "v3"), on a copy:
/// - the story gets `marks: []`, `basedOn: null` and `brief: null`;
/// - each enter step gets `scale`: the size the version 2 stage gave the role as it entered (its
///   scene's placement scale or its last scale step in the scene before, else 1.0), so the
///   story plays as before;
/// - enter and exit keep `"left"` and `"right"`, now as directions; every other value stays.
///
/// What version 2 couldn't hold is rejected at its path as the version 2 decoder rejected it: a
/// key only version 3 knows, or an enter or exit up or down. Anything else that is wrong is left
/// as it is for the decoder to report.
final class _V2ToV3 {
  Map<String, Object?> document(Map<String, Object?> json) {
    final doc = {...json, 'version': 3};
    final story = _copy(doc['story']);
    if (story == null) return doc;
    doc['story'] = story;
    _add(story, r'$.story',
        {'marks': <Object?>[], 'basedOn': null, 'brief': null});
    final content = _copy(story['content']);
    if (content == null || content['type'] != 'scripted') return doc;
    story['content'] = content;
    const scriptPath = r'$.story.content.script';
    final script = _copy(content['script']);
    if (script == null) return doc;
    content['script'] = script;
    _list(script, 'scenes', _scene, '$scriptPath.scenes');
    return doc;
  }

  void _scene(Map<String, Object?> scene, String path) {
    // The size of each role as the version 2 stage kept it through the scene.
    final sizes = <Object?, Object?>{};
    final onStage = scene['onStage'];
    if (onStage is List<Object?>) {
      for (final placement in onStage) {
        if (placement is Map<String, Object?> && placement['scale'] is num) {
          sizes[placement['role']] = placement['scale'];
        }
      }
    }
    final travel = _copy(scene['travel']);
    if (travel != null) {
      scene['travel'] = travel;
      _steps(travel, 'during', '$path.travel.during', sizes);
    }
    _steps(scene, 'timeline', '$path.timeline', sizes);
  }

  void _steps(Map<String, Object?> parent, String key, String path,
          Map<Object?, Object?> sizes) =>
      _list(parent, key, (step, path) {
        switch (step['type']) {
          case 'enter':
            _add(step, path, {'scale': sizes[step['role']] ?? 1.0});
            _side(step['from'], '$path.from');
          case 'exit':
            _side(step['toward'], '$path.toward');
          case 'scale' when step['factor'] is num:
            sizes[step['role']] = step['factor'];
          case 'together':
            _steps(step, 'steps', '$path.steps', sizes);
        }
      }, path);
}

// ---------------------------------------------------------------------------------------------
// Migration helpers

/// Copies the objects of the list [parent][key] in place and calls [each] on each copy.
void _list(
  Map<String, Object?> parent,
  String key,
  void Function(Map<String, Object?> item, String path) each,
  String path,
) {
  final items = parent[key];
  if (items is! List<Object?>) return;
  final copied = [
    for (final item in items) _copy(item) ?? item,
  ];
  parent[key] = copied;
  for (final (i, item) in copied.indexed) {
    if (item is Map<String, Object?>) each(item, '$path[$i]');
  }
}

/// Adds the [keys] the next version needs; an older document that has one already had an
/// unknown key there.
void _add(Map<String, Object?> object, String path, Map<String, Object?> keys) {
  for (final key in keys.keys) {
    if (object.containsKey(key)) invalidAt('$path.$key', 'unknown key');
  }
  object.addAll(keys);
}

/// A value a later version widened (a facing, a direction, a way in or out): the older version
/// held only left and right.
void _side(Object? value, String path) {
  if (value is String && value != 'left' && value != 'right') {
    invalidAt(path, 'expected "left" or "right"');
  }
}

Map<String, Object?>? _copy(Object? json) =>
    json is Map<String, Object?> ? {...json} : null;

// ---------------------------------------------------------------------------------------------
// Migration v4 → v5

/// Turns a version 4 document into a version 5 one (ADR-0022, amendment "v5"; plan
/// script-format-v5, Decision 3), on a copy:
/// - the story gets `audience: "child"` (every story before the audience setting was written
///   under the child rules);
/// - the script gets its `look` (the story mood's mood look, no season), the default `opening`
///   (a paper dissolve from the night colour) and `closing` (a slow fade to it): the curtain is
///   gone everywhere (owner, 2026-12-19);
/// - the first scene is cut to (the opening covers it); every other curtain becomes a change
///   (fade, normal, night, soft), a fade a change (fade, the nearest pace, paper, soft), written
///   as a fade with its `change` object; a transition's other keys stay with it;
/// - each scene gets its `look`: the weather of the lasting stage effects before its first line
///   (snow → `snowy`, rain → `rainy`, clouds → `cloudy`), else the story mood's weather; `night`
///   when the first time of day before its first line is night, else `day`; the rest neutral;
/// - steps stay as they are (the `night` and `day` effects still change the time in a scene).
///
/// A version 4 document may already hold one of these keys (kept unknown there): it is kept as it
/// is, and the reader reads it as version 5. A document of versions 1 to 3 is read strictly: a key,
/// step or value only version 4 or 5 knows is rejected at its path as its own decoder rejected it.
final class _V4ToV5 {
  _V4ToV5({required this.strict});

  final bool strict;

  /// The mood look and weather of each story mood (the lighting spike's `moodLook`, the looks
  /// spike's "Parameters for format v5"); an unknown mood plays as cheerful.
  static const _moods = {
    'cheerful': ('cheerful', 'sunny'),
    'exciting': ('exciting', 'clear'),
    'calm': ('calm', 'clear'),
    'spookyButKind': ('spooky', 'foggy'),
  };

  static const _opening = {
    'kind': 'paperDissolve',
    'pace': 'normal',
    'colour': 'night',
    'edge': 'soft',
    'at': null,
    'toward': null,
  };
  static const _closing = {
    'kind': 'fade',
    'pace': 'slow',
    'colour': 'night',
    'edge': 'soft',
    'at': null,
    'toward': null,
  };

  /// The step types and stage effect kinds only version 5 knows.
  static const _v5Steps = {
    'look',
    'glow',
    'focus',
    'light',
    'particles',
    'wash',
    'lightingEnd',
  };
  static const _v5Effects = {'thunder', 'rainbow'};
  static const _directions = {'left', 'right', 'up', 'down'};

  Map<String, Object?> document(Map<String, Object?> json) {
    final doc = {...json, 'version': 5};
    final story = _copy(doc['story']);
    if (story == null) return doc;
    doc['story'] = story;
    _put(story, r'$.story', {'audience': 'child'});
    final content = _copy(story['content']);
    if (content == null || content['type'] != 'scripted') return doc;
    story['content'] = content;
    const scriptPath = r'$.story.content.script';
    final script = _copy(content['script']);
    if (script == null) return doc;
    content['script'] = script;
    final (moodLook, weather) = _moods[script['mood']] ?? _moods['cheerful']!;
    _put(script, scriptPath, {
      'look': {'mood': moodLook, 'season': 'none'},
      'opening': {..._opening},
      'closing': {..._closing},
    });
    var first = true;
    _list(script, 'scenes', (scene, path) {
      _scene(scene, path, weather, first: first);
      first = false;
    }, '$scriptPath.scenes');
    return doc;
  }

  void _scene(Map<String, Object?> scene, String path, String moodWeather,
      {required bool first}) {
    final travel = _copy(scene['travel']);
    if (travel != null) scene['travel'] = travel;
    final opening = [
      if (travel != null) ..._steps(travel, 'during', '$path.travel.during'),
      ..._steps(scene, 'timeline', '$path.timeline'),
    ];
    _transition(scene, '$path.transition', first: first);
    _put(scene, path, {
      'look': {
        'weather': _weather(opening) ?? moodWeather,
        'time': _night(opening) ? 'night' : 'day',
        'nightStrength': 'normal',
        'lightOn': null,
        'lightSources': 'auto',
        'skyBodies': 'auto',
        'variants': <String, Object?>{},
        'mood': null,
        'season': null,
      },
    });
  }

  void _transition(Map<String, Object?> scene, String path,
      {required bool first}) {
    final transition = _copy(scene['transition']);
    if (transition == null) return;
    scene['transition'] = transition;
    final type = transition['type'];
    if (strict && transition.containsKey('change')) {
      invalidAt('$path.change', 'unknown key');
    }
    if (type != 'fade' && type != 'curtain' && !(first && type == 'pan')) {
      return;
    }
    final ms = asInt(transition['durationMs']);
    // A malformed transition is left for the reader to reject at its path, as before.
    final wellFormed = ms != null &&
        (type != 'pan' || _directions.contains(transition['toward']));
    if (first && wellFormed) {
      transition
        ..remove('durationMs')
        ..remove('toward')
        ..['type'] = 'cut';
      return;
    }
    if (type == 'pan') return;
    final (pace, paceMs) =
        type == 'curtain' || ms == null ? ('normal', 1100) : _nearestPace(ms);
    transition['type'] = 'fade';
    if (ms != null) transition['durationMs'] = paceMs;
    _put(transition, path, {
      'change': {
        'kind': 'fade',
        'pace': pace,
        'colour': type == 'curtain' ? 'night' : 'paper',
        'edge': 'soft',
        'at': null,
        'toward': null,
      },
    });
  }

  /// The pace (and its length in ms) nearest to [ms] (`ChangePace`'s lengths).
  static (String, int) _nearestPace(int ms) {
    const paces = [('quick', 600), ('normal', 1100), ('slow', 1800)];
    var best = paces[1];
    for (final pace in paces) {
      if ((pace.$2 - ms).abs() < (best.$2 - ms).abs()) best = pace;
    }
    return best;
  }

  /// Gives every stage effect step in [owner]'s list [key] (a group's children included) its
  /// `variant` (null), and returns the stage effects before the scene's first line; in a strict
  /// read it checks that no step is one only version 5 knows.
  List<Map<String, Object?>> _steps(
      Map<String, Object?> owner, String key, String path) {
    final effects = <Map<String, Object?>>[];
    var lineSeen = false;
    void walk(Map<String, Object?> owner, String key, String path) {
      final steps = owner[key];
      if (steps is! List<Object?>) return;
      final copied = [...steps];
      owner[key] = copied;
      for (final (i, step) in steps.indexed) {
        if (step is! Map<String, Object?>) continue;
        final at = '$path[$i]';
        final type = step['type'];
        if (strict) _checkStrict(step, at);
        switch (type) {
          case 'say':
            lineSeen = true;
          case 'stageEffect':
            final effect = {...step};
            copied[i] = effect;
            _put(effect, at, {'variant': null});
            if (!lineSeen) effects.add(effect);
          case 'together':
            final group = {...step};
            copied[i] = group;
            walk(group, 'steps', '$at.steps');
        }
      }
    }

    walk(owner, key, path);
    return effects;
  }

  void _checkStrict(Map<String, Object?> step, String path) {
    final type = step['type'];
    if (_v5Steps.contains(type)) invalidAt('$path.type', 'unknown type');
    if (type == 'stageEffect' || type == 'stageEffectEnd') {
      if (type == 'stageEffect' && step.containsKey('variant')) {
        invalidAt('$path.variant', 'unknown key');
      }
      if (_v5Effects.contains(step['kind'])) {
        invalidAt('$path.kind', 'not a stage effect of this version');
      }
    }
  }

  static String? _weather(List<Map<String, Object?>> effects) {
    final kinds = {for (final effect in effects) effect['kind']};
    if (kinds.contains('snow')) return 'snowy';
    if (kinds.contains('rain')) return 'rainy';
    if (kinds.contains('clouds')) return 'cloudy';
    return null;
  }

  static bool _night(List<Map<String, Object?>> effects) {
    for (final effect in effects) {
      if (effect['kind'] == 'night') return true;
      if (effect['kind'] == 'day') return false;
    }
    return false;
  }

  /// Adds the [keys] version 5 needs: a document of versions 1 to 3 that has one already had an
  /// unknown key there (rejected). In a version 4 document such a key was an unknown key kept as
  /// read (ADR-0026); it may not read as version 5's, so it moves aside to `<key>V4`, kept and
  /// written back as an unknown key, and the key gets version 5's value.
  void _put(
      Map<String, Object?> object, String path, Map<String, Object?> keys) {
    if (strict) {
      _add(object, path, keys);
      return;
    }
    for (final MapEntry(:key, :value) in keys.entries) {
      if (object.containsKey(key)) {
        object.putIfAbsent('${key}V4', () => object[key]);
      }
      object[key] = value;
    }
  }
}

// ---------------------------------------------------------------------------------------------
// Migration v5 → v6

/// Turns a version 5 document into a version 6 one (ADR-0030; plan effects-round-2, T5), on a
/// copy, in every timeline, travel and group:
/// - a stage effect's `kind` becomes its `effect` id (sparkle → `magic:sparkle`, night →
///   `transition:day-to-night`, day → `transition:night-to-day`, light → `light:warm`, the
///   weather kinds → `weather:<kind>`), its `intensity` its `strength`; it gets `source: null`
///   and `settings: {}`;
/// - a stage effect end's `kind` becomes its `effect` by the same table; it gets
///   `category: null`;
/// - a figure effect's `kind` becomes `figure:<kebab-case>` and it gets `settings: {}`;
/// - an enter step gets `peek: false`, a move `arc: 0.0` and `roll: false`, a light step
///   `flicker: null` and `edge: null`.
///
/// A kind version 5 didn't know is rejected at its path, as the version 5 reader rejected it. A
/// version 5 key with a version 6 name (an unknown key kept as read) moves aside to `<key>V5`,
/// kept and written back as an unknown key; in a document of versions 1 to 3 such a key was
/// already rejected.
final class _V5ToV6 {
  _V5ToV6({required this.strict});

  final bool strict;

  static const _stageEffects = {
    'sparkle': 'magic:sparkle',
    'night': 'transition:day-to-night',
    'day': 'transition:night-to-day',
    'light': 'light:warm',
    'rain': 'weather:rain',
    'wind': 'weather:wind',
    'clouds': 'weather:clouds',
    'snow': 'weather:snow',
    'thunder': 'weather:thunder',
    'rainbow': 'weather:rainbow',
  };

  static const _figureEffects = {
    'bow': 'figure:bow',
    'stretch': 'figure:stretch',
    'squash': 'figure:squash',
    'tilt': 'figure:tilt',
    'shake': 'figure:shake',
    'wobble': 'figure:wobble',
    'hop': 'figure:hop',
    'fallOver': 'figure:fall-over',
    'grow': 'figure:grow',
    'shrink': 'figure:shrink',
    'rest': 'figure:rest',
  };

  Map<String, Object?> document(Map<String, Object?> json) {
    final doc = {...json, 'version': 6};
    final story = _copy(doc['story']);
    if (story == null) return doc;
    doc['story'] = story;
    final content = _copy(story['content']);
    if (content == null || content['type'] != 'scripted') return doc;
    story['content'] = content;
    const scriptPath = r'$.story.content.script';
    final script = _copy(content['script']);
    if (script == null) return doc;
    content['script'] = script;
    _list(script, 'scenes', (scene, path) {
      final travel = _copy(scene['travel']);
      if (travel != null) {
        scene['travel'] = travel;
        _list(travel, 'during', _step, '$path.travel.during');
      }
      _list(scene, 'timeline', _step, '$path.timeline');
    }, '$scriptPath.scenes');
    return doc;
  }

  void _step(Map<String, Object?> step, String path) {
    switch (step['type']) {
      case 'stageEffect':
        final effect = _kind(step, path, _stageEffects);
        final strength = step.remove('intensity');
        _put(step, path, {
          'effect': effect,
          if (strength != null) 'strength': strength,
          'source': null,
          'settings': <String, Object?>{},
        });
      case 'stageEffectEnd':
        final effect = step['kind'] == null
            ? step.remove('kind')
            : _kind(step, path, _stageEffects);
        _put(step, path, {'effect': effect, 'category': null});
      case 'figureEffect':
        _put(step, path, {
          'effect': _kind(step, path, _figureEffects),
          'settings': <String, Object?>{},
        });
      case 'enter':
        _put(step, path, {'peek': false});
      case 'move':
        _put(step, path, {'arc': 0.0, 'roll': false});
      case 'light':
        _put(step, path, {'flicker': null, 'edge': null});
      case 'together':
        _list(step, 'steps', _step, '$path.steps');
    }
  }

  /// Removes [step]'s `kind` and returns its id from [table]; a missing or unknown kind is
  /// rejected at its path.
  String _kind(
      Map<String, Object?> step, String path, Map<String, String> table) {
    final kind = step.remove('kind');
    final id = table[kind];
    if (id == null) {
      invalidAt('$path.kind',
          'expected one of ${table.keys.map((k) => '"$k"').join(', ')}');
    }
    return id;
  }

  void _put(
      Map<String, Object?> object, String path, Map<String, Object?> keys) {
    if (strict) {
      _add(object, path, keys);
      return;
    }
    for (final MapEntry(:key, :value) in keys.entries) {
      if (object.containsKey(key)) {
        object.putIfAbsent('${key}V5', () => object[key]);
      }
      object[key] = value;
    }
  }
}
