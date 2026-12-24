// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/core/widgets/parent_gate.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/ai_report.dart';
import 'ai_providers.dart';

/// "Report this" (plan language-check, Decision 8; Apple 1.2 and Google's policy on AI-generated
/// content): the parent gate, then a sheet with "Include the text" (off) and "Write the mail",
/// which opens a draft to [supportAddress] in the mail app with the app version, the slot, the
/// model, the date, the audience and, only when ticked, the text. Never a picture; nothing is sent
/// until the family sends the mail.
Future<void> reportAiOutput(BuildContext context, ReportContext report) async {
  final l10n = AppLocalizations.of(context);
  if (!await confirmByParent(context, action: l10n.reportGate) ||
      !context.mounted) {
    return;
  }
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ReportSheet(report: report),
  );
}

class _ReportSheet extends ConsumerStatefulWidget {
  const _ReportSheet({required this.report});

  final ReportContext report;

  @override
  ConsumerState<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends ConsumerState<_ReportSheet> {
  var _includeText = false;
  var _failed = false;

  Future<void> _write() async {
    final l10n = AppLocalizations.of(context);
    final uri = reportMailUri(widget.report,
        includeText: _includeText,
        subject: l10n.reportSubject,
        intro: l10n.reportBodyIntro);
    final opened = await ref.read(mailDraftsProvider).open(uri);
    if (!mounted) return;
    if (opened) {
      Navigator.of(context).pop();
    } else {
      setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        key: const ValueKey('reportSheet'),
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.reportTitle, style: theme.textTheme.titleLarge),
                const SizedBox(height: 8),
                Text(l10n.reportIntro(supportAddress)),
                const SizedBox(height: 8),
                SwitchListTile(
                  key: const ValueKey('reportIncludeText'),
                  contentPadding: EdgeInsets.zero,
                  minTileHeight: 64,
                  title: Text(l10n.reportIncludeText),
                  subtitle: Text(l10n.reportIncludeTextLine),
                  value: _includeText,
                  onChanged: widget.report.text == null
                      ? null
                      : (on) => setState(() => _includeText = on),
                ),
                if (_failed) ...[
                  const SizedBox(height: 8),
                  Text(l10n.reportNoMailApp(supportAddress),
                      key: const ValueKey('reportNoMailApp'),
                      style: TextStyle(color: theme.colorScheme.error)),
                ],
                const SizedBox(height: 12),
                FilledButton.icon(
                  key: const ValueKey('reportWriteMail'),
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
                  onPressed: _write,
                  icon: const Icon(Icons.mail_outline),
                  label: Text(l10n.reportWriteMail),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The menu entry and button label of "Report this", with its icon.
Widget reportThisLabel(BuildContext context) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.flag_outlined),
        const SizedBox(width: 12),
        Text(AppLocalizations.of(context).reportThis),
      ],
    );
