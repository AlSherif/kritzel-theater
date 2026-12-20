// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

/// How long the parent gate's button must be held.
const parentGateHold = Duration(seconds: 2);

/// The minimal parent gate (FIRST_DRAFT default "hold to unlock"): a dialog with an adult
/// wording and a button that must be pressed and held for [parentGateHold], with a progress
/// ring. Returns true once it was held long enough, false if the dialog was closed. Letting go
/// early resets the ring and does nothing. The full gate design is an M5 task.
///
/// [action] says what the grown-up is about to allow (e.g. "Delete this drawing?"); [detail],
/// if given, what else they should know (e.g. who uses what is about to be deleted, key
/// `parentGateDetail`).
Future<bool> confirmByParent(BuildContext context,
    {required String action, String? detail}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (_) => _ParentGateDialog(action: action, detail: detail),
  );
  return confirmed ?? false;
}

class _ParentGateDialog extends StatefulWidget {
  const _ParentGateDialog({required this.action, this.detail});

  final String action;
  final String? detail;

  @override
  State<_ParentGateDialog> createState() => _ParentGateDialogState();
}

class _ParentGateDialogState extends State<_ParentGateDialog> {
  /// Keeps the hold button (its state and the finger on it) when the layout switches between
  /// beside and below the texts, e.g. when the device turns while it is held (a phone leaving
  /// the landscape theater): without it the press was lost and the gate never opened.
  final _hold = GlobalKey();

  /// A screen less high than this (a phone in landscape) puts the circle beside the texts.
  static const _shortScreen = 560.0;

  /// What a short screen's dialog needs besides the circle (insets, title, cancel button,
  /// paddings), about.
  static const _around = 250.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final media = MediaQuery.of(context);
    final height =
        media.size.height - media.padding.vertical - media.viewInsets.bottom;
    // A phone in landscape: the circle beside the texts, as big as the height allows (plan
    // exploration-fixes, U23).
    final short = height < _shortScreen;
    final hold = KeyedSubtree(
      key: _hold,
      child: HoldToConfirmButton(
        key: const ValueKey('parentGateHold'),
        label: l10n.parentGateHold,
        dimension: short
            ? (height - _around).clamp(HoldToConfirmButton.minDimension,
                HoldToConfirmButton.maxDimension)
            : HoldToConfirmButton.maxDimension,
        onConfirmed: () => Navigator.of(context).pop(true),
      ),
    );
    final texts = [
      Text(widget.action, style: Theme.of(context).textTheme.titleMedium),
      if (widget.detail case final detail?) ...[
        const SizedBox(height: 8),
        Text(detail,
            key: const ValueKey('parentGateDetail'),
            style: Theme.of(context).textTheme.bodyLarge),
      ],
      const SizedBox(height: 12),
      Text(l10n.parentGateHint, textAlign: TextAlign.center),
    ];
    return AlertDialog(
      key: const ValueKey('parentGate'),
      title: Text(l10n.parentGateTitle),
      content: SingleChildScrollView(
        child: short
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child:
                        Column(mainAxisSize: MainAxisSize.min, children: texts),
                  ),
                  const SizedBox(width: 20),
                  hold,
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [...texts, const SizedBox(height: 20), hold],
              ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('parentGateCancel'),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
      ],
    );
  }
}

/// A big round button that calls [onConfirmed] after being held for [duration]; a ring shows
/// the progress, letting go early resets it.
class HoldToConfirmButton extends StatefulWidget {
  const HoldToConfirmButton({
    super.key,
    required this.label,
    required this.onConfirmed,
    this.duration = parentGateHold,
    this.dimension = maxDimension,
  }) : assert(dimension >= minDimension);

  /// The circle's size where there is room.
  static const maxDimension = 132.0;

  /// The smallest circle (a phone in landscape): still a big target.
  static const minDimension = 96.0;

  final String label;
  final VoidCallback onConfirmed;
  final Duration duration;

  /// The size of the circle, ring included; the label scales down to stay inside.
  final double dimension;

  @override
  State<HoldToConfirmButton> createState() => _HoldToConfirmButtonState();
}

class _HoldToConfirmButtonState extends State<HoldToConfirmButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _progress =
      AnimationController(vsync: this, duration: widget.duration)
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed) widget.onConfirmed();
        });

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  void _release() {
    // The finger may lift after the dialog closed (e.g. Cancel tapped with another finger).
    if (!mounted) return;
    if (_progress.status != AnimationStatus.completed) _progress.reset();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: widget.label,
      // Screen readers send no pointer events; their long-press action confirms.
      onLongPress: widget.onConfirmed,
      child: Listener(
        onPointerDown: (_) => _progress.forward(from: 0),
        onPointerUp: (_) => _release(),
        onPointerCancel: (_) => _release(),
        child: SizedBox.square(
          dimension: widget.dimension,
          child: AnimatedBuilder(
            animation: _progress,
            builder: (context, _) => Stack(
              alignment: Alignment.center,
              children: [
                SizedBox.expand(
                  child: CircularProgressIndicator(
                    value: _progress.value,
                    strokeWidth: 10,
                    backgroundColor: colors.surfaceContainerHighest,
                  ),
                ),
                Container(
                  width: widget.dimension - 28,
                  height: widget.dimension - 28,
                  decoration: BoxDecoration(
                      color: colors.primaryContainer, shape: BoxShape.circle),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.all(8),
                  // The label stays inside the circle, however small it is.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(widget.label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: colors.onPrimaryContainer,
                            fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
