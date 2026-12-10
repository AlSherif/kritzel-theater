# Architecture decisions

* [ADR-0001: One Flutter app without own backend](0001-flutter-app-without-backend.md) - single Flutter app, given stack, no backend in v1.
* [ADR-0002: Feature modules by domain, Flutter layers inside](0002-module-layout.md) - five modules, barrel files, boundary check.
* [ADR-0003: Story model first, serializers as adapters](0003-story-model-first.md) - Story with metadata and sealed content, script model in story_script, JSON formats at the edges.
* [ADR-0004: One drift database and file folder per module](0004-data-ownership.md) - data ownership, references by id.
* [ADR-0005: AI behind adapters, ai_access as the privacy gate](0005-ai-behind-adapters.md) - ports in the domains, one access module for providers, hand-written OpenRouter client.
* [ADR-0006: Story storage format: explicit fields, structural decoding, rules at save and play](0006-story-storage-format.md) - every key required, no defaults, codec checks shape only, raw script in ScriptedStory, validation at save and play.
* [ADR-0007: Theater stage: fixed 16:9, 1600 × 900, letterbox, landscape while playing](0007-theater-stage.md) - stage geometry that gives stored StagePoints their meaning, figure base height, captions as overlay, runner/port split.
* [ADR-0008: OpenCV built from source with a module subset](0008-opencv-from-source.md) - dartcv4 compiles OpenCV (core, imgproc, imgcodecs, photo) from source for every target, no prebuilt binaries (F-Droid); hook output cached in CI.
* [ADR-0009: Only on-device text-to-speech voices](0009-on-device-voices-only.md) - the theater never chooses or lists a voice that needs the network or isn't installed; story text stays on the device.
* [ADR-0010: Lines play as audio clips with a known duration](0010-lines-as-audio-clips.md) - a clip port next to TheaterImages and one playback adapter; recorded lines and a later own voice use it; TTS for lines without a clip.
* [ADR-0011: Every cut-out is a figure with a suggested role; the script decides who acts](0011-figures-with-suggested-roles.md) - drawings keeps a suggested role and a speech suggestion as figure data and AI input; layouts, cast and backdrops accept any figure; hooks for parts of figures or backdrops.
* [ADR-0012: A figure's orientation is a view and a heading; the theater turns it by view](0012-figure-orientation.md) - drawings stores view (side, top, front, none) and heading instead of left/right; the theater gets it through its image port and mirrors, rotates or keeps a figure by view; the script's Facing means the look on stage.
* [ADR-0013: A saved backdrop is a recipe plus a flattened image, owned by drawings](0013-saved-backdrops.md) - backdrops are saved items: a paper or drawing base with per-figure keep or remove plus placed figures with stable ids, and a flat 16:9 JPEG the stage plays; layouts migrate (schema v4); hooks for parts kept as live layers.
