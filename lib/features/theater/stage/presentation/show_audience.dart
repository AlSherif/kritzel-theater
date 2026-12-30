// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/stories/stories_model.dart'
    show StoryAudience;

/// Whom a show without a story plays for (the owner, 2026-12-27; ADR-0039, "As built"): a stage
/// set's play-through, "Try on stage" and the built-in sample show have no story that says it,
/// so they follow the family's setting "Who are the stories for?". The theater doesn't know that
/// setting (it belongs to `ai_access`): the app shell wires this port
/// (`lib/app/stage_wiring.dart`).
typedef ShowAudience = Future<StoryAudience> Function();

/// The [ShowAudience] of this app. Unwired, it answers the little ones' audience: the safe side,
/// the soft stage (review G1: fail closed).
final showAudienceProvider =
    Provider<ShowAudience>((ref) => () async => StoryAudience.little);
