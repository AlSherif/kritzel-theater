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
