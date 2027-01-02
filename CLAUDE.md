# Kritzel-Theater

A Flutter app for families: photograph a kid's drawing → cut out the figures as sprites (on device) → name them with a
vision LLM → generate a short story script from a prompt or the user's own lines → play it as a live paper-puppet theater
(Flame) with captions and on-device TTS. One app plus one minimal key service (ADR-0027: per-install keys for "Kritzel
AI", never sees drawings), no other backend; AI calls go straight from the app to OpenRouter with the parent's own key
or a per-install Kritzel AI key.

- **Product decisions and research:** `FIRST_DRAFT.md` (record new product decisions there, with a date)
- **Architecture:** `docs/` (OKF bundle; architecture document, ADRs, module pages, plans)
- **Open work:** `TASKS.md`
- **Early ideas:** `BRAINSTORM.md`

## Workflow (overrides `~/CLAUDE.md`)
- **No beads (`bd`) in this project.** Plans, decisions and tasks live in readable Markdown files in the repo.
- **No ticket system (no Jira).** Plans are named after the task slug in `TASKS.md` (with the prefix below) and record `Ticket: none`.
- **Tasks:** `TASKS.md` is the roadmap (one line per task, ticked when done). A task that gets a plan keeps it in
  `docs/plans/`; the task line links to the plan once it exists and is ticked when the plan is done.
  Follow-up work found along the way goes into `TASKS.md` under the right milestone.
- **Plan names (owner, 2026-12-11), always:** every plan's file name and title start with its milestone and batch.
  - File: `docs/plans/<milestone>-<batch-slug>-<n>-<task-slug>.md`, `<n>` being its place in the batch, e.g.
    `m2.6-library-stage-sets-1-background-plates.md`. A plan outside a batch uses `single` and no number:
    `m1-single-script-model.md`.
  - Title (frontmatter and heading): `M2.6 · Library & stage sets · 1/6 · <title>`, or `M1 · Single plan · <title>`.
  - Frontmatter `milestone` and `batch`; `plan_id` stays the task slug (branch `feat/<plan_id>`). The milestone is the
    batch's, even when the plan's task line sits under another milestone. If a batch's order or size changes before it
    runs, rename its plans and update the links.
- The global "push before ending a session" rule applies only once a git repo with a remote exists (see `TASKS.md`, M0).
  Never create or publish the GitHub repo without the owner's go-ahead (visibility still open).
- **Commits: Conventional Commits**, in English: `type(scope): description`. No `Co-Authored-By` trailer (owner,
  2026-12-08: the CLA check maps it to an unsigned GitHub user), no `Claude-Session` line, and no "Generated with
  Claude Code" line in PR descriptions (owner, 2026-12-10).
  - Types: `feat`, `fix`, `docs`, `refactor`, `test`, `chore`, `ci`, `build`; breaking change with `!` / `BREAKING CHANGE:`.
  - Scopes: one per top-level module as named in "Project specifics", plus `docs`, `ci`, `deps`; no scope for repo-wide changes.
  - One concern per commit. Not enforced yet; with outside PRs: squash merge + PR title check in CI.
- **Batch pipeline (owner, 2026-12-08):** the owner may approve a batch of plans at once; each approved plan is then
  executed in its own fresh session, strictly one after another, and the next starts only after the previous PR is
  merged and `main` is pulled. Within a batch the executing session:
  - adapts its plan to what earlier plans actually delivered and resolves open questions with its best judgement,
    recording every adjustment and decision (with a one-line reason) in the plan's execution notes and in the PR;
  - **stops and waits for the owner only for:** a dependency licence outside the allowlist or any change to the hard
    rules (privacy, AGPL, F-Droid, CLA); anything that costs money or touches accounts, secrets, repo settings or app
    stores; a new top-level module or moved data ownership. Everything else (allowlisted dependencies, interfaces,
    format version bumps (with a migration only from the public release on), ADRs) it decides and documents;
  - before merging: all local gates pass, `/code-review` at medium effort on the branch with confirmed findings fixed
    (unfixed ones listed in the PR), CI green; then merges with a merge commit, deletes the branch locally and pulls `main`.
    Once the head is green it pushes no notes-only commits (each push reruns the ~35-minute platform run): after the
    merge it creates the next plan's branch from `main`, cherry-picks its unpushed notes commits, adds the `Done` line
    there and deletes its own local branch with `-D` after checking that only its plan file differed. The next session
    starts on that branch. The last plan of a batch does this on a `docs/close-<batch>` branch, pushed, opened as a docs-only PR and merged
    once green, without waiting for the owner (owner, 2026-12-15);
- **Architecture review after each batch (owner, 2026-12-17):** once a batch's close-out is merged, a review with
  `isaqb-software-architect` checks what the batch changed (structure, boundaries, data ownership, interfaces, docs vs
  code, module sizes) and reports its findings to the owner, each with severity and a proposed fix. It writes nothing
  but the report (`docs/evaluations/architecture-review-<batch-slug>.md`, a docs-only PR merged once green); findings
  the owner accepts go into `TASKS.md` and into the next batch's planning.
  - lists in the PR: what was delivered, every decision and answered question, deviations from the plan, the checks run,
    and pending manual acceptance (e.g. real phone/tablet runs).
  - **stays resumable:** after every finished task it appends a line to the plan's `## Execution notes (nonbinding)`
    and commits its work on the branch (and pushes the branch once it exists remotely), so a session that ends early
    (shutdown, credit limit) loses at most the task in progress. Before a remote write (push, PR, merge) it notes the
    intent in the execution notes, afterwards the result (SHA, PR URL). The last line of a finished plan is
    `- Done: … Not to be resumed.`
- **Batches:** the M4 batch "One-tap story" (approved by the owner 2026-12-20 with the answers recorded in the plans:
  "otherwise let's continue as proposed"; revision 1 of each plan, `docs/plans/m4-one-tap-story-*`, 8 plans:
  chain-use-cases → one-tap-story → screen-hints → story-types-b-c → versions-and-translation → mouths →
  ask-the-ai-again → modifiers-round-2; story format v4 and ADR-0026 "Robustness and extensibility" in plan 1) is done,
  merged as PRs #151, #153, #154, #155, #156, #157, #158 and #160 (with its close-out PR; the owner's device checks are
  open, listed in `TASKS.md`); its architecture review merged as PR #162 (findings E1–E8, decided by the owner
  2026-12-21: "fix everything as recommended, but rather sooner than later"); the single plan
  review-fixes-one-tap-story (E3–E7, `docs/plans/m4-single-review-fixes-one-tap-story.md`) merged as PR #164, and
  the single plan write-story-one-tap-part (E1 + E2: one `WriteStory` use case, the part `one_tap`;
  `docs/plans/m4-single-write-story-one-tap-part.md`) as PR #165; the M4 batch "Lighting & looks"
  (approved by the owner 2026-12-20: "The rest you got right, go ahead, make the plans and implement as planned.";
  revision 2 of each plan, 2026-12-21, adapted to "One-tap story", its review's E8, `WriteStory` and the story's
  audience, covered by that approval and the owner's decisions of 2026-12-21; plan 6 at revision 3 after the owner
  answered its Q1 on 2026-12-22 ("let's do as you recommend": two or three scenes from one picture);
  `docs/plans/m4-lighting-looks-*`, 6 plans: looks-spike → glow-tags → script-format-v5 → scene-looks →
  lights-and-toolkit → writer-looks (with the batch close-out); format v5 with the story's `audience` and the codec
  split in plan 3, ADR-0028 "Looks are data"; budget 1.00 USD: 0.50 + 0.10 + 0.40) is done, merged as PRs #172, #173,
  #174, #175, #176 and #177 (with its close-out PR; 0.18 USD spent; the owner's device checks are open, listed in
  `TASKS.md`); the single plans ai-wishes-and-test-stories (PR #182) and tablet-effects and the batch's architecture
  review (PR #186) are done; the single plan replace-real-drawings (`docs/plans/m5-single-replace-real-drawings.md`,
  revision 2, approved by the owner 2026-12-23; made-up drawings in the repository, the real ones in the local
  `samples/`; 0.0709 of 0.10 USD) merged as PR #190 (close-out #191), the history rewritten on 2026-12-23; **current:
  the three review-fix single plans**, one after another (approved by the owner 2026-12-23: "Okay"): review-fixes-lighting-looks
  (`docs/plans/m4-single-review-fixes-lighting-looks.md`: F2–F5, F7, F8 and F6's rules) merged as PR #192, then
  story-maker-part (`docs/plans/m4-single-story-maker-part.md`: F1) merged as PR #193 and editor-scene-looks (`docs/plans/m4-single-editor-scene-looks.md`:
  F6) as PR #194; then the M5 batch "Easy AI access & content safety" (approved
  by the owner 2026-12-21 with the changes recorded in the plans: "The rest as recommended."; revision 2 of each plan,
  `docs/plans/m5-easy-ai-access-content-safety-*`, 8 plans: provider-port → audience-setting → language-check →
  build-flavours → key-service → kritzel-ai-provider → subscription → privacy-and-store-texts (with the batch
  close-out); ADR-0027 accepted) is done, merged as PRs #199, #201, #202, #203, #205, #206, #208 and #211 (with its
  close-out PR; the owner's steps before the beta and device checks are open, listed in `TASKS.md`); its architecture
  review merged as PR #214; then the single plans lights-quick-wins (`docs/plans/m5-single-lights-quick-wins.md`,
  being built) and review-fixes-easy-ai-access (`docs/plans/m5-single-review-fixes-easy-ai-access.md`, PR #217),
  then the M5 batch "Lights & stage" (**approved by the owner 2026-12-26**: "alright as recommended", with G2 = the
  part `lighting` with the `LitSprite` port and the live check's budget of up to 0.30 USD;
  `docs/plans/m5-lights-stage-*`, 8 plans: lighting-part → light-rig → lit-figures-and-shadows →
  light-sources-and-shapes → weather-renderers → drawn-clouds → figure-balancing → writer-lights (with the batch
  close-out); plans 4 and 5 at revision 4 (pitch black as a darker dark room, the soft rainbow), plans 2 and 8 at
  revision 3, plan 6 at revision 2, plans 1, 3 and 7 at revision 1; ADR-0036 "The stage's light is one rig" and
  ADR-0037 "The stage adapts its detail to the measured device speed" accepted; no story, stage set or scan format
  change, looks definitions version 2; the owner's answers on the mock-up of 2026-12-26 recorded: the rainbow also by
  itself after rain, fainter; `neutral` kept for stories from a family's own lines, no migration), which is done, merged as PRs #227, #230, #233, #237, #240, #243, #244 and #245 (with its close-out PR; 0.14 of 0.30 USD
  spent on plan 8's live check; the owner's device checks are open, listed in `TASKS.md`; its architecture review next)
  after those two single plans; alongside it the single plan story-audiences (`docs/plans/m5-single-story-audiences.md`, four story audiences `little`, `child`, `teen`, `adult`, ADR-0039; approved by the owner 2026-12-27) merged as PR #239, its two owner-approved follow-ups as PR #241; then the batch "Themes & design" (revision 1
  approved by the owner 2026-12-25: its six questions and OFL-1.1 answered yes, ADR-0031 "The look lives in a module
  `themes`" accepted; **revision 2 approved by the owner 2026-12-26** ("7. till 8. as recommended") with usability
  round 5 folded in, ADR-0032 to ADR-0035 accepted, ADR-0035 with the story format v7 for `everyonePlays` and
  `leftOut`; `docs/plans/m5-themes-design-*`, 15 plans: themes-module → media-painter → theme-components →
  motion-and-sound → look-setting → library-filter-sort → item-pages-and-links → one-tap-from-anywhere →
  made-together → design-home-library → design-scan → design-stories-editor → design-settings-theater →
  audience-icons-logos → design-speed-check (with the batch close-out); the design system in
  `docs/design-system.md`; 0 USD), then plan B "Effect pieces and props", then the figure parts spike and the basic figure animation, then
  the new demo and developer test stories (owner, 2026-12-28: moved "to after … the basic figure animation. so that
  we can have the animation in."; the first task of "Story quality" plan 11, which then becomes the later improvement
  round), then the extensibility spike and `.story` export and import, before the beta (owner, 2026-12-28: "the story
  export import should come before the beta so that people can share some stories"); the offline batch and the M5
  audio spike in an order still to be settled. The M5 batch "Story quality" (**approved by the owner
  2026-12-26**: "yes. with those changes i approve the batch as recommended", with stage use measured from round 0;
  `docs/plans/m5-story-quality-*`, 11 plans: quality-harness → round-0-baseline → craft-cards → round-1-variants →
  writer-slot → writer-pipeline → new-cards → fact-cards → playbill → story-keeps-its-making → final-round; ADR-0038
  "A story is written as a play first, then staged" accepted; budget 20 USD; story format v8 in plan 10, after v7)
  runs on Fable, in its own worktree: plans 1–4 and plan 8's fact list alongside "Lights & stage", plan 6 after
  "Lights & stage" plan 8, plan 10 after v7 of "Themes & design", plan 11 last before the beta (after plan B and
  the basic figure animation). Then the beta preparation (owner, 2026-12-21: beta in Germany; target
  countries the UK, Germany, Austria, Switzerland and Ireland). The image check spike
  (`docs/plans/m5-single-image-check-spike.md`, 0 USD, its own worktree) runs alongside, off the batch's path; the image
  check itself runs only on export or upload and is planned after the spike, by the owner's decision. The UI design
  exploration (with a logo idea and app icon sketches) starts right after "Story writing" closes (owner, 2026-12-20).
  Single-plan spikes alongside, approved by the owner 2026-12-20, each in its own worktree with 0 USD: the free scan
  model spike (`docs/plans/m4-single-free-scan-model-spike.md`), the on-device inpainting models spike
  (`docs/plans/m4-single-inpainting-models-spike.md`) and, after the free scan model spike reports, easy AI access for
  the beta (`docs/plans/m4-single-easy-ai-access-spike.md`, no accounts; its implementation is its own batch before the
  beta). The M4 batch "Story writing" (approved by the owner 2026-12-19: "1. ok 2.picture is okay. I approve as
  proposed"; plans at revision 2, plan 5 at revision 4, plan 7 at revision 3, `docs/plans/m4-story-writing-*`, 11
  plans: audio-voices → theater-performance → story-modifiers-spike → script-format-v3 → script-author →
  speech-recognition → prompt-screen → record-in-place → manual-adjustment → sample-stories, with
  background-clean-up-spike as plan 10 alongside) is done, merged as PRs #116, #120, #121, #122, #125, #129, #133,
  #134, #135 and #137, plan 10 as #128, with its close-out PR (the owner's device checks are open, among them a sample
  story on a phone and a tablet); alongside it the single plans library-polish (PR #126), the cut-out quality spike
  (PR #119), the lighting spike (PR #124) and the cut-out fix (PR #123). The M4 batch "Story foundations" (approved by the owner
  2026-12-18 with the recommended answers; plan 1 at revision 2 (role voices for every synthesized voice), plans 2–5 at
  revision 1: own-neural-voice → stories-parts → effects-spike → script-format-change → story-store,
  `docs/plans/m4-story-foundations-*`) is done, merged as PRs #107, #108, #109, #110 and #111 (with its close-out PR;
  the owner's device checks are open). Its architecture review merged as PR #113 (findings C1–C11, placed by the owner
  on 2026-12-19 with the new module structure). The single plan exploration-fixes (fixes from the agent's
  UI/UX exploration, PR #102, and the architecture review of the batch "Story spike", PR #101) merged as PR #104 with
  its close-out #105; the resources and audio architecture spike merged as PR #103 ("all as recommended"). The M4 batch "Story spike" (approved by the owner 2026-12-17; plans 1–3 at revision 2 after the architecture
  review of the batch "AI scan", plans 4 and 5 at revision 1: drawings-inner-parts → scan-follow-ups →
  story-generation-spike → personal-voice, with clean-german-voice in parallel, `docs/plans/m4-story-spike-*`) is done,
  merged as PRs #94, #96, #97, #92 (with its close-out #95) and #99 (the owner's device checks are open); alongside it the single plan ai-review-fixes (fixes from the
  owner's AI scan device check, `docs/plans/m4-single-ai-review-fixes.md`) merged as PR #98 (the owner's phone check
  of its fixes is open); the spike's decisions are recorded (FIRST_DRAFT.md, 2026-12-18; ADR-0018). The M3 batch "AI scan" (approved by the owner 2026-12-15; plans 1, 4, 5 and 7 at
  revision 1, plans 2, 3 and 6 at revision 2: scan-session → ai-scan-contract → ai-scan → ai-cut-assist →
  ai-results-review → stage-set-drafts → figure-parts, `docs/plans/m3-ai-scan-*`; figure-parts after the owner's go at
  plan 2's T5) is done, merged as PRs #78, #79, #81, #83, #85, #86 and #87 (the owner's device checks with a key are
  open). The M3
  batch "Stable base & AI access" (approved by the owner 2026-12-14; plan 1 at revision 1, plans 2–4 at revision 2 after
  an architecture check: ci-hardening → native-crash → connect-openrouter → parent-consent,
  `docs/plans/m3-stable-base-ai-access-*`) is done, merged as PRs #67, #73, #74 and #75 (the owner's device checks of
  the OpenRouter connection on an Android phone and an iPad are open). The usability review (PR #60), its
  part-1 fixes and the small follow-ups (PR #61) and the single plan add-scene-dialog (PR #62) were done and merged on
  2026-12-14; usability fixes part 2 (U6, U9, U10, U11, U14–U16) followed the same day, and the layout findings U7, U8,
  U12 and U13 moved to the UI design exploration (`TASKS.md`, "Alongside M4") (PR #64). M2.6 is closed except the
  owner's device checks. The M2.6 batch "Library & stage sets" (approved by the owner 2026-12-11, revision 1 of each plan,
  revision 2 of stage-sets, default-roles and stage-set-from-image after the owner's default-role decision the same day:
  background-plates → library-tabs → stage-sets → default-roles → stage-set-from-image → wide-stage-sets) is done,
  merged as PRs #48, #49, #51, #56, #57 and #58. The M2.5 batch "Figure model & library" (approved by the owner 2026-12-10, revision 1
  of each plan: speaker-cues → review-removed-parts → segmentation-refinement → figure-roles → figure-orientation →
  saved-backdrops → tags-and-library-views → local-metadata) is done, merged as PRs #32, #33, #34, #35, #37, #39, #42
  and #43; the M2 batch (approved 2026-12-08: demo-drawings → drawing-library →
  theater-hardening → drawing-capture → voice-quality → figure-segmentation → figure-review → backdrops-and-preview)
  is done, merged as PRs #9, #11, #12, #13, #18, #21, #22 and #23; the M1 batch (platform-ci → timeline-runner →
  flame-player → player-scenery) is done, merged as PRs #3–#6. **To resume after an interruption** (when a batch is current): the first plan in the current batch whose
  execution notes lack a `Done` line is the one in progress; check `git status`, the branch named in its delivery task
  (local and `origin`) and any PR for it (`gh pr list --head <branch> --state all`), then continue it with
  `execute-approved-plan` ("resume `<plan path>`"): confirm done tasks by their checks, finish partial ones from the
  file state, never repeat a remote write whose result is unclear without checking. A plan whose PR is merged but whose
  `Done` line is missing only needs its cleanup (pull `main`, delete the local branch, prune) and that line.
- **Branches after merge:** GitHub deletes a merged PR's head branch on the remote (`delete_branch_on_merge`); also
  delete it locally (`git branch -d <branch>`) and prune stale remote-tracking refs (`git fetch --prune`).

## How we work
- **System-level design** (a new system or module, module boundaries, technology, API contracts, restructuring): use `isaqb-software-architect`. It owns the architecture documentation and the "Project specifics" block below.
- **New project:** while "Project specifics" says the architecture is not designed yet, design it with `isaqb-software-architect` before planning or writing the first feature.
- **Feature-sized changes:** plan with `plan-feature` and implement the approved plan with `execute-approved-plan`, in a fresh session. If a change needs a system-level decision, the plan settles it with `isaqb-software-architect` first.
- **Small, obvious fixes inside one module** need no plan; the rules below still apply.
- **UX and design work (owner, 2026-12-22):** UI/UX design work (design rounds, canvases, mood boards, prototypes, logo
  and icon work, the look of screens) is delegated to a session running on Fable (a subagent started with `model: fable`).
  The session that delegates hands it the owner's feedback and decisions and checks its result before it goes to the owner.
- **Story generation work (owner, 2026-12-26: "fable to be used for all story generation work, as this is the core of
  our app"):** everything that shapes the stories the app writes goes to a session running on Fable, the same way:
  - the writer's prompts, pipeline and craft rules, and the tones, genres and ideas;
  - story evaluations and judging, and reading or assessing generated stories;
  - planning and executing story-quality work;
  - the writer's part of other plans (e.g. a batch's writer vocabulary and its live check).
  
  An executing session whose plan contains such a task runs it on Fable or hands it to a Fable subagent.
- **Who writes and who executes a plan (owner, 2026-12-29: "yes let's do it like that"):**
  - every plan, technical ones included, is written by a session running on Fable (`plan-feature` with `model: fable`);
  - technical plans (data and migrations, CI, the key service, structure changes, test fixes) are executed on Opus,
    the default model;
  - design and story plans keep executing on Fable;
  - a mixed plan executes on Opus and hands its design or writer tasks to a Fable subagent.
- **Documentation:** after an increment is implemented, run `document-with-okf` as an impact check on the change and apply the targeted updates it finds.
- **Reviews:** `architecture-review` for an in-depth architecture review; Claude Code's `/code-review` for the code.
  No GitHub Copilot review (owner, 2026-12-11: free tier only).
- **Commits and PRs:** commit messages and PR titles follow the Conventional Commits rules under "Workflow"; PR descriptions come from `pr-summary`.
  Whenever a PR description mentions a file or plan, link it to that file in the PR's branch so a reviewer can open it
  in one click (owner, 2026-12-11). Use the head-commit form `https://github.com/AlSherif/kritzel-theater/blob/<head-sha>/<path>`:
  it shows the branch's version and keeps working after the branch is deleted on merge. Refresh the links when the body
  is updated after a new push.

## Hard rules
- **License AGPL-3.0.** SPDX header (`// SPDX-License-Identifier: AGPL-3.0-or-later`) in every source file.
  Only permissive dependency licences (MIT, BSD, Apache-2.0, Zlib, ISC) plus MPL-2.0 (file-level copyleft, App Store compatible), enforced by `scripts/check_licenses.sh`. No GPL, LGPL or AGPL: it would block App Store builds and dual licensing; an exception needs the owner's decision.
  Exception (owner, 2026-12-21, ADR-0027): Google's proprietary Play Integrity and Play Billing libraries, in the
  Android `play` flavour only (native Gradle dependencies, outside the Dart check; the `fdroid` flavour carries neither).
  Development tools that never ship (owner, 2026-12-25: wrangler and Miniflare for `services/key_service`) may bring
  transitive packages outside the allowlist (LGPL libvips binaries via sharp, 0BSD, CC0); the licence checks cover
  shipped packages only.
  Development-only Dart packages (`dev_dependencies`, never shipped) may also be under the Boost Software License 1.0
  (owner, 2026-12-31: "allow boost"; `json_schema`, which checks the stories' formats in the tests).
  Fonts (owner, 2026-12-22 and 2026-12-25; ADR-0031, plan themes-module): fonts may be Apache-2.0 or OFL-1.1; stroke
  data made from an OFL font stays under OFL-1.1 and carries none of its reserved names; Hershey Sans ships under the
  Hershey fonts' terms with their credit lines. Every font and stroke file in `assets/themes/` sits beside its licence
  text and credit and is on the app's licences page, guarded by `test/features/themes/font_licences_test.dart`
  (`scripts/check_licenses.sh` covers Dart packages only).
- **F-Droid-friendly:** no Firebase / Google Play Services / ML Kit in the default build (optional flavor at most). With
  ADR-0027 only the Android `play` flavour may carry Play Integrity and Play Billing; the `fdroid` flavour has neither,
  nor Kritzel AI or purchases (plans kritzel-ai-provider and subscription; `fdroid/play_only_packages.txt`).
- **CLA:** no outside contribution is merged until its author has signed the CLA (needed for App Store builds and dual licensing).
- **No real drawings in the repository (owner, 2026-12-22 and 2026-12-23):** no real child's drawing, nor anything
  made from one (photos, crops, masks, AI answers, stories), is committed; committed tests and the sample pack use the
  made-up set in `test/fixtures/drawings/photos/`; demos, spikes, evaluations and fine-tuning use the real drawings
  from the local, git-ignored `samples/` folder, and only their numbers are committed. Guard:
  `test/architecture/no_real_drawings_guard_test.dart`.
- **Kids' privacy:** drawings stay on device. Only the cropped paper area goes to OpenRouter, only after parent consent,
  never in the background, always with `provider.data_collection: "deny"`. No analytics, no personal accounts (an
  anonymous random install id for Kritzel AI is allowed, ADR-0027), no logging of images, prompts or story text. The image check (ADR-0042) runs on the device only when the family exports or uploads, and its result stays on the device: never sent, stored or logged. The key
  service never receives drawings, prompts or story text and keeps no request bodies or IP addresses (ADR-0027). Speech is recognized on the device; exception: the platform speech recognition,
  which may send the voice to Apple or Google, only when a parent switched it on (owner, 2026-12-19).
- **No secrets in code.** The OpenRouter key and the per-install Kritzel AI key live only in `flutter_secure_storage`;
  the key service's management and store keys only in its host's secret store (ADR-0027). Model names are config, not
  hard-coded.
- **The story model is the central contract** between LLM, player and editor (ADR-0003): Dart types in `stories` (the part
  `script` and `Story` with its sealed StoryContent; ADR-0023); JSON formats are serializers. Any change to the persisted storage
  format: bump its version, update its JSON Schema and fixtures, add a migration so old stories and `.story` files still load.
  **Until the public release, no migrations (owner, 2026-12-30: "Dont waste work on migration etc. Outdated stories can
  also just be thrown away."):** a change to any persisted format (stories, `.story` files, databases, stage sets, scan
  records, sample packs) still bumps its version and updates its schema and fixtures, but carries no migration and no
  reader for old versions. A reader meets an older version cleanly: it skips or resets that data, reports it, and never
  crashes or misreads it. Fixtures and sample packs are rebuilt in the new format. Plans written before this rule drop
  their migrations when they run, and record that in their execution notes. The migration rule above applies again from
  the public release on.

## Targets
- Android + iOS, **phones and tablets**. Check every UI change on a phone size *and* a tablet size (portrait + landscape).
- **Everything is tested, the UI included, on Android and iOS (owner, 2026-12-08).** Domain and data code with unit
  tests; every widget with widget tests at phone and tablet sizes (portrait + landscape); every user-facing flow with an
  integration test in `integration_test/` that runs in GitHub Actions on an iOS simulator and an Android emulator, each
  as phone and tablet. To spare the scarce macOS runners and the emulators, a pull request runs the Android emulator
  tests (phone and tablet) only when needed: when it changes native code, shaders, the on-device models, the device
  tests, CI or the packages, or carries the label `device-tests` (owner, 2026-12-31); the iOS tests (phone and tablet)
  and the iOS simulator build run on GitHub only every night on `main` (owner, 2026-12-14), with the Android emulator
  tests, where a failure opens an issue that the next session fixes first. A session that changes screens or flows
  runs the affected integration test files on local Android emulators, phone and tablet, and lists the results in its
  pull request. On-demand iOS checks run locally: a change that needs one (native changes: `ios/`, a new or updated plugin with native code; or an iOS-specific bug) runs the
  integration tests on an iPhone and an iPad simulator on the owner's machine (the full suite for `ios/` or native
  plugin changes, otherwise the affected test files) and reports the results in its pull request; updates of Dart-only
  packages (e.g. `drift`, `material_ui`) are left to the nightly run (owner, 2026-12-14). A change is done only when its pull request's checks pass in
  CI; a check that can't run is reported as pending, never as passed.
- Big, playful touch targets (parent and kid use it together). Parent gate only on settings, OpenRouter, costs (opt-in daily limit), sharing, deleting
  (putting a cut-out back into its picture, "Not a figure", is a correction of the scan, not a delete: no gate, for
  every cut-out, after a question that names where the figure is used; owner, 2026-12-25, widening the rule of
  2026-12-18 for AI-found figures; deleting keeps the gate).
- UI in **German + English** from day one (i18n, no hard-coded user-facing strings). Code, comments and docs in English.

## Documentation
- All architecture and code documentation is one OKF bundle in `docs/`. If it doesn't exist yet, the first skill that writes documentation starts it. The root files (`CLAUDE.md`, `TASKS.md`, `FIRST_DRAFT.md`, `BRAINSTORM.md`) stay outside the bundle. For a new task, read the bundle's `index.md` and the relevant concepts first, then the code. Code is authoritative for implemented behaviour; fix documentation that disagrees with it.
- **Architecture:** lean arc42 in `docs/architecture/architecture.md`, with at least the context view (§3) and the level-1 building block view (§5) as Mermaid diagrams. ADRs in `docs/architecture/adr/`, one page per module in `docs/modules/`.
- **Decisions:** architecture decisions (structure, technology, contracts, data, privacy mechanics) become ADRs; product decisions (scope, audience, business, naming) go into `FIRST_DRAFT.md` with a date.
- **Effects catalog (owner, 2026-12-31):** a change to what the stage can show (effects, looks, lights, scene changes, staging tags, props) updates `docs/effects-catalog.md` in the same pull request.
- **Plans are kept** as a record in `docs/plans/`, named by milestone, batch and the task's slug in `TASKS.md` (see "Plan names"). They carry `type: Plan` in their frontmatter, like every concept in the bundle.
- **Sources:** the requirements source is `FIRST_DRAFT.md` (product decisions and research); related repositories: none. Record this in the `## Sources` section of `docs/index.md` when the bundle is created.

## Architecture
- **Structure:** the code is organized by domain modules (bounded contexts), not by technical layer. Each module owns its data and exposes one public entry point (see "Project specifics"). Use other modules only through that entry point; never import their internals or read their tables.
- **Placement:** put new code in the module that owns the concept. Business rules belong in the module's domain code, not in widgets, controllers, adapters, queries or shared code. Fix bugs where the rule lives.
- **Reuse screens and flows (owner, 2026-12-14):** a task that already has a screen or flow reuses it wherever it is needed (e.g. "Add scene" from an image opens the "stage set from an image" flow, and an image's "Existing figures" opens the Figures tab's "by image" view). Don't build a second version in another place or another way; make the existing flow easier to reach and connect it instead.
- **Domain purity:** domain code doesn't import frameworks, ORM, HTTP or SDK types; technical code depends on domain code, never the reverse.
- **Robustness and extensibility (owner, 2026-12-20, ADR-0026):** readers accept and keep well-formed values they don't know and reject only what is broken or unsafe; unknown elements are reported, never silently dropped; new vocabularies are open ids or definition files, not closed enums, wherever that is safe.
- **Stack idiom:** follow the conventions of the stack named in "Project specifics" and described in the architecture docs (§4); don't introduce patterns from other ecosystems.
- **API contracts:** every API that crosses a process boundary has a spec generated from the providing side's code, committed and checked in the build. Consumers use clients generated from it; never hand-write them. Exception: a third-party API we only consume (OpenRouter) may use a small hand-written client behind one module, with contract tests (ADR-0005).
- **Stop and ask** before adding a top-level module, a new dependency between modules or any cycle, an incompatible change to a public interface, event, API contract or persisted schema, or moving data ownership. Propose the change with its trade-off instead of working around the structure.
- **Keep docs in step:** when responsibilities, interfaces or dependencies change, update the architecture docs or the module's page in the same change. A new or removed top-level module, external system or module dependency also updates the context diagram or the level-1 diagram.
- **Check before finishing:** the boundary check from "Project specifics" and the affected tests.

## Build & test
Flutter 3.50 (stable), Python 3 for the repository checks. All of these run in CI (`.github/workflows/ci.yml`):

```bash
flutter pub get                                              # also generates l10n (lib/core/l10n, gitignored)
python3 scripts/fetch_assets.py                              # own voices + cut-out and image check models (~155 MB, not in git; --check verifies only)
dart run build_runner build                                  # drift code (*.g.dart, committed; CI checks it is current)
dart format --output=none --set-exit-if-changed lib test integration_test test_driver
flutter analyze
flutter test                                                 # includes the network guard (test/architecture)
python3 scripts/check_boundaries.py
python3 scripts/check_spdx.py
scripts/check_licenses.sh                                    # needs very_good_cli (dart pub global activate)
python3 scripts/check_website.py && python3 scripts/check_store_texts.py   # website/ and fastlane/metadata (each has --self-test)
python3 scripts/check_release_texts.py [--strict]            # placeholders in the Impressum; --strict (release tags) fails on one
python3 scripts/write_impressum_local.py                     # the owner's private Impressum details from IMPRESSUM_* into the git-ignored
                                                             #   assets/legal/impressum.local.json (store builds, website; never commit it)
python3 scripts/build_website.py                             # the website into build/website (python3 -m http.server -d build/website)
python3 scripts/build_web_stage.py --publish|--local [--writers] [--wasm]   # the web stage (player + ratings page) into
                                                             #   build/web_stage/<mode>/site; --publish: made-up drawings only, writes publish.json;
                                                             #   --local may add KRITZEL_REAL_DRAWINGS (never committed or published); --check: self-test
python3 scripts/serve_web_stage.py [--local]                 # serves it on 127.0.0.1:8642/s/webstage/, stores #bench-<id> results
(cd webplayer/webstage && flutter analyze && flutter test)     # the web stage's own checks (not in CI yet)
flutter run --flavor play                                    # Android device or emulator: the Play flavour
flutter run                                                  # iOS device or simulator: one build, no flavour
python3 scripts/dev_build.py run|apk|ios [--mode release] [-d <device>]   # developer build (KRITZEL_DEV), never for store builds
python3 scripts/dev_build.py run|apk|ios --lab [-d <device>]             # the developer lab (story player, flavour lab, own app id)
                                                             #   both check the models first (--without-models skips it)
python3 scripts/check_app_size.py --store play|ios|fdroid <apk|aab|ipa|Runner.app>   # the estimated download against
                                                             #   scripts/app_size_limits.json (raising a mark: the owner)
python3 scripts/fdroid_prepare.py <copy>                     # F-Droid build: on a copy, then flutter pub get and
                                                             #   flutter build apk --flavor fdroid -t lib/main_fdroid.dart
```
The key service (`services/key_service`, Node 24 from `.nvmrc`; CI job `key-service`, which `checks` waits for; page
`docs/services/key-service.md`): `npm ci`, `npm run typecheck`, `npm test` (Workers runtime on Miniflare with a local
D1, every outside system faked), `npm run spec && git diff --exit-code openapi.json` (the contract is generated from
the routes), `node scripts/check_licenses.mjs` (shipped npm packages against the allowlist). Never deployed from CI or
by an agent: the deploy is the owner's (runbook on the page).
Android has two product flavours (plan build-flavours, ADR-0027): `play` (`lib/main.dart`, with the store-only
adapters of `lib/app/store_wiring.dart`) and `fdroid` (`lib/main_fdroid.dart`, without them, from a tree without the
packages in `fdroid/play_only_packages.txt`); every Android build or run names its flavour (`--flavor play`, which the
device tests use); APKs are `build/app/outputs/flutter-apk/app-<flavour>-<mode>.apk`. iOS has one build. Google
libraries only as `playImplementation(...)`, Play-only Kotlin only in `android/app/src/play/`; see `fdroid/README.md`.
Native builds compile OpenCV from source (ADR-0008) and need `cmake` and `ninja` on the `PATH` (e.g.
`brew install cmake ninja`); the first build per platform takes a while, later ones reuse `.dart_tool/hooks_runner`. If a native build fails once (e.g. "Check size of size_t - failed", then `jsimd.c: expected
expression`), CMake keeps the failed check: delete `.dart_tool/hooks_runner` and build again. The same after an Xcode
update: the cached OpenCV build still points at the old SDK (`ld: framework 'UIKit' not found` when building for iOS).
Material comes from `package:material_ui` (not `package:flutter/material.dart`, deprecated since Flutter 3.47).
UI strings: add them to `lib/core/l10n/app_en.arb` and `app_de.arb`.

**Platform tests run on GitHub** (`.github/workflows/platform.yml`, from plan `platform-ci`): integration tests on an
iOS simulator (macOS runner) and an Android emulator (Linux runner with KVM), phone and tablet, plus iOS-simulator and
Android debug builds (`android-build (play)` and `android-build (fdroid)`; the F-Droid leg prepares its checkout with
`scripts/fdroid_prepare.py` and checks its APK with `scripts/check_fdroid_apk.py`). Use what GitHub Actions offers: matrix runs, caching, build artifacts (debug APK to install on a
phone, simulator app), screenshots as artifacts, test results in the job summary, Dependabot for actions, and the
platform jobs as required status checks. Actions are pinned by commit SHA (as in `ci.yml`). Changing repository
settings or rulesets (e.g. required checks) is the owner's step; paid (larger) runners need the owner's go-ahead.
The job `platform` sums the platform jobs up as the one required check (with `checks` from `ci.yml`); a pull request
that changes only docs (`docs/`, root `*.md`, issue/PR templates, `cla/`, `LICENSE`) skips the device and build jobs
and still passes it. Pull requests, pushes to `main` and `workflow_dispatch` run Android only (owner, 2026-12-14): the
APK builds always, the emulator tests (`android-test`) on a pull request only when needed (owner, 2026-12-31; paths in
`.github/scripts/classify_changes.sh`: `android/`, `ios/`, `shaders/`, `assets/*/*.lock.json`,
`scripts/fetch_assets.py`, `integration_test/`, `test_driver/`, `.github/workflows/`, `.github/scripts/`, `pubspec.*`;
or the label `device-tests`, also added to an open pull request; a run started by any other label cancels and tests
nothing), on `workflow_dispatch`, never on a push to `main`; `platform` passes when they were skipped by design.
The job `android-release (play)` builds a release APK (`--release --flavor play`, x86_64, the debug key, no secrets,
no store), because R8 breaks things only there: `scripts/check_release_bundle.py --without-impressum` checks it for
developer code, test material and the pinned voices and models (ADR-0045), `scripts/check_app_size.py` estimates its
download size (warns at 300 MB, fails at 330), and `.github/scripts/check_release_start.py` (self-test in `checks`) starts it on an
emulator, answers the first-start question with "Later" and passes only when the home's spoken hint was rendered by the
own voice (the ONNX Runtime ran), the process lives on and logcat shows no crash or hang of the app (Android's dialog
about another app that hangs is sent away); a change to the first start or the
home's hint adapts it. It runs nightly, on `workflow_dispatch`, and on a pull request that changes `android/`,
`pubspec.*`, `platform.yml`, the pinned models' locks, `assets/samples/` or the job's scripts (`release` in `classify_changes.sh`) or carries `device-tests`. Only
the nightly run (03:00 Berlin) runs the full matrix with iOS; a failed nightly run opens or
updates the issue "Nightly platform run failed" and can be rerun with `gh run rerun` (it keeps the schedule event).
When only jobs that never got a runner failed, `nightly-followup.yml` reruns them once by itself instead of reporting
(owner, 2027-01-01; decided by `.github/scripts/nightly_rerun.py`, self-test in `checks`); any real failure, and a
rerun that fails again, is reported.
When a change needs an iOS check, run the integration tests locally on an iPhone and an iPad simulator (see
"Targets") and list the results in the pull request. `cache-cleanup.yml` deletes a pull request's caches when it closes and, after each Platform run on main and every
morning, main's outdated caches (all but the newest of each cache family; 10 GB budget). The Android
jobs keep Gradle's cache themselves (`gradle-caches-…`, keyed by the Gradle files, the Flutter version and
`pubspec.lock`; `android-build` saves it when its build had to go online) and build offline from it first
(`.github/scripts/android_build.sh`), online only when it lacks something; Gradle retries failed downloads
(`android/gradle.properties`), and a failed online build is tried once more.
All device jobs use `.github/scripts/run_integration_tests.sh` (self-test `test_run_integration_tests.sh`, run in
`checks`): the iOS phone and tablet suites run in four shards each (`ios-test (phone 1/4)` … `(tablet 4/4)`, at most four at
a time: with `ios-build` that is GitHub's limit of five macOS jobs), the Android phone and
tablet suites in three each (`android-test (phone 1/3)` … `(tablet 3/3)`; owner, 2026-12-16); a `flutter drive` that
doesn't exit after its result was reported counts with that result, and one without a result is retried once after a
device reset (iOS: simulator reboot; Android: adb and app restart), also when the Android emulator drops off adb in the
middle of a test. An Android emulator whose process has ended is booted again with the same AVD and options
(`DEVICE_START`: `.github/scripts/android_emulator.sh`, self-test `test_android_emulator.sh`; at most twice per shard and
within the time budget) and its file retried once; if that fails, the remaining files are "not run". What is known about
a lost emulator lies beside the drive logs (`….device-evidence.txt`, `emulator.log`, `host-memory.log`). An iOS launch whose "VM Service URL" line `flutter drive` missed is retried up to three times; per-file
times are in the job summaries. On the prebuilt app the driver saves each screenshot as it is taken
(`integration_test/support/screenshot_handover.dart`), so the answer with a file's result stays small. Each
device job builds the app once: `.github/scripts/write_test_entry.sh` writes `integration_test/suite_entry.dart`
(gitignored; it imports every test file), the warm step builds it, and every file runs on that binary
(`APP_BINARY`: `flutter drive --use-application-binary`, the driver selects the file through `KRITZEL_TEST_FILE`) with
a fresh install, its own result and retries as before (plan device-tests-build-once). If the app restarts after the
selection (a cold Android emulator can recreate the activity, whose new engine runs `main` again in the same process),
the driver ends the attempt at once and the runner retries it after a device reset (`RESTART_RETRIES`, default 2).
Before the first file the runner runs the optional `DEVICE_SETTLE` hook once (bounded by `SETTLE_TIMEOUT`, default
300 s; its failure fails nothing; its result goes to `results.txt`): the Android jobs pass `.github/scripts/android_settle.sh`,
which waits until the cold-booted emulator's own start-up work has calmed down (1-minute load below 2, at most 240 s).
A local Android run matches CI with a cold boot, animations off and the same hook. Every integration test starts the
app through `integration_test/support/start_app.dart`, which applies `appOverrides()` (a guard test checks it).
Locally (on an Android emulator add `--flavor play` to `flutter test` / `flutter drive`, and use
`app-play-debug.apk` as `APP_BINARY`), with full Xcode + CocoaPods: `flutter test integration_test -d <simulator>`, or one file the way CI ran it
before: `flutter drive --driver=test_driver/integration_test.dart --target=integration_test/<file> -d <udid>`
(`python3 .github/scripts/pick_simulator.py phone|tablet` prints the simulator CI picks), or the whole suite the way
CI runs it now: `.github/scripts/write_test_entry.sh && flutter build ios --simulator --debug --target
integration_test/suite_entry.dart`, then `APP_BINARY=build/ios/iphonesimulator/Runner.app LAUNCH_TIMEOUT=45
.github/scripts/run_integration_tests.sh <udid> build/screenshots/local` (`SHARD=k/n` for a part).

## Project specifics
<!-- arch:project-specifics: maintained by isaqb-software-architect. Keep each entry to one line. -->
- **Architecture:** designed and accepted 2026-12-07 (ADR-0001 to ADR-0005): [docs/architecture/architecture.md](docs/architecture/architecture.md). Modular monolith: one Flutter app; outside it one minimal key service (`services/key_service/`, TypeScript on Cloudflare Workers with D1, AGPL, ADR-0027; built by plan key-service, not yet deployed; page `docs/services/key-service.md`).
- **Stack:** Flutter 3.50 (Dart 3.14) with `material_ui` + Flame, Riverpod, drift, opencv_dart, flutter_tts + `audioplayers` + `record` (`audio`; `record` for the recordings), `flutter_onnxruntime` (`audio`: the own voices; `drawings`: the cut-out model), `http` + `flutter_secure_storage` + `url_launcher` (`ai_access`), `in_app_purchase` (`ai_access/purchases`, store builds only); on-device speech-to-text through own channels in `audio` (ADR-0024); planned: go_router (when deep links or many routes need it); Android + iOS, phones and tablets. The key service (`services/key_service`): TypeScript on Cloudflare Workers, routes with Hono and `@hono/zod-openapi`, D1.
- **Modules:** `lib/features/<module>/`, public entry `lib/features/<module>/<module>.dart` (barrel, exports with `show`): `ai_access`, `audio`, `drawings`, `editor`, `resources`, `stories`, `theater`, `themes`.
- **Model entries and the stage entry (ADR-0040, ADR-0041):** three kinds of module entry: the barrel
  `<module>.dart` (the interface for the app), where the barrel is not pure a model entry
  `lib/features/<module>/<module>_model.dart` (so far `stories_model.dart`: the script, Story and stage set model and
  the format reader `decodeStory`; `audio_model.dart`: the voice, playback and sound focus ports and the recordings'
  catalog port; `drawings_model.dart`: the drawing and figure model, the stage layout, `containedInFlat` and
  `FindFigures`; `resources.dart` is pure itself), and later a wiring entry `<module>_wiring.dart` (named, not built:
  follow-up 3). Parts have `<part>.dart`, `<part>_model.dart` and `<part>_data.dart`. Other modules' `domain/` code
  imports a model entry, their `presentation/` code the barrel; a model entry is pure by its compile closure (every
  import and export, whatever `show` names; only the reader named in `modelEntryReaders` may be a `data/` file) and
  shows only names its barrel shows, checked by the boundary check and `test/architecture/model_entries_test.dart`. The theater's stage parts (`stage`, `captions`, `lighting`, `scene_look`, `effects`, `looks`, `particles`, `weather`) import other
  modules only through model entries; what the stage needs from the device to make sound comes through its port
  `StageSound` (`stageSoundProvider`, unwired it throws), filled by `stageSoundOverrides()` in
  `lib/app/stage_wiring.dart` (tests that build a stage themselves: `test/support/stage_sound.dart`). The stage entry
  `lib/features/theater/theater_stage.dart` (the stage alone, without `performance`) is imported only from outside
  `lib/features` (`rootEntries`); `test/architecture/stage_closure_guard_test.dart` guards its compile closure.
- **Allowed module dependencies:** `drawings → ai_access, audio, resources` (`audio` only for the spoken screen hints and later a figure's sounds; ADR-0002 amendment, plan screen-hints); `stories → drawings, audio, ai_access, resources`; `theater → stories, drawings, audio, resources`; `editor → theater, stories, drawings, audio, resources` (ADR-0023; `stories` reaches the theater and the editor only through the `StoryStage` and `StoryEditing` ports the app shell wires); `audio → resources` (ADR-0019; it knows no stories, scripts, theater or AI); `resources` uses none (pure Dart, only what is identical for two kinds of resources, ADR-0020); `ai_access`, `audio`,
  `drawings`, `stories`, `theater`, `editor` → `themes`, from their `presentation/` code only (ADR-0031; guard
  `test/architecture/themes_use_guard_test.dart`; drawn on level 1 as a foundation block, `foundationModules`);
  `themes` uses none; nothing else, no cycles.
- **Parts inside a module:** `drawings` has enforced parts (`library`, `rendering`, `ai_scan`, `review`, `scanning`, `library_tabs`, `image_check` → `library`: the image check on export and upload, ADR-0042): folders `lib/features/drawings/<part>/` with their own layers, used by the other parts only through `<part>/<part>.dart` (and, from `data/`, `library/library_data.dart`) along `parts.drawings` in `architecture-rules.json`; see `docs/modules/drawings.md`, "Structure (level 2)". `stories` has enforced parts
  too (`script`, the bottom part: the script model and its validation, domain only; `ai_wishes`, a bottom part beside it:
  what the writer's AI asked for, ADR-0029; `playwright` → `script`: the craft cards (tones, genres, story ideas) as
  data in `assets/stories/playwright/cards.json` and the pure deal, ADR-0038; `stage_sets` → `script`, with the one database and its data entry `stage_sets/stage_sets_data.dart`; `library` → `script`, `stage_sets`;
  `writing` → `script`, `library`, `stage_sets`, `ai_wishes`, `playwright`: the writer, no screens; `translation` →
  `script`, `library`: the translator (`StoryTranslator`, `TranslateStory`), no screens; `maker` → `writing`, `translation`, `library`, `stage_sets`, `script`, `playwright`: "Make a story" and the review, the doors, the library trip, "Translate
  this story"'s screen, review "Lighting & looks" F1; `one_tap` → `maker`, `writing`, `library`, `stage_sets`, `script`, `playwright`: the "Create a
  story" chooser, the one-tap ways and the library tabs' story doors, review E1; later `sharing` → `script`, `library`,
  `stage_sets`, created by its first file) along `parts.stories`; see `docs/modules/stories.md`, "Structure (level 2)" (ADR-0018, ADR-0023).
  `theater` has enforced parts too (`effects`; `particles` → `effects`: the engine that moves and draws particles of
  light and of lit paper, plan effect-forms; `weather` → `particles`, `effects`: the weather renderers, the materials,
  their recipes and the stage effects player, review "Lights & stage" H3; `looks` → `effects`; `scene_look` → `effects`, `looks`,
  `particles`, `weather`: the scene look layer and the drawn clouds, review of the lighting code S1; `lighting` → `scene_look` (the
  cloud values only), `effects`, `looks`, `particles`, `weather`: the lights, the lighting steps and the shadows behind the ports
  `LitSprite` and `LitBackdrop`; `captions` → `effects`: the caption rules, the overlay and the port `StageDress`
  (ADR-0043); `stage` → `captions`, `lighting`, `scene_look`, `effects`, `looks`, `particles`, `weather`; `performance` → `stage`, `lighting`, `effects`, `looks`) along
  `parts.theater`; see `docs/modules/theater.md`, "Structure (level 2)" (ADR-0023).
  `ai_access` has enforced parts too (`safety`, the bottom part, pure domain: the audiences and their preambles;
  `gateway` → `safety`: the gateway, the provider port and its definitions, consent, cost gate, the audience setting's
  store; `settings` → `gateway`, `safety`: the AI settings screen, the model picker, the free models' switch and "Who
  are the stories for?" and the way choice; `kritzel_ai` → `gateway`: Kritzel AI, store builds only, reached
  only through the module's store entry `ai_access_store.dart`, which only `lib/app/store_wiring.dart` imports
  (`storeEntry`, `storeParts` in `architecture-rules.json`); `purchases` → `kritzel_ai`: the Kritzel AI
  subscription through `in_app_purchase`, store builds only like `kritzel_ai`, off until the public release) along
  `parts.ai_access`; see `docs/modules/ai_access.md`, "Structure (level 2)" (plans provider-port, audience-setting,
  kritzel-ai-provider, subscription).
  `themes` has enforced parts too (`definitions`, the bottom part: the look's model and rules, the reader of
  `assets/themes/` with its schema, the family's choice in `shared_preferences` and the font licences; `media` →
  `definitions`: the painter; `components` → `media`, `definitions`: the scope, the `ThemeData` and the components;
  `settings` → `components`, `definitions`: the first-start choice and the section "Look"; all four are built) along
  `parts.themes`; see `docs/modules/themes.md`, "Structure (level 2)" (ADR-0031).
  `audio` has enforced parts too (`playback`, the bottom part with the sound focus; `dictation` → `playback`;
  `voices` → `playback`; `recordings` → `playback`, `hints`; `hints` → `voices`, `playback`) along `parts.audio`;
  the shell's "Sound and speech" page composes the voices, dictation and hint settings; see `docs/modules/audio.md`,
  "Structure (level 2)" (ADR-0019).
- **Domain code:** `domain/` inside a module (pure Dart as compiled: no Flutter, plugins, drift, HTTP or `lib/core`, and no `presentation/` or `data/` file anywhere in its compile closure, whatever `show` names; ADR-0041): a domain file reaches another part through its model entry `<part>/<part>_model.dart` and another module through `<module>_model.dart` (or an entry pure as a whole, `script/script.dart`, `resources.dart`); `data/` is private; `presentation/` holds widgets and Riverpod providers.
- **Use cases (owner, 2026-12-20; ADR-0002 amendment):** a process (scan a photo, cut figures, make a stage set, write a story) is a use case in the owning module's (or part's) `domain/` (`…_use_case.dart`, ports in, results or a progress stream out, no `BuildContext`, `Navigator`, widgets or `Ref`); screens and controllers call it and keep only UI state; a cross-module task's orchestrator lives in the module that owns the task; applied from the first plan of "One-tap story" on and by every plan that touches a process, no refactor of the whole app at once.
- **Outside the modules:** `lib/main.dart`, `lib/main_fdroid.dart` + `lib/app/` = composition root (shell, settings hub, wiring; a router later); `lib/core/` = technical helpers without business rules, imports no module.
  `webplayer/webstage/` = the web stage, a second composition root in its own Flutter package (`kritzel_web_stage`,
  path dependency on the app; plan web-stage-spike, ADR-0040): it wires the stage's ports for a browser, imports the
  app only through `theater_stage.dart`, the model entries and `core/l10n` (guard
  `test/architecture/stage_closure_guard_test.dart`), and is analyzed and tested in its own folder; no CI build yet.
- **Data:** each module owns its own drift database and file folder; other modules refer to its data by id (ADR-0004).
- **API contracts:** the key service's HTTP API (ADR-0027): `services/key_service/openapi.json`, generated from the service's routes (`npm run spec`), committed and checked in CI; the app's client is generated from it (plan kritzel-ai-provider). OpenRouter is consumed through a hand-written client in `ai_access/gateway/data` (`OpenAiCompatibleProvider`, for every provider definition of its kind; ADR-0005, deviation approved by the owner). Story formats are serializers in the `data/` of `stories`' parts: the versioned storage/`.story` format (JSON Schema per version, migrations) and the LLM format (ADR-0003).
- **Boundary check:** `python3 scripts/check_boundaries.py` (config `architecture-rules.json`; also compares the level-1 diagram and the modules' level-2 diagrams with the code).
  Domain purity is its compile-closure rule for every `domain/` file, part model entry and module model entry (ADR-0041;
  the violation names the shortest chain). Two guard tests beside it: `test/architecture/port_providers_test.dart` (a
  barrel shows only providers typed by a `domain/` type, or named exceptions with their reasons) and
  `test/architecture/model_entries_test.dart`.
  It also reports the size marks (`sizeMarks` in `architecture-rules.json`: files and folders with the lines the owner
  set for them): a `PAST MARK` line is a warning, not a failure; a mark whose path is gone fails. A plan that leaves a
  marked path past its mark records it in its execution notes and PR with the named next cut; setting or raising a
  mark is the owner's decision (review "Lights & stage" H8).
- **Tests:** `flutter test` (unit, widget, network guard); format and analyze as in "Build & test".
- **Commit scopes:** the module names (`resources`, `audio`, `editor` and `themes` included) plus `key_service` (the service), `webstage` (the web stage), `app`, `core`, `docs`, `ci`, `deps`.
- **Non-negotiables:** only `ai_access` sends data off the device (consent + `data_collection: deny` enforced there; to the key service only the install id, attestation, an invite code and purchase receipts, ADR-0027), except the platform speech recognition, only when a parent switched it on (owner, 2026-12-19); the theater plays only scripts validated by `stories/script`; domains reach AI only through their own ports.
<!-- /arch:project-specifics -->
