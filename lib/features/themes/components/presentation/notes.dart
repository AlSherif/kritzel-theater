// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'basics.dart';
import 'kritzel_theme_scope.dart';
import 'specs.dart';
import 'surfaces.dart';

/// How long a note stays (Material's snack bar time); with an action, longer.
const noteTime = Duration(seconds: 4);
const noteTimeWithAction = Duration(seconds: 7);

/// The note on screen per overlay: a new one takes the old one's place.
final _shown = Expando<_NoteHandle>('note');

final class _NoteHandle {
  _NoteHandle(this.entry);
  final OverlayEntry entry;
  var gone = false;

  void remove() {
    if (gone) return;
    gone = true;
    entry.remove();
    entry.dispose();
  }
}

/// Shows a short note ("Saved", "Deleted", "… is used in …") as the look's paper note at the
/// screen's top edge (design system section 12, usability U13): it never lies on the actions
/// at a screen's foot, and it leaves the back mark and the heading's own actions free on a
/// phone. It lies above sheets and dialogs too. A tap takes it away; otherwise it goes by
/// itself. A new note replaces the one on screen. The screen reader announces it.
///
/// [key] is the note's key for tests; [action] one thing to do about it ("Undo"), which also
/// takes the note away.
void showNote(BuildContext context, String text,
    {Key? key, ActionSpec? action, Duration? duration}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  final look = KritzelThemeScope.of(context);
  final scale = componentScaleOf(context);
  final theme = Theme.of(context);
  hideNote(context);
  late final _NoteHandle handle;
  handle = _NoteHandle(OverlayEntry(
    builder: (_) => Theme(
      data: theme,
      child: inLook(
        look,
        scale,
        _Note(
          noteKey: key,
          text: text,
          action: action,
          duration:
              duration ?? (action == null ? noteTime : noteTimeWithAction),
          onGone: () {
            if (identical(_shown[overlay], handle)) _shown[overlay] = null;
            handle.remove();
          },
        ),
      ),
    ),
  ));
  _shown[overlay] = handle;
  overlay.insert(handle.entry);
}

/// Takes the note on screen away, if there is one.
void hideNote(BuildContext context) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  _shown[overlay]?.remove();
  _shown[overlay] = null;
}

class _Note extends StatefulWidget {
  const _Note({
    required this.noteKey,
    required this.text,
    required this.action,
    required this.duration,
    required this.onGone,
  });

  /// The key of the note's paper (what a test finds and measures).
  final Key? noteKey;
  final String text;
  final ActionSpec? action;
  final Duration duration;
  final VoidCallback onGone;

  @override
  State<_Note> createState() => _NoteState();
}

class _NoteState extends State<_Note> with SingleTickerProviderStateMixin {
  late final AnimationController _in = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 180));
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.duration, widget.onGone);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (lookIsStill(context)) {
      _in.value = 1;
    } else if (_in.status == AnimationStatus.dismissed) {
      _in.forward();
    }
    // the heading is laid out after this build (a turned device): place the note again
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  /// Where the note lies at the top edge. On a phone: in the middle, the back mark's place
  /// free on both sides (as wide as a heading's one action). On a wider screen the heading's
  /// actions stand beside its title, where the middle of the screen can be theirs: there the
  /// note lies over the title, between the back mark and the actions, where that leaves it
  /// [_least] of room (the owner's feedback on plan design-stories-editor: "saved" covered
  /// "Undo" on a wide screen).
  static const _least = 200.0;

  /// The width the back mark takes at the heading's start.
  static const _backMark = 64.0;

  ({double left, double right}) _place(Size screen, double side) {
    if (screen.width < 600) return (left: side, right: side);
    final actions = HeadingActions.onTop();
    if (actions == null || actions.width <= 0) return (left: side, right: side);
    final left = math.max(side, _backMark);
    final taken = screen.width - (actions.left - 8);
    if (screen.width - taken - left < _least) return (left: side, right: side);
    return (left: left, right: math.max(side, taken));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final look = KritzelThemeScope.of(context);
    final k = componentScaleOf(context);
    final screen = MediaQuery.sizeOf(context);
    // On a phone the back mark's place stays free beside the note.
    final side = screen.width < 600 ? 56.0 : 16.0;
    final insets = MediaQuery.paddingOf(context);
    final place = _place(screen, side);
    final action = widget.action;
    final note = look.shapes.surface(
      SurfaceKind.note,
      // The words, then the action beside them; where both have no room in one line (a
      // phone, a long word) the action goes below.
      Wrap(
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8 * k,
        runSpacing: 4,
        children: [
          Text(widget.text, style: Theme.of(context).textTheme.bodyMedium),
          if (action != null)
            actionOf(
                context,
                ActionSpec(
                    key: action.key,
                    label: action.label,
                    icon: action.icon,
                    rank: ActionRank.secondary,
                    onPressed: action.onPressed == null
                        ? null
                        : () {
                            action.onPressed!();
                            widget.onGone();
                          })),
        ],
      ),
    );
    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
              place.left, 6, math.max(side, place.right - insets.right), 0),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 520 * math.min(k, 1.3)),
            child: FadeTransition(
              opacity: _in,
              child: Material(
                type: MaterialType.transparency,
                // `lookNote`: what a test finds to take any note away.
                child: KeyedSubtree(
                  key: const ValueKey('lookNote'),
                  child: Semantics(
                    key: widget.noteKey,
                    container: true,
                    liveRegion: true,
                    onDismiss: widget.onGone,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: widget.onGone,
                      child: note,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
