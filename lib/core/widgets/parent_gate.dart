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
/// [action] says what the grown-up is about to allow (e.g. "Delete this drawing?").
Future<bool> confirmByParent(BuildContext context,
    {required String action}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (_) => _ParentGateDialog(action: action),
  );
  return confirmed ?? false;
}

class _ParentGateDialog extends StatelessWidget {
  const _ParentGateDialog({required this.action});

  final String action;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      key: const ValueKey('parentGate'),
      title: Text(l10n.parentGateTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(action, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            Text(l10n.parentGateHint, textAlign: TextAlign.center),
            const SizedBox(height: 20),
            HoldToConfirmButton(
              key: const ValueKey('parentGateHold'),
              label: l10n.parentGateHold,
              onConfirmed: () => Navigator.of(context).pop(true),
            ),
          ],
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
  });

  final String label;
  final VoidCallback onConfirmed;
  final Duration duration;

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
          dimension: 132,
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
                  width: 104,
                  height: 104,
                  decoration: BoxDecoration(
                      color: colors.primaryContainer, shape: BoxShape.circle),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.all(8),
                  child: Text(widget.label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: colors.onPrimaryContainer,
                          fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
