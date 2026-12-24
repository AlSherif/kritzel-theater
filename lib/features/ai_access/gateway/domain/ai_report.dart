// SPDX-License-Identifier: AGPL-3.0-or-later

import 'ai_request.dart' show AiModelSlot;

/// Where "Report this" writes to (plan language-check, Decision 8): the project's address
/// (`CONTRIBUTING.md`, `SECURITY.md`).
const supportAddress = 'hello@kritzeltheater.app';

/// The app's version as the report names it; kept equal to `pubspec.yaml`'s by a test.
const reportAppVersion = '0.1.0+1';

/// What a report of an AI text says (plan language-check, Decision 8): the [slot] and [model]
/// that wrote it, when ([date]), the [audience] it was written for and, only when the parent
/// includes it, its [text]. Never a picture.
final class ReportContext {
  const ReportContext(
      {required this.date, this.slot, this.model, this.audience, this.text});

  final DateTime date;
  final AiModelSlot? slot;
  final String? model;
  final String? audience;
  final String? text;
}

/// The mail draft of [report] to [supportAddress]: [subject], [intro] for the family to fill in,
/// then the facts; the text only with [includeText].
Uri reportMailUri(ReportContext report,
    {required bool includeText,
    required String subject,
    required String intro}) {
  final day = report.date.toUtc().toIso8601String().substring(0, 10);
  final body = [
    intro,
    '',
    '',
    '--',
    'App: Kritzel-Theater $reportAppVersion',
    if (report.slot case final slot?) 'Slot: ${slot.name}',
    if (report.model case final model?) 'Model: $model',
    'Date: $day',
    if (report.audience case final audience?) 'Audience: $audience',
    if (includeText && report.text != null) ...['', 'Text:', report.text!],
  ].join('\n');
  return Uri.parse('mailto:$supportAddress'
      '?subject=${Uri.encodeComponent(subject)}'
      '&body=${Uri.encodeComponent(body)}');
}
