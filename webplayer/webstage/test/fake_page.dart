// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:kritzel_web_stage/src/page_port.dart';
import 'package:kritzel_web_stage/src/stage_pack.dart';
import 'package:kritzel_web_stage/src/voice_choice.dart';

/// A page for the tests: files from a map, a fragment the test sets, fake voices.
final class FakePage implements StagePage {
  FakePage(this.files, {String fragment = ''}) : _fragment = fragment;

  final Map<String, Object> files;
  String _fragment;
  final fetched = <String>[];
  final results = <String>[];
  final _changes = StreamController<String>.broadcast();

  /// Sets the fragment as the browser would after a click on a link.
  void go(String fragment) {
    _fragment = fragment;
    _changes.add(fragment);
  }

  @override
  Future<Uint8List> fetch(String path) async {
    fetched.add(path);
    final file = files[path];
    if (file == null) throw StateError('$path: 404');
    return file is Uint8List
        ? file
        : Uint8List.fromList(utf8.encode(jsonEncode(file)));
  }

  @override
  String get fragment => _fragment;

  @override
  Stream<String> get fragmentChanges => _changes.stream;

  @override
  void showFragment(String fragment) => _fragment = fragment;

  @override
  Future<List<BrowserVoiceInfo>> voices() async => const [
        BrowserVoiceInfo(name: 'Anna', uri: 'anna', lang: 'de-DE', local: true),
        BrowserVoiceInfo(
            name: 'Samantha', uri: 'samantha', lang: 'en-US', local: true),
      ];

  @override
  Stream<void> get voicesChanged => const Stream.empty();

  @override
  SpeechEngine get speech => const _SilentSpeech();

  @override
  double now() => 0;

  @override
  List<({String url, int transferred, int encoded})> resources() => const [];

  @override
  String get browser => 'test';

  @override
  Future<bool> postResult(String json) async {
    results.add(json);
    return true;
  }
}

final class _SilentSpeech implements SpeechEngine {
  const _SilentSpeech();

  @override
  Future<bool> speak(String text,
          {required String lang,
          required String voiceUri,
          required double pitch,
          required double rate}) async =>
      true;

  @override
  void cancel() {}

  @override
  void pause() {}

  @override
  void resume() {}
}

/// A bundle index of [stories] (id, input, letter, title, language).
Map<String, Object?> indexOf(
        List<
                (
                  String id,
                  String input,
                  String? letter,
                  String title,
                  String language
                )>
            stories) =>
    {
      'format': stageIndexFormat,
      'version': stageIndexVersion,
      'mode': 'publish',
      'stories': [
        for (final (id, input, letter, title, language) in stories)
          {
            'id': id,
            'input': input,
            if (letter != null) 'letter': letter,
            'title': title,
            'language': language,
            'audience': 'child',
            'file': 'stories/$id.json',
            'packs': ['packs/p.json'],
          },
      ],
    };

/// A small valid story on paper: one narrator line.
Map<String, Object?> paperStory(String id, String title) => {
      'format': 'kritzel-theater.story',
      'version': 8,
      'story': {
        'id': id,
        'title': title,
        'language': 'en',
        'createdAt': '2026-12-30T12:00:00Z',
        'updatedAt': '2026-12-30T12:00:00Z',
        'tags': [],
        'marks': [],
        'sources': [],
        'origin': 'madeHere',
        'basedOn': null,
        'brief': null,
        'audience': 'child',
        'content': {
          'type': 'scripted',
          'script': {
            'mood': 'cheerful',
            'style': 'paper',
            'look': {'mood': 'cheerful', 'season': 'none'},
            'opening': _change('paperDissolve', 'day'),
            'closing': _change('fade', 'day'),
            'cast': [
              {
                'id': 'fox',
                'name': 'Fox',
                'figure': 'drawing/0',
                'voice': {'pitch': 1.0, 'speed': 1.0},
              },
            ],
            'scenes': [
              {
                'id': 'scene_1',
                'transition': {
                  'type': 'fade',
                  'durationMs': 600,
                  'change': _change('fade', 'paper'),
                },
                'backdrop': {
                  'type': 'canvas',
                  'fill': {'type': 'solid', 'color': '#FFFFF8E7'},
                  'items': [],
                },
                'travel': null,
                'stageWish': null,
                'look': {
                  'weather': 'sunny',
                  'time': 'morning',
                  'nightStrength': 'normal',
                  'lightOn': null,
                  'lightSources': 'auto',
                  'skyBodies': 'auto',
                  'variants': {},
                  'mood': null,
                  'season': null,
                },
                'onStage': [
                  {
                    'role': 'fox',
                    'at': {'x': 0.5, 'y': 0.8},
                    'facing': 'right',
                    'scale': 1.0,
                    'figure': null,
                  },
                ],
                'timeline': [
                  {
                    'type': 'say',
                    'speaker': {'type': 'narrator'},
                    'text': 'Once upon a time.',
                    'recording': null,
                  },
                ],
              },
            ],
          },
        },
      },
    };

Map<String, Object?> _change(String kind, String colour) => {
      'kind': kind,
      'pace': 'normal',
      'colour': colour,
      'edge': 'soft',
      'at': null,
      'toward': null,
    };
