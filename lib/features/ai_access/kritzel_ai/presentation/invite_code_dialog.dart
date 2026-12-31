// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/themes/themes.dart'
    show ActionRank, KritzelButton, PaperDialog, showPaperDialog;
import 'package:material_ui/material_ui.dart';

/// The invite code (behind the parent gate: the first-use flow asks it first, the AI settings sit
/// behind the settings hub's). With [setUp] (a new install) it offers "Without a code" (returns an
/// empty text) and "Continue" (the code); otherwise "Cancel" and "Use code". Closing it returns
/// null.
Future<String?> showInviteCodeDialog(BuildContext context,
        {required bool setUp}) =>
    showPaperDialog<String>(
      context,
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
    return PaperDialog(
      key: const ValueKey('kritzelAiInviteDialog'),
      title: l10n.kritzelAiInviteTitle,
      body: ConstrainedBox(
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
                  KritzelButton(
                    key: const ValueKey('kritzelAiInviteSkip'),
                    label:
                        widget.setUp ? l10n.kritzelAiInviteSkip : l10n.cancel,
                    rank: ActionRank.secondary,
                    onPressed: () =>
                        Navigator.of(context).pop(widget.setUp ? '' : null),
                  ),
                  KritzelButton(
                    key: const ValueKey('kritzelAiInviteConfirm'),
                    label: widget.setUp
                        ? l10n.kritzelAiInviteContinue
                        : l10n.kritzelAiInviteRedeem,
                    onPressed: _code.text.trim().isEmpty
                        ? null
                        : () => Navigator.of(context).pop(_code.text.trim()),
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
