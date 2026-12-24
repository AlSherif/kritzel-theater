// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/ai_access/ai_access.dart'
    show AiModelSlot, ReportContext, reportAiOutput;
import 'package:material_ui/material_ui.dart';

import '../../script/script.dart' show storyTexts;
import '../domain/story.dart';

/// "Report this" for a story (plan language-check, Decision 8): the AI wrote it, so a parent can
/// report what it says; the text offered is its title and every text of its script (names,
/// lines, stage wishes), included only when the parent ticks it.
Future<void> reportStory(BuildContext context, Story story) => reportAiOutput(
    context,
    ReportContext(
      date: story.updatedAt,
      slot: AiModelSlot.story,
      audience: story.audience.id,
      text: reportTextOf(story),
    ));

/// The text "Report this" offers for [story]: its title, then its script's texts, one a line.
String reportTextOf(Story story) => [
      story.title,
      for (final t in storyTexts(switch (story.content) {
        ScriptedStory(:final script) => script,
      }))
        t.text,
    ].join('\n');
