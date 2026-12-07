// SPDX-License-Identifier: AGPL-3.0-or-later

/// A story script: cast plus scenes, versioned.
///
/// Thin first slice to show the module pattern. The full model (backgrounds, actor placement,
/// timeline steps, voices), its JSON Schema and JSON mapping come with M1.
class StoryScript {
  const StoryScript({required this.version, required this.cast, required this.scenes});

  /// Format version. Bumped on every change to the format (ADR-0003).
  final int version;

  /// Characters that appear in the story. The narrator is not a cast member.
  final List<CastMember> cast;

  final List<Scene> scenes;
}

/// A role in the story, played by a figure from the drawings library.
class CastMember {
  const CastMember({required this.id, required this.figure});

  /// Id of the role inside this script (e.g. "dragon").
  final String id;

  final FigureRef figure;
}

/// One scene of the story. Background, placement and timeline come with M1.
class Scene {
  const Scene({required this.id});

  final String id;
}

/// Reference to a figure in the drawings library, by id. A script never holds image data.
extension type const FigureRef(String id) {}
