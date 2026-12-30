// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../media/media.dart';
import 'basics.dart';
import 'kritzel_look.dart';
import 'kritzel_theme_scope.dart';
import 'specs.dart';
import 'written_text.dart';

/// Whether a sheet is a side panel here (usability U13, Decision 11): in phone landscape and
/// on tablets; a bottom sheet in phone portrait.
bool sheetIsSidePanel(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return size.width >= 600 || size.width > size.height;
}

/// Whether surfaces and screens change without motion here: the device's setting, the
/// family's "less motion" or the slow-device fallback.
bool lookIsStill(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context) ||
    (PictureCacheScope.maybeOf(context)?.finishedOnly ?? false);

/// Gives a route's content the look of the place it was opened from (the parents' area keeps
/// its look in its sheets and dialogs).
Widget inLook(KritzelLook look, double scale, Widget child) => LookScope(
    look: look,
    themed: true,
    child: ComponentScale(scale: scale, child: child));

/// Shows the theme's sheet (design system section 9): paper laid on top, a fold-out page or a
/// dark panel with a neon line. A bottom sheet in phone portrait; in phone landscape and on
/// tablets a side panel with the full height ([sheetIsSidePanel]). No motion with reduced
/// motion.
Future<T?> showPaperSheet<T>(BuildContext context,
    {required WidgetBuilder builder}) {
  final look = KritzelThemeScope.of(context);
  final scale = componentScaleOf(context);
  final still = lookIsStill(context);
  Widget content(BuildContext context) => inLook(
      look,
      scale,
      Material(
          type: MaterialType.transparency,
          child: look.shapes.surface(SurfaceKind.sheet,
              SingleChildScrollView(child: Builder(builder: builder)))));
  if (sheetIsSidePanel(context)) {
    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: const Color(0x73000000),
      transitionDuration:
          still ? Duration.zero : const Duration(milliseconds: 240),
      pageBuilder: (context, _, __) {
        final size = MediaQuery.sizeOf(context);
        return SafeArea(
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Semantics(
              scopesRoute: true,
              explicitChildNodes: true,
              child: SizedBox(
                key: const ValueKey('paperSidePanel'),
                width: math.min(440 * math.min(scale, 1.3), size.width * 0.62),
                height: double.infinity,
                child: content(context),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (context, animation, _, child) => SlideTransition(
        position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(
            CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
        child: child,
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: Colors.transparent,
    elevation: 0,
    isScrollControlled: true,
    useSafeArea: true,
    sheetAnimationStyle: still ? AnimationStyle.noAnimation : null,
    builder: (context) => ConstrainedBox(
      key: const ValueKey('paperBottomSheet'),
      constraints:
          BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.88),
      child: content(context),
    ),
  );
}

/// Shows [builder]'s dialog (a [PaperDialog]) in the look of the place it is opened from.
Future<T?> showPaperDialog<T>(BuildContext context,
    {required WidgetBuilder builder, bool barrierDismissible = true}) {
  final look = KritzelThemeScope.of(context);
  final scale = componentScaleOf(context);
  return showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    animationStyle: lookIsStill(context) ? AnimationStyle.noAnimation : null,
    builder: (context) => inLook(look, scale, Builder(builder: builder)),
  );
}

/// The theme's dialog surface (design system section 9; usability U32): a written [title], a
/// [body] and the [actions] in one row when they fit, else all in one column, never mixed.
/// Give the safe choice last.
class PaperDialog extends StatelessWidget {
  const PaperDialog({
    super.key,
    required this.title,
    this.body,
    this.actions = const [],
  });

  final String title;
  final Widget? body;
  final List<ActionSpec> actions;

  @override
  Widget build(BuildContext context) {
    final look = KritzelThemeScope.of(context);
    final k = componentScaleOf(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Semantics(
        scopesRoute: true,
        namesRoute: true,
        explicitChildNodes: true,
        label: title,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 480 * math.min(k, 1.4)),
          child: look.shapes.surface(
            SurfaceKind.dialog,
            // On a short screen (a phone held sideways, a large text size) the whole dialog
            // scrolls: its actions in a column can be higher than the screen.
            SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                      header: true,
                      label: title,
                      excludeSemantics: true,
                      child: WrittenText(title, size: WrittenSize.title)),
                  if (body != null) ...[
                    SizedBox(height: 10 * k),
                    body!,
                  ],
                  if (actions.isNotEmpty) ...[
                    SizedBox(height: 16 * k),
                    ActionsRowOrColumn(actions: actions),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Actions in one row when they all fit on one line each, else all in one column (usability
/// U32: never mixed), in the order given.
class ActionsRowOrColumn extends StatelessWidget {
  const ActionsRowOrColumn({super.key, required this.actions});

  final List<ActionSpec> actions;

  @override
  Widget build(BuildContext context) {
    final shapes = KritzelThemeScope.of(context).shapes;
    final k = componentScaleOf(context);
    final gap = 12 * k;
    return LayoutBuilder(builder: (context, box) {
      var wanted = gap * (actions.length - 1);
      for (final a in actions) {
        wanted += shapes.actionWidth(context, a);
      }
      if (wanted <= box.maxWidth) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            for (var i = 0; i < actions.length; i++) ...[
              if (i > 0) SizedBox(width: gap),
              actionOf(context, actions[i]),
            ],
          ],
        );
      }
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          for (var i = 0; i < actions.length; i++) ...[
            if (i > 0) SizedBox(height: gap * 0.7),
            actionOf(context, actions[i]),
          ],
        ],
      );
    });
  }
}
