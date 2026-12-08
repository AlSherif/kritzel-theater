# Update Log

## 2026-12-08
* **Update**: demo drawings: the sample show's figures and meadow are crayon-style drawings painted in code (`lib/app/demo/`), reusable as synthetic test drawings; the CI format check also covers `integration_test/` and `test_driver/`; the M2 plans — [theater](/modules/theater.md), plan [demo-drawings](/plans/demo-drawings.md).
* **Update**: player scenery: image and canvas backdrops, cut, fade, curtain and pan transitions (with carry-over of shared roles) and the scrolling travel on the Flame stage; "Scenes" section — [theater](/modules/theater.md), plan [player-scenery](/plans/player-scenery.md).
* **Update**: Flame player: `TheaterScreen` with a letterboxed 16:9 stage, `TheaterGame` implementing `StagePort`, figures with every move and gesture, placeholders, caption overlay, `TheaterImages` port; sample show on the start screen; ADR-0007 on the stage geometry — [theater](/modules/theater.md), [ADR-0007](/architecture/adr/0007-theater-stage.md), plan [flame-player](/plans/flame-player.md).
* **Update**: timeline runner in `theater/domain` with the `StagePort` and `VoiceSource` ports, the `flutter_tts` adapter `FlutterTtsVoice` and the "Playing a script" section — [theater](/modules/theater.md), plan [timeline-runner](/plans/timeline-runner.md).
* **Update**: platform tests in GitHub Actions (`platform.yml`): integration tests on iOS simulator and Android emulator, phone and tablet, with screenshots and debug builds as artifacts; Testing bullet in the architecture §8; the four M1 batch plans — [architecture](/architecture/architecture.md), plan [platform-ci](/plans/platform-ci.md).
* **Update**: `Story` model with sealed `StoryContent` (`ScriptedStory`) and the storage format v1 (codec, JSON Schema, fixtures) in `stories`; ADR-0006 on the format rules — [stories](/modules/stories.md), [ADR-0006](/architecture/adr/0006-story-storage-format.md), plan [story-storage-format](/plans/story-storage-format.md).
* **Update**: full script model in `story_script` (backdrops, scene transitions, scrolling travel, sealed timeline steps, media references) and `validateScript` with the `ValidScript` gate; theater and drawings interfaces take `DrawingRef` — [story_script](/modules/story_script.md), plan [script-model](/plans/script-model.md).

## 2026-12-07
* **Creation**: documentation bundle with the architecture description, ADR-0001 to ADR-0005 and module pages — [Kritzel-Theater architecture](/architecture/architecture.md).
