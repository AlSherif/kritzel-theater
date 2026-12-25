// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The invite code (behind the parent gate: the first-use flow asks it first, the AI settings sit
/// behind the settings hub's). With [setUp] (a new install) it offers "Without a code" (returns an
/// empty text) and "Continue" (the code); otherwise "Cancel" and "Use code". Closing it returns
/// null.
Future<String?> showInviteCodeDialog(BuildContext context,
        {required bool setUp}) =>
    showDialog<String>(
      context: context,
      builder: (_) => _InviteCodeDialog(setUp: setUp),
    );

class _InviteCodeDialog extends StatefulWidget {
  const _InviteCodeDialog({required this.setUp});

  final bool setUp;

  @override
  State<_InviteCodeDialog> createState() => _InviteCodeDialogState();
}

class _InviteCodeDialogState extends State<_InviteCodeDialog> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    const buttonSize = Size(120, 64);
    return AlertDialog(
      key: const ValueKey('kritzelAiInviteDialog'),
      scrollable: true,
      title: Text(l10n.kritzelAiInviteTitle),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.kritzelAiInviteHint),
            const SizedBox(height: 16),
            TextField(
              key: const ValueKey('kritzelAiInviteField'),
              controller: _code,
              maxLength: 64,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: l10n.kritzelAiInviteField,
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    key: const ValueKey('kritzelAiInviteSkip'),
                    style: OutlinedButton.styleFrom(minimumSize: buttonSize),
                    onPressed: () =>
                        Navigator.of(context).pop(widget.setUp ? '' : null),
                    child: Text(
                        widget.setUp ? l10n.kritzelAiInviteSkip : l10n.cancel),
                  ),
                  FilledButton(
                    key: const ValueKey('kritzelAiInviteConfirm'),
                    style: FilledButton.styleFrom(minimumSize: buttonSize),
                    onPressed: _code.text.trim().isEmpty
                        ? null
                        : () => Navigator.of(context).pop(_code.text.trim()),
                    child: Text(widget.setUp
                        ? l10n.kritzelAiInviteContinue
                        : l10n.kritzelAiInviteRedeem),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
