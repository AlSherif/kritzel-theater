---
type: Decision
title: "ADR-0031: The look lives in a module `themes`"
description: "Accepted - a new top-level module themes owns the app's look: themes, drawing media, audience presets, icon forms, logos, pen fonts and interface sounds as definition files (ADR-0026), the family's chosen look, the painter that draws them and the components screens are built from. It uses no other module; every module with screens may use it from its presentation code only. It plays its sounds through a port the app shell wires to audio. The look and the AI audience are two settings: in the settings the look never changes what the AI may write; the first start sets both with one choice, the older audiences after the parent gate (amendment of 2026-12-29). The older Crayon toolkit stays in lib/core for the stage."
tags: [adr, themes, design, modules, presets, media, definitions, extensibility, accepted]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-24T20:00:00Z }
---

# ADR-0031: The look lives in a module `themes`
Status: **accepted** 2026-12-25 by the owner with the batch "Themes & design" (batch question 1: yes; a new top-level
module is the owner's decision; proposed 2026-12-24; the owner agreed to the idea and the name on 2026-12-22 and 2026-12-23: "yes. maybe a new
themes module for mediums, themes and presets", "themes is fine"). Designed with `isaqb-software-architect` in
planning mode; findings T1–T9 below. Built by plan
[themes-module](../../plans/m5-themes-design-1-themes-module.md). Under
[ADR-0002](0002-module-layout.md) (modules by domain) and [ADR-0026](0026-robustness-and-extensibility.md) (open by
default); it follows [ADR-0028](0028-looks-are-data.md)'s pattern for definitions.

## Context
The app gets its own look ([design system](../../design-system.md)): three themes, four drawing media painted by the
app, four audience presets, written headings, drawn icons, motion and sound rules. Today there is no look to own:
`MaterialApp` has no theme, 21 screens and their sheets use plain Material widgets and about 350 Material icons, and
the only drawing code is the small `Crayon` toolkit in `lib/core`, used by the stage's paper effects.

The look is a concept with its own data (definitions, a family's choice), its own rules (which medium a preset uses,
how fast a heading is written, when a screen counts as visited) and about 6,000 lines of painter code proven in the
look check. Every module with screens needs it. The owner wants more media and presets later without touching the
screens.

Drivers: screens must not each depend on a pile of look details; a new medium or preset should be data; the
drawing must stay smooth on tablets; golden tests must be stable; the level-1 picture must stay readable.

## Options
1. **Everything in `lib/core`.** No new module and no new arrows. But `lib/core` is for technical helpers without
   rules; it would triple in size and own definitions, a setting and design rules. Rejected.
2. **A module `themes` at the bottom, used by every module with screens** (chosen).
3. **A module `themes` that only the app shell uses, handing components to the modules through ports.** Keeps the
   module graph unchanged, but every button, icon and heading in six modules would pass through a port made only to
   avoid an import. Rejected.
4. **A separate package.** Clean, but a second pubspec, asset bundling across packages and its own checks for a
   design that still moves with every screen. Possible later; the module boundary makes the move cheap.

## Decision
- **A new top-level module `themes`** (`lib/features/themes/`, entry `themes.dart`). In one sentence: it knows how
  the app looks, for whom, and paints it.
- **It owns:**
  - the definitions, as versioned files in `assets/themes/` (`themes.json`, `media.json`, `presets.json`,
    `icons/<form>.json`, `logos.json`, `sounds.json`, `strokes/<font>.json`; format `kritzel-theater.themes`,
    version 1, with a JSON Schema). Its reader follows ADR-0026: unknown keys are kept and ignored, a broken
    definition is skipped and reported, the rest load;
  - the fonts and the sound files in `assets/themes/`, each with its licence text;
  - the family's choice in `shared_preferences`: `themes.preset`, `themes.graphite`, `themes.lessMotion`,
    `themes.sounds`. An unknown stored preset id is kept and shown as the default preset.
- **Open and closed.** Presets, themes, media, icon forms and icon ids are open ids. What needs code is a closed
  list with a fallback: a medium's renderer (`fingerPaint`, `colouredPencil`, `graphite`, `neon`) and a theme's
  shape language (`paperStrips`, `bookPages`, `neonMarks`). A definition that names an unknown renderer is skipped.
  A new preset, a new medium on a known renderer, a new icon or a new form of an icon is a definition.
- **Parts, enforced** (`parts.themes`):

  | Part | Holds | May use |
  |---|---|---|
  | `definitions` | the model (pure Dart), the rules (pace, first visit, the graphite variant), the reader with its schema, the bundled source, the choice's store | none |
  | `media` | the painter: seeded noise, paper tooth, the four renderers, pen fonts and text layout, drawing in, the picture cache | `definitions` |
  | `components` | the scope and the Material `ThemeData` built from a preset, and the components of the design system | `media`, `definitions` |
  | `settings` | the first-start choice and the settings section "Look" | `components`, `definitions` |

- **Dependencies.** `themes` uses no module. `ai_access`, `audio`, `drawings`, `stories`, `theater` and `editor` may
  use `themes`; `resources` stays pure Dart and does not. Only `presentation/` code and the app shell import it: a
  module's `domain/` and `data/` never do (the domain's import closure already forbids it; a guard test covers
  `data/`).
- **The level-1 diagram** shows `themes` as a block with one note, "used by the presentation of every module with
  screens", instead of six arrows, as `lib/core` is left out today. `architecture-rules.json` still lists `themes`
  under each module; a new key `foundationModules: ["themes"]` tells the checker that arrows into these blocks need
  not be drawn. The checker's self-test covers the key.
- **Sounds go through a port.** `themes` defines `InterfaceSounds` (play a sound id, quietly); the app shell wires
  it to `audio`'s playback under the one sound focus, so a look sound never plays over a hint, a recording or a
  show. `themes` does not import `audio` (which uses `themes` for its own screens).
- **The look and the AI audience are two settings.** `themes` owns "How should the app look, and for whom"
  (four presets). `ai_access` owns "Who are the stories for" (three audiences, behind the parent gate, plan
  [audience-setting](../../plans/m5-easy-ai-access-content-safety-2-audience-setting.md)). Neither module knows
  the other. Choosing a look never changes the AI audience. The app shell may offer the matching look after a
  parent changed the AI audience (`child` → Kids, `teen` → Teens and up, `adult` → Grown-ups); it offers, it does
  not switch.
- **Figures stay with `drawings`.** `CutOutFrame` takes an image and a cache key from its caller and makes the
  sticker edge in memory. `themes` knows no figure, drawing or story.
- **`Crayon` stays in `lib/core`** for the stage's paper effects (since plan effect-looks only the focus pointer's arrow); the new painter lives in `themes/media`. The
  stage is not themed.
- **Golden tests** live in `test/features/themes/`: every component in every preset at a phone and a tablet size,
  with fixed seeds and the bundled fonts loaded, compared with a tolerance so macOS and Linux agree. Screens get
  one golden per group and size class in the kids' preset, not one per preset.

## Consequences
- Six modules gain one allowed dependency, on a block that depends on nothing. No cycle is possible.
- The app has two drawing toolkits until someone unifies them. Unifying means moving the stage's effects onto the
  new painter; that is not planned.
- Showing a story in a preset's style on the stage (the owner's later idea of 2026-12-23) would be `theater`
  using `themes`, which this decision already allows.
- `CLAUDE.md` "Project specifics", the architecture document (§5, §8) and a new module page change with plan 1.
- The font licence rule gains OFL-1.1 for fonts (owner, 2026-12-22), recorded in `CLAUDE.md` "Hard rules" by plan 1.

## Architecture check (planning mode, 2026-12-24)
| # | Finding | Severity | Settled by |
|---|---|---|---|
| T1 | A look kept in `lib/core` would put rules, data and a setting into the shared technical folder | high | the module |
| T2 | `themes → audio` for sounds would close a cycle with `audio → themes` | high | the `InterfaceSounds` port |
| T3 | One setting for look and AI audience would let a look change raise what the AI may write, outside the parent gate's meaning | high | two settings; the shell only offers |
| T4 | Six new arrows make the level-1 diagram hard to read | medium | `foundationModules` and a note |
| T5 | The look check's string specs and global cache as a public interface would leak the painter into every screen | medium | typed components; the painter stays behind `components` |
| T6 | A sticker edge made in `drawings` would put a theme rule into `drawings`; made in `themes` from a figure id it would need `themes → drawings` | medium | `CutOutFrame` takes an image and a key |
| T7 | Goldens differ slightly between macOS and Linux | medium | a tolerant comparator, proven on both in plan 1; otherwise Linux is the reference |
| T8 | Two drawing toolkits | low | accepted; noted in §11 of the architecture document |
| T9 | The module may pass 6,000 lines soon | low | four parts from the start; the architecture review after the batch looks at its size |

## Amendment: four story audiences, and an offer in both directions (2026-12-27, plan [story-audiences](../../plans/m5-single-story-audiences.md), [ADR-0039](0039-four-story-audiences.md))
Accepted 2026-12-27 with plan story-audiences (revision 3, approved by the owner). It changes the decision's bullet
"The look and the AI audience are two settings" in two points and leaves the rest:
- `ai_access` owns four audiences (`little`, `child`, `teen`, `adult`), one per preset. The shell's table is
  `little` ↔ `little`, `kids` ↔ `child`, `teens` ↔ `teen`, `grown` ↔ `adult`.
- "Choosing a look never changes the AI audience" becomes: choosing a look never changes the story audience **by
  itself**. The app shell may offer the matching story audience after a look was picked, as it offers the matching
  look after the audience was changed. Accepting it asks the parent gate unless the family is already behind it.

In force: the four audiences since plan story-audiences was built (2026-12-27, branch `feat/story-audiences`); the
offer in both directions comes with plan look-setting, which builds the look setting and the shell's table.

Finding T3 stands: one setting for both, or a write without the parent gate, would let a look change what the AI
may write. `themes` and `ai_access` still do not know each other.

## Amendment: the first start sets the look and the story audience (2026-12-29, owner)
The owner, 2026-12-29: "it's okay to have two settings, but we can hide that in the settings screen. at the start the
choice chooses looks and audience. in the settings you can separately change the looks and/or the audience". It
changes one point of the amendment above and leaves the rest:
- **At the first start** one choice sets both: the app shell writes the story audience that goes with the picked
  look (`setAudienceForFirstLook` in `lib/app/look_offer.dart`), without an offer. The first start is open to anyone
  holding the device, so finding T3 is kept this way: `little` and `child` (the default, and the one below it) are
  written directly; `teen` and `adult`, which open content, only after the parent gate. A gate that was left keeps
  the picked look and leaves the story audience as it was. "Later" writes nothing. The pick stays noted in the
  look's memory (`themes.firstStartLook`, a preset id; `themes` does not know what the shell does with it) until
  the shell has settled it, so an app closed on the maths question asks again at its next start.
- **In the settings** nothing changes: two settings (the look under "Look", the audience under "AI"), the shell
  offers the partner of the one that was changed, once each, and choosing a look there never changes the story
  audience by itself.
- `themes` and `ai_access` still do not know each other; the table and both rules live in the app shell.

Also on 2026-12-29 the owner switched the look's sounds off by default (the generated sounds are placeholders until
the audio spike's): the choice's key is `themes.soundsOn`; the first key, `themes.sounds`, is no longer read.


