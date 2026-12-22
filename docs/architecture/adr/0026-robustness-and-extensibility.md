---
type: Decision
title: "ADR-0026: Robustness and extensibility"
description: Accepted - a rule for the whole application. Every reader of a saved format, an import, an AI answer or a definition file accepts and keeps a well-formed value it doesn't know (open vocabularies, unknown fields in an extras map, unknown steps as opaque steps), opens a newer version's document as far as it understands it and saves an edit to it as a new story in its chain, rejects only what is broken or unsafe, plays only what is valid, reports unknown elements to the family instead of dropping them, and makes new vocabularies open ids or definition files instead of closed enums wherever an unknown value has a safe meaning.
tags: [adr, robustness, extensibility, formats, stories, drawings, ai, import, accepted]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-20T20:00:00Z }
---

# ADR-0026: Robustness and extensibility
Status: **accepted** 2026-12-20 by the owner with the batch "One-tap story" (plan
[chain-use-cases](../../plans/m4-one-tap-story-1-chain-use-cases.md), Decision 11, checked with
`isaqb-software-architect` in planning mode). Written by that plan, which also builds its first implementation, the
story format v4 ([ADR-0022](0022-story-script-format-v2.md), amendment "v4").

## Context
The batch "One-tap story" needs marks of how a story was made (one picture, the library, one idea). The first proposal
added them as a closed list, which needs a format change for every new mark. The owner (2026-12-20):

> "First how are the marks implmented? we should do them like system tags, they should be easily extensible and not
> require a change of format, Why do they require a change of format? We want to follow the Robustness principle, we
> want to accept new different tags, even system tags easily, whether they are used is a different question. Also we
> are open to extension always, as much as we can."

and, after the coordinator's proposal of a rule:

> "Robustness as a rule for the whole application. On story import and possibly AI scan, we can notify the user of
> unknown elements. As mentionen before, everything should be set up so as to be easily extensible. otherwise let's
> continue as proposed"

Asked "Should the robustness rule keep unknown fields too, and open newer-version files as far as the app understands
them?", the owner answered "yes".

Until now the readers were strict: the story codec failed on an unknown key, closed enums (moods, styles, step kinds,
marks) rejected values they didn't know, and a document of a newer format version didn't open. With `.story` sharing
before the beta, families will exchange files between app versions; AI answers already bring values the app doesn't
use (ADR-0017 keeps them).

## Decision
1. **Accept and keep.** Every reader of a saved format, an import, an AI answer or a definition file accepts a
   well-formed value it doesn't know in an open vocabulary (system marks, tags, definition ids, kinds that have a safe
   fallback), keeps it unchanged through load, save, copy, translation and export, and ignores it where it can't use
   it. Features react only to the values they know.
2. **Unknown fields and newer versions.** An unknown field (key) in a known object is kept in an extras map beside the
   typed model, written back unchanged on save, copy, translation and export, and otherwise ignored. A document of a
   newer version opens as far as the app understands it (the known fields read; unknown fields, values and steps kept),
   with the notice "Made by a newer version of the app; some things may be missing". It plays and can be read, and an
   edit never rewrites it: the edit is saved as a new story in its chain (`basedOn` the original) that keeps the unknown
   parts and the newer version number, never a downgraded one, so the newer app's original stays byte for byte (an
   older app can't know how its edit interacts with parts it doesn't understand). Deleting stays possible behind the
   parent gate. A newer document whose known parts don't validate is rejected with a clear message ("This story needs
   a newer version of the app").
   - **Reject only what is broken or unsafe:** malformed JSON, a wrong type for a known field, a value outside its
     pattern, limits passed (limits exist only against broken or hostile input). An unknown value in a closed list
     outside a step (a mood, a style) uses the list's documented fallback when it has one and keeps the raw value in
     the extras; otherwise the document is rejected as above.
3. **Play only what is valid.** The theater plays only scripts validated by `stories/script`. An unknown step kind, or
   a known step that doesn't read in a newer document, is kept as an opaque step (its JSON unchanged), valid for the
   gate, shown in the story editor as "a step this app can't show", kept by every edit operation, and skipped when the
   story plays.
4. **Tell the family.** Unknown elements are reported, never silently lost: on story import (with `.story` sharing,
   before the beta) a short list of what this app version doesn't know, and after an AI scan a short note on what the
   AI said that the app doesn't use (plan [one-tap-story](../../plans/m4-one-tap-story-2-one-tap-story.md)). AI output
   is never cut or dropped (the owner's rule, 2026-12-15).
5. **Open by default.** A new vocabulary is an open id with a pattern and known constants, or a definition file (the
   batch "Lighting & looks", "Looks are data"), not a closed enum, wherever an unknown value has a safe meaning. A
   closed enum stays only where every value needs its own code, and then rule 3 or a documented fallback applies. The
   extensibility spike reviews the remaining closed lists app-wide.
6. **Where it applies now.**
   - Built: the story format v4 (plan chain-use-cases: open marks, extras on every object the codec reads, opaque steps,
     newer versions).
   - In this batch: the parts record v2 and the description v3 (plan
     [mouths](../../plans/m4-one-tap-story-6-mouths.md)), the assessment record (plan
     [ask-the-ai-again](../../plans/m4-one-tap-story-7-ask-the-ai-again.md)), the hints' memory (plan
     [screen-hints](../../plans/m4-one-tap-story-3-screen-hints.md)).
   - Exempt, with their reason: the create-story choices (a device preference: an unknown stored value means no
     default and is overwritten by the next choice) and the drift tables' indexed columns (derived from the documents
     and rebuilt from them).
   - Built 2026-12-22: the story format v5 (plan [script-format-v5](../../plans/m4-lighting-looks-3-script-format-v5.md):
     open look ids and audiences, documented fallbacks for the new closed lists outside steps, kept as read; a scene
     change written so a v4 app plays it as a fade; a key a v4 document already had under a new v5 name kept as
     `<key>V4`; [ADR-0028](0028-looks-are-data.md)).
   - Built 2026-12-22: the scan record v3 (plan [glow-tags](../../plans/m4-lighting-looks-2-glow-tags.md): unknown
     keys on every object it reads, unknown words of closed lists kept in a finding's extras, newer records read and
     never rewritten; value objects stay closed).
   - At their next change: the stage set format, the drawings' metadata codec. Already so: the AI scan's kept extras and unknown tag categories (ADR-0017), with plan 2's note;
     look ids (ADR-0028).
   - The extensibility spike keeps a table of the known closed lists.
   - Built 2026-12-21 (plan [review-fixes-one-tap-story](../../plans/m4-single-review-fixes-one-tap-story.md), review
     E3): a review save of a drawing's figures updates kept figures in place (`drawings.sqlite` schema 13, an explicit
     save order), so no row linked to a kept figure is lost, a newer version's included; a guard test checks every
     table with a foreign key to `figures`.

## Consequences
- More fixtures (unknown values, fields and steps that round-trip; newer documents) and slightly larger readers.
- A newer app's files keep working in older ones as far as their values go; an older app never damages them.
- The JSON Schemas of formats under this rule allow unknown keys (no `additionalProperties: false`) and still check the
  required keys and the known fields' types.
- Value equality of model objects includes their extras, so an edit that keeps them is still a no-op where it should
  be (review D5).
- A newer story edited in an older app becomes two stories in one chain; the versions view of the batch groups them.

## Alternatives
- **Strict readers with a format bump per new value:** rejected by the owner (2026-12-20): every new mark or kind would
  need a release before files that use it could open.
- **Extras only at a few levels** (the document and the story): rejected: a newer app's field in a placement would be
  lost on save, against the owner's "yes".
- **Saving an edit of a newer document in place:** rejected: it could leave the document inconsistent for the newer
  app.
- **Dropping unknown elements with a note:** rejected: against "never cut or drop AI output" and the owner's "keep".
