# Plans

* [Script model in story_script](script-model.md) - full script model with backdrops, transitions and scrolling travel, sealed timeline steps, validation with a ValidScript gate (M1).
* [Story model and storage format v1 in stories](story-storage-format.md) - Story with sealed StoryContent (ScriptedStory), storage format v1 codec, JSON Schema and good/bad fixtures (M1).
* [Platform tests in GitHub Actions](platform-ci.md) - integration tests with screenshots on an iOS simulator and an Android emulator (phone and tablet each) plus iOS-simulator and Android debug builds as artifacts (M1).
* [Timeline runner](timeline-runner.md) - pure timeline runner in theater/domain synced to text-to-speech, with the flutter_tts adapter (M1).
* [Flame player](flame-player.md) - letterboxed 16:9 Flame stage with puppet figures, moves, captions and a hand-written sample show (M1).
* [Player scenery](player-scenery.md) - image and canvas backdrops, scene transitions and scrolling travel on the stage (M1).
* [Demo drawings](demo-drawings.md) - crayon-style drawings painted in code for the sample show, reusable as synthetic test drawings, plus the CI format check for integration_test/ and test_driver/ (M2).
* [Drawing library](drawing-library.md) - domain model, drift store, files and public API of the drawings module (M2).
* [Theater hardening](theater-hardening.md) - per-scene image memory, a public test probe for the stage, and the iOS simulator launch hang in CI (M2).
* [Drawing capture](drawing-capture.md) - camera or gallery, paper crop with OpenCV, several drawings per session (M2).
* [Voice quality](voice-quality.md) - the best installed on-device voice per language, a voice picker with preview and tempo, no network voices (M2).
* [Figure segmentation](figure-segmentation.md) - cut-out candidates with OpenCV, splitting touching figures, tested on synthetic drawings (M2).
* [Figure review](figure-review.md) - merge, split, edge editing and role assignment after a scan (M2).
* [Backdrops and stage preview](backdrops-and-preview.md) - drawing backdrops, actors removed, backdrop composer, try on stage (M2).
