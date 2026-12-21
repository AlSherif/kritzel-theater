// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';

import '../../library/library.dart';
import '../data/ai/openrouter_drawing_analyzer.dart';
import '../domain/analyze_drawing_use_case.dart';
import '../domain/find_parts_use_case.dart';
import '../domain/drawing_analyzer.dart';

/// The AI scan of a drawing and the parts of a figure, through `ai_access`'s gateway (ADR-0017;
/// used from plan 3 on). Tests override it with a fake.
final drawingAnalyzerProvider = Provider<DrawingAnalyzer>(
    (ref) => OpenRouterDrawingAnalyzer(ref.watch(aiGatewayProvider)));

/// Finding a figure's (or a drawing's actors') parts and mouths as a use case (plan mouths).
final findPartsProvider = Provider<FindParts>((ref) => FindParts(
    analyzer: ref.watch(drawingAnalyzerProvider),
    library: ref.watch(drawingLibraryProvider)));

/// The AI scan of one drawing as a use case (sent, stored and applied).
final analyzeDrawingProvider = Provider<AnalyzeDrawing>((ref) => AnalyzeDrawing(
    analyzer: ref.watch(drawingAnalyzerProvider),
    library: ref.watch(drawingLibraryProvider)));
