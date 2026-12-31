// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../definitions/definitions.dart';
import '../../media/media.dart';
import '../domain/icon_id.dart';
import 'kritzel_theme_scope.dart';
import 'look_sounds.dart';
import 'parts.dart';
import 'shapes/tab_box.dart';
import 'specs.dart';
import 'visit_pace.dart';
import 'waiting_mark.dart';
import 'written_text.dart';

/// The theme's ground behind a screen (design system section 3): the preset's ground colour
/// with the paper's tooth, none on Nachtmarker's wall.
class PaperGround extends StatelessWidget {
  const PaperGround({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final look = KritzelThemeScope.of(context);
    final tooth = look.theme.ground == 'none'
        ? null
        : PictureCacheScope.maybeOf(context)?.resources?.tooth;
    return RepaintBoundary(
      child: CustomPaint(
        painter:
            GroundPainter(Color(look.preset.ground), tooth, look.preset.dark),
        // Material's ink (a list tile's splash) is painted on the nearest Material: one on
        // the ground, or the ground would cover it
        child: Material(type: MaterialType.transparency, child: child),
      ),
    );
  }
}

/// A screen's written title with the back mark (design system sections 5 and 8): one heading
/// for the screen reader, announced once. [pictures] says the screen is one where a picture
/// is the point (home, library covers, the theater frame), for the grown-ups' graphite "by
/// content". Without a [leading] it shows the back mark when there is a screen to go back to.
///
/// It also says its screen is there (plan motion-and-sound, T1): everything on the route
/// below a `KritzelThemeScope` then draws in at the visit's pace, slowly the first time the
/// screen [screenId] is shown since the app started, twice as fast afterwards and on coming
/// back, and a preset with two graphite variants shows the visit's variant.
class ScreenHeading extends StatelessWidget {
  const ScreenHeading(
    this.title, {
    super.key,
    this.screenId,
    this.pictures = false,
    this.leading,
    this.actions = const [],
    this.penTip = false,
  });

  /// Show the pen while the title is written: only for the first heading after the first
  /// start (design system section 6).
  final bool penTip;

  final String title;

  /// What the screen is known by for its visits; null: the route's name, else the [title].
  final String? screenId;
  final bool pictures;
  final Widget? leading;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    // the screen's visit first: the look below is this visit's
    final route = ModalRoute.of(context);
    if (route != null) {
      VisitLog.maybeOf(context)?.declare(
          route, screenId ?? screenIdOf(route, title),
          pictures: pictures);
    }
    final look = KritzelThemeScope.of(context);
    final k = componentScaleOf(context);
    final canPop = Navigator.maybeOf(context)?.canPop() ?? false;
    // Without a visit (no scope that counts them) a preset with two graphite variants shows
    // what the family's choice says for this kind of screen.
    final variant = look.shadedMedium == null || look.visit != null
        ? null
        : graphiteVariantFor(look.graphite,
            picturesScreen: pictures,
            visit: ScreenVisit('',
                first: false,
                shadedDraw: look.variant == GraphiteVariant.shaded));
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 8 * k, vertical: 6),
      child: Row(
        children: [
          if (leading != null)
            leading!
          else if (canPop)
            Pressable(
              key: const ValueKey('screenHeadingBack'),
              label: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: () => Navigator.maybePop(context),
              minWidth: 56,
              minHeight: 56,
              child: DrawnIcon(KIcons.back, size: 34 * k),
            ),
          Expanded(
            child: Semantics(
              header: true,
              label: title,
              excludeSemantics: true,
              child: WrittenText(title,
                  size: WrittenSize.heading,
                  variant: variant,
                  showPenTip: penTip),
            ),
          ),
          if (actions.isNotEmpty) HeadingActions(children: actions),
        ],
      ),
    );
  }
}

/// A heading's own actions, at its end. Known to the note at the top edge, which keeps clear
/// of them on a wide screen ([HeadingActions.onTop]; the owner's feedback on plan
/// design-stories-editor: a "saved" note covered "Undo" on a wide screen).
class HeadingActions extends StatefulWidget {
  const HeadingActions({super.key, required this.children});

  final List<Widget> children;

  static final _shown = <State<HeadingActions>>[];

  /// Where the actions of the screen on top lie, in the screen's coordinates; null where
  /// that screen's heading has none (or a sheet or dialog covers it).
  static Rect? onTop() {
    for (final state in _shown.reversed) {
      if (!state.mounted) continue;
      if (!(ModalRoute.of(state.context)?.isCurrent ?? true)) continue;
      final box = state.context.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) continue;
      return box.localToGlobal(Offset.zero) & box.size;
    }
    return null;
  }

  @override
  State<HeadingActions> createState() => _HeadingActionsState();
}

class _HeadingActionsState extends State<HeadingActions> {
  @override
  void initState() {
    super.initState();
    HeadingActions._shown.add(this);
  }

  @override
  void dispose() {
    HeadingActions._shown.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, children: widget.children);
}

/// A whole screen in the look (the conversion steps of the design plans): the paper ground,
/// the written [title] with the back mark, and the [body] below it. [screenId] is what the
/// screen's visits are counted by; it stays the same whatever the title says.
///
/// [roomyActions] are actions that need room (a labelled button, undo and redo): they stand
/// beside the heading's [actions] where the screen is at least [roomyFrom] wide, and in a row
/// of their own under the heading, at its end, on a narrower one, so a phone's title keeps
/// its room. [note] is the screen's instruction: a paper note under the heading.
class PaperScreen extends StatelessWidget {
  const PaperScreen({
    super.key,
    required this.title,
    required this.screenId,
    required this.body,
    this.pictures = false,
    this.leading,
    this.actions = const [],
    this.roomyActions = const [],
    this.note,
    this.resizesForKeyboard = true,
  });

  final String title, screenId;
  final bool pictures;
  final Widget? leading;
  final List<Widget> actions, roomyActions;
  final String? note;
  final Widget body;

  /// False for a screen without a text field of its own (its sheets handle the keyboard
  /// themselves): a keyboard still closing must not squeeze its body.
  final bool resizesForKeyboard;

  /// From this width on the roomy actions stand beside the heading.
  static const roomyFrom = 600.0;

  @override
  Widget build(BuildContext context) {
    final k = componentScaleOf(context);
    return Scaffold(
      resizeToAvoidBottomInset: resizesForKeyboard,
      body: PaperGround(
        child: SafeArea(
          child: LayoutBuilder(builder: (context, box) {
            final beside =
                roomyActions.isEmpty || box.maxWidth >= roomyFrom * k;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ScreenHeading(title,
                    screenId: screenId,
                    pictures: pictures,
                    leading: leading,
                    actions: [
                      ...actions,
                      if (beside)
                        for (final action in roomyActions)
                          Padding(
                              padding: EdgeInsetsDirectional.only(start: 4 * k),
                              child: action),
                    ]),
                if (!beside)
                  Padding(
                    key: const ValueKey('screenRoomyActions'),
                    padding: EdgeInsets.fromLTRB(8 * k, 0, 8 * k, 4),
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Wrap(
                        alignment: WrapAlignment.end,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 4 * k,
                        runSpacing: 4,
                        children: roomyActions,
                      ),
                    ),
                  ),
                if (note case final text?)
                  Padding(
                    padding: EdgeInsets.fromLTRB(12 * k, 0, 12 * k, 4),
                    child: PaperNote(text, key: const ValueKey('screenNote')),
                  ),
                Expanded(child: body),
              ],
            );
          }),
        ),
      ),
    );
  }
}

/// An instruction on a screen (design system section 12, usability U7): a short text on the
/// look's paper note, in the screen's flow (it never lies over anything). It is as wide as
/// its text needs, at most its place's width, and stands in the middle.
class PaperNote extends StatelessWidget {
  const PaperNote(this.text, {super.key, this.icon});

  final String text;

  /// A mark before the text.
  final IconId? icon;

  @override
  Widget build(BuildContext context) {
    final look = KritzelThemeScope.of(context);
    final k = componentScaleOf(context);
    final words = Text(text,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyMedium);
    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 560 * math.min(k, 1.4)),
        child: Semantics(
          container: true,
          child: look.shapes.surface(
            SurfaceKind.note,
            icon == null
                ? words
                : Row(mainAxisSize: MainAxisSize.min, children: [
                    DrawnIcon(icon!, size: 26 * math.min(k, 1.4)),
                    SizedBox(width: 8 * k),
                    Flexible(child: words),
                  ]),
          ),
        ),
      ),
    );
  }
}

/// The theme's action (design system section 3): a torn strip, a tab or a written neon label
/// as the primary action, the smaller shape as the secondary one. Its label takes two lines
/// before it shrinks; it is one button for the screen reader; it can be tapped while it is
/// still being drawn. Without [onPressed] it is shown but can't be taken.
class KritzelButton extends StatelessWidget {
  const KritzelButton({
    super.key,
    required this.label,
    this.icon,
    required this.onPressed,
    this.rank = ActionRank.primary,
    this.busy = false,
  });

  final String label;
  final IconId? icon;
  final VoidCallback? onPressed;
  final ActionRank rank;

  /// What the action started is still at work: it shows the look's waiting icon, drawn again
  /// slowly ([Redrawing]), and can't be taken.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final shapes = KritzelThemeScope.of(context).shapes;
    final spec = ActionSpec(
        label: label,
        icon: busy ? KIcons.waiting : icon,
        onPressed: busy ? null : onPressed,
        rank: rank);
    final action = rank == ActionRank.primary
        ? shapes.primaryAction(spec)
        : shapes.secondaryAction(spec);
    return busy ? Redrawing(child: action) : action;
  }
}

/// An action shown as its drawn icon alone (design system section 9): a small action in a
/// heading, a row or a bar. The screen reader and a long press say its [label]; its target is
/// at least 48 points. Without [onPressed] it is shown but can't be taken. [selected] says it
/// is the chosen one of several, or switched on.
class IconAction extends StatelessWidget {
  const IconAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.size = 30,
    this.target = 48,
    this.selected,
    this.colour,
    this.busy = false,
  });

  final IconId icon;
  final String label;
  final VoidCallback? onPressed;

  /// What the action started is still at work: the look's waiting icon, drawn again slowly;
  /// it can't be taken.
  final bool busy;

  /// The icon's size and the least side of its touch target, in points at scale 1.
  final double size, target;
  final bool? selected;

  /// One colour for the icon (ARGB); null: the form's own.
  final int? colour;

  @override
  Widget build(BuildContext context) {
    final k = math.min(componentScaleOf(context), 1.4);
    final drawn =
        DrawnIcon(busy ? KIcons.waiting : icon, size: size * k, colour: colour);
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Pressable(
        label: label,
        onPressed: busy ? null : onPressed,
        selected: selected,
        minWidth: target,
        minHeight: target,
        child: busy ? Redrawing(child: drawn) : drawn,
      ),
    );
  }
}

/// The action of [spec] in the theme's shape for its rank.
Widget actionOf(BuildContext context, ActionSpec spec) {
  final shapes = KritzelThemeScope.of(context).shapes;
  return spec.rank == ActionRank.primary
      ? shapes.primaryAction(spec)
      : shapes.secondaryAction(spec);
}

/// An icon or a picture with a label, for grids and choosers (design system section 9). It
/// fills the place its grid gives it; where none is set it is a square of 132 points. A
/// [caption] is a second, smaller line under the label; a chooser says which tile is
/// [selected] (the chosen one carries the look's done mark and is announced as chosen).
class DrawnTile extends StatelessWidget {
  const DrawnTile({
    super.key,
    required this.label,
    this.caption,
    this.icon,
    this.picture,
    this.onTap,
    this.selected,
    this.autofocus = false,
  });

  final String label;
  final String? caption;

  /// Whether the tile takes the keyboard's focus when it appears.
  final bool autofocus;

  /// For a chooser: whether this tile is the chosen one; null where nothing is chosen.
  final bool? selected;
  final IconId? icon;
  final Widget? picture;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final look = KritzelThemeScope.of(context);
    final k = componentScaleOf(context);
    final theme = Theme.of(context);
    return LayoutBuilder(builder: (context, box) {
      final width = box.maxWidth.isFinite ? box.maxWidth : 132 * k;
      final height = box.maxHeight.isFinite ? box.maxHeight : 132 * k;
      final tile = SizedBox(
        width: width,
        height: height,
        child: look.shapes.surface(
          SurfaceKind.card,
          Column(
            children: [
              Expanded(
                child: picture ??
                    LayoutBuilder(
                        builder: (context, inner) => Center(
                            child: icon == null
                                ? null
                                : DrawnIcon(icon!,
                                    size: math.max(
                                        24,
                                        math.min(inner.maxWidth,
                                                inner.maxHeight) *
                                            0.9)))),
              ),
              const SizedBox(height: 4),
              ReadingLabel(label,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleSmall!
                      .copyWith(fontSize: 15 * math.min(k, 1.4), height: 1.1)),
              if (caption != null)
                ReadingLabel(caption!,
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall!.copyWith(
                        fontSize: 12 * math.min(k, 1.4), height: 1.2)),
            ],
          ),
        ),
      );
      final said = caption == null ? label : '$label, $caption';
      final shown = selected != true
          ? tile
          : Stack(children: [
              tile,
              PositionedDirectional(
                  top: 6,
                  end: 6,
                  child: DrawnIcon(KIcons.doneCircle,
                      key: const ValueKey('tileSelected'),
                      size: 26 * math.min(k, 1.4))),
            ]);
      if (onTap == null) {
        return Semantics(
            label: said,
            selected: selected,
            child: ExcludeSemantics(child: shown));
      }
      return Pressable(
          autofocus: autofocus,
          label: said,
          selected: selected,
          onPressed: onTap,
          child: shown);
    });
  }
}

/// The look's card (design system section 9): a paper piece, a page or a neon panel around
/// [child], for a grid's tile that carries more than a picture and a label (a figure with its
/// delete mark, a story's card with its marks and actions). A tap and a long press are the
/// card's; an action inside it stays its own, for a finger and for the screen reader. The
/// card says what its texts say; [selected] says it is picked. It fills the place its grid
/// gives it.
class PaperCard extends StatefulWidget {
  const PaperCard({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.selected,
  });

  final Widget child;
  final VoidCallback? onTap, onLongPress;
  final bool? selected;

  @override
  State<PaperCard> createState() => _PaperCardState();
}

class _PaperCardState extends State<PaperCard> {
  var _down = false, _focused = false;

  void _set(bool down) {
    if (_down != down && mounted) setState(() => _down = down);
  }

  void _tap() {
    final onTap = widget.onTap;
    if (onTap == null) return;
    playLookSound(context, LookEvent.tap);
    onTap();
  }

  @override
  Widget build(BuildContext context) {
    final look = KritzelThemeScope.of(context);
    final card = LayoutBuilder(
        builder: (context, box) => SizedBox(
            width: box.maxWidth.isFinite ? box.maxWidth : null,
            height: box.maxHeight.isFinite ? box.maxHeight : null,
            child: look.shapes.surface(SurfaceKind.card, widget.child)));
    final taps = widget.onTap != null;
    if (!taps && widget.onLongPress == null) {
      return Semantics(container: true, selected: widget.selected, child: card);
    }
    final ink = Theme.of(context).colorScheme.onSurface;
    return Semantics(
      container: true,
      button: taps,
      selected: widget.selected,
      onTap: taps ? _tap : null,
      onLongPress: widget.onLongPress,
      child: FocusableActionDetector(
        enabled: taps,
        mouseCursor: SystemMouseCursors.click,
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        actions: {
          ActivateIntent:
              CallbackAction<ActivateIntent>(onInvoke: (_) => _tap()),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          // The card's own node above says its actions once.
          excludeFromSemantics: true,
          onTap: taps ? _tap : null,
          onLongPress: widget.onLongPress,
          onTapDown: (_) => _set(true),
          onTapUp: (_) => _set(false),
          onTapCancel: () => _set(false),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                  color: _focused ? ink : const Color(0x00000000), width: 2),
            ),
            child: AnimatedOpacity(
              opacity: _down ? 0.72 : 1,
              duration: reducedMotionOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 90),
              child: card,
            ),
          ),
        ),
      ),
    );
  }
}

/// One row of a list (design system section 9; the settings hub and a page's entries): a
/// drawn [icon], the [title], a [hint] under it and what stands at the row's end ([trailing];
/// a row that opens something shows the look's chevron), on the look's card. At least 72
/// points high; it grows with its texts.
class PaperRow extends StatelessWidget {
  const PaperRow({
    super.key,
    this.icon,
    required this.title,
    this.hint,
    this.trailing,
    this.onTap,
  });

  final IconId? icon;
  final String title;
  final String? hint;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final k = math.min(componentScaleOf(context), 1.4);
    final textTheme = Theme.of(context).textTheme;
    return PaperCard(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: 72 * k),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 16 * k, vertical: 10),
          child: Row(
            children: [
              if (icon case final icon?) ...[
                DrawnIcon(icon, size: 36 * k),
                SizedBox(width: 16 * k),
              ],
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: textTheme.titleLarge),
                    if (hint case final hint?)
                      Text(hint, style: textTheme.bodyMedium),
                  ],
                ),
              ),
              if (trailing != null || onTap != null) ...[
                SizedBox(width: 8 * k),
                trailing ?? DrawnIcon(KIcons.chevron, size: 24 * k),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A section of a page (design system section 9; the settings' pages): the look's card
/// around a headline (a drawn [icon], the [title] and what stands at its end, [trailing]) and
/// the section's [children] in a column.
class PaperSection extends StatelessWidget {
  const PaperSection({
    super.key,
    this.icon,
    required this.title,
    this.trailing,
    this.children = const [],
  });

  final IconId? icon;
  final String title;
  final Widget? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final k = math.min(componentScaleOf(context), 1.4);
    return PaperCard(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20 * k, 16, 20 * k, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (icon case final icon?) ...[
                  DrawnIcon(icon, size: 32 * k),
                  SizedBox(width: 12 * k),
                ],
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(title,
                        style: Theme.of(context).textTheme.titleLarge),
                  ),
                ),
                if (trailing case final trailing?) trailing,
              ],
            ),
            if (children.isNotEmpty) const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// A page of the area behind the parent gate (design system section 1; the settings hub and
/// every page reached from it): always the grown-ups' look with graphite as line
/// ([ParentAreaScope]), the written [title] with the back mark, and [child] in one scrolling
/// column, at most [maxWidth] wide, in the middle.
class ParentPage extends StatelessWidget {
  const ParentPage({
    super.key,
    required this.title,
    required this.screenId,
    required this.child,
    this.actions = const [],
    this.maxWidth = 720,
    this.scrollKey,
  });

  final String title, screenId;
  final Widget child;
  final List<Widget> actions;
  final double maxWidth;

  /// The key of the page's scroll view (a test scrolls it).
  final Key? scrollKey;

  @override
  Widget build(BuildContext context) => ParentAreaScope(
        child: PaperScreen(
          title: title,
          screenId: screenId,
          actions: actions,
          body: SingleChildScrollView(
            key: scrollKey,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: child,
              ),
            ),
          ),
        ),
      );
}

/// The library's tabs as paper tabs, book tabs or neon words (design system section 9). With
/// a vertical [axis] they are a side rail (phone landscape, Decision 11), which leaves the
/// top row to the filter bar.
class DrawnTabs extends StatefulWidget {
  const DrawnTabs({
    super.key,
    required this.tabs,
    required this.index,
    required this.onChanged,
    this.axis = Axis.horizontal,
  });

  final List<TabSpec> tabs;
  final int index;
  final ValueChanged<int> onChanged;
  final Axis axis;

  /// The side rail's width at scale 1.
  static const railWidth = 96.0;

  /// The smallest a tab's label is drawn before the row gives it more room or scrolls.
  static const smallestLabel = 0.8;

  @override
  State<DrawnTabs> createState() => _DrawnTabsState();
}

class _DrawnTabsState extends State<DrawnTabs> {
  final _scroll = ScrollController();
  late List<GlobalKey> _keys = _keysFor(widget.tabs.length);

  static List<GlobalKey> _keysFor(int n) =>
      [for (var i = 0; i < n; i++) GlobalKey()];

  @override
  void didUpdateWidget(DrawnTabs old) {
    super.didUpdateWidget(old);
    if (old.tabs.length != widget.tabs.length) {
      _keys = _keysFor(widget.tabs.length);
    }
    if (old.index != widget.index) _showChosen();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Brings the chosen tab into view where the row scrolls.
  void _showChosen() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.index < 0 || widget.index >= _keys.length) return;
      final tab = _keys[widget.index].currentContext;
      if (tab == null || !_scroll.hasClients) return;
      Scrollable.ensureVisible(tab,
          alignment: 0.5,
          duration: reducedMotionOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 200));
    });
  }

  /// What each tab's label needs at [factor] of its size: its widest word (a word is never
  /// broken) and the tab's own insets.
  List<double> _needs(BuildContext context, double factor) {
    final style = TabBox.labelStyleOf(context);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    return [
      for (final tab in widget.tabs)
        () {
          var widest = 0.0;
          for (final word in tab.label.split(RegExp(r'\s+'))) {
            final painter = TextPainter(
                text: TextSpan(text: word, style: style),
                textDirection: direction,
                textScaler: scaler,
                maxLines: 1)
              ..layout();
            widest = math.max(widest, painter.width);
            painter.dispose();
          }
          return (widest * factor).ceilToDouble() + 2 * TabBox.labelInset + 6;
        }(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final shapes = KritzelThemeScope.of(context).shapes;
    final k = componentScaleOf(context);
    final axis = widget.axis;
    final children = [
      for (var i = 0; i < widget.tabs.length; i++)
        KeyedSubtree(
          key: _keys[i],
          child: shapes.tab(widget.tabs[i],
              index: i,
              selected: i == widget.index,
              onTap: () => widget.onChanged(i),
              axis: axis),
        ),
    ];
    Widget padded(Widget tab) =>
        Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: tab);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: axis == Axis.horizontal
          // Equal shares where every label has room; else each tab as wide as its label
          // needs, with what is left shared out; and where even the smallest readable
          // labels have no room (a narrow phone, large text, a long word), the row scrolls.
          ? LayoutBuilder(builder: (context, box) {
              final n = children.length;
              if (n == 0 || !box.maxWidth.isFinite) {
                return Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final tab in children) Expanded(child: padded(tab))
                    ]);
              }
              final width = box.maxWidth;
              final small = _needs(context, DrawnTabs.smallestLabel);
              if (small.every((need) => need <= width / n)) {
                return Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final tab in children) Expanded(child: padded(tab))
                    ]);
              }
              final full = _needs(context, 1);
              double sum(List<double> l) => l.fold(0.0, (a, b) => a + b);
              final needs = sum(full) <= width ? full : small;
              final slack = (width - sum(needs)) / n;
              if (slack >= 0) {
                return Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final (i, tab) in children.indexed)
                        SizedBox(width: needs[i] + slack, child: padded(tab))
                    ]);
              }
              return SingleChildScrollView(
                key: const ValueKey('drawnTabsScroll'),
                controller: _scroll,
                scrollDirection: Axis.horizontal,
                child:
                    Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  for (final (i, tab) in children.indexed)
                    SizedBox(width: full[i], child: padded(tab))
                ]),
              );
            })
          : SizedBox(
              width: DrawnTabs.railWidth * math.min(k, 1.4),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final tab in children)
                      Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: tab),
                  ],
                ),
              ),
            ),
    );
  }
}
