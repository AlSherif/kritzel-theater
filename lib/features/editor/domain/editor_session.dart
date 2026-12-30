// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories_model.dart'
    show ClipRef, EditResult, Edited, StoryScript;

/// One editing session of the story editor (plan record-in-place, Decision 1; ADR-0023): the
/// script as edited, undo and redo, the selected scene, whether anything is unsaved, and the
/// recordings made in this session. It knows no rule of a valid story: every change comes as
/// the [EditResult] of one of the script's pure edit operations (`stories/script`).
///
/// Undo and redo go back and forth through the scripts the edits made, at most [maxHistory]
/// steps back; a new edit after an undo drops what could be redone.
final class EditorSession {
  EditorSession(StoryScript script) : _history = [script];

  /// How many edits can be undone.
  static const maxHistory = 50;

  final List<StoryScript> _history;
  var _at = 0;
  // Index of the saved script in [_history]; -1 once it fell out of the history.
  var _savedAt = 0;

  /// The selected scene (an index into the script's scenes).
  var scene = 0;

  final _made = <String>{};

  /// The script as edited now.
  StoryScript get script => _history[_at];

  bool get canUndo => _at > 0;
  bool get canRedo => _at < _history.length - 1;

  /// Whether the script differs from the one saved last (or loaded).
  bool get unsaved => _at != _savedAt;

  /// Applies [result]: an [Edited] script becomes the current one (one undo step); an
  /// [Unchanged] or [EditRefused] result changes nothing. Returns [result].
  EditResult apply(EditResult result) {
    if (result case Edited(:final script)) {
      _history
        ..removeRange(_at + 1, _history.length)
        ..add(script);
      _at++;
      // The saved script was among those that could have been redone: it is gone.
      if (_savedAt >= _at) _savedAt = -1;
      if (_history.length > maxHistory + 1) {
        _history.removeAt(0);
        _at--;
        _savedAt = _savedAt <= 0 ? -1 : _savedAt - 1;
      }
    }
    return result;
  }

  void undo() {
    if (canUndo) _at--;
  }

  void redo() {
    if (canRedo) _at++;
  }

  /// The current script was saved.
  void markSaved() => _savedAt = _at;

  /// Notes a recording made in this session (so it can be deleted if nothing keeps it).
  void made(ClipRef recording) => _made.add(recording.id);

  /// The recordings made in this session.
  Set<ClipRef> get madeRecordings => {for (final id in _made) ClipRef(id)};
}
