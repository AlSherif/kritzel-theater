// SPDX-License-Identifier: AGPL-3.0-or-later

// Debug-only developer player of the story spike (plan story-generation-spike, Decision 8;
// docs/evaluations/story-generation.md, "How to watch the stories"). It lives outside lib/, so
// lib/main.dart never imports it and no release build contains it; it adds no assets. It lists
// the generated stories of a bundle folder and plays the chosen one on the real stage
// (`TheaterScreen`), with the figures and plates cut from the six real photos.
//
// Build the bundle first (local only; real photo derivatives are never committed):
//
//   KRITZEL_STORY_BUNDLE=1 flutter test test/eval/story_player_bundle_test.dart
//
// iOS simulator (it reads the host folder):
//
//   flutter run -t tool/story_player_main.dart -d <simulator> \
//     --dart-define=STORY_PLAYER_DIR=$PWD/build/eval/story-player
//
// Android emulator or phone, iPhone or iPad: without STORY_PLAYER_DIR it reads
// `story-player/` in the app's documents folder; copy the bundle there (see the evaluation).

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';
import 'package:kritzel_theater/features/stories/library/domain/story.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

const _dirDefine = String.fromEnvironment('STORY_PLAYER_DIR');

/// Plays the first story whose file path contains this text at once (for checks without a tap,
/// e.g. `room-box-c`).
const _playDefine = String.fromEnvironment('STORY_PLAYER_PLAY');

void main() {
  if (!kDebugMode) {
    throw StateError('tool/story_player_main.dart is for debug runs only.');
  }
  runApp(MaterialApp(
    title: 'Story player (developer)',
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const _StoryList(),
  ));
}

/// The bundle folder: STORY_PLAYER_DIR, else `story-player/` in the app's documents folder.
Future<Directory> _bundle() async => _dirDefine.isNotEmpty
    ? Directory(_dirDefine)
    : Directory(
        '${(await getApplicationDocumentsDirectory()).path}/story-player');

/// One story of the bundle's index.
typedef _Entry = ({String file, String title, String language, String about});

class _StoryList extends StatefulWidget {
  const _StoryList();

  @override
  State<_StoryList> createState() => _StoryListState();
}

class _StoryListState extends State<_StoryList> {
  Directory? _dir;
  Map<String, Object?>? _index;
  String? _problem;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final dir = await _bundle();
    final file = File('${dir.path}/index.json');
    if (!file.existsSync()) {
      setState(() => _problem = 'No bundle in ${dir.path} (index.json missing). '
          'See docs/evaluations/story-generation.md, "How to watch the stories".');
      return;
    }
    setState(() {
      _dir = dir;
      _index = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    });
    if (_playDefine.isNotEmpty) {
      final entry =
          _entries.where((e) => e.file.contains(_playDefine)).firstOrNull;
      if (entry != null) await _play(entry);
    }
  }

  List<_Entry> get _entries => [
        for (final s in (_index?['stories'] as List? ?? const []).cast<Map>())
          (
            file: s['file'] as String,
            title: s['title'] as String,
            language: s['language'] as String,
            about: (s['tags'] as List)
                .map((t) => '$t'.split(':').skip(1).join(':'))
                .join(' · '),
          ),
      ];

  Future<void> _play(_Entry entry) async {
    final dir = _dir!;
    final story = decodeStory(
        jsonDecode(File('${dir.path}/${entry.file}').readAsStringSync()));
    final validation = validateScript((story.content as ScriptedStory).script);
    if (validation is! ValidScript) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Invalid script: ${entry.file}')));
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => TheaterScreen(
        script: validation,
        language: entry.language == 'de' ? 'de-DE' : 'en-US',
        images: _BundleImages(dir, _index!),
      ),
    ));
  }

  String _filter = '';

  @override
  Widget build(BuildContext context) {
    final words = _filter.toLowerCase().split(' ').where((w) => w.isNotEmpty);
    final entries = [
      for (final e in _entries)
        if (words.every(
            (w) => '${e.title} ${e.about} ${e.file}'.toLowerCase().contains(w)))
          e,
    ];
    return Scaffold(
      appBar: AppBar(title: Text('Generated stories (${entries.length})')),
      body: _problem != null
          ? Padding(padding: const EdgeInsets.all(24), child: Text(_problem!))
          : Column(children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  key: const ValueKey('storyFilter'),
                  decoration: const InputDecoration(
                      labelText: 'Filter (model, flow, prompt, title)'),
                  onChanged: (v) => setState(() => _filter = v),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: entries.length,
                  itemBuilder: (context, i) => ListTile(
                    key: ValueKey('story-${entries[i].file}'),
                    title: Text(entries[i].title),
                    subtitle: Text(entries[i].about),
                    trailing: const Icon(Icons.play_arrow),
                    onTap: () => _play(entries[i]),
                  ),
                ),
              ),
            ]),
    );
  }
}

/// The bundle's cut-outs (by figure id) and plates (by drawing ref); missing ones read as null
/// (the stage shows a placeholder).
final class _BundleImages implements TheaterImages {
  _BundleImages(this._dir, this._index);

  final Directory _dir;
  final Map<String, Object?> _index;

  Uint8List? _read(String? file) {
    if (file == null) return null;
    final f = File('${_dir.path}/$file');
    return f.existsSync() ? f.readAsBytesSync() : null;
  }

  @override
  Future<FigureImage?> figure(FigureRef figure) async {
    final entry = (_index['figures'] as Map?)?[figure.id] as Map?;
    final bytes = _read(entry?['file'] as String?);
    if (bytes == null) return null;
    final view = SpriteView.values.byName(entry!['view'] as String);
    final heading = entry['heading'] as int;
    return FigureImage(bytes,
        orientation: SpriteOrientation(
            view,
            switch (view) {
              SpriteView.side || SpriteView.top => heading,
              _ => null,
            }));
  }

  @override
  Future<Uint8List?> drawing(DrawingRef drawing) async =>
      _read((_index['plates'] as Map?)?[drawing.id] as String?);
}
