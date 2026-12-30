// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/used_in.dart';
import '../domain/figure.dart';
import '../domain/ids.dart';
import 'library_providers.dart';
import 'usage_names.dart';

/// "Not a figure" (owner, 2026-12-25; ADR-0034): puts the cut-out [figure] back into its
/// picture, from wherever it shows (its page, its picture's page, the AI's results, the stage
/// set editor, a story's review), with the same words everywhere. It asks once and names the
/// stage sets and stories that use the figure; there is no parent gate, because this corrects
/// the scan (deleting keeps the gate). Nothing happens while the users can't be found out
/// (review D6), for a background plate, or for a figure that is gone.
///
/// True when the figure was put back: its picture shows it again on every plate that had
/// painted it out ([FigureDeleter]), and the stage sets and stories that used it go on
/// without it.
Future<bool> putFigureBack(
    BuildContext context, WidgetRef ref, FigureId figure) async {
  final l10n = AppLocalizations.of(context);
  // Read before waiting: the screen may be gone once the question is answered.
  final library = ref.read(drawingLibraryProvider);
  final deleter = ref.read(figureDeleterProvider);
  final usage = ref.read(resourceUsageProvider);
  final Figure? found;
  try {
    found = await library.figure(figure);
  } on Object {
    return false;
  }
  if (found == null || found.isPlate) return false;
  final List<ResourceUse> uses;
  try {
    uses = await usesOfAll(
        usage, [ResourceRef(ResourceKind.figure, figure.value)],
        failOnUnknown: true);
  } on UsageUnknown {
    if (context.mounted) {
      showNote(context, AppLocalizations.of(context).usageUnknown,
          key: const ValueKey('usageUnknown'));
    }
    return false;
  }
  if (!context.mounted) return false;
  final used = usedInText(l10n, [for (final u in uses) useName(l10n, u)]);
  const style = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size(96, 56)),
      padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 24)));
  final yes = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      key: const ValueKey('notAFigureDialog'),
      scrollable: true,
      title: Text(found!.name == null
          ? l10n.notAFigureQuestion
          : l10n.notAFigureQuestionNamed(found.name!)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.notAFigureDetail),
          if (used != null) ...[
            const SizedBox(height: 12),
            Text(used, key: const ValueKey('notAFigureUsedIn')),
            Text(l10n.notAFigureUsersGoOn),
          ],
        ],
      ),
      actions: [
        OutlinedButton(
          key: const ValueKey('notAFigureNo'),
          style: style,
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.notAFigureNo),
        ),
        FilledButton(
          key: const ValueKey('notAFigureYes'),
          style: style,
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.notAFigureYes),
        ),
      ],
    ),
  );
  if (yes != true) return false;
  try {
    await deleter.putBackIntoBackground(found);
  } on Object {
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(l10n.actionFailed)));
    }
    return false;
  }
  return true;
}
