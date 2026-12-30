// SPDX-License-Identifier: AGPL-3.0-or-later

import 'stage_pack.dart';

/// One story of the bundle's `index.json` (plan web-stage-spike, Decision 8): its published id
/// (`<input>-<letter>`, lower case, letters, digits and hyphens: what the address's
/// `#story-<id>` names), the input it was written for, its place on the ratings page, its own
/// title, language and audience, its file and the packs its pictures are in. The writer only in a
/// local build made with `--writers`; the published index names none.
final class IndexedStory {
  const IndexedStory({
    required this.id,
    required this.input,
    required this.title,
    required this.language,
    required this.file,
    required this.packs,
    this.letter,
    this.audience,
    this.group,
    this.writer,
  });

  factory IndexedStory.fromJson(Map<String, Object?> json) => IndexedStory(
        id: json['id']! as String,
        input: json['input']! as String,
        letter: json['letter'] as String?,
        title: json['title']! as String,
        language: json['language']! as String,
        audience: json['audience'] as String?,
        file: json['file']! as String,
        packs: [for (final p in json['packs']! as List) '$p'],
        group: json['group'] as String?,
        writer: json['writer'] as String?,
      );

  final String id;
  final String input;

  /// `A` to `E` on the ratings page; null for a story without one (a local story of a real
  /// drawing).
  final String? letter;
  final String title;

  /// The story's language (`de`, `en`).
  final String language;

  /// The audience the story was written for (`little`, `child`, `teen`, `adult`); null unknown.
  final String? audience;

  /// The story's file in the bundle (the storage format, screens resolved).
  final String file;

  /// The packs its pictures are in.
  final List<String> packs;

  /// The heading it is listed under (null: its input).
  final String? group;

  /// The writer, only in a local build made with `--writers`.
  final String? writer;

  /// The heading the list shows it under.
  String get heading => group ?? input;

  /// How the list names it: the place on the ratings page, never the writer (published).
  String get label => [
        if (letter != null) 'Story $letter',
        title,
        if (writer != null) '($writer)',
      ].join(' · ');

  /// The voices' language tag of the story.
  String get voiceLanguage => language == 'de' ? 'de-DE' : 'en-US';

  /// Whether the story matches every word of [query] (its id, input, title, letter, language,
  /// audience and heading; case ignored).
  bool matches(String query) {
    final words =
        query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    final text = [
      id,
      input,
      title,
      if (letter != null) 'story $letter',
      language,
      if (audience != null) audience!,
      heading,
      if (writer != null) writer!,
    ].join(' ').toLowerCase();
    return words.every(text.contains);
  }
}

/// The bundle's index: its mode (`publish`, `local`) and stories.
final class StoryIndex {
  StoryIndex({required this.mode, required List<IndexedStory> stories})
      : stories = List.unmodifiable(stories);

  factory StoryIndex.fromJson(Map<String, Object?> json) {
    if (json['format'] != stageIndexFormat) {
      throw const StagePackException('not a web stage index');
    }
    if (json['version'] != stageIndexVersion) {
      throw StagePackException('index version ${json['version']}, this player '
          'reads $stageIndexVersion');
    }
    return StoryIndex(
      mode: json['mode']! as String,
      stories: [
        for (final s in json['stories']! as List)
          IndexedStory.fromJson((s as Map).cast<String, Object?>()),
      ],
    );
  }

  final String mode;
  final List<IndexedStory> stories;

  /// The story [id] names; null if none.
  IndexedStory? byId(String id) => stories.where((s) => s.id == id).firstOrNull;

  /// The stories matching [query], by heading in the index's order.
  List<({String heading, List<IndexedStory> stories})> grouped(String query) {
    final groups = <String, List<IndexedStory>>{};
    for (final story in stories) {
      if (story.matches(query)) (groups[story.heading] ??= []).add(story);
    }
    return [
      for (final MapEntry(:key, :value) in groups.entries)
        (heading: key, stories: value),
    ];
  }
}

/// The story id an address's fragment names: `#story-<id>` (or `#bench-<id>` for a measured
/// run, [benchOf]); null for anything else. Only a plain name passes through the artifact host
/// (letters, digits, hyphens), so nothing else is read.
String? storyOfFragment(String fragment) => _idOf(fragment, 'story-');

/// The story a measured run's fragment `#bench-<id>` names; null otherwise.
String? benchOf(String fragment) => _idOf(fragment, 'bench-');

String? _idOf(String fragment, String prefix) {
  final text = fragment.startsWith('#') ? fragment.substring(1) : fragment;
  if (!text.startsWith(prefix)) return null;
  final id = text.substring(prefix.length);
  return RegExp(r'^[a-z0-9-]+$').hasMatch(id) ? id : null;
}
