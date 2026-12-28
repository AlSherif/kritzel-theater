// SPDX-License-Identifier: AGPL-3.0-or-later

/// The plan of a story (ADR-0038, decision 2): what the playwright decided before writing, read
/// leniently from labelled plain text. Every field is as written; one the plan lacks is empty.
/// [extras] keeps the labels this version doesn't know with their text (ADR-0026), [text] the
/// plan as written. Kept in the session only (decision 6, P6): never stored, never logged.
final class StoryPlan {
  StoryPlan({
    this.premises = '',
    this.obvious = '',
    this.choice = '',
    this.want = '',
    this.obstacle = '',
    this.turn = '',
    this.cost = '',
    this.lastImage = '',
    this.runningElement = '',
    Map<String, String> voices = const {},
    List<String> beats = const [],
    this.title = '',
    this.length = '',
    Map<String, String> extras = const {},
    required this.text,
  })  : voices = Map.unmodifiable(voices),
        beats = List.unmodifiable(beats),
        extras = Map.unmodifiable(extras);

  final String premises, obvious, choice;
  final String want, obstacle, turn, cost, lastImage, runningElement;

  /// How each speaking character talks, by its name.
  final Map<String, String> voices;
  final List<String> beats;
  final String title;

  /// The length the plan names (`short`, `full`), or empty.
  final String length;
  final Map<String, String> extras;
  final String text;
}
