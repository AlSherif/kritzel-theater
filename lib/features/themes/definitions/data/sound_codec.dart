// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:flutter/services.dart';

import '../domain/interface_sounds.dart';
import '../domain/look_definitions.dart';

// The reader of `assets/themes/sounds.json` (plan motion-and-sound, T3). It keeps what it
// doesn't know (an event or a sound id of a later version) and skips only what is broken,
// naming it (ADR-0026).

const soundsFormat = 'kritzel-theater.themes.sounds';
const soundsVersion = 1;
const soundsFileName = 'sounds.json';
const soundsAsset = 'assets/themes/$soundsFileName';

final _fileName = RegExp(r'^[A-Za-z0-9_][A-Za-z0-9_.-]*$');

/// Reads the sounds file's [text]. A file that is no sounds file gives the empty map.
SoundMap decodeSounds(String text, {String name = soundsFileName}) {
  final problems = <DefinitionProblem>[];
  SoundMap broken(String message) =>
      SoundMap(problems: [DefinitionProblem(name, message)]);
  final Object? json;
  try {
    json = jsonDecode(text);
  } on FormatException catch (e) {
    return broken('not JSON (${e.message})');
  }
  if (json is! Map<String, Object?>) return broken('not an object');
  if (json['format'] != soundsFormat) {
    return broken('not a "$soundsFormat" file');
  }
  final version = json['version'];
  if (version is! int || version < 1) return broken('no version');
  if (version > soundsVersion) {
    problems.add(DefinitionProblem(
        name,
        'version $version is newer than $soundsVersion; read as far as it '
        'is understood'));
  }
  final files = <SoundId, String>{};
  final sounds = json['sounds'];
  if (sounds is Map<String, Object?>) {
    for (final MapEntry(key: id, :value) in sounds.entries) {
      final file = value is Map<String, Object?> ? value['file'] : null;
      // a plain file name in the sounds folder, never a path out of it
      if (file is String && _fileName.hasMatch(file) && !file.contains('..')) {
        files[SoundId(id)] = file;
      } else {
        problems.add(DefinitionProblem(name, 'no file name', id: id));
      }
    }
  } else {
    problems.add(DefinitionProblem(name, 'no sounds'));
  }
  SoundId? sound(Object? value, String event) {
    if (value is! String) return null;
    if (!files.containsKey(SoundId(value))) {
      problems.add(DefinitionProblem(name, 'names the unknown sound "$value"',
          id: event));
      return null;
    }
    return SoundId(value);
  }

  Map<String, SoundId> byId(Object? value, String event) => {
        if (value is Map<String, Object?>)
          for (final MapEntry(:key, value: v) in value.entries)
            if (sound(v, event) case final id?) key: id,
      };

  final events = <LookEvent, EventSounds>{};
  final listed = json['events'];
  if (listed is Map<String, Object?>) {
    for (final MapEntry(key: event, :value) in listed.entries) {
      if (value is! Map<String, Object?>) {
        problems.add(DefinitionProblem(name, 'not an object', id: event));
        continue;
      }
      events[LookEvent(event)] = EventSounds(
        byMedium: byId(value['media'], event),
        byTheme: byId(value['themes'], event),
        any: sound(value['default'], event),
      );
    }
  } else {
    problems.add(DefinitionProblem(name, 'no events'));
  }
  return SoundMap(files: files, events: events, problems: problems);
}

/// The sounds file shipped with the app, read from [bundle] (default: the app's). A file that
/// can't be loaded gives the empty map with the problem.
Future<SoundMap> loadBundledSounds([AssetBundle? bundle]) async {
  final String text;
  try {
    text = await (bundle ?? rootBundle).loadString(soundsAsset);
  } on Object catch (e) {
    return SoundMap(
        problems: [DefinitionProblem(soundsFileName, 'not found ($e)')]);
  }
  return decodeSounds(text);
}
