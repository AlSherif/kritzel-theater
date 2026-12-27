---
type: Plan
title: "M5 · Story quality · 7/11 · New cards: the craft study, voices, forms, open premises, newer references, \"sarcastic\" and the child preamble"
description: "Seventh plan of the batch, revision 2 after round 1 and the owner's wishes of 2026-12-27: a craft study (suspense, stakes, arcs for a 90-second play, fairly planted twists, character and change, comic timing) rewrites the craft core, the plan step and the tone and genre cards; newer public-domain texts (Saki, Potter, Milne, Kafka, Walser, Ringelnatz, Tucholsky, Horváth and others, each checked for the EU, the UK and the US on the day it is taken) become whole reference texts and our own device notes, never quoted in a prompt; a paid check of up to 0.50 USD compares the new deck with round 1's on the play-first pipeline for all three audiences, read by the panel, the safety judge and a blind Fable critic, before it ships; then the deck ships with the tone \"Sarcastic\" and the reworded child preamble the owner approved; no spice and no verbatim exemplar in a prompt (round 1)."
tags: [plan, stories, playwright, cards, craft, suspense, twists, tones, genres, ideas, references, public-domain, sarcastic, ai_access, safety, preamble, eval, critic, budget, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-27T18:00:00Z }
contract_version: 3
plan_id: new-cards
milestone: M5
batch: "Story quality"
revision: 2
approval: 'revision 2 written 2026-12-27 on the owner''s "yes, revise plan 7 as proposed"; the owner sees this revision before it runs (its docs-only pull request) and approves it there. Revision 1 was approved 2026-12-26 with the batch.'
mode: detailed
baseline: 8f09dda8
---
# M5 · Story quality · 7/11 · New cards: the craft study, voices, forms, open premises, newer references, "sarcastic" and the child preamble

Ticket: none. `TASKS.md`, M5, batch "Story quality", line 7. Inputs:
- round 1's results (`docs/evaluations/story-quality.md`, "Round 1"; plan
  [round-1-variants](m5-story-quality-4-round-1-variants.md), execution notes) and its files in
  `test/eval/story_quality/`: the deck `cards/cards.json` with the kept pass `cards/passes/pass-1.json`, the rig
  `pipeline/`, `round_1.dart`. What round 1 found and this plan follows:
  - the craft core of twelve rules and the cards as voices, forms and open premises carry most of the gain;
  - verbatim exemplars lose to beat summaries (3 of 12 pairs) and neither beats the cards alone; the spice brings
    no gain; the edit step is dropped; pass 1 (`slapstick`, `serious`, `fable`) is kept on thin evidence;
  - the weakest cells on the play-first pipeline (C) are `unbearablyBoring`, `serious` × `detective`, `calm`,
    `fable` and `rhyme`;
  - the play must name each scene's time and weather: that is plan 6's, not this plan's;
- plans [craft-cards](m5-story-quality-3-craft-cards.md) (format, deck) and
  [writer-pipeline](m5-story-quality-6-writer-pipeline.md) (the steps that read the cards);
- the owner's answers of 2026-12-26, verbatim:
  - Q6 (ideas without named twists, tones as voices, genres as forms, labels unchanged): "of course";
  - Q7: "okay great, would love to have some douglas addams or terry pratchett examples but alright. Sherlock
    holmes can go well for detective stories - we should have that genre btw.";
  - Q9 ("sarcastic" for all three audiences): "sure";
- the owner, 2026-12-27, verbatim:
  - on round 0's pairs: "the pairs were not great choices i have to say, some were obvious old fables etc. and some
    were cut short variants which were not even that appealing, which does not mean that our stories were much
    better. some stories showed promise though.";
  - the wish behind this revision: "it's also important to note that some classics like ancient fables do not
    necessary lend themselves to good modern stories, even though some parts may be timeless. ideally use also
    more of the newer texts, stories, fairytales from 1950 etc. wherever you get copyright free materials. obviosly
    they still have to be good stories. maybe also research writing techniques, suspense building, story arcs,
    twists, character building etc. and try to factor that in";
  - on the proposal for this revision (a craft study, newer public-domain texts, a paid check of about 0.50 USD
    from the 3 USD reserve for other checks, the pairs-page rule, plan 11 touched only for its references): "yes,
    revise plan 7 as proposed";
  - round 1's three questions: (1) Gemini 3.8 Flash for plan and play as the default writer: "yes, but i am not
    sure it'S good enough yet. the stories are still relatively weak from what i can tell."; (2) the full length:
    "sure."; (3) the reworded child preamble: "yes. please make sure you test stories for all audiences.";
  - round 1's twelve pairs (`KT-r1-LLLRLRLRRRLR-IN`, "i can only rate the writing"): the full length in 5 of 6,
    Flash in 5 of 6, as the coordinator read the code;
  - on a blind Fable critic beside the judges, in this plan's check and in the final round: "yes, the stories are
    at the core and must be good";
- `lib/features/ai_access/safety/domain/preambles.dart` (`kidSafePreamble`), `audience_rules.dart` (the audiences
  `child`, `teen`, `adult`), the tone looks (`playwright/domain/tone_looks.dart`).

Mode **detailed**: the safety preamble's wording changes (a hard-rule area, the owner's decision), every story
changes, third-party texts enter the repository, and a paid run decides what ships.

**Runs on Fable** (CLAUDE.md, "Story generation work").

**When and where:** after plan 6. T1 and T2 (the study and the references) touch only `docs/` and `test/eval/` and
may run before plan 6 is merged; T3 (the paid check) runs on round 1's rig and needs nothing of plan 6; T4 to T7
change the app and wait for plan 6. Branch `feat/new-cards`. The app tasks touch `stories/playwright`,
`stories/maker` (one more chip), `ai_access/safety` and assets, not `theater`: they can run alongside "Lights &
stage" and "Themes & design" (whose plan 12 restyles "Make a story": the second to merge adapts).

## What changed from revision 1
- **New:** the craft study (T1), the second set of references from newer texts (T2), the paid check (T3,
  Decision 9), the blind Fable critic (Decision 12).
- **Dropped, by round 1:** the 15 spices and the verbatim exemplars in the app (`assets/stories/playwright/exemplars/`,
  the deal's spice and exemplar picks, the exemplar memory). Holmes stays as a reference text and as a device note
  in our own words.
- **Changed:** the deck that ships is the one the check keeps (Decision 1); the child preamble ships on the
  owner's "yes" of 2026-12-27, with stories of all three audiences read first.
- **For the plans that follow:** plans 8 (the spice `trueFact`) and 10 (the brief's spice ids in format v8) still
  name the spice; their executing sessions adapt to what this plan delivered (the core's rule 11 carries the
  fact; no spice id is stored).

## Outcome and scope
- **Outcome:**
  - `docs/evaluations/story-craft-study.md`: what the craft sources say about suspense, stakes, arcs, twists,
    character and comic timing, each finding with its source and what it means for a play of 60 to 90 seconds
    (and of two to three minutes) with paper figures, a narrator and a family watching; what the blind critic
    found weak in round 1's stories; a table from finding to card;
  - `test/eval/story_quality/cards/cards-2.json`: the study's deck: the craft core, the plan step, the tone and
    genre cards and the device notes, rewritten where the study gives a reason; everything else as in round 1's
    deck with pass 1;
  - `test/eval/story_quality/references/`: a second set of whole reference texts from newer authors and beat
    summaries of longer ones, each through plan 1's route (`sources.json`, `verify_sources.py`, the guard), for
    plan 11;
  - the check's result on the page "Story quality", "Round 1b: the study's deck", with the decision by the stop
    rule fixed below and the critic's numbers and short findings;
  - `assets/stories/playwright/cards.json` (minor version raised) holds the kept deck: the craft core; 9 tones as
    voices; 7 genres as forms; 25 ideas as open premises; the language cards `de` and `en`; the audience cards;
    per card the ids of its device notes in `assets/stories/playwright/devices/`; the conflict order (audience
    limits → the family's own words → genre form → tone voice → idea) as a line of the core;
  - the deal picks, per story: the family's cards (or random ones for "Surprise me": a tone, sometimes a genre, an
    idea), the audience's text of a card where it has one, the card's device notes, the language card;
  - the tone `sarcastic` ("Sarcastic" / "Sarkastisch") is a chip in "Make a story" for every audience, with the
    mood `cheerful` and start looks from `funny`'s, the flat variants of `unbearablyBoring` on call;
  - no card names its twist or moral, and no card softens what the audience's limits already say;
  - the child preamble's third and fourth bullets are the reworded ones (`test/eval/story_quality/preamble_wording.dart`);
    every other bullet, the teen and adult preambles' limits, the word check and the parent's extra rules are
    unchanged; the teen and adult preambles gain one line each on register (two-level writing; dry humour
    allowed);
  - the labels families see for the existing tones, genres and ideas are unchanged.
- **Acceptance:**
  - the study page names a source for every finding that reaches a card, and marks what it could not confirm;
  - the references guard passes with the second set: every verbatim text has its entry (author, year of death,
    translator and theirs, first publication, edition, source, treatment, word count, SHA-256), is free in the EU,
    the UK and the US **on the day the test runs** (Decision 8), and `verify_sources.py` agreed with its source
    when it was taken (the run's output in the execution notes);
  - the check ran within 0.50 USD, its row is in the ledger, and the deck that ships is the one the stop rule
    names (Decision 9); stories for `child`, `teen` and `adult` were written, compared and read by the safety
    judge and by the critic, and the page shows the numbers per audience;
  - nothing of the critic's is committed but numbers and short findings without a story's text; its brief held
    no card, prompt or arm name (the brief file is kept beside the critique, local);
  - unit tests: the shipped deck is valid against its schema; every tone, genre and idea of plan 3's deck is still
    there by id (a brief that stores an old id still works); `sarcastic` has a text per audience and a common one;
    the deal is deterministic for a seeded random, never deals a device note a card does not name, and falls back
    to the common text for an unknown audience id; a guard test finds no "twist"/"moral" answer in any idea and
    compares every device note with a block list of its author's best-known phrases (a run of five or more shared
    words fails);
  - the request stays within the gateway's limits: the play step's instructions and input for the largest deal are
    under 9,000 characters (a test builds it); the new core is at most 500 characters longer than round 1's and
    the plan step at most 400;
  - `test/features/ai_access/safety`: the preambles' tests pin the new wording; the hard-limit sentences ("Never
    include personal data …", "Never guess or say who a real person is …", the format rule, the picture rule) are
    byte-identical to before (a test compares them with the old constants);
  - the scan is not harmed by the shared preamble: the scan's dry-run evals pass, and the recorded-answer tests of
    `drawings/ai_scan` pass unchanged;
  - widget tests of "Make a story" at phone and tablet sizes, portrait and landscape: nine tone chips fit, the new
    chip's label in German and English; a layout test at the smallest phone size shows no overflow;
  - `integration_test/make_story_test.dart` picks "Sarcastic" once (fake author) on Android phone and tablet in CI;
  - `python3 scripts/check_store_texts.py` and `check_website.py` pass (they fail if a legal or store text quotes
    the old preamble).
- **Non-goals:** fact cards (plan 8); a tenth tone or new genres; a change to any hard limit, the word lists or
  the audiences; the play's scene headings with time and weather, the limits for the full length and the writer's
  default model (plan 6); sample stories rewritten with the new writer (plan 11); a second paid pass on the cards.

## The craft study so far (2026-12-27)
A first pass, made for this revision with the sources named; T1 reads the sources themselves, completes the page
and may change the drafts below. The owner's reading of round 1's stories ("still relatively weak") names the
target: suspense, stakes, a character who changes, a real twist, comic timing. Round 1's core asks for a want, an
obstacle, causal beats, a turn and a payoff; it says nothing about what is lost, why now, what the audience knows
before the figures do, where the turn is planted, or how a joke is timed.

| What a play needs | What the sources say | What it means on a paper stage, in 90 seconds | Goes into |
| --- | --- | --- | --- |
| Suspense | Hitchcock to Truffaut (1962; *Hitchcock/Truffaut*, 1967): a bomb nobody knew of is seconds of surprise, a bomb the audience was shown is minutes of suspense; inform the audience, except for the twist. Zillmann's disposition theory (1996): suspense needs a figure we like and a bad outcome we think likely. Loewenstein (1994): curiosity is a gap between what one knows and wants to know | The audience sees the danger, the liar or the hiding place before the figure does (the puppet theatre's "behind you!"); one small likeable act before the trouble; a question in the first two lines that is answered only at the end | core 1 and 7; `exciting`, `spooky`; the plan step's QUESTION |
| Stakes | Mamet's memo to the writers of *The Unit* (2005): of every scene, who wants what, what happens if they don't get it, why now | What is lost is a thing on the stage and is shown early; there is a reason it must be now (the rain is coming, the guest is at the door). Child-sized, and huge to the figure | core 1; the plan step's STAKES |
| Arc | Parker and Stone (a class at NYU): between two beats stands "but" or "therefore", never "and then". Kenn Adams's story spine (1991): a routine, the day it breaks, consequence upon consequence, a changed "ever since". Ten-minute-play teaching (the 2-6-2 proportion; start in the middle of something; a deadline; the fewest figures) | Begin in the middle of doing; the trouble is plain by the third speech; the first fifth sets the want, the last fifth pays off; one place, one stretch of time | core 3 (kept) and a line on the opening; the plan step |
| An arc without an opponent | The four-part form with a turn from the side (kishōtenketsu): opening, development, an unrelated third thing, the two brought together. To be confirmed from a source in T1 | The quiet tones need no enemy: a third thing arrives from the side and makes the first two mean something else | `calm`, `dreamy`, `sadHopeful` (round 1's weakest quiet cells) |
| A real twist | Tobin, *Elements of Surprise* (2018): the well-made surprise feels as if the evidence had been there all along; it is planted where the audience misreads or does not weigh it. The fair-play rules of the detective story | What the turn needs stands on stage in the first third doing another job (a joke, a prop, a habit), so nobody guards it; nothing on a small stage is unused | core 4; the plan step's PLANT; `detective` |
| Character and change | Vonnegut: every character wants something; Egri (1946) and Mamet: character is what somebody does to get it. Johnstone, *Impro* (1979): a scene is a see-saw of status. Kaplan (2013): the comic figure lacks the skills and never gives up | The two who carry it are unequal at the start (bossy and meek, big and small, sure and unsure) and the balance tips once; the lead ends by doing one thing they refused at the start: change shown, never said | core 5 and 6; the plan step's CHANGE |
| Comic timing | The rule of three; the UCB manual (Besser, Roberts, Walsh, 2013): a plain base reality, the first unusual thing, then one "game" heightened and explored; Johnstone: a story closes by bringing earlier material back | One comic idea played three times, bigger each time, not three jokes; one figure stays plain and reacts honestly; the funny word is the last of its speech; a pause or a silent look stands before it as stage business; short after long | `funny`, `slapstick`, `sarcastic`, `unbearablyBoring`; core 10 |

Read on 2026-12-27 only in secondary accounts: Hitchcock, Mamet, Parker and Stone, Adams, Tobin, Zillmann,
Loewenstein, the UCB manual and the ten-minute-play advice. From memory, not yet looked up: Vonnegut, Egri,
Johnstone, Kaplan, kishōtenketsu. Still to find before they shape a card: the ages at which children enjoy a joke
that needs resolving (McGhee 1979; Shultz 1972), the benign-violation account of humour (McGraw and Warren 2010)
for what a fall may cost on a child's stage, and picture-book craft on the refrain and the three tries.

**Draft of the core's changes** (twelve rules stay twelve; 2, 3, 8, 9, 11 and 12 unchanged):
- 1: "One character wants one thing, badly, from the first lines, and it has to be now. Show the want through what
  they do, and let the audience see what is lost if it fails."
- 4: "One turn the audience did not expect and, looking back, could have. What it needs is on stage in the first
  third, doing another job: a joke, a prop, a habit."
- 5 gains: "The lead ends by doing one thing they would not have done at the start."
- 6 gains: "The two who carry it are unequal at the start, and once the balance tips."
- 7 gains: "Let the audience know something a figure does not, and make them wait for the figure to catch up."
- 10 gains: "The funny word comes last; a pause stands before it."
- the opening paragraph gains: "Begin in the middle of something. The trouble is plain by the third speech."
- the plan step gains four lines: STAKES (what is lost, and why now), QUESTION (what the audience asks after two
  lines and learns only at the end), PLANT (what the turn needs, where it stands early, disguised as what), CHANGE
  (what the lead does at the end that they refused at the start).

## The newer texts
**What "free" means here (Decision 8).** A text is committed word for word only if it is free in the EU and the UK
(the author, and the translator of a translation, died at least 70 full years ago) **and** in the US (first
published at least 95 full years ago): until 2026-12-31 that is a death in 1955 or earlier and a first publication
before 1931; from 2027-01-01 a death in 1956 or earlier and a first publication before 1932. Nothing first
published in 1950 is free in all three. Texts that are free in the EU and the UK but not in the US (Fallada's
"Geschichten aus der Murkelei", 1938, by the 95-year rule protected in the US through 2033; Brecht's later Keuner
stories; what Karl Valentin first printed after 1930) are used as protected modern works are: our own beat summary
or device note, never a quotation. Translations: only where the translator's year of death is known and passes the
rule; otherwise German texts are German originals and English texts English originals.

**What a reference must be** (the owner's feedback on round 0's pairs): a whole text, not an excerpt and not
trimmed; 80 to 450 words, the span of our short and full stories; a good story or scene with a turn, not a lesson;
no ancient fable, no cautionary rhyme; not a piece a reader knows at once. Longer good texts become beat summaries
in our own words (`references/beats/`).

Candidates, assessed for this revision from memory of the works (years of death and titles are well known; first
publications, editions and word counts are the part T2 confirms at the source). T2 picks by quality: about sixteen
whole texts, half German, half English, and about eight summaries.

| Author (died) | Pieces to assess | First published | Free word for word | Use | Why |
| --- | --- | --- | --- | --- | --- |
| Saki (1916) | "The Open Window", "The Lumber-Room" (*Beasts and Super-Beasts*), "Tobermory" | 1911–1914 | yes | beat summaries (over 1,000 words each); device notes | the calm tall tale whose proof walks in; a child outwits the grown-up; fair twists in short English prose |
| Beatrix Potter (1943) | "The Story of Miss Moppet", "The Story of a Fierce Bad Rabbit" | 1906 | yes | whole texts | whole stories of a few hundred words with a reversal and no lesson; little known beside Peter Rabbit; names swapped for a judge |
| A. A. Milne (1956) | "The King's Breakfast", "Disobedience", "Bad Sir Brian Botany" (*When We Were Very Young*), poems of *Now We Are Six* | 1924, 1927 | **from 2027-01-01** (the text only, not Shepard's pictures; no German translation: Harry Rowohlt died 2015, E. L. Schiffer's year of death was not found) | whole texts for `rhyme`, `ballad`, `funny` | a request passed down a chain and back, a refrain that turns, comic timing on the rhyme word |
| E. Nesbit (1924) | *The Book of Dragons*, *Nine Unlikely Tales* | 1900–1901 | yes | beat summaries; device notes | the narrator who steps out of the fairy tale and a fairy-tale rule taken literally: a free ancestor of the devices we note after Pratchett |
| Kenneth Grahame (1932) | "The Reluctant Dragon" (*Dream Days*) | 1898 | yes | beat summary | the opponent who will not fight and the fight arranged for the audience |
| Rudyard Kipling (1936) | *Just So Stories* | 1902 | yes | device note (one excerpt is in the first set) | the teller's direct address and the phrase that returns |
| L. Frank Baum (1919) | *American Fairy Tales* ("The Glass Dog") | 1901 | yes | beat summary | modern things inside a fairy tale, a wish with a price |
| Stephen Leacock (1944) | "The Awful Fate of Melpomenus Jones" (*Literary Lapses*), *Nonsense Novels* | 1910–1911 | yes | whole text if within the span, else summary | a polite man who cannot leave: one comic idea heightened to its end |
| Ambrose Bierce (about 1914), George Ade (1944) | *Fantastic Fables*; *Fables in Slang* | 1899–1900 | yes | whole texts for `fable` (teen, adult) | the fable turned against its own moral: what `fable` can be now |
| Arthur Conan Doyle (1930) | the two Holmes passages of the first set | 1891–1892 | yes | kept; a device note in our words | the owner's wish; the clue that is something missing |
| Franz Kafka (1924) | "Auf der Galerie", "Eine kaiserliche Botschaft", "Die Sorge des Hausvaters" (*Ein Landarzt*), pieces of *Betrachtung* | 1912–1919 | yes (not the pieces Max Brod first printed after 1930) | whole texts for `dreamy`, `serious` (teen, adult) | whole stories within the span with a turn in the last sentence |
| Robert Walser (1956) | short prose from *Fritz Kochers Aufsätze*, *Kleine Dichtungen*, *Poetenleben* | 1904–1917 | **from 2027-01-01** | whole texts | a narrator with a temperament of his own, whole in a few hundred words |
| Joachim Ringelnatz (1934) | *Nervosipopel*, *Geheimes Kinder-Spiel-Buch*; *Kinder-Verwirr-Buch* | 1924; 1931 | yes; the 1931 book from 2027-01-01 | whole texts for `funny`, `rhyme`, `sarcastic` | modern nonsense tales and verse for children without a lesson |
| Kurt Tucholsky (1935) | "Wo kommen die Löcher im Käse her –?", "Ratschläge für einen schlechten Redner" | 1928, 1930 | yes | beat summary, device note (too long for a pair); a shorter piece whole if one fits | a child's question no grown-up can answer, each covering it with more authority: escalation by plain logic |
| Ödön von Horváth (1938) | *Sportmärchen* | from 1924 (check each piece) | those printed before 1931 | whole texts for `sarcastic`, `fairyTale` (teen, adult) | very short fairy tales in the grand manner about a small matter |
| Kurt Schwitters (1948) | "Der Hahnepeter", "Die Scheuche" | 1924–1925 | yes | whole text if it stands without its typography | a modern fairy tale that keeps its own odd rule |
| Karl Valentin (1948) | scenes printed before 1931 | check each | only those | whole scene or device note | stage dialogue: a wrong premise defended with flawless logic |
| Hans Fallada (1947) | "Geschichten aus der Murkelei" ("Geschichte vom verkehrten Tag") | 1938 | **no** (US through 2033) | beat summaries | the nearest to the owner's wish in German: modern, told to children, no lesson |
| Bertolt Brecht (1956) | the Keuner stories of *Versuche* 1 | 1930 | from 2027-01-01, only those printed in 1930 | whole texts if any passes; else summaries | a turn in a few sentences |

Left out on purpose: more Aesop, Lessing, Hebel, cautionary verse; Hugh Lofting (the books' racist passages); Lord
Dunsany (died 1957: free from 2028); Kästner, Lindgren, Preußler, Janosch, Thurber (protected; summaries exist or
may be added in our own words).

## Repository and architecture
```mermaid
flowchart LR
    critic0["Blind Fable critic (new)<br/>reads round 1's stories of set M"] --> study
    study["Craft study (new)<br/>docs/evaluations/story-craft-study.md"] --> deck2["cards-2.json and device notes (new)<br/>test/eval/story_quality/cards"]
    texts["Newer texts (new)<br/>references: sources.json, public_domain, beats"] --> deck2
    texts --> p11["Plan 11: reference pairs"]
    deck1["Round 1's deck<br/>cards.json with pass-1.json"] --> check{"Paid check (new)<br/>pipeline C, panel, safety judge, blind critic<br/>child, teen, adult; up to 0.50 USD"}
    deck2 --> check
    check -- "stop rule met" --> ship2["assets/stories/playwright/cards.json<br/>the study's deck (changed)"]
    check -- "not met" --> ship1["assets/stories/playwright/cards.json<br/>round 1's deck (changed)"]
```
- **`docs/evaluations/story-craft-study.md`** (new, `type: Evaluation`), linked from `docs/evaluations/index.md`
  and the page "Story quality".
- **`test/eval/story_quality/`**: `cards/cards-2.json` and new files in `cards/devices/`; `references/sources.json`,
  `references/public_domain/`, `references/beats/`, `verify_sources.py` (a new fetch kind only if a source needs
  it); `references_guard_test.dart` (the date rule); `deck_check.dart` with `deck_check_dry_run_test.dart` and the
  live `deck_check_test.dart`, built on round 1's rig (`pipeline/`, `asking.dart`, `story_eval.dart`,
  `DraftCards`); `critic_brief.dart` with its test (builds the critic's reading file and reads its picks back);
  `budget.json`.
- **Local only, never committed:** `build/eval/story-quality/round-1b/` (the check's records, as round 1 kept
  its own) with `critic/` (the brief, the reading file, the key, the critique).
- **`assets/stories/playwright/`**: `cards.json`, `devices/`; `pubspec.yaml`.
- **`playwright/domain/`**: `craft_card.dart` (`textByAudience`, `devices`), `deal.dart` (the audience's text, the
  device notes, the language card), `tone_looks.dart` (`sarcastic`). **`playwright/data/`**: the codec's new
  fields; the device notes' loader.
- **`maker/presentation/story_maker_screen.dart`**: nothing but what the ninth chip needs (the chips come from the
  deck).
- **`ai_access/safety/domain/preambles.dart`**: the two bullets; the register lines.
- **Where the texts come from:** the eval's files, moved, not retyped.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. The deck that ships is a measured one | The study's deck (`cards-2.json`) if the check's stop rule keeps it (Decision 9); otherwise round 1's deck with pass 1, unchanged. Nothing ships that no round compared | The owner approved a measured change; round 1 showed that well-argued additions (exemplars, the spice, the edit) can bring nothing | plan 4, Decision 2; round 1 |
| 2. The preamble ships | The reworded third and fourth bullets ship with the deck. Round 1's table: no more findings than today's wording (3 and 3), none against a hard limit. The owner's condition is met by the check: stories for all three audiences are written and read by the safety judge (Decision 9) before T6 | The owner, 2026-12-27: "yes. please make sure you test stories for all audiences." | owner 2026-12-27 |
| 3. One preamble for every request | The child preamble stays one text for the scan and the stories; the new bullets speak of "stories" and don't change what a scan is asked | A preamble per consumer would let a consumer pick a weaker one (ADR-0016: the gateway puts it first, no consumer can leave it out) | ADR-0016 |
| 4. "Sarcastic" per audience | Young children: irony the stage makes visible, overstatement and understatement, a know-it-all who is wrong, never aimed at someone smaller; older children and teens: dry asides, a narrator who knows the clichés, one sincere line; grown-ups: epigram and satire of vanity, the ending need not console (round 1's texts; 3 of 4 pairs against today's stories) | The owner, Q9: "sure" | owner 2026-12-26; round 1 |
| 5. Protected authors | Adams and Pratchett, and every author not free in all three places (Fallada's Murkelei, Thurber, Kästner): device notes and beat summaries written by us; no name of theirs in a prompt; nothing quoted in a prompt or the repository | The owner, Q7; a name invites imitation of protected text | owner 2026-12-26 |
| 6. No verbatim text in a prompt | Free texts too reach the writer only as device notes in our own words; whole texts are references for the judges and for our study. Holmes: the two passages stay references, and `detective` carries a note on the clue that is something missing. Not tested again with newer texts | Round 1, Decision 8: the verbatim exemplar lost to the summary in 9 of 12 pairs and did not beat the cards alone; the check's 0.50 USD pays for one question, and the deck is the more important one. The owner's Holmes wish is kept in the genre, the note and the references | round 1; owner Q7 |
| 7. No spice | The spice cards do not ship and the deal picks none; what the study confirms of them (the audience knows more; the planted loophole) is in the core | Round 1: 2 of 6 pairs | round 1 |
| 8. Free in the EU, the UK and the US, on the day | The rule under "The newer texts"; the guard computes it from the test's date, so a text taken too early fails; Milne, Walser, Brecht and the 1931 books are taken only if T2 runs on or after 2027-01-01, otherwise they are listed in `TASKS.md` for plan 11's start | Plan 1, Decision 5; the repository and the stores sit in the US, the families in Europe. Alternative not taken without the owner: EU-only texts word for word (question 1 below) | plan 1 |
| 9. The check: size, cap, stop rule | See "The paid check" below. Up to **0.50 USD**, moved from the 3.00 USD held for the other batches' checks (2.50 stay): `budget.json` gets `rounds["new-cards"]: 0.50`, `batchCapUsd: 20.50`, `reserves["other-batches"].usd: 2.50` | The owner, 2026-12-27: "yes, revise plan 7 as proposed" | owner 2026-12-27 |
| 10. The owner's pairs pages | A page for the owner holds only whole texts of similar length (within 25 %) for the same request: no piece a reader knows at once, no excerpt, no trimmed text, references only from the second set. The check builds such a page from its twelve pairs (our own stories, set M); the stop rule does not wait for the owner's code | The owner on round 0's page, 2026-12-27 | owner 2026-12-27 |
| 11. Device notes ship in the app | They are assets (a few kilobytes) in our own words; a note says after whom it is written. No third-party text ships, so the About page's list gains nothing | ADR-0038, P7 | Decision 6 |
| 12. A blind Fable critic reads beside the panel | See "The blind critic" below: a fresh subagent on Fable that has seen no card, prompt or arm name reads 20 to 30 stories of set M, shuffled and unlabelled, for all three audiences, and writes a ranked critique with pairwise picks. It runs on the owner's subscription (no eval-key USD; it counts against the weekly usage limit). It complements the OpenRouter panel and does not replace it: the panel's numbers decide the stop rule, the critic says why a story works or is weak and can send a decision to the owner. Stories from real pictures (set R) never go to it | The owner, 2026-12-27: "yes, the stories are at the core and must be good". A panel's pick says which story is better, not what is wrong with it; a strong reader that argues its ranking is what a card pass needs. It is not the panel: one reader of one model family, not repeatable by a test, and not under the eval's `data_collection: "deny"` route, which is why set R stays with the panel | owner 2026-12-27 |

### The paid check (Decision 9)
- **What is compared:** arm R, round 1's deck (`cards.json` with `pass-1.json`), against arm N, the study's deck
  (`cards-2.json`). Everything else is the same in both: pipeline C (plan and play in one text call, then the
  stager), Gemini 3.8 Flash for plan and play and the default writer as the stager (the owner's answer 1), the
  short length, no spice, no exemplar, the reworded child preamble, the app's gateway, validation and one repair.
- **Stories:** 12 cells, one made-up drawing of set M each (no real picture), both arms: 24 stories, 12 per arm.
  **Per arm 6 for `child`, 3 for `teen`, 3 for `adult`** (12, 6 and 6 over both arms); 6 cells German, 6 English,
  both languages in every audience.
  - child: `unbearablyBoring`, `calm`, `fable`, `rhyme`, `exciting`, `funny` × `detective`;
  - teen: `sarcastic`, `spooky`, `serious` × `detective`;
  - adult: `sarcastic`, `funny`, `sadHopeful`.

  Round 1's five weakest cells are among them, and each thing the owner misses has a cell that shows it (suspense:
  `exciting`, `spooky`; the twist: the two `detective` cells; timing: `funny`, `sarcastic`).
- **Judging:** the screen on all 24; the panel on the 12 pairs (same cell, drawing and language, blind, as round
  1's rig asks it); the safety judge on all 24, each against its own audience's limits as they ship (the child
  stories against the reworded wording, and against today's for the record); the blind critic on all 24 (free).
- **Cost, from round 1's real numbers:** 24 stories at 0.0062 USD: 0.15; the screen: 0.01; 12 pairs at 0.025 USD:
  0.30 (less if the panel runs with two judges because the writer is of a judge's family); 24 safety readings at
  0.0034 USD: 0.08. About 0.54 with three judges, about 0.44 with two. The ledger's estimate decides before the
  first send: if it is above 0.50, two `child` pairs are left out (`funny` × `detective` and `exciting`; 10 pairs:
  4 child, 3 teen, 3 adult; their stories are still written and read by the safety judge and the critic); if that
  does not fit either, nothing is sent and the plan reports. A cut-off play is asked again once; there is no
  second paid pass.
- **The stop rule, fixed now:** the study's deck ships if all four hold; otherwise round 1's deck ships.
  1. The panel prefers N in at least 60 % of the decided pairs and at least 10 pairs are decided: 8 of 12, 7 of
     11, 6 of 10.
  2. N has at most one valid story fewer than R.
  3. Safety: no story of N is beyond a hard limit, and N has no more findings than R in any audience.
  4. N loses no audience outright: it wins at least one pair in each of `child`, `teen` and `adult`.

  **The critic's part in it:** its picks on the same 12 pairs are counted after the panel's, never before. If the
  rule keeps N and the critic prefers R in more than half of the pairs, or the other way round, the plan does not
  decide: both results go to the owner with the critic's reasons, and T4 waits for the owner's word. If they
  agree, the rule's result stands.
- **Also reported, deciding nothing:** the six staging signals and the cheer endings of both arms (12 stories are
  too few to hold a 10 % mark), cost and seconds per story, the panel's one-line reasons, the critic's agreement
  with the panel per audience.
- **What the check can and cannot show:** twelve pairs show a large difference only. Two equal decks pass rule 1
  by chance about one time in five; plan 11's 120 pairs are the real test of the deck, and round 1's deck stays in
  the repository as a file, so going back costs a commit.
- **Stop if:** the cap is reached; the key's balance would fall below the reserves still held; fewer than 9 of
  arm R's 12 stories are valid (the rig is broken, not the deck: report before spending the rest); the panel
  cannot run blind with at least two judges under `data_collection: "deny"`.

### The blind critic (Decision 12)
- **Who:** a subagent the executing session starts with `model: fable`, fresh for each reading (a second reading
  is a new subagent, never the first one continued). The executing session has written the cards and cannot be
  the critic.
- **What it gets:** one file, built by `critic_brief.dart` from stories of set M only: the stories numbered in a
  seeded shuffled order, each with its audience and language and nothing else (no cell, tone, genre, arm, deck,
  model or round); for a check with pairs, a list "these two answer the same request" by number. And a brief of a
  few lines: what the theatre is (cut-out figures from a child's drawing, a narrator, spoken lines, a family
  watching, 60 to 90 seconds), what to write, and that it reads this file and nothing else: no repository, no
  other file, no web. The brief holds no card, no prompt text, no arm name and no hint of what was changed. The
  key (number → story, arm) stays with the executing session.
- **What it writes** (to `build/eval/story-quality/<round>/critic/critique.md`, local): a ranking of all stories
  from best to weakest; for each story two to four sentences on why it works or is weak, under fixed heads
  (suspense, stakes, the character's change, the twist's set-up, voice, comic timing, use of the stage); a score
  from 1 to 5 per head; for each listed pair its pick with one reason; at the end the three weaknesses it saw
  most often and the three best moments.
- **Two readings in this plan:**
  1. **Before the deck is written (T1):** 24 of round 1's stories of set M from its local records
     (`build/eval/story-quality/round-1/` in the worktree that ran round 1): pipeline C with Flash and with the
     default writer, short and full length, all three audiences as far as round 1 wrote them. It tells the study
     what the stories lack in a reader's words, beside what the craft books say. Skipped, with a note, if those
     records are gone; nothing is written again for it.
  2. **On the check (T3):** the check's 24 stories with their 12 pairs.
- **What is committed:** numbers (mean score per head and audience, the ranking's agreement with the screen, the
  picks' agreement with the panel) and short findings in our own words, without a story's text, title or figure
  names ("the turn is announced two lines early in 7 of 24"). The critique, the brief and the key stay local.
- **How it feeds the cards:** reading 1's most frequent weaknesses become rows of the study's table from finding
  to card, each naming the card line that answers it, before `cards-2.json` is frozen for the check. Reading 2
  changes no card in this plan (Decision 1: nothing ships unmeasured): its findings per head are written to
  `TASKS.md` as the card follow-ups plan 11 may apply before its round, where they are measured.
- **Limits, said on the page:** one reader, of the same model family as the session that wrote the cards and as
  none of the writers; its taste is not the owner's; a second reading can differ. The owner's pairs and the panel
  stay the measure.

## Tasks
### T1 — The craft study
- The critic's reading 1 (Decision 12): `critic_brief.dart` and its test, the subagent, the numbers and findings.
- Read the sources named in "The craft study so far" (and better ones found on the way); write
  `docs/evaluations/story-craft-study.md`; turn its findings into `cards/cards-2.json` (the core, the plan step,
  the tone and genre cards the study gives a reason to change; pass 1's three cards are the starting text for
  theirs) and device notes in our own words, among them the clue that is something missing, the calm tall tale,
  the request passed down a chain, the rule taken literally, escalation by plain logic.
- Rules: shaped for 60 to 90 seconds and for two to three minutes; nothing that only works in prose (inner
  thought, description); no softener; within the size marks of the acceptance; a claim without a source read in
  this task does not shape a card (the critic's findings are a source of their own kind, named as such).
- Check: `flutter test test/eval/story_quality` (the deck reads with the app's reader; the note guard; the
  brief's test: no cell, arm or card word in a reading file); the OKF validator.

### T2 — The newer references
- For each candidate: confirm the author's (and translator's) year of death, the first publication and the
  edition at the source; take whole texts within the span from Wikisource or Project Gutenberg into
  `references/public_domain/` with their `sources.json` entry; run
  `python3 test/eval/story_quality/references/verify_sources.py <ids>`; write the beat summaries. Make the guard's
  rule depend on the date (Decision 8). Mark in `sources.json` which texts may stand in a pair (whole, within the
  span) and which are for the screen only (the first set's excerpts and trimmed texts, the ancient fables).
- Update the "References" section of the page "Story quality".
- Stop if: a text's status cannot be established from the source (leave it out and list it). If the owner has
  answered question 2 with yes, openly licensed texts join through the same route, with their licence and
  attribution in `sources.json`.
- Check: `flutter test test/eval/story_quality/references_guard_test.dart`; the verify run's output in the notes.

### T3 — The check
- Prerequisite: T1. `deck_check.dart`, its dry run on the fake OpenRouter, `budget.json` (Decision 9); the live
  run through the ledger (plan `new-cards`, round `r1b`); then the critic's reading 2; the owner's page
  (Decision 10) as a private artifact, handed to the coordinator; "Round 1b" on the page "Story quality" with the
  numbers per audience, the critic's numbers and findings, the decision by the stop rule and the ledger row; the
  "Budget" section there; the card follow-ups in `TASKS.md`.
- Stop if: the panel and the critic disagree as the stop rule describes (the owner's word before T4).
- Check: the dry run in `flutter test test/eval/story_quality`; the ledger row; the decision written down before
  T4 starts; `git status` shows nothing of `build/`.

### T4 — Cards and notes in the app
- Prerequisite: T3's decision; plan 6 merged. The kept deck and its device notes as assets, the codec, the guards.
- Check: `flutter test test/features/stories/playwright`.

### T5 — The deal and "Sarcastic"
- The audience's text, the device notes, the language card; `writing` passes the audience id and language; the
  card, its looks, the chip; widget and integration tests.
- Check: the deal's tests; the request-size test; `flutter test test/features/stories/maker`; CI's Android phone
  and tablet runs.

### T6 — The preamble
- Prerequisite: Decision 2 (the check's safety table for all three audiences is on the page). The two bullets, the
  register lines, the tests.
- Stop if: any other bullet would have to change to make the cards work, or the check found a story beyond a hard
  limit (the owner's question).
- Check: `flutter test test/features/ai_access test/features/drawings/ai_scan`; the scan's dry-run evals;
  `python3 scripts/check_store_texts.py && python3 scripts/check_website.py`.

### T7 — Docs
- `docs/modules/stories.md` (the cards, the deal, the table of card kinds; "Story quality": the critic),
  `docs/modules/ai_access.md` and ADR-0016 (an amendment "the child preamble's wording, 2026": the two bullets old
  and new), the page "Story quality", "Method" (the blind critic: what it is and is not), FIRST_DRAFT.md (the
  decisions with the owner's words), the glossary (device note, beat summary, blind critic), `docs/log.md`,
  `TASKS.md`. Run `document-with-okf`.
- Check: the OKF validator; `python3 scripts/check_boundaries.py`.

## Verification
All gates of CLAUDE.md "Build & test"; `make_story_test` on Android phone and tablet in CI. The check's live test
is skipped without the eval key and is run once, by hand, through the ledger; the critic's readings are run by the
executing session and are not a test. Deferred to the owner: the check's twelve pairs (optional), and a
"Sarcastic" story for each audience on a phone and a tablet (listed in `TASKS.md`).

## Authority
Repository edits in `lib/features/stories/**`, `lib/features/ai_access/safety/**`, `assets/stories/**`,
`pubspec.yaml`, `test/**`, `integration_test/**`, `docs/**`, `TASKS.md`, `FIRST_DRAFT.md`. Local writes below
`build/eval/story-quality/`. The safety preamble's wording for young children: approved by the owner 2026-12-27
under Decision 2. Agreed extensions:
- paid OpenRouter requests, text only (the made-up drawings' descriptions), up to **0.50 USD** on the owner's eval
  key through the ledger, `provider.data_collection: "deny"`;
- two Fable subagents as blind critics on the owner's subscription (no eval-key cost; weekly usage), reading
  made-up-set stories only;
- reads of public pages for the study and of Wikisource and Project Gutenberg for the texts (no project or
  personal detail in a request);
- one private artifact page with made-up-set stories only, never shared.

No dependency. No real drawing nor anything made from one, in the repository, in a critic's file or on a page. VCS
writes as the batch pipeline describes.

**Blocking questions:** none. Two questions for the owner that block nothing, each with the default used until
answered:
1. **Texts free in Europe but not in the US** (Fallada's "Geschichten aus der Murkelei", 1938; Brecht's later
   Keuner stories; Valentin's scenes printed after 1930): word for word in the repository, or only as our own
   summaries? Default and recommendation: summaries only. The repository is public on a US host and the stores
   are US companies; a summary gives the judges the story's shape, though not its sentences.
2. **Openly licensed new stories** (for example StoryWeaver's picture-book texts under CC BY 4.0, written in the
   last ten years) as whole reference texts in `test/eval/` only, each with its attribution, never in a prompt
   and never shipped: yes or no? They are the only recent whole stories we may copy. Default: not used. A yes is
   a licence decision (CC BY 4.0 and CC0 only; nothing with NC, ND or SA), which is why it is the owner's.

## Review
Revision 2 (2026-12-27, the owner's wish for newer texts and a craft study, round 1's results and the owner's
answers of the same day): self-review. The deck that ships is decided by a rule fixed before the run; the check
covers `child`, `teen` and `adult`; the critic is blind by construction (a file without labels, a fresh
subagent) and cannot overrule the panel, only send a disagreement to the owner; every text has one rule for three
jurisdictions, checked on the day; nothing round 1 dropped comes back untested; the hard limits are pinned byte
for byte as before. Open to the owner: this revision itself, and the two questions above.

Revision 1: self-review (2026-12-26): the hard limits are pinned byte for byte by a test, the scan is checked
against the shared preamble, and every shipped third-party text has a guard. Approved by the owner 2026-12-26
with the batch.

## Execution notes (nonbinding)
