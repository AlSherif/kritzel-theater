// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:kritzel_theater/features/audio/audio.dart'
    show RecordingId, RecordingTidier;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/editor_session.dart';

/// What loading the story found.
enum EditorLoad { loading, ready, missing }

/// The story editor's state (plan record-in-place): loads the story through `stories`
/// ([StoryLibrary]), keeps the [EditorSession], applies the script's edit operations and saves.
/// Recordings made in the session that no stored story uses are deleted when the session ends
/// ([close]), through `audio`'s [RecordingTidier].
class StoryEditorController extends ChangeNotifier {
  StoryEditorController({
    required this.storyId,
    required StoryLibrary library,
    required RecordingTidier tidier,
    Future<StoryScript> Function(Story story)? resolve,
  })  : _library = library,
        _tidier = tidier,
        _resolve = resolve;

  final StoryId storyId;
  final StoryLibrary _library;
  final RecordingTidier _tidier;

  /// The story's play-time script (`stories`' `PlayableStories.of`: screens resolved); null =
  /// screens show paper.
  final Future<StoryScript> Function(Story story)? _resolve;

  /// What each screen a scene stands on shows now (resolved by [_resolve]), and those being
  /// resolved.
  final _shown = <ScreenRef, Backdrop>{};
  final _resolving = <ScreenRef>{};

  var _load = EditorLoad.loading;
  Story? _story;
  EditorSession? _session;
  var _saving = false;
  var _disposed = false;

  EditorLoad get load => _load;

  /// The story as loaded or last saved; null while loading or when it can't be edited.
  Story? get story => _story;

  /// The session; null while loading or when the story can't be edited.
  EditorSession? get session => _session;

  bool get saving => _saving;

  bool get unsaved => _session?.unsaved ?? false;

  /// The story as edited now.
  Story? get edited {
    final story = _story, session = _session;
    if (story == null || session == null) return null;
    return story.withContent(ScriptedStory(session.script));
  }

  /// Loads the story; a story that is gone, newer or damaged can't be edited
  /// ([EditorLoad.missing]).
  Future<void> open() async {
    try {
      final story = await _library.story(storyId);
      if (story != null) {
        _story = story;
        _session = EditorSession(switch (story.content) {
          ScriptedStory(:final script) => script,
        });
      }
    } catch (_) {
      // Unreadable here: can't be edited.
    }
    _load = _session == null ? EditorLoad.missing : EditorLoad.ready;
    _notify();
  }

  /// The backdrop the stage view shows for [scene]: a screen as it is now (paper until it is
  /// resolved, or when it is gone), else the scene's own.
  Backdrop shownBackdrop(Scene scene) => switch (scene.backdrop) {
        ScreenBackdrop(:final screen) => _shown[screen] ?? Backdrop.paper,
        final backdrop => backdrop,
      };

  /// Resolves the screens the script's scenes stand on that aren't resolved yet.
  Future<void> _resolveScreens() async {
    final resolve = _resolve, story = edited;
    if (resolve == null || story == null) return;
    final script = _session!.script;
    final missing = {
      for (final scene in script.scenes)
        if (scene.backdrop case ScreenBackdrop(:final screen)
            when !_shown.containsKey(screen) && !_resolving.contains(screen))
          screen,
    };
    if (missing.isEmpty) return;
    _resolving.addAll(missing);
    try {
      final resolved = await resolve(story);
      for (final (i, scene) in script.scenes.indexed) {
        if (scene.backdrop case ScreenBackdrop(:final screen)
            when missing.contains(screen) && i < resolved.scenes.length) {
          _shown[screen] = resolved.scenes[i].backdrop;
        }
      }
    } catch (_) {
      // Unreadable: the screens show paper.
    } finally {
      for (final screen in missing) {
        _shown.putIfAbsent(screen, () => Backdrop.paper);
      }
      _resolving.removeAll(missing);
      _notify();
    }
  }

  String get _sceneId => _session!.script.scenes[_session!.scene].id;

  /// Moves [role]'s start place in the scene shown ([moveStart]).
  EditResult moveRole(RoleId role, StagePoint at) =>
      _apply(moveStart(_session!.script, _sceneId, role, at));

  /// Sets [role]'s start size in the scene shown ([scaleStart]).
  EditResult scaleRole(RoleId role, double scale) =>
      _apply(scaleStart(_session!.script, _sceneId, role, scale));

  /// Lets [figure] play [role] in the whole story ([swapRoleFigure]); its own figure is no edit.
  EditResult swapFigure(RoleId role, FigureRef figure) {
    final session = _session!;
    if (session.script.cast.where((c) => c.id == role).firstOrNull?.figure ==
        figure) {
      return Edited(session.script);
    }
    return _apply(swapRoleFigure(session.script, role, figure));
  }

  /// Lets [figure] play [role] in the scene shown only; null = the cast figure again
  /// ([swapSceneFigure]).
  EditResult swapFigureInScene(RoleId role, FigureRef? figure) =>
      _apply(swapSceneFigure(_session!.script, _sceneId, role, figure));

  /// Sets the backdrop of the scene shown ([swapBackdrop]).
  EditResult swapSceneBackdrop(Backdrop backdrop) =>
      _apply(swapBackdrop(_session!.script, _sceneId, backdrop));

  void selectScene(int index) {
    final session = _session;
    if (session == null ||
        index < 0 ||
        index >= session.script.scenes.length ||
        index == session.scene) {
      return;
    }
    session.scene = index;
    _notify();
  }

  /// Sets a line's text ([setLineText]); a text unchanged is no edit.
  EditResult setText(LinePath line, String text) {
    final session = _session!;
    if (lineAt(session.script, line)?.text == text.trim()) {
      return Edited(session.script);
    }
    return _apply(setLineText(session.script, line, text));
  }

  /// Lets a line play recording [recording]; a [isNew] one was made in this session.
  EditResult attach(LinePath line, RecordingId recording,
      {bool isNew = false}) {
    final session = _session!;
    final clip = ClipRef(recording.value);
    if (isNew) session.made(clip);
    if (lineAt(session.script, line)?.recording == clip) {
      _notify(); // e.g. its trim changed: views reload the clip.
      return Edited(session.script);
    }
    return _apply(attachRecording(session.script, line, clip));
  }

  /// Lets a line speak with the voice again.
  EditResult remove(LinePath line) =>
      _apply(removeRecording(_session!.script, line));

  EditResult _apply(EditResult result) {
    _session!.apply(result);
    if (result is Edited) _notify();
    return result;
  }

  void undo() {
    _session?.undo();
    _notify();
  }

  void redo() {
    _session?.redo();
    _notify();
  }

  /// Saves the story as edited. Throws what [StoryLibrary.save] throws (nothing is stored then).
  /// A save while one is in flight waits for it, then saves again what changed meanwhile.
  Future<void> save() async {
    final running = _inFlight;
    if (running != null) {
      await running;
      if (unsaved) await save();
      return;
    }
    final saving = _save();
    _inFlight = saving;
    try {
      await saving;
    } finally {
      if (identical(_inFlight, saving)) _inFlight = null;
    }
  }

  Future<void>? _inFlight;

  Future<void> _save() async {
    final edited = this.edited, session = _session;
    if (edited == null || session == null) return;
    final saved = session.script;
    _saving = true;
    _notify();
    try {
      _story = await _library.save(edited);
      // Only what was saved counts as saved: an edit made meanwhile stays unsaved.
      if (identical(session.script, saved)) session.markSaved();
    } finally {
      _saving = false;
      _notify();
    }
  }

  /// Ends the session (the editor closes, saved or not): the recordings made in it that no
  /// stored story uses are deleted. Until then an undo may bring one back.
  Future<void> close() async {
    final session = _session;
    if (session == null) return;
    // A save in flight first, so its story's uses are stored before they are asked.
    try {
      await _inFlight;
    } catch (_) {
      // Not saved: its recordings count as unused.
    }
    // Asked against the stored stories: an edit left unsaved keeps nothing.
    await _tidier.deleteUnused(
        [for (final c in session.madeRecordings) RecordingId(c.id)]);
  }

  /// The story as edited from its scene at [index] on ("Play from this scene").
  Story fromScene(int index) => edited!
      .withContent(ScriptedStory(scriptFromScene(_session!.script, index)));

  void _notify() {
    if (_disposed) return;
    notifyListeners();
    if (_load == EditorLoad.ready) unawaited(_resolveScreens());
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
