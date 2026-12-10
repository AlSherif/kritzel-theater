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
* [Speaker cues v1](speaker-cues.md) - the speaking figure gets a cue (glow, wiggle, spotlight, breathing, hop) chosen in an app setting with a live preview; captions as a band or a speech bubble (M2.5).
* [Review: removed parts become figures](review-removed-parts.md) - erased or lassoed-away parts become figures, unsaved-changes prompt, smooth sprite edges, cheaper canvas repaint (M2.5).
* [Segmentation refinement](segmentation-refinement.md) - seed taps with a marker watershed, colour and stroke cues where they help, paper finding with table strips, page-filling figures kept, measured criteria on the real photos, then the tap-to-segment re-evaluation (M2.5).
* [Everything cut out is a figure](figure-roles.md) - ADR-0011: the kind becomes a suggested role and a prominent input in the review, the script decides who acts, hooks for movable parts; drift schema v2 and migration tooling (M2.5).
* [Orientation model](figure-orientation.md) - ADR-0012: view and heading replace left/right; the theater mirrors, rotates or keeps a figure by its view; schema v3 (M2.5).
* [Backdrops as saved items](saved-backdrops.md) - ADR-0013: recipe plus flattened image, from a drawing with keep or remove per figure or from another backdrop; layouts migrate; hooks for live parts; schema v4 (M2.5).
* [Tags and library views](tags-and-library-views.md) - user tags on figures and backdrops, library grouped by drawing or by tag; schema v5 (M2.5).
* [Local metadata](local-metadata.md) - ADR-0014: measured colours, brightness and size per figure and drawing, stored where the M3 AI descriptions go; schema v6 (M2.5).
* [Background plates and cut more](background-plates.md) - ADR-0015 for the batch; every scanned drawing keeps a background plate (all cut figures painted out, holes filled from the surroundings by Telea and an exemplar fill, evaluated on the real photos) as a figure, plates with chosen parts removed, schema v7, "Cut more from this image" adds or combines figures (M2.6).
* [Library tabs](library-tabs.md) - the library in the app shell with the tabs Stories (placeholder), Figures, Stage sets, Images and Sounds (placeholder), hosted from each module's tab bodies (M2.6).
* [Stage sets](stage-sets.md) - stage sets owned by stories (`stories.sqlite` v1): title, setting, a plate or paper base and placed figures with role, speaks or makes sounds, name, description and tags; flat images rendered by drawings; live layers for speaking fixed figures; saved backdrops imported with their roles (M2.6).
* [Role-free figures](role-free-figures.md) - schema v8 drops the suggested role and speech suggestion (snapshot for pending imports), the review without roles, actor-free backdrops and the original setup removed (M2.6).
* [Stage set from an image](stage-set-from-image.md) - take parts out of an image, the rest becomes the plate of a new stage set with the parts as actors at their places (M2.6).
* [Script directions and loops](script-directions-and-loops.md) - pans and travel up and down, a travel looping up to three tiles, up to six scenes; storage format v2 with migration (M2.6).
* [Wide stage sets](wide-stage-sets.md) - a path of up to six screens, each way left, right, up or down with an optional looping segment, a play-through (M2.6).
* [Hole filling spike](hole-filling-spike.md) - classical, learned on-device and AI options for filling plate holes, measured on the background-plates set and rubric, with a recommendation; closes the M2.6 batch (M2.6).
