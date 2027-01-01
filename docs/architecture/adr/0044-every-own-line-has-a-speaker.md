---
type: Decision
title: "ADR-0044: Every own line has a speaker"
description: "Accepted with plan own-lines-speakers - a line the family writes itself is a row with a speaker picked first: a figure of the story (by ref and name), the narrator, one of two or more figures, or anyone; a line without a speaker cannot exist. The rows are part of the brief (StoryBrief.ownLines as OwnLine with a sealed LineSpeaker, in stories/library/domain) and stored in story storage format v8 with an open speaker kind; the writer is asked per line by speaker and the staged script is checked by the figures themselves; 'all together' is left to a later kind. No migration (before the public release): a v7 story is listed as outdated."
tags: [adr, stories, maker, writing, brief, format, own-lines, speaker, accepted]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-31T12:00:00Z }
---

# ADR-0044: Every own line has a speaker
Status: **accepted** 2026-12-29 by the owner with plan
[own-lines-speakers](../../plans/m5-single-own-lines-speakers.md) ("Yes go ahead" to the proposal: rows, the speaker
picked first, a figure, the narrator, "one of these" or "anyone", story format v8). Built by that plan
(2026-12-31). Checked with `isaqb-software-architect` in planning mode (the plan's review). Under
[ADR-0003](0003-story-model-first.md), [ADR-0006](0006-story-storage-format.md),
[ADR-0026](0026-robustness-and-extensibility.md) and
[ADR-0035](0035-what-the-family-asked-everyone-plays.md) (the brief is what the family asked).

**Format number:** story storage format **v8** is taken by this decision. Plan
[story-keeps-its-making](../../plans/m5-story-quality-10-story-keeps-its-making.md) adds its optional keys to the
same v8 as long as no build that writes v8 was released between the two; otherwise it takes v9.

## Context
The family's own lines were one text field, a line per row, `Name: words`; a row without a name was the narrator's
(`StoryBrief.ownLines` as strings since format v3). The input check of 2026-12-29 found 82 of 90 test own lines
spoken by the narrator: a family typing "I am hungry!" means a figure. The owner: "lines need to be set separately
and always be tied to an actor or the narrator or possibly a set of possible speakers. […] I dont see why adding an
orphaned line should be possible." The writer was asked for the lines word for word, and the check looked only at
the words, not at who said them.

## Decision
1. **A line has a speaker, always.** `OwnLine(speaker, text)` with the sealed `LineSpeaker`
   (`stories/library/domain/own_line.dart`, beside `StoryBrief`, whose part it is):
   - `NarratorSpeaks`;
   - `FigureSpeaks(name, {ref})`: a figure of the story, by its id (`ref`, as `brief.figures` has it) and the name
     it had when it was picked. The ref survives a rename; the name survives a figure that is gone and serves a line
     known by name only (a recipe's or a test matrix's `Name: words`);
   - `OneOfSpeaks(figures)`: two or more figures; the writer chooses, the check accepts any of them;
   - `AnyoneSpeaks`: any figure of the story the writer finds fitting; the narrator only while no figure is on
     stage;
   - `OtherSpeaker(kind, rest)`: a well-formed kind this version does not know (ADR-0026), kept whole and written
     back, and asked of the writer as "anyone".
   There is no default speaker and no reading of a name out of the words: on the maker's screen the picker opens
   before the row exists, and a row's words are the line as typed (`Mia: hello` typed into a row is said as it
   stands). `parseOwnLines` (`Name: words`, a nameless row the narrator's) stays as the notation of recipes and
   test matrices only, in `library/domain`.
2. **Stored in the brief, format v8.** `brief.ownLines` items are
   `{"speaker": {"kind": "narrator" | "figure" | "oneOf" | "anyone" | <open>, "figures": [{"name", "ref"}]},
   "text"}`. For the four known kinds every key is written: `figures` is empty for the narrator and anyone, holds
   one figure for `figure` and two to twenty for `oneOf`; `ref` is a figure id or `null`. The reader rejects a known
   kind with the wrong number of figures, a figure without a name and a line without a speaker; a speaker of an
   unknown kind keeps all its keys. Unknown keys of a line, a speaker's figure and the brief are kept (ADR-0026).
   Limits (`StoryBriefLimits`): 20 figures per speaker, 200 code points per name.
3. **No migration** (owner, 2026-12-30: none before the public release). The app reads v8 only; a v7 story is
   listed as outdated and never misread. Fixtures and the sample pack (pack 5) were rebuilt in v8; their lines keep
   their words and order, `Name: words` rows as that figure's line and nameless ones as the narrator's.
4. **The writer is asked by speaker, and checked.**
   - `stories/writing` resolves each speaker for the request (`askedLines`): a figure by its ref to the name the
     request gives it, a name without a ref (or whose figure is not in the request) by the name itself.
   - The commission (`CommissionLine`: `text`, `speakers`, `anyone`, `narrator`) and the request text say per line
     "said by X", "one of A, B (you choose who fits)" or "any figure (you choose who fits; the narrator only when no
     figure is on stage)".
   - The play check (`misgivenOwnLines` in `stories/playwright`) names a line said by somebody it was not given to;
     it is lenient where the play may rename (a speaker the commission does not list is not flagged).
   - The staged script is checked by the figures themselves (`misgivenOwnLines` in `stories/writing`: the role's
     figure against the speaker's ref; a name without a ref against the role's name). The single-call writer uses
     its one domain repair for a lost or misgiven line; the pipeline's stager gets no extra send. What is left is
     reported with the story (`AuthorOwnLinesLost.misgiven`), which the family may keep as it is; nothing the writer
     wrote is dropped.
   - Words said more than once count for the right speaker where they can, and "anyone" may be the narrator only
     while no role is on stage (the play check, which cannot see that, accepts him in a scene where no figure
     speaks).
   - A change round asks for the lines as the story says them now (`ownLinesAsSaid`): a speaker the family kept is
     no mistake again. It spends no repair on who says a line, as the family may have asked for somebody else; it
     tells the family, who may keep it. The brief keeps the speaker the family picked ("Write again" asks for it).
5. **A figure that left the story.** A row whose figure is no longer among the story's figures (by ref; by name for a
   name without a ref) keeps its name, is marked on the maker's screen and blocks "Write" until the family picks
   again or deletes the row (`goneSpeakers`, pure, in `library/domain`).
6. **"All together"** (one line by several figures at once) is not built: the stage and the voices cannot play one
   line from several figures yet. The open speaker kind leaves room for it (`together`) without a format change.

## Alternatives rejected
- **Keep the text field and warn about nameless rows:** two ways to enter a line would bring the orphaned line back.
- **A speaker by name only:** breaks when the family renames a figure and cannot tell two figures of one name apart.
- **A closed enum of speaker kinds:** the next kind ("all together") would make older apps reject the story
  (ADR-0026).
- **Riding in plan 10's format bump:** this plan runs first and changes a stored shape; plan 10's keys are optional.

## Consequences
- `StoryBrief.ownLines` is `List<OwnLine>` everywhere: the maker's inputs, the request, the commission, the eval
  harness (its `Name: words` rows are parsed at the harness' edge with `ownLinesOf`).
- Stories of format v7 on a developer's or tester's device are listed as outdated; the sample pack is installed anew
  (pack 5).
- A wrong speaker is now a visible problem ("This line of yours is said by somebody else: …") where it was silent
  before; the single-call writer may spend its one repair on it.
- The web stage's run reader (`test/eval/web_stage/web_stage_bundle.dart`, `asCurrentStoryFormat`) rebuilds a run's
  format 6 or 7 story in v8, as the committed fixtures were.
