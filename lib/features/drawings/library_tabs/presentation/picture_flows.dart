// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../library/library.dart';
import '../../review/review.dart';
import 'find_parts_screen.dart';

/// "Cut figures" for the saved picture [picture] (plan made-together: the open step of its
/// chain): the cut-out review, the one the picture's page opens ("Edit cut-outs"). Completes
/// when the review is closed; nothing opens when the picture is gone.
Future<void> cutFiguresOf(BuildContext context, DrawingId picture) => _open(
    context, picture, (drawing) => FigureReviewScreen(drawings: [drawing]));

/// "Find mouths and parts" for the saved picture [picture] (plan made-together): the picture
/// page's "Find parts of figures (AI)", which asks for the AI consent and the cost itself.
/// Completes when it is closed; nothing opens when the picture is gone.
Future<void> findPartsOf(BuildContext context, DrawingId picture) =>
    _open(context, picture, (drawing) => FindPartsScreen(drawing: drawing));

Future<void> _open(BuildContext context, DrawingId picture,
    Widget Function(Drawing drawing) screen) async {
  final navigator = Navigator.of(context);
  final drawing = await ProviderScope.containerOf(context, listen: false)
      .read(drawingLibraryProvider)
      .drawing(picture);
  if (drawing == null || !navigator.mounted) return;
  await navigator.push(themedRoute<void>((_) => screen(drawing)));
}
