// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/audio/audio.dart'
    show
        RecordingId,
        RecordingKept,
        RecordingRemoved,
        ScreenHint,
        recordingTidierProvider,
        showRecordSheet;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/theater.dart'
    show SceneStartView, theaterImagesProvider;
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/widgets/full_sheet.dart';
import 'figure_chooser_sheet.dart';
import 'story_editor_controller.dart';

/// The story editor v1 (plan record-in-place; ADR-0023): a saved story's scenes as a strip, the
/// chosen scene's lines as big cards; tapping a line shows its text large to edit it and to
/// record it in place (`audio`'s record sheet; the recording plays instead of the voice). "Play
/// from this scene" plays the story as edited from there (through `stories`' [StoryStage], the
/// theater); "Save" stores it through `stories`. Undo and redo; leaving with unsaved changes
/// asks. Every change is one of the script's pure edit operations; the editor keeps only the
/// session.
///
/// The scene's "Stage" view (plan manual-adjustment) is the theater's [SceneStartView]: the
/// scene's start as the show draws it, with its look (plan editor-scene-looks); dragging a role moves its start place, pinching sizes it;
/// "Swap figure" lets another figure (`drawings`' chooser) play the chosen role in the whole
/// story or in this scene only, "Swap background" puts the scene on another stage set screen or
/// paper (`stories`' [showScreenChooser]).
class StoryEditorScreen extends ConsumerStatefulWidget {
  const StoryEditorScreen({super.key, required this.story, this.at});

  final StoryId story;

  /// The line to open first (plan language-check: "Change the line" from the language check):
  /// its scene is shown and the line's sheet opens once the story is loaded.
  final LinePath? at;

  @override
  ConsumerState<StoryEditorScreen> createState() => _StoryEditorScreenState();
}

class _StoryEditorScreenState extends ConsumerState<StoryEditorScreen> {
  late final StoryEditorController _c = StoryEditorController(
    storyId: widget.story,
    library: ref.read(storyLibraryProvider),
    tidier: ref.read(recordingTidierProvider),
    resolve: (story) async =>
        (await ref.read(playableStoriesProvider).of(story)).script,
  );
  var _playing = false;

  /// Whether the scene's stage is shown (else its lines), and the role chosen on it.
  var _stage = false;
  RoleId? _role;
  var _choosing = false;

  @override
  void initState() {
    super.initState();
    _c.addListener(_changed);
    _c.open().then((_) => _openAt());
  }

  /// Shows [StoryEditorScreen.at]'s scene and opens its line; nothing for a line that is gone.
  Future<void> _openAt() async {
    final at = widget.at;
    final session = _c.session;
    if (at == null || session == null || !mounted) return;
    final scene = session.script.scenes.indexWhere((s) => s.id == at.scene);
    if (scene < 0) return;
    _c.selectScene(scene);
    final line = linesWithPaths(session.script.scenes[scene])
        .where((l) => l.path == at)
        .firstOrNull;
    if (line == null) return;
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) await _openLine(line);
  }

  @override
  void dispose() {
    _c.removeListener(_changed);
    unawaited(_c.close());
    _c.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _say(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  /// Tells the family why an edit was refused; true when it was.
  bool _refused(EditResult result) {
    if (result case EditRefused(:final reason)) {
      final l10n = AppLocalizations.of(context);
      _say(switch (reason) {
        EditRefusal.emptyText => l10n.editorRefusedEmpty,
        EditRefusal.breaksRule ||
        EditRefusal.textTooLong =>
          l10n.editorRefusedTooLong,
        EditRefusal.offStage ||
        EditRefusal.scaleOutOfRange =>
          l10n.editorRefusedStage,
        _ => l10n.editorRefused,
      });
      return true;
    }
    return false;
  }

  Future<bool> _save() async {
    final l10n = AppLocalizations.of(context);
    try {
      await _c.save();
      if (mounted) _say(l10n.editorSaved);
      return true;
    } catch (_) {
      if (mounted) _say(l10n.editorNotSaved);
      return false;
    }
  }

  Future<void> _leave() async {
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    switch (await askToLeave(context,
        title: l10n.editorLeaveTitle,
        message: l10n.editorLeaveMessage,
        keyPrefix: 'editorLeave')) {
      case LeaveChoice.save:
        if (await _save() && mounted) navigator.pop();
      case LeaveChoice.discard:
        if (mounted) navigator.pop();
      case LeaveChoice.cancel:
        break;
    }
  }

  Future<void> _playFrom(int scene) async {
    if (_playing) return;
    _playing = true;
    try {
      await ref
          .read(storyStageProvider)
          .playDraft(context, _c.fromScene(scene));
    } finally {
      _playing = false;
    }
  }

  String? _speakerName(StoryScript script, SayStep line) =>
      switch (line.speaker) {
        RoleSpeaker(:final role) =>
          script.cast.where((c) => c.id == role).firstOrNull?.name ??
              role.value,
        _ => null,
      };

  Future<void> _openLine(ScriptLine line) async {
    final script = _c.session!.script;
    final text = await showFullSheet<String>(
      context,
      closeKey: 'editorLineClose',
      messenger: true,
      builder: (_) => _LineSheet(
        controller: _c,
        path: line.path,
        speaker: _speakerName(script, line.line) ??
            AppLocalizations.of(context).editorNarrator,
        onRefused: _refused,
      ),
    );
    FocusManager.instance.primaryFocus?.unfocus();
    if (text != null && mounted) _refused(_c.setText(line.path, text));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final session = _c.session;
    return PopScope<Object?>(
      canPop: !_c.unsaved,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        // The body has no text field (the line sheet handles the keyboard itself): a keyboard
        // still closing must not squeeze the scenes and lines.
        resizeToAvoidBottomInset: false,
        appBar: AppBar(
          title: Text(l10n.editorTitle),
          actions: [
            ScreenHint(id: 'storyEditor', text: l10n.hintStoryEditor),
            IconButton(
              key: const ValueKey('editorUndo'),
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              tooltip: l10n.editorUndo,
              onPressed: session?.canUndo ?? false ? _c.undo : null,
              icon: const Icon(Icons.undo),
            ),
            IconButton(
              key: const ValueKey('editorRedo'),
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              tooltip: l10n.editorRedo,
              onPressed: session?.canRedo ?? false ? _c.redo : null,
              icon: const Icon(Icons.redo),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton.tonalIcon(
                key: const ValueKey('editorSave'),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: _c.unsaved && !_c.saving ? _save : null,
                icon: const Icon(Icons.save),
                label: Text(l10n.save),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: switch (_c.load) {
            EditorLoad.loading =>
              const Center(child: CircularProgressIndicator()),
            EditorLoad.missing => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(l10n.editorCannotOpen,
                      key: const ValueKey('editorCannotOpen'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge),
                ),
              ),
            EditorLoad.ready => _body(context, session!.script, session.scene),
          },
        ),
      ),
    );
  }

  Widget _body(BuildContext context, StoryScript script, int selected) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scene = script.scenes[selected];
    final lines = linesWithPaths(scene);
    final unknown = unknownStepsIn(scene);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 72,
          child: ListView(
            key: const ValueKey('editorScenes'),
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            children: [
              for (final (i, _) in script.scenes.indexed)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    key: ValueKey('editorScene-$i'),
                    label: Text(l10n.editorScene(i + 1),
                        style: theme.textTheme.titleMedium),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    selected: i == selected,
                    onSelected: (_) => _c.selectScene(i),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SegmentedButton<bool>(
                style: SegmentedButton.styleFrom(
                    minimumSize: const Size(0, 56),
                    textStyle: theme.textTheme.titleMedium),
                segments: [
                  ButtonSegment(
                      value: false,
                      icon: const Icon(Icons.notes,
                          key: ValueKey('editorShowLines')),
                      label: Text(l10n.editorShowLines)),
                  ButtonSegment(
                      value: true,
                      icon: const Icon(Icons.theaters,
                          key: ValueKey('editorShowStage')),
                      label: Text(l10n.editorShowStage)),
                ],
                selected: {_stage},
                showSelectedIcon: false,
                onSelectionChanged: (chosen) =>
                    setState(() => _stage = chosen.single),
              ),
              FilledButton.icon(
                key: const ValueKey('editorPlayFromScene'),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
                onPressed: () => _playFrom(selected),
                icon: const Icon(Icons.play_arrow, size: 32),
                label: Text(l10n.editorPlayFromScene),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _stage
              ? _stageView(context, script, scene)
              : lines.isEmpty && unknown == 0
                  ? Center(
                      child: Text(l10n.editorNoLines,
                          key: const ValueKey('editorNoLines'),
                          style: theme.textTheme.titleMedium))
                  : ListView.builder(
                      key: const ValueKey('editorLines'),
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                      itemCount: lines.length + (unknown > 0 ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index == lines.length) {
                          // Kept and skipped when the story plays (ADR-0026).
                          return Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 760),
                              child: Card(
                                key: const ValueKey('editorUnknownSteps'),
                                child: ListTile(
                                  minTileHeight: 72,
                                  leading: const Icon(Icons.help_outline),
                                  title: Text(l10n.editorUnknownSteps(unknown)),
                                ),
                              ),
                            ),
                          );
                        }
                        final line = lines[index];
                        final speaker = _speakerName(script, line.line) ??
                            l10n.editorNarrator;
                        return Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 760),
                            child: Card(
                              key: ValueKey('editorLine-$index'),
                              child: InkWell(
                                onTap: () => _openLine(line),
                                child: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(minHeight: 72),
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Row(children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(speaker,
                                                style: theme
                                                    .textTheme.titleSmall
                                                    ?.copyWith(
                                                        color: theme.colorScheme
                                                            .primary)),
                                            Text(line.line.text,
                                                key: ValueKey(
                                                    'editorLineText-$index'),
                                                style:
                                                    theme.textTheme.titleLarge),
                                          ],
                                        ),
                                      ),
                                      if (line.line.recording != null)
                                        Tooltip(
                                          message: l10n.editorRecorded,
                                          child: Icon(Icons.mic,
                                              key: ValueKey(
                                                  'editorLineRecorded-$index'),
                                              size: 32,
                                              color: theme.colorScheme.error),
                                        ),
                                    ]),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }

  /// The scene's stage: its start as the show draws it, with the chosen role's tools beside it
  /// (wide) or below it.
  Widget _stageView(BuildContext context, StoryScript script, Scene scene) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final role = _role;
    final member = script.cast.where((c) => c.id == role).firstOrNull;
    final placement = scene.onStage.where((p) => p.role == role).firstOrNull;
    final view = Center(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: SceneStartView(
          key: const ValueKey('editorStage'),
          cast: script.cast,
          // The scene's start with its look (plan editor-scene-looks); only the backdrop is
          // the one shown (a stage set screen resolved).
          scene: Scene(
            id: scene.id,
            backdrop: _c.shownBackdrop(scene),
            look: scene.look,
            onStage: scene.onStage,
          ),
          look: script.look,
          mood: script.mood,
          style: script.style,
          // The story's audience: a little ones' story plays gentle here as in the show
          // (review G1); not loaded yet: the safe side, the little ones' limits (ADR-0039).
          audience: _c.story?.audience ?? StoryAudience.little,
          images: ref.watch(theaterImagesProvider),
          selected: role,
          onTap: (tapped) => setState(() => _role = tapped),
          onMove: (role, at) => _refused(_c.moveRole(role, at)),
          onScale: (role, scale) => _refused(_c.scaleRole(role, scale)),
        ),
      ),
    );
    // A column (not a lazy list): every element stays reachable.
    final tools = SingleChildScrollView(
      key: const ValueKey('editorStageTools'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.editorStageHint, style: theme.textTheme.bodyLarge),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in script.cast)
              ChoiceChip(
                key: ValueKey('editorRole-${c.id.value}'),
                label: Text(c.name, style: theme.textTheme.titleMedium),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                selected: c.id == role,
                onSelected: (on) => setState(() => _role = on ? c.id : null),
              ),
          ]),
          const SizedBox(height: 12),
          if (member == null)
            Text(l10n.editorChooseRole,
                key: const ValueKey('editorChooseRole'),
                style: theme.textTheme.titleMedium)
          else ...[
            if (placement == null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(l10n.editorRoleEntersLater(member.name),
                    key: const ValueKey('editorRoleEntersLater'),
                    style: theme.textTheme.titleMedium),
              ),
            OutlinedButton.icon(
              key: const ValueKey('editorSwapFigure'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
              onPressed: () => _swapFigure(member, placement),
              icon: const Icon(Icons.swap_horiz, size: 28),
              label: Text(l10n.editorSwapFigure),
            ),
            if (placement?.figure != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: TextButton.icon(
                  key: const ValueKey('editorSceneFigureBack'),
                  style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: () =>
                      _refused(_c.swapFigureInScene(member.id, null)),
                  icon: const Icon(Icons.undo),
                  label: Text(l10n.editorSceneFigureBack),
                ),
              ),
          ],
          const SizedBox(height: 16),
          OutlinedButton.icon(
            key: const ValueKey('editorSwapBackdrop'),
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
            onPressed: () => _swapBackdrop(scene),
            icon: const Icon(Icons.wallpaper, size: 28),
            label: Text(l10n.editorSwapBackdrop),
          ),
        ],
      ),
    );
    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth > constraints.maxHeight) {
        return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: view),
          SizedBox(
              width: (constraints.maxWidth * 0.36).clamp(240.0, 360.0),
              child: tools),
        ]);
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        view,
        Expanded(child: tools),
      ]);
    });
  }

  /// "Swap figure": where the new figure plays the role (asked when the role stands on stage at
  /// the scene's start, so it can play it in this scene only), then which figure.
  Future<void> _swapFigure(CastMember member, Placement? placement) async {
    if (_choosing) return;
    _choosing = true;
    try {
      var whole = true;
      if (placement != null) {
        final answer = await _askWhere(member.name);
        if (answer == null || !mounted) return;
        whole = answer;
      }
      final figure = await showFigureChooser(context,
          current: whole ? member.figure : placement?.figure ?? member.figure);
      if (figure == null || !mounted) return;
      _refused(whole
          ? _c.swapFigure(member.id, figure)
          : _c.swapFigureInScene(member.id, figure));
    } finally {
      _choosing = false;
    }
  }

  /// True: the whole story; false: this scene only; null: closed.
  Future<bool?> _askWhere(String name) {
    final l10n = AppLocalizations.of(context);
    return showDialog<bool>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(l10n.editorSwapWhere(name)),
        children: [
          for (final (whole, key, label) in [
            (true, 'editorSwapWhole', l10n.editorSwapWhole),
            (false, 'editorSwapScene', l10n.editorSwapScene),
          ])
            SimpleDialogOption(
              key: ValueKey(key),
              onPressed: () => Navigator.of(context).pop(whole),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(label,
                        style: Theme.of(context).textTheme.titleMedium)),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _swapBackdrop(Scene scene) async {
    if (_choosing) return;
    _choosing = true;
    try {
      final backdrop =
          await showScreenChooser(context, current: scene.backdrop);
      if (backdrop == null || !mounted) return;
      _refused(_c.swapSceneBackdrop(backdrop));
    } finally {
      _choosing = false;
    }
  }
}

/// A line opened large: its text to edit and its recording (record, or change the recording).
/// Closes with the text as typed (applied by the editor as one edit); a recording is applied at
/// once.
class _LineSheet extends StatefulWidget {
  const _LineSheet(
      {required this.controller,
      required this.path,
      required this.speaker,
      required this.onRefused});

  final StoryEditorController controller;
  final LinePath path;
  final String speaker;
  final bool Function(EditResult result) onRefused;

  @override
  State<_LineSheet> createState() => _LineSheetState();
}

class _LineSheetState extends State<_LineSheet> {
  StoryEditorController get _c => widget.controller;
  SayStep? get _line => lineAt(_c.session!.script, widget.path);
  late final _text = TextEditingController(text: _line?.text ?? '');
  var _recording = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _record() async {
    if (_recording) return;
    _recording = true;
    try {
      final current = _line?.recording;
      final result = await showRecordSheet(context,
          text: _text.text.trim().isEmpty ? _line?.text ?? '' : _text.text,
          speaker: widget.speaker,
          recording: current == null ? null : RecordingId(current.id));
      if (!mounted) return;
      switch (result) {
        case RecordingKept(:final id, :final isNew):
          widget.onRefused(_c.attach(widget.path, id, isNew: isNew));
        case RecordingRemoved():
          if (current != null) widget.onRefused(_c.remove(widget.path));
        case null:
          break;
      }
      setState(() {});
    } finally {
      _recording = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final recorded = _line?.recording != null;
    return SingleChildScrollView(
      key: const ValueKey('editorLineSheet'),
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.speaker,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(color: theme.colorScheme.primary)),
              const SizedBox(height: 8),
              TextField(
                key: const ValueKey('editorLineField'),
                controller: _text,
                minLines: 2,
                maxLines: 6,
                maxLength: ScriptLimits.maxLineLength,
                style: theme.textTheme.headlineSmall,
                decoration: InputDecoration(
                  labelText: l10n.editorLineText,
                  border: const OutlineInputBorder(),
                  counterText: '',
                ),
              ),
              const SizedBox(height: 16),
              if (recorded)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(children: [
                    Icon(Icons.mic, color: theme.colorScheme.error),
                    const SizedBox(width: 8),
                    Text(l10n.editorRecorded,
                        key: const ValueKey('editorLineIsRecorded'),
                        style: theme.textTheme.titleMedium),
                  ]),
                ),
              OutlinedButton.icon(
                key: const ValueKey('editorRecord'),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 64)),
                onPressed: _record,
                icon: const Icon(Icons.mic, size: 32),
                label: Text(
                    recorded ? l10n.editorChangeRecording : l10n.editorRecord),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const ValueKey('editorLineDone'),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
                onPressed: () => Navigator.of(context).pop(_text.text),
                icon: const Icon(Icons.check),
                label: Text(l10n.editorLineDone),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
