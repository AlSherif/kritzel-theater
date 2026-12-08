---
type: Module
title: theater
description: Performs a story script as a paper-puppet show on a Flame stage, with captions and voices kept in sync.
tags: [module, core, player]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-08T12:00:00Z }
---

# theater
**Responsibility:** Performs a story script as a paper-puppet show on a Flame stage, with captions and voices kept in sync.
**Owns data:** none (voice settings travel inside the script's cast).
**Public interface:** `lib/features/theater/theater.dart`: theater screen that takes a `ValidScript` and an image loader for `FigureRef` (sprite PNG bytes) and `DrawingRef` (whole cropped drawings, for image backdrops), from M1.
**Depends on:** `story_script`; voices through its own `Voice` port (device text-to-speech now, recorded lines as a later voice source).
**Invariants:** a missing sprite shows a placeholder instead of failing; the next timeline step starts only when the current line has been spoken.
**Internal layout:** `domain/` timeline runner (pure: script steps → schedule, waits on the `Voice` port); `data/` flutter_tts adapter; `presentation/` Flame game, stage scaling with letterbox, captions.

Level 1 and the dependency rules: [architecture §5](../architecture/architecture.md#5-building-block-view).
