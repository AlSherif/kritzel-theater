// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart'
    show aiGatewayProvider;

import '../data/openrouter_playwright.dart';
import '../domain/playwright_port.dart';
import 'craft_deck_provider.dart';

/// The playwright (ADR-0038): on `ai_access`'s gateway, the slot `writer`, with the craft
/// deck's prompts.
final playwrightProvider = Provider<Playwright>((ref) => OpenRouterPlaywright(
    ref.watch(aiGatewayProvider),
    deck: () => ref.read(craftDeckProvider.future)));

/// The developer switch (plan writer-pipeline, Decision 10): a build with
/// `--dart-define=KRITZEL_WRITER=single` writes with the single call, as before the pipeline.
const _writer = String.fromEnvironment('KRITZEL_WRITER');

/// Which steps write a story: round 1's confirmed pipeline, or the single call with the
/// developer switch. A provider, so the developer lab (and a test) can flip it.
final writerStepsProvider = Provider<WriterSteps>((ref) =>
    _writer == 'single' ? WriterSteps.singleCall : WriterSteps.pipeline);
