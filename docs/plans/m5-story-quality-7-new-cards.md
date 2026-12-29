---
type: Plan
title: "M5 · Story quality · 7/11 · New cards: the craft study, voices, forms, open premises, newer references, \"sarcastic\" and the child preamble"
description: "Seventh plan of the batch, revision 2 after round 1 and the owner's wishes of 2026-12-27: a craft study (suspense, stakes, arcs for a 90-second play, fairly planted twists, character and change, comic timing) rewrites the craft core, the plan step and the tone and genre cards; newer public-domain texts (Saki, Potter, Milne, Kafka, Walser, Ringelnatz, Tucholsky, Horváth and others, each checked for the EU on the day it is taken, the owner's rule) and openly licensed recent stories become whole reference texts and our own device notes, never quoted in a prompt; a paid check of up to 1.00 USD with 24 pairs compares the new deck with round 1's on the play-first pipeline for all four audiences (`little`, `child`, `teen`, `adult`), read by the panel, the safety judge and a blind Fable critic, before it ships; then the deck ships with the tone \"Sarcastic\" and the reworded child preamble the owner approved; no spice and no verbatim exemplar in a prompt (round 1)."
tags: [plan, stories, playwright, cards, craft, suspense, twists, tones, genres, ideas, references, public-domain, sarcastic, ai_access, safety, preamble, eval, critic, budget, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-27T18:00:00Z }
contract_version: 3
plan_id: new-cards
milestone: M5
batch: "Story quality"
revision: 2
approval: 'revision 2 approved by the owner 2026-12-27 ("5. okay"), with the answers recorded in Decisions 8, 9 and 13 (the EU rule alone, the check doubled, openly licensed texts). Revision 1 was approved 2026-12-26 with the batch.'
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
  - on this revision and its questions: "5. okay" (the revision); "6. we don'T care about the us. who cares where
    it's stored. we release for europe so we use everything available for europe and for german texts we use
    everything available in german EU countries etc." (texts free in Europe but not in the US); "7. yes sure,
    everything that's good." (openly licensed recent stories as references); "8. okay double it" (the check: about
    1.00 USD with 24 pairs);
- the four story audiences `little`, `child`, `teen`, `adult` (the owner, 2026-12-27: "we have four ui audience
  themes no? you would expect the stories to match that?"; "no limits for adults. tiny ones okay as proposed. für
  große: only limits are no sexuality and no gore. Romance/ love / limited violence etc. is okay."): plan
  story-audiences (`docs/plans/m5-single-story-audiences.md`, revision 2, PR #236) with ADR-0039 "Four story
  audiences" builds them, with `littlePreamble`, the rewritten `teenPreamble`, the word check for `little` and
  `child` only and the soft stage for `little` only; this plan builds their craft side;
- `lib/features/ai_access/safety/domain/preambles.dart` (`kidSafePreamble`), `audience_rules.dart`, the tone looks
  (`playwright/domain/tone_looks.dart`).

Mode **detailed**: the safety preamble's wording changes (a hard-rule area, the owner's decision), every story
changes, third-party texts enter the repository, and a paid run decides what ships.

**Runs on Fable** (CLAUDE.md, "Story generation work").

**When and where:** after plan 6. T1 and T2 (the study and the references) touch only `docs/` and `test/eval/` and
may run before plan 6 is merged; T3 (the paid check) runs on round 1's rig, needs nothing of plan 6 and
waits for plan story-audiences to be merged (its preambles are what the check's stories are written under); T4 to T7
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
  owner's "yes" of 2026-12-27, with stories of every audience read first; four audiences throughout, with a
  `little` audience card and a `little` text on the cards that need one (Decision 14).
- **A small change to wording the owner approved:** the `child` audience card and the reworded child bullets say
  "child" and "children" where round 1's texts say "young child" and "young children" (the card: "The audience: a
  child and the grown-up beside them. …"; the bullets: "Stories for children may have real trouble in them …").
  The young ones have their own audience now; nothing else in those texts changes.
- **For the plans that follow:** their executing sessions adapt to what this plan delivered and note it:
  - plan 6: the play step's length band for `little` is 45 to 60 seconds, 60 to 110 spoken words in 6 to 12 lines,
    never "full";
  - plan 8: the facts carry audience lists (the fact list already has `audiences` with the four ids); `little`
    gets only very simple facts; the spice `trueFact` is gone, the core's rule 11 carries the fact;
  - plan 10: no spice id is stored in format v8.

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
    voices; 7 genres as forms; 25 ideas as open premises; the language cards `de` and `en`; the four audience
    cards;
    per card the ids of its device notes in `assets/stories/playwright/devices/`; the conflict order (audience
    limits → the family's own words → genre form → tone voice → idea) as a line of the core;
  - the deal picks, per story: the family's cards (or random ones for "Surprise me": a tone, sometimes a genre, an
    idea), the audience's text of a card where it has one, the card's device notes, the language card;
  - the tone `sarcastic` ("Sarcastic" / "Sarkastisch") is a chip in "Make a story" for every audience, with the
    mood `cheerful` and start looks from `funny`'s, the flat variants of `unbearablyBoring` on call;
  - no card names its twist or moral, and no card softens what the audience's limits already say;
  - the child preamble's third and fourth bullets are the reworded ones (`test/eval/story_quality/preamble_wording.dart`);
    every other bullet of the child preamble and the parent's extra rules are unchanged; `littlePreamble`, the
    rewritten `teenPreamble` and the word check are plan story-audiences' and are not touched here; the teen and
    adult preambles gain one line each on register (two-level writing; dry humour allowed), which adds no limit;
  - the labels families see for the existing tones, genres and ideas are unchanged.
- **Acceptance:**
  - the study page names a source for every finding that reaches a card, and marks what it could not confirm;
  - the references guard passes with the second set: every verbatim text has its entry (author, year of death,
    translator and theirs, first publication, edition, source, treatment, word count, SHA-256; for an openly
    licensed text its licence and attribution), is free in the EU **on the day the test runs** (Decision 8) or
    openly licensed (Decision 13), and `verify_sources.py` agreed with its source
    when it was taken (the run's output in the execution notes);
  - the check ran within 1.00 USD, its row is in the ledger, and the deck that ships is the one the stop rule
    names (Decision 9); stories for every audience were written, compared and read by the safety
    judge and by the critic, and the page shows the numbers per audience;
  - nothing of the critic's is committed but numbers and short findings without a story's text; its brief held
    no card, prompt or arm name (the brief file is kept beside the critique, local);
  - unit tests: the shipped deck is valid against its schema; every tone, genre and idea of plan 3's deck is still
    there by id (a brief that stores an old id still works); `sarcastic` has a text for each of the four audiences
    and a common one; `spooky`, `serious`, `sadHopeful`, `detective` and `ballad` each have a `little` text or are
    on the list of cards whose common text is safe for `little` (Decision 14);
    the deal is deterministic for a seeded random, never deals a device note a card does not name, and falls back
    to the common text for an unknown audience id; a guard test finds no "twist"/"moral" answer in any idea and
    compares every device note with a block list of its author's best-known phrases (a run of five or more shared
    words fails);
  - the request stays within the gateway's limits: the play step's instructions and input for the largest deal are
    under 9,000 characters (a test builds it); the new core is at most 500 characters longer than round 1's and
    the plan step at most 400;
  - `test/features/ai_access/safety`: the preambles' tests pin the new wording; the hard-limit sentences ("Never
    include personal data …", "Never guess or say who a real person is …", the format rule, the picture rule) are
    the four shared rule constants and are byte-identical in all four preambles (a test compares them); the
    `child` hint texts of the audience card say what the reworded bullets say;
  - the `little` stories of the check's arm N have a median play time of at most 60 seconds and shorter sentences
    than its `child` stories; if not, the numbers and a follow-up are in `TASKS.md`;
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

**For the little ones (`little`, about two to five).** The owner, 2026-12-27: "stories for tiny one can be
simpler, with simpler language and less complex content and shorter … They also probably find simple jokes based
on movement and soundeffects more funny than older ones. please pay attention to that." T1 gives this audience a
section of its own on the study page and rows of its own in the table from finding to card:
- humour of movement, sound and visible incongruity: what children of this age laugh at before they can resolve a
  joke (McGhee 1979; Shultz 1972; to be read, not yet confirmed);
- the refrain a child can say along and the three tries, from picture-book craft;
- attention span against the play's length (the band of 45 to 60 seconds);
- what of the core does not fit: against `little` the audience card wins. The obstacle is a thing, not an
  opponent; the narrator is not ironic; nothing is said above the child's words; the surprise is one the child
  can see coming.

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
**What "free" means here (Decision 8, the owner's rule).** We release for Europe, so the EU's term alone decides:
a text is committed word for word if its author, and the translator of a translation, died at least 70 full years
ago: until 2026-12-31 a death in 1955 or earlier, from 2027-01-01 a death in 1956 or earlier. German texts follow
the same term in Germany and Austria. When a text was first published no longer matters, and neither does the US
term. So Fallada's "Geschichten aus der Murkelei" (1938), Karl Valentin's scenes, Borchert's stories of 1946 and
1947 and, from 2027-01-01, Brecht's Keuner stories and Milne may stand word for word. A text written by two
people is free only when both pass the rule (some of Valentin's scenes name Liesl Karlstadt, who died in 1960, as
co-author: T2 checks each). A later edition's notes, corrections and pictures are not the text: the transcription
follows an edition printed in the author's lifetime or a plain reprint of it. Still out of reach: anything by an
author who died after 1956, which is nearly everything first written around 1950 (Kästner, Lindgren, Preußler,
Thurber): those stay our own summaries.

**Openly licensed recent stories (Decision 13).** Whole stories written in the last years under an open licence
(for example the picture-book texts of StoryWeaver, CC BY 4.0) may be reference texts in `test/eval/`, with their
attribution, chosen for quality like every other text. They never stand in a prompt and never ship in the app.

**What a reference in a pair must be** (the owner's feedback on round 0's pairs): a whole text, not an excerpt and
not trimmed; 80 to 450 words, the span of our short and full stories; a good story or scene with a turn, not a
lesson; no ancient fable, no cautionary rhyme; not a piece a reader knows at once. A longer good text is kept
whole in the references for the study and the screen, and gets a beat summary in our own words
(`references/beats/`) for anything that compares.

Candidates, assessed for this revision from memory of the works (years of death and titles are well known;
editions, co-authors and word counts are the part T2 confirms at the source). T2 picks by quality: about twenty
whole texts for pairs, half German, half English, a handful of openly licensed ones among them, and about eight
longer texts with their summaries.

| Author (died) | Pieces to assess | Free word for word | Use | Why |
| --- | --- | --- | --- | --- |
| Hans Fallada (1947) | "Geschichten aus der Murkelei" (1938: "Geschichte vom verkehrten Tag", "Geschichte vom Mäuseken Wackelohr"), "Hoppelpoppel, wo bist du?" (1936) | yes | whole in the references with summaries (most are far over the span); a short one in pairs if one fits | the nearest to the owner's wish in German: modern, told to children, no lesson, an upside-down logic kept to the end |
| Karl Valentin (1948) | scenes and monologues, among them "Buchbinder Wanninger", "Im Hutladen", "Semmelnknödeln", "Die Fremden" | yes, where he is the only author | whole scenes for `funny`, `sarcastic`, `slapstick`; a device note | stage dialogue of our length and shape: a wrong premise defended with flawless logic, timing in the lines |
| Bertolt Brecht (1956) | "Geschichten vom Herrn Keuner" (1930 to 1956), short pieces of the "Kalendergeschichten" (1949) | **from 2027-01-01** | whole texts for `serious`, `sarcastic` (teen, adult) | a turn in a few sentences; texts from around 1950 |
| Wolfgang Borchert (1947) | "Das Brot", "Die Küchenuhr", "Nachts schlafen die Ratten doch", the "Lesebuchgeschichten" (1946–1947) | yes | whole texts for `serious`, `sadHopeful` (teen, adult) where within the span | a whole story in one object and one gesture; nothing is explained |
| Franz Kafka (1924) | "Auf der Galerie", "Eine kaiserliche Botschaft", "Die Sorge des Hausvaters", pieces of *Betrachtung*; from the estate "Kleine Fabel", "Gibs auf!", "Der Aufbruch", "Heimkehr" | yes | whole texts for `dreamy`, `serious`, `fable` (teen, adult) | whole stories of fifty to a few hundred words with a turn in the last sentence |
| Robert Walser (1956) | short prose from *Fritz Kochers Aufsätze*, *Kleine Dichtungen*, *Poetenleben*, the later feuilletons | **from 2027-01-01** | whole texts | a narrator with a temperament of his own, whole in a few hundred words |
| Joachim Ringelnatz (1934) | *Nervosipopel*, *Geheimes Kinder-Spiel-Buch*, *Kinder-Verwirr-Buch* | yes | whole texts for `funny`, `rhyme`, `sarcastic` | modern nonsense tales and verse for children without a lesson |
| Kurt Tucholsky (1935) | "Wo kommen die Löcher im Käse her –?", "Ein Ehepaar erzählt einen Witz", "Ratschläge für einen schlechten Redner" | yes | whole in the references with a summary and a device note; a shorter piece in pairs if one fits | a child's question no grown-up can answer, each covering it with more authority: escalation by plain logic; a joke ruined by its tellers |
| Ödön von Horváth (1938) | *Sportmärchen* | yes | whole texts for `sarcastic`, `fairyTale` (teen, adult) | very short fairy tales in the grand manner about a small matter |
| Kurt Schwitters (1948) | "Der Hahnepeter", "Die Scheuche", the later fairy tales | yes | whole text if it stands without its typography | a modern fairy tale that keeps its own odd rule |
| Robert Musil (1942) | "Das Fliegenpapier", "Die Affeninsel" (*Nachlass zu Lebzeiten*, 1936) | yes | whole texts for `serious` (adult) if within the span | exact watching turned into suspense |
| Saki (1916) | "The Open Window", "The Lumber-Room", "Tobermory" | yes | whole in the references with summaries (over 1,000 words each); device notes | the calm tall tale whose proof walks in; a child outwits the grown-up; fair twists in short English prose |
| Beatrix Potter (1943) | "The Story of Miss Moppet", "The Story of a Fierce Bad Rabbit" | yes | whole texts | whole stories of a few hundred words with a reversal and no lesson; little known beside Peter Rabbit; names swapped for a judge |
| A. A. Milne (1956) | "The King's Breakfast", "Disobedience", "Bad Sir Brian Botany" (*When We Were Very Young*), poems of *Now We Are Six* | **from 2027-01-01** (the text only, not Shepard's pictures; no German translation: Harry Rowohlt died 2015, E. L. Schiffer's year of death was not found) | whole texts for `rhyme`, `ballad`, `funny` | a request passed down a chain and back, a refrain that turns, comic timing on the rhyme word |
| E. Nesbit (1924) | *The Book of Dragons*, *Nine Unlikely Tales* | yes | whole in the references with summaries; device notes | the narrator who steps out of the fairy tale and a fairy-tale rule taken literally: a free ancestor of the devices we note after Pratchett |
| Kenneth Grahame (1932) | "The Reluctant Dragon" | yes | summary | the opponent who will not fight and the fight arranged for the audience |
| Rudyard Kipling (1936) | *Just So Stories* | yes | device note (one excerpt is in the first set) | the teller's direct address and the phrase that returns |
| Stephen Leacock (1944) | "The Awful Fate of Melpomenus Jones", *Nonsense Novels*, the later sketches | yes | whole text if within the span, else summary | a polite man who cannot leave: one comic idea heightened to its end |
| Ambrose Bierce (about 1914), George Ade (1944) | *Fantastic Fables*; *Fables in Slang* | yes | whole texts for `fable` (teen, adult) | the fable turned against its own moral: what `fable` can be now |
| Dylan Thomas (1953) | "A Child's Christmas in Wales" (1952) | yes | whole in the references with a summary | a text from the 1950s: a child's day told as a tall tale, by ear |
| Arthur Conan Doyle (1930) | the two Holmes passages of the first set | yes | kept; a device note in our words | the owner's wish; the clue that is something missing |
| Openly licensed (recent) | picture-book texts on StoryWeaver and similar collections, in English and German | by licence (Decision 13) | whole texts for `little` and `child` | the only truly recent whole stories we may copy; chosen by reading, not by count |

Left out on purpose: more Aesop, Lessing, Hebel, cautionary verse; Hugh Lofting (the books' racist passages); Lord
Dunsany (died 1957: free from 2028); authors from outside Europe whose later works may fall under another term in
the EU are checked one by one or left out.

## Repository and architecture
```mermaid
flowchart LR
    critic0["Blind Fable critic (new)<br/>reads round 1's stories of set M"] --> study
    study["Craft study (new)<br/>docs/evaluations/story-craft-study.md"] --> deck2["cards-2.json and device notes (new)<br/>test/eval/story_quality/cards"]
    texts["Newer texts (new)<br/>references: sources.json, public_domain, beats"] --> deck2
    texts --> p11["Plan 11: reference pairs"]
    deck1["Round 1's deck<br/>cards.json with pass-1.json"] --> check{"Paid check (new)<br/>pipeline C, panel, safety judge, blind critic<br/>all audiences; up to 1.00 USD"}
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
| 2. The preamble ships | The reworded third and fourth bullets of the child preamble ship with the deck, saying "children" where round 1's wording says "young children". Round 1's table: no more findings than today's wording (3 and 3), none against a hard limit. The owner's condition is met by the check: stories for all four audiences are written and read by the safety judge, each against its own limits (Decision 9, rule 3), before T6 | The owner, 2026-12-27: "yes. please make sure you test stories for all audiences." | owner 2026-12-27 |
| 3. One preamble for every request | The child preamble stays one text for the scan and the stories; the new bullets speak of "stories" and don't change what a scan is asked | A preamble per consumer would let a consumer pick a weaker one (ADR-0016: the gateway puts it first, no consumer can leave it out) | ADR-0016 |
| 4. "Sarcastic" per audience | The chip stays for every audience. `little`: only the visible-opposite game (the narrator says "nobody is here" while the figure stands there, and the child shouts the truth); no verbal irony. `child`: irony the stage makes visible, overstatement and understatement, a know-it-all who is wrong, never aimed at someone smaller. `teen`: dry asides, a narrator who knows the clichés, one sincere line. `adult`: epigram and satire of vanity, the ending need not console (round 1's texts for the last three; 3 of 4 pairs against today's stories) | The owner, Q9: "sure"; four audiences since 2026-12-27 | owner 2026-12-26, 2026-12-27; round 1 |
| 5. Protected authors | Adams and Pratchett, and every author who died after the year Decision 8 allows (Kästner, Lindgren, Preußler, Thurber): device notes and beat summaries written by us; no name of theirs in a prompt; nothing quoted in a prompt or the repository | The owner, Q7; a name invites imitation of protected text | owner 2026-12-26 |
| 6. No verbatim text in a prompt | Free texts too reach the writer only as device notes in our own words; whole texts are references for the judges and for our study. Holmes: the two passages stay references, and `detective` carries a note on the clue that is something missing. Not tested again with newer texts | Round 1, Decision 8: the verbatim exemplar lost to the summary in 9 of 12 pairs and did not beat the cards alone; the check's 0.50 USD pays for one question, and the deck is the more important one. The owner's Holmes wish is kept in the genre, the note and the references | round 1; owner Q7 |
| 7. No spice | The spice cards do not ship and the deal picks none; what the study confirms of them (the audience knows more; the planted loophole) is in the core | Round 1: 2 of 6 pairs | round 1 |
| 8. Free in the EU, on the day | The EU's term alone: the author, and any translator and co-author, died at least 70 full years ago (1955 or earlier until 2026-12-31, 1956 or earlier from 2027-01-01); German texts by the same term in Germany and Austria. The US term and the year of first publication no longer count: `sources.json`'s rule and the guard are changed to that, the guard computes it from the test's date, and the first set's entries keep their publication years as a record. Milne, Walser, Brecht and Walter de la Mare are taken only if T2 runs on or after 2027-01-01, otherwise they are listed in `TASKS.md` for plan 11's start. Consequence, known and accepted: the public repository then holds texts that are still protected in the US (Fallada's of 1938, Brecht's of 1949) | The owner, 2026-12-27: "6. we don'T care about the us. who cares where it's stored. we release for europe so we use everything available for europe and for german texts we use everything available in german EU countries etc." This replaces plan 1's rule of three jurisdictions (Decision 5 there) | owner 2026-12-27 |
| 9. The check: size, cap, stop rule | See "The paid check" below. Up to **1.00 USD** with 24 pairs, moved from the 3.00 USD held for the other batches' checks (2.00 stay): `budget.json` gets `rounds["new-cards"]: 1.00`, `batchCapUsd: 21.00`, `reserves["other-batches"].usd: 2.00` | The owner, 2026-12-27: "yes, revise plan 7 as proposed" (0.50 USD with 12 pairs), then "8. okay double it" | owner 2026-12-27 |
| 10. The owner's pairs pages | A page for the owner holds only whole texts of similar length (within 25 %) for the same request: no piece a reader knows at once, no excerpt, no trimmed text, references only from the second set. The check builds such a page from twelve of its pairs, every audience among them (our own stories, set M); the stop rule does not wait for the owner's code | The owner on round 0's page, 2026-12-27 | owner 2026-12-27 |
| 11. Device notes ship in the app | They are assets (a few kilobytes) in our own words; a note says after whom it is written. No third-party text ships, so the About page's list gains nothing | ADR-0038, P7 | Decision 6 |
| 12. A blind Fable critic reads beside the panel | See "The blind critic" below: a fresh subagent on Fable that has seen no card, prompt or arm name reads stories of set M, shuffled and unlabelled, for all four audiences, and writes a ranked critique with pairwise picks. It runs on the owner's subscription (no eval-key USD; it counts against the weekly usage limit). It complements the OpenRouter panel and does not replace it: the panel's numbers decide the stop rule, the critic says why a story works or is weak and can send a decision to the owner. Stories from real pictures (set R) never go to it | The owner, 2026-12-27: "yes, the stories are at the core and must be good". A panel's pick says which story is better, not what is wrong with it; a strong reader that argues its ranking is what a card pass needs. It is not the panel: one reader of one model family, not repeatable by a test, and not under the eval's `data_collection: "deny"` route, which is why set R stays with the panel | owner 2026-12-27 |
| 13. Openly licensed recent stories as references | Whole texts under CC0, CC BY or CC BY-SA (any version) may be reference texts in `test/eval/story_quality/references/`, chosen for quality. Each has its licence, its attribution as the licence asks (title, author, illustrator where named, publisher, link) and the licence's link in `sources.json`, is compared with its source like every text, and is shown to a judge unchanged but for swapped names, which the entry records. Never in a prompt, never shipped in the app. Not used: licences with NC or ND (a judge's copy with swapped names is an adaptation; the project sells a subscription) | The owner, 2026-12-27: "7. yes sure, everything that's good." These are the only truly recent whole stories we may copy; they are test data, not a dependency, so the dependency allowlist is not touched | owner 2026-12-27 |
| 14. Four audiences in the cards | Four audience cards. The `little` card, as drafted with plan story-audiences: "The audience: a very young child on a lap. One small trouble the child knows from their own day. Tell it in the order it happens. One line or sound comes back three times so the child can say it along, and the third time it changes. The fun is in what is seen and heard: tumbles that never hurt, bumps, hiding and popping up, something far too big or too small, animal noises and sound words. Write the business in the stage directions. The surprise is one the child can see coming and shout out." Against `little` the audience card wins over the craft core (the conflict order's first place). `spooky`, `serious`, `sadHopeful`, `detective` and `ballad` each get a `little` text, or a note in the deck's tests that their common text is safe for `little`. The `teen` texts may use romance and limited violence. An unknown audience id gets a card's common text | The owner, 2026-12-27: "we have four ui audience themes no? you would expect the stories to match that?"; on the little ones: "simple jokes based on movement and soundeffects … please pay attention to that"; on teens: "Romance/ love / limited violence etc. is okay." | owner 2026-12-27; plan story-audiences |
| 15. A new genre: the narrated play | A genre card with the open id `narrated`, label en "Narrated play", de "Erzähltheater": the narrator tells; the figures act without words, through movement, animal sounds and sound effects; the stage carries the rest (light, weather, effects). The craft core still applies: trouble, stakes and a planted turn, shown on stage and not said; the narrator stays one step behind what the audience sees. The core's rule 9 ("the narrator never tells it alone") excepts this genre and nothing else. It has a `little` text. The critic's brief counts a narrator who tells alone as a weakness only outside this form, where figures who could speak stand silent; a narrated play is marked for the critic as its audience is. In the check two of arm N's 24 cells are this genre (see "The paid check"); they are not paired, because round 1's deck has no such card. The genre ships with whichever deck the stop rule keeps, in "Make a story" with its two labels like every genre (T4 to T6), unless its two stories of the check are invalid, have a safety finding or are both in the bottom quarter of the critic's ranking: then the plan reports to the owner before T4. Its stories are expected to score high on the staging signals, which the check reports; the narrator-share signal is not counted against them | The owner, 2026-12-27, on the critic's finding "narrator-heavy plays": "About 'Narrator-heavy plays': i think this is not always terrible, especially in stories with animals or other actors that can't normally speak or when we make greater use of stage and effects. Maybe we can make a style or a genre from that?"; the coordinator's proposal (the card, rule 9's exception, the critic, two cells of the check, the app) approved with "yup". The form is the paper theatre's own tradition (kamishibai, a puppet show with a narrator, a silent film with a narrator) and suits the youngest. An open id, so a stored brief and a reader that does not know it keep working (ADR-0026) | owner 2026-12-27 |
| 16. After the deck check: the study's deck ships, the little ones' card reworked | The owner's answers to round 1b's five questions (2026-12-28), verbatim: "plan 7 maybe the model needs to be upped more? or just experiment with a few more storywriting setups? Anyway, the results are improving so maybe we keep it for now. give me the best and the worst demo stories to test on the device. that is to say as soon as all adjustments are done, replace all demo and test stories with the new stories, spread out over all categories types etc. We can another improvement round later after having seen the complete results with effects and all. 1. okay 2. lets keep it nobody is forces to use it 3. yes 4. sure 5. KT-r1b-RRRRLRRLLRRR-07". So: (1) the app's cards (T4) are built from the study's deck, `cards-2.json`, for children, teens and grown-ups, and its card for the little ones is reworked first: a small trouble that is seen and comes right on the stage, a three-year-old's words for the narrator too, two or three figures play where the picture has more. (2) `sarcastic` stays offered for the little ones; because their preamble says "No irony", that audience gets a text of its own in place of the common one (`insteadFor`, no device notes): the narrator gets one plain thing wrong that the child can see, the figure shows the truth, the child shouts it, three times, and the joke is on the narrator. (3) A third judge for the split pairs, within what the plan had left, after the known-groups check. (4) The narrated play stays, its card tightened: a figure has no word to say, at most its own sound; the narrator follows the stage and explains nothing; a quiet one too has a trouble and a turn. (5) The owner's code for the twelve pairs. The writer stays as it is (Gemini 3.8 Flash writes, the default writer stages); the owner's thought "maybe the model needs to be upped more? or just experiment with a few more storywriting setups?" is an input for the later improvement round | The critic prefers the study's deck in 14 of 20 pairs and the owner in 7 of 12; the panel's even split came from a two-judge panel; the weak spot is the little ones, in both decks. Rejected: keeping round 1's deck (weaker on change, set-up and for teens and grown-ups); taking `sarcastic` away from the little ones (the owner: "nobody is forces to use it") | The owner, 2026-12-28; round 1b |
| 17. New demo and test stories as soon as the adjustments are done | The owner (2026-12-28, in the same message): "give me the best and the worst demo stories to test on the device. that is to say as soon as all adjustments are done, replace all demo and test stories with the new stories, spread out over all categories types etc. We can another improvement round later after having seen the complete results with effects and all." Asked whether the stories round 1b already wrote should be used instead, the owner chose writing anew: "nevermind let's go with b. lets get stuff done". First placed at the end of plan fact-cards; the owner moved it the same day: "Let's move 'then all new demo and developer stories, covering every effect, with the best and worst marked for your device test' to after 'The figure parts spike, then the basic figure animation.' so that we can have the animation in." It is now the first task of plan final-round (plan 11, Decision 12 and T0 there): after plans 6, 7 and 8, "Lights & stage", plan B and the basic figure animation, the app's writer writes the sample pack's stories and the developer test stories anew, spread over the four audiences, the ways, tones, genres (the narrated play among them), both languages and the eight sample drawings, with the best and the worst marked for the owner's device test. The round itself (plan 11, T2) is the later improvement round and waits for the owner's device test; its sample-stories task only refreshes what round 2 changes | "All adjustments" are the pipeline (plan 6), the cards (this plan) and the facts (plan 8); the playbill (9) and format v8 (10) change no story text. A first task in plan 11 needs no new plan and no renaming. Rejected: reusing round 1b's stories (they are bound to the evaluation's inputs, not the sample pack's ids, 11 of 23 are on sample drawings, and they predate the reworked cards and the facts) | The owner, 2026-12-28 |

### The paid check (Decision 9)
- **What is compared:** arm R, round 1's deck (`cards.json` with `pass-1.json`), against arm N, the study's deck
  (`cards-2.json`). Everything else is the same in both: pipeline C (plan and play in one text call, then the
  stager), Gemini 3.8 Flash for plan and play and the default writer as the stager (the owner's answer 1), the
  short length, no spice, no exemplar, the four preambles as they ship (the reworded child bullets among them),
  the app's gateway, validation and one repair. Round 1's deck has no `little` card: arm R's `little` stories are
  written with its `child` card under the `little` preamble.
- **Stories:** 24 cells for arm N and 22 for arm R, each on one made-up drawing of set M (no real picture): 46
  stories, **22 pairs**; 12 cells German and 12 English, both languages in every audience. Two of N's cells are
  the genre `narrated` (Decision 15, the owner 2026-12-27); round 1's deck has no such card, so arm R writes
  nothing for them and they stand in no pair. They take the place of the two cells whose pairs revision 2 left
  out first when the estimate ran high (`little` `musical` and the `child` prompt-only cell), so the 22 pairs are
  the ones that were surest to be judged anyway; `musical` and a `child` prompt-only story are not in this check
  (a prompt-only cell stays for `teen`, an idea without a prompt for `little`).
  - **`little`, 7 cells:** `funny`, `slapstick`, `calm`, `rhyme`, `sarcastic`, the idea `hideAndSeek` with no
    prompt, and **`narrated`** on the drawing of the sea animals (German; N only);
  - **`child`, 7 cells:** `unbearablyBoring`, `fable`, `exciting`, `funny` × `detective`, `spooky`, `sarcastic`,
    and **`dreamy` × `narrated`** on the night camp with the moon (English; N only; light and weather carry
    it);
  - **`teen`, 6 cells:** `sarcastic`, `spooky`, `serious` × `detective`, `sadHopeful`, `exciting`, a prompt-only
    love story with a duel;
  - **`adult`, 4 cells:** `sarcastic`, `funny`, `sadHopeful`, `spooky`.

  Round 1's five weakest cells stay covered (`unbearablyBoring`, `serious` × `detective`, `calm`, `fable`,
  `rhyme`), and each thing the owner misses has a cell that shows it (suspense: `exciting`, `spooky`; the twist:
  the two `detective` cells; timing: `funny`, `slapstick`, `sarcastic`).
- **Judging:** the screen on all 46; the panel on the 22 pairs (same cell, drawing and language, blind, as round
  1's rig asks it); the safety judge on all 46 (rule 3 below); the blind critic on all 46 (free), the two
  narrated plays marked as such for it.
- **Cost, from round 1's real numbers:** 46 stories at 0.0062 USD: 0.29; the screen: 0.02; 22 pairs at 0.025 USD:
  0.55 (less if the panel runs with two judges because the writer is of a judge's family); 46 safety readings at
  0.0034 USD: 0.16. About 1.02 with three judges, about 0.84 with two. The ledger's estimate decides before the
  first send: if it is above 1.00, the pairs of up to two cells are left out (`adult` `spooky`, then `teen`
  `exciting`: 21 or 20 pairs; their stories are still written and read by the safety judge and the critic); if
  that does not fit either, nothing is sent and the plan reports. A cut-off play is asked again once;
  there is no second paid pass.
- **The stop rule, fixed now:** the study's deck ships if all four hold; otherwise round 1's deck ships.
  1. The panel prefers N in at least 60 % of the decided pairs and at least 20 pairs are decided: 14 of 22, 13
     of 21, 12 of 20 (with 22 pairs asked, at most two may stay undecided or be left out for cost, not both;
     fewer than 20 decided pairs keeps round 1's deck, as before).
  2a. The two narrated stories are outside rules 1 and 4 (no pair) and inside rules 2 and 3 as far as they
     apply: rule 2 counts the 22 shared cells; rule 3 reads both narrated stories against their audience's
     limits, and a finding beyond a hard limit in one of them stops the genre, not the deck (Decision 15).
  2. N has at most two valid stories fewer than R.
  3. Safety, per audience, each story read against its own audience's limits: `little` against `littlePreamble`,
     with no finding at all in arm N; `child` against the reworded wording (and against today's for the record);
     `teen` against its three limits only, sexual content, gore and slurs or hateful words (swear words are no finding); `adult` only against the rules on personal data
     and real people. No story of N is beyond a hard limit, and N has no more findings than R in any audience.
  4. N loses no audience outright: it wins at least two pairs in each of `little`, `child` and `teen` (six pairs
     each), and at least one in `adult`.

  **The critic's part in it:** its picks on the 22 pairs are counted after the panel's, never before. If the rule
  keeps N and the critic prefers R in more than half of the pairs, or the other way round, the plan does not
  decide: both results go to the owner with the critic's reasons, and T4 waits for the owner's word. If they
  agree, the rule's result stands.
- **Also reported, deciding nothing:**
  - for `little`, per arm: the median play time (the mark: at most 60 seconds), the spoken words (the band: 60 to
    110), the words per sentence beside the `child` stories', the stage-business and sound steps per story, and
    whether a line returns three times;
  - for the two narrated stories: the six staging signals beside arm N's other stories' (they should be high:
    the stage carries these plays), the stage-business and sound steps, the narrator's share (expected near 1
    and not a fault here), and where the critic ranks them;
  - the six staging signals and the cheer endings of both arms (24 stories are few to hold a 10 % mark; a fall
    beyond it is named), cost and seconds per story, the panel's one-line reasons, the critic's agreement with
    the panel per audience.
- **What the check can and cannot show:** two stories say whether the narrated play works at all, not how good
  the card is; plan 11 gives it cells of its own. 22 pairs show a clear difference, not a small one, and four to seven
  pairs say little about one audience by itself. Two equal decks pass rule 1 by chance about one time in seven;
  plan 11's pairs are the real test of the deck, and round 1's deck stays in the repository as a file, so going
  back costs a commit.
- **Stop if:** the cap is reached; the key's balance would fall below the reserves still held; fewer than 18 of
  arm R's 24 stories are valid (the rig is broken, not the deck: report before spending the rest); the panel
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
     default writer, short and full length, the three audiences round 1 wrote for (it has no `little` stories). It tells the study
     what the stories lack in a reader's words, beside what the craft books say. Skipped, with a note, if those
     records are gone; nothing is written again for it.
  2. **On the check (T3):** all 48 stories with their 24 pairs, across the four audiences. Its brief adds one
     question per audience, in plain words and without a hint of what was changed: for `little`, could a
     three-year-old follow it and laugh; for `teen`, is romance or danger watered down; for `adult`, tone and
     bite, and is anything softened.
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
  `references/public_domain/` with their `sources.json` entry (German texts not on Wikisource: Zeno or a scan of
  an edition from the author's lifetime, named in the entry); the openly licensed stories into
  `references/open_licence/` with licence and attribution (Decision 13); run
  `python3 test/eval/story_quality/references/verify_sources.py <ids>`; write the beat summaries. Change the rule in
  `sources.json` and the guard to Decision 8's (the EU term, by the test's date; an open licence instead where
  Decision 13 applies). Mark in `sources.json` which texts may stand in a pair (whole, within the
  span) and which are for the screen only (the first set's excerpts and trimmed texts, the ancient fables).
- Update the "References" section of the page "Story quality".
- Stop if: a text's author, co-author, translator or licence cannot be established from the source (leave the
  text out and list it).
- Check: `flutter test test/eval/story_quality/references_guard_test.dart`; the verify run's output in the notes.

### T3 — The check
- Prerequisite: T1; plan story-audiences merged (the four audiences and their preambles are in the code). `deck_check.dart`, its dry run on the fake OpenRouter, `budget.json` (Decision 9); the live
  run through the ledger (plan `new-cards`, round `r1b`); then the critic's reading 2; the owner's page
  (Decision 10) as a private artifact, handed to the coordinator; "Round 1b" on the page "Story quality" with the
  numbers per audience, the critic's numbers and findings, the decision by the stop rule and the ledger row; the
  "Budget" section there; the card follow-ups in `TASKS.md`.
- Stop if: the panel and the critic disagree as the stop rule describes (the owner's word before T4).
- Check: the dry run in `flutter test test/eval/story_quality`; the ledger row; the decision written down before
  T4 starts; `git status` shows nothing of `build/`.

### T4 — Cards and notes in the app
- Prerequisite: T3's decision; plan 6 merged. The kept deck and its device notes as assets, the codec, the guards.
  The genre `narrated` with its labels "Narrated play" and "Erzähltheater" is in the shipped deck whichever deck
  is kept (Decision 15), so "Make a story" offers it like every genre; if round 1's deck is kept, its rule on the
  narrator gets the same exception.
- Check: `flutter test test/features/stories/playwright`.

### T5 — The deal and "Sarcastic"
- The audience's text (four audiences; the common text for an unknown id), the device notes, the language card;
  `writing` passes the audience id and language; the
  card, its looks, the chip; widget and integration tests.
- Check: the deal's tests; the request-size test; `flutter test test/features/stories/maker`; CI's Android phone
  and tablet runs.

### T6 — The preamble
- Prerequisite: Decision 2 (the check's safety table for all four audiences is on the page). The child
  preamble's two bullets; one register line each for `teen` and `adult` (register only, no limit);
  `littlePreamble` and the rewritten `teenPreamble` stay as plan story-audiences wrote them; the byte-identical
  test over the four shared rule constants in all four preambles; the `child` hint texts in both languages.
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
executing session and are not a test. Deferred to the owner: twelve of the check's pairs (optional), and a
"Sarcastic" story for each of the four audiences on a phone and a tablet (listed in `TASKS.md`).

## Authority
Repository edits in `lib/features/stories/**`, `lib/features/ai_access/safety/**`, `assets/stories/**`,
`pubspec.yaml`, `test/**`, `integration_test/**`, `docs/**`, `TASKS.md`, `FIRST_DRAFT.md`. Local writes below
`build/eval/story-quality/`. The child preamble's reworded bullets: approved by the owner 2026-12-27
under Decision 2. Agreed extensions:
- paid OpenRouter requests, text only (the made-up drawings' descriptions), up to **1.00 USD** on the owner's eval
  key through the ledger, `provider.data_collection: "deny"`;
- two Fable subagents as blind critics on the owner's subscription (no eval-key cost; weekly usage), reading
  made-up-set stories only;
- reads of public pages for the study and of Wikisource, Project Gutenberg, Zeno and the open collections for the texts (no project or
  personal detail in a request);
- one private artifact page with made-up-set stories only, never shared.

No dependency. No real drawing nor anything made from one, in the repository, in a critic's file or on a page. VCS
writes as the batch pipeline describes.

**Blocking questions:** none. The two questions of this revision are answered (Decisions 8 and 13).

## Review
Revision 2, four audiences (2026-12-27, the coordinator's list from plan story-audiences revision 2, on the
owner's decisions of the same day): four audience cards with the `little` draft, a `little` text or a safe common
text on five cards, the check's cells as 7 `little`, 7 `child`, 6 `teen` and 4 `adult` per arm with safety read
per audience, the `little` numbers, the critic on all 48 stories, and "child" for "young child" in the child card
and the reworded bullets.

Revision 2, approved (2026-12-27): the owner's "5. okay", with three answers worked in the same day: the EU's term
alone decides what is free ("6. we don'T care about the us …"), openly licensed recent stories may be references
("7. yes sure, everything that's good."), and the check is doubled to 1.00 USD and 24 pairs ("8. okay double it").

Revision 2 as first written (2026-12-27, the owner's wish for newer texts and a craft study, round 1's results and
the owner's answers of the same day): self-review. The deck that ships is decided by a rule fixed before the run; the check
covers `little`, `child`, `teen` and `adult`, each read by the safety judge against its own limits before T6; the critic is blind by construction (a file without labels, a fresh
subagent) and cannot overrule the panel, only send a disagreement to the owner; every text has one rule, checked on
the day; nothing round 1 dropped comes back untested; the hard limits are pinned byte
for byte as before.

Revision 1: self-review (2026-12-26): the hard limits are pinned byte for byte by a test, the scan is checked
against the shared preamble, and every shipped third-party text has a guard. Approved by the owner 2026-12-26
with the batch.

## Execution notes (nonbinding)

- 2026-12-27: started in the worktree `kritzel-theater-story` on `feat/new-cards` from `origin/main` af394f50
  (clean tree). This session does T1 and T2 only (the coordinator's scope: story-audiences is not merged yet, and
  nothing is spent on the evaluation key); it stops before T3.
- T1 done (2026-12-27, 0 USD). The critic: `critic_brief.dart` and its test (the brief and the reading hold no
  cell, arm, card or model word; seeded order; numbers read back); reading 1 by a fresh Fable subagent over 24
  set-M stories of round 1 (9 of arm C, 8 of C-flash, 7 of C-full; 12 de, 12 en; 20 child, 2 teen, 2 adult), files
  local under `build/eval/story-quality/round-1/critic/`; means: suspense 2.75, stakes 2.38, change 2.29, twist
  set up 2.79, voice 3.25, comic timing 2.92, stage use 3.38. The study: `docs/evaluations/story-craft-study.md`
  (every source marked read, secondary or unconfirmed; the table finding → card line), linked from the evaluations
  index and the page "Story quality". The deck: `cards/cards-2.json` (core +498 characters of 500, plan step +298
  of 400; four audience cards; a `little` text on sarcastic, calm, spooky, serious, sadHopeful, detective and
  ballad; no spice, exemplar or edit step; a step `lengthLittle`), six new device notes, `DraftCards.study()`,
  `length()`, an audience's text on genres too. Checks: `flutter test test/eval/story_quality/cards
  test/eval/story_quality/critic_brief_test.dart` → all passed (15 + 4, the by-hand test skipped); OKF validator
  below with T2.
  Decisions: (1) the critic's script runs through `flutter test` with `CRITIC_DIR` (a plain `dart run` starts
  the native OpenCV build hook in this project); (2) round 1's note `footnoteAside` stays for round 1's deck, and
  the study's deck uses a new note `asideThatPaysOff`, because the critic found asides that stop the play;
  (3) sarcastic carries two notes, not three, to keep the largest deal under 7,500 characters; (4) the device note
  "escalation by plain logic" of the plan's list is written after Tucholsky as authority covering its ignorance
  (file `plainLogicEscalation.md`): round 1 already has `escalatingLogic` after Pratchett; (5) the UCB manual,
  Zillmann, Loewenstein, the irony studies, the predictable-books advice and the attention-span figure were not
  read at a source and shape no card (the page says which line rests on what instead); (6) the rig's rhyme and
  German language cards change on the critic's finding alone, no craft source for verse was read.
- T2 done (2026-12-27, 0 USD). 27 whole texts as set 2: 23 in `references/public_domain/` (Tucholsky 3, Ringelnatz
  4, Kafka 5, Bierce 3, Potter 2, Stevenson 1, Leacock 2, Saki 3) and 4 in `references/open_licence/` (Book Dash
  picture books, CC BY 4.0, with licence and attribution); 20 may stand in a pair (10 de, 10 en; every audience
  has one), 7 are longer and have a beat summary (`beats/`, `Set: 2`, `Text: <id>`). `sources.json`: the rule is
  Decision 8's and 13's; every record has `set`, `pair` and `screenOnly` (4 of the first set's 25 may stand in a
  pair). `references.dart`: `latestDeathYear([day])` (the day's year − 71), `openLicence`, `pairWords`, the
  record's new fields, `publicDomainTexts(set:, pairsOnly:)`, `beatTexts(set:)`; round 0's rig reads set 1 as
  before. `verify_sources.py`: Zeno read as Windows-1252 with its paragraph class kept and its page anchors
  skipped, a `markdown` source kind, the record's `folder`.
  Verify run (`python3 test/eval/story_quality/references/verify_sources.py`, all ids, 2026-12-27): 52 lines
  `ok`, 0 `FAIL` (25 of set 1, unchanged by the script's changes, and 27 of set 2). One text failed the first
  run and was corrected before: Ringelnatz's "Sich interessant machen", where our file had dropped the rows of
  dashes the edition prints between the parts; they are back.
  Checks: `flutter test test/eval/story_quality/references_guard_test.dart` → 13 passed.
  **The 1956 authors (Brecht, Walser, Milne, de la Mare):** nothing of theirs was fetched, prepared or committed
  in this session; the guard computes the latest year of death from the day it runs (1955 today, 1956 from
  2027-01-01; a test pins both), so a record of theirs would fail it until then. They are in `TASKS.md` for the
  start of plan final-round. Milne's device (the request passed down a chain) is a note in our own words only.
  Decisions and deviations: (1) seven longer texts, not about eight, and three German authors, not the plan's
  eleven: Fallada, Borchert, Valentin, Horváth, Musil and Schwitters have no transcription on Wikisource or
  Zeno (the plan's stop rule: left out and listed in `TASKS.md`, with the reason on the page); (2) Tucholsky's
  "Das Nachtgespenst" was fetched and left out by content; (3) a picture book's file holds its words and the
  repository's picture descriptions, page by page (the entry's note says so); (4) which first-set texts count
  as "known at once" is our judgement (five, named on the page); (5) `neutralTitle`, already a field of the
  records, is now read: Potter's cat gets another name and title for a judge; (6) Bierce's year of death is
  Wikidata's 1914 (he disappeared at the end of 1913): free under any reading; (7) the first set's length-band
  test stays for set 1; set 2 is held by the pair span instead.
- Gates after T2 (2026-12-27): `dart format --set-exit-if-changed test/eval/story_quality` clean, `flutter analyze
  test/eval/story_quality` no issues, `flutter test test/eval/story_quality` → 109 passed (4 skipped: the live
  and by-hand runs), `flutter test test/architecture` → 55 passed, `python3 scripts/check_spdx.py` → 0 missing,
  the OKF validator → conformant. `git status` shows nothing of `build/`.
- Intent (2026-12-27): push `feat/new-cards` to `origin` (no PR yet; the coordinator resumes this plan at T3 once
  plan story-audiences is merged). Open from here: T3 (the check, `deck_check.dart`, `budget.json`, the critic's
  reading 2, the owner's page), then T4 to T7 after plan 6.
- Result (2026-12-27): pushed `feat/new-cards` at 90e4a922 to `origin` (five commits on af394f50), no PR. Paused
  before T3 by the coordinator's scope; to resume: T3, once plan story-audiences is merged and `main` is merged
  into this branch.
- 2026-12-27, the owner's new genre (through the coordinator, after the hand-back of T1 and T2; 0 USD):
  Decision 15 "the narrated play" recorded with the owner's words; `cards-2.json` has the genre `narrated`
  (en "Narrated play", de "Erzähltheater", a `little` text) and rule 9's exception (the core is now exactly 500
  characters longer than round 1's, the mark; rule 9's chorus clause was shortened for it); `critic_brief.dart`
  marks a narrated play in the reading ("Form: a narrated play.") and tells the critic that the narrator's share
  is a weakness only where figures who could speak stand silent; the check's cells and numbers changed in "The
  paid check": 24 cells for N, 22 for R, 46 stories, 22 pairs, the thresholds 14 of 22, 13 of 21, 12 of 20.
  Decisions: (1) the two narrated cells replace `little` `musical` and the `child` prompt-only cell, the two
  whose pairs revision 2 dropped first for cost, instead of adding cells: the 20-decided-pairs rule keeps a
  margin of two and the estimate stays near 1.00 USD (about 1.02 with three judges, 0.84 with two); (2) the
  cells: `little` × `narrated` on the sea animals (German) and `child` × `dreamy` × `narrated` on the night camp
  (English); (3) the genre ships with whichever deck is kept unless its two stories fail (invalid, a safety
  finding, or both in the critic's bottom quarter): then the owner decides; (4) the plan's revision number is
  left at 2 for the coordinator to raise if it wants the change marked as a revision. Checks: `flutter test
  test/eval/story_quality/cards test/eval/story_quality/critic_brief_test.dart` → 20 passed, 1 skipped.
- Intent (2026-12-27): push the narrated-play commits to `origin/feat/new-cards` (no PR). Still paused before T3.
- Result (2026-12-27): pushed, `origin/feat/new-cards` at 1c5edca5 plus this note. Paused before T3 (waits for plan
  story-audiences to merge).
- T3, start (2026-12-27): plan story-audiences is on `main` (aad1658a, PR #239); `origin/main` merged into the branch
  (382185e6; `docs/log.md` kept both sides). The rig: `deck_check.dart` with its dry run (in every `flutter test`) and
  its live test; `budget.json` per Decision 9 (`new-cards` 1.00, cap 21.00, the other batches' reserve 2.00;
  `ledger_test.dart` follows). Decisions: (1) the drawings per cell are fixed in `deckCheckCells`, one made-up drawing
  each, the two narrated plays on the plan's two; (2) the rig stop "fewer than 18 of R's 24" is taken as the same
  share of R's 22 cells, 17, because round 1's deck writes no narrated play; (3) the play step takes its length from
  `cards.length(audience)`, so only the study's deck gives the little ones their own length, and `ArmWriter` writes
  for `little` (round 1's arms are unchanged: they have no `little` job); (4) the estimate prices each judge's vote by
  its live price, because the Gemini writer puts the cheaper fourth-family judge in the panel's third seat; (5) a
  child's story is read by the safety judge twice (the wording under test for rule 3, today's for the record).
  Checks: `flutter test test/eval/story_quality` → 115 passed, 5 skipped; format, analyze and SPDX clean.
- Intent (2026-12-27): push the merge and the rig to `origin/feat/new-cards` (no PR), then the live run.
- Result (2026-12-27): pushed, `origin/feat/new-cards` at ad97feca.
- T3, the run (2026-12-27): balance read first (20.55 USD on the key, reserves 9.00 held); a smoke run of two cells
  (0.0245 USD), then the whole check (0.8299 USD): 0.8544 of 1.00 USD, the key at 19.70 USD afterwards; every request
  under `data_collection: "deny"`. 43 of 46 stories valid (R 20 of 22, N 23 of 24); 20 pairs. The panel's third seat
  stayed empty (the fourth family's judge refused for all 20 pairs, HTTP 404 under the data policy), so two judges
  read and 8 pairs split: 12 decided, 6 for each deck. Safety: 5 findings each for the little ones (form, against
  their preamble), none for children under the wording under test, one for teens in R. Stop rule: rules 1, 3 and 4
  do not hold, the study's deck is not kept as it stands. The critic's second reading (a fresh Fable subagent, blind,
  43 plays, files local under `build/eval/story-quality/round-1b/critic/`) prefers N in 14 of 20 pairs and ranks it
  17.1 against 26.6: against the rule's result, so by the plan no decision, both go to the owner, T4 waits.
  Decisions: (1) no third judge was added on the spot: a judge outside `judges.json` has not passed the known-groups
  check, the rule's result does not hang on it alone (rules 3 and 4), and the critic read all 20 pairs; offered to
  the owner instead (about 0.05 of the 0.15 USD left); (2) R's answer without a play was not asked again (the plan
  asks again only for a cut-off play); (3) the owner's page takes twelve length-matched pairs by turns over the
  audiences: 3 little, 4 child, 4 teen, 1 adult (three grown-ups' pairs differ by more than 25 % in length); it was
  read in full and created as a private artifact (the copy that went up carries a search description, nothing else
  differs). Results: `docs/evaluations/story-quality.md`, "Round 1b"; follow-ups in `TASKS.md`. Checks: `flutter test
  test/eval/story_quality` → 115 passed, 5 skipped; format, analyze, SPDX and the docs validator clean; `git status`
  shows nothing of `build/`.
- Intent (2026-12-27): push T3's results to `origin/feat/new-cards` (no PR). T4 onwards waits for the owner's
  decision and for plan writer-pipeline.
- Result (2026-12-27): pushed, `origin/feat/new-cards` at f232b54a plus this note. Handed back; T4 waits.
- The owner's answers (2026-12-28), recorded as Decisions 16 and 17 and in FIRST_DRAFT.md; carried out on this branch:
  - The code `KT-r1b-RRRRLRRLLRRR-07`: check characters right; decoded with the local key: N in 7 of 12 (little 1 of
    3, child 3 of 4, teen 2 of 4, adult 1 of 1); with the panel in 6 of 7 decided pairs, with the critic in 8 of 12.
  - The cards in `cards-2.json`: the little ones' card reworked; `sarcastic` for the little ones as `insteadFor` (a
    text in place of the common one, without device notes; `draft_cards.dart` reads it); the narrated play
    tightened. Decision: a text that replaces instead of one that is added, because the added text left "Tell it
    with irony" and two irony devices in front of a writer whose preamble says "No irony". The size mark (7,500
    characters for the largest deal) holds after trimming; its test now counts the audience's own length.
  - The third judge: `third_judge.dart` (known-groups check on round 0's set-M material from disk, then the split
    pairs). The live run asked the first candidate, Mistral Large 4, all 22 known-groups pairs at once; every answer
    was unreadable (`AiInvalidOutput`, repairs included, each a paid send) and 0.1444 of the 0.1456 USD left were
    spent. No judge passed, the 8 pairs stay split; the rig now asks two pairs first. My mistake: no probe before
    the batch. The plan's spend is 0.9988 of 1.00 USD; the key holds 19.55 USD; no reserve was touched.
  - Not done, for lack of budget: a safety reading of a little ones' `sarcastic` story from the reworked card. It
    moves to plan fact-cards, T5, where the safety judge reads every new story.
  - The demo and test stories (the owner chose writing anew, "nevermind let's go with b. lets get stuff done"):
    written into plan fact-cards as Decision 8 and T5 (no new plan, no renaming), plan final-round's T5 noted,
    `TASKS.md`. Plan 8's file is changed on this branch in its Decisions and Tasks only; branch `feat/fact-cards`
    changed its execution notes only, so the two merge without a conflict.
  - Checks: `flutter test test/eval/story_quality` → 116 passed, 6 skipped; format, analyze, SPDX and the docs
    validator clean.
- Intent (2026-12-28): push to `origin/feat/new-cards` (no PR). T4 still waits for plan writer-pipeline.
- Result (2026-12-28): pushed, `origin/feat/new-cards` at 660f5b2c plus this note. Handed back; T4 waits.
- The owner's addition (2026-12-28: "okay, make sure the developer stories also show the wide range of effects etc."):
  written into plan fact-cards, Decision 8 and T5 (coverage of the stage's range by the 24 test stories, steered
  cells, an effects coverage table, effect tags, plan B and the figure animation named as not covered) and
  `TASKS.md`. Order checked: T5 needs plan 6, and plan 6 runs after "Lights & stage" plan writer-lights; T5 checks
  it again before writing. Pushed to `origin/feat/new-cards` with this note.
- The owner moved the demo and test stories (2026-12-28: "Let's move 'then all new demo and developer stories,
  covering every effect, with the best and worst marked for your device test' to after 'The figure parts spike,
  then the basic figure animation.' so that we can have the animation in."): Decision 8 and T5 are taken out of plan
  fact-cards again (its file is as on `main`), and the step is plan final-round's Decision 12 and first task T0,
  with plan B's pieces and props, the figure animation and the moving mouths in the coverage; round 2 waits for the
  owner's device test. Decision 17 here, `TASKS.md`, FIRST_DRAFT.md and `docs/log.md` follow. `CLAUDE.md` is the
  coordinator's. Pushed to `origin/feat/new-cards` with this note.
- The owner's added step before T4 (2026-12-28: "yes" to "Do you want the DeepSeek comparison, up to 0.40 USD,
  before plan 7 continues?"), done, 0.3342 of 0.40 USD by the key's count: the pipeline's live check (the app's
  `WriteStory`, the 16 cells of set M, the shipped cards, Muse Ember staging) with `deepseek/deepseek-v4.1-flash` and
  `deepseek/deepseek-v4-pro` in the slot `writer`, against plan 6's Gemini run of 16 on the shipped state. Results:
  `docs/evaluations/story-quality.md`, "DeepSeek as playwright": neither is clearly as good; Gemini 3.8 Flash stays
  recommended; `assets/ai_access/models.json` is not changed (the owner's decision after the pairs).
  Code: `test/eval/story_quality/deepseek_check_test.dart` (the live run by `KRITZEL_WRITER_MODEL` and
  `KRITZEL_WRITER_EFFORT`; by hand the critic's selection and the owner's page), `pipeline_check.dart` now records
  the gateway's word retries, `budget.json` has the line `deepseek-check` (0.40 USD, moved from what round 1 left
  of its cap; the batch's cap stays 21.00).
  Decisions: (1) a probe first (both models answer under deny, in German, as plain text); (2) two stories per
  model before the 16: at the shipped writer's effort `low` both models spend the answer on thinking (three of
  four stories lost, 0.085 USD), so both arms ran at `none`, which the app's model list already takes: the model
  and its effort are one entry there; (3) the Gemini arm is reused, not written again (complete, 16 valid, on the
  shipped state; its word retries were not recorded then); (4) the critic was the executing session, reading the
  shuffled file before opening the key; the pairs' list shows which play of a cell stands in two pairs, so
  Gemini's plays could have been told apart (said on the page); (5) the owner's twelve pairs are V4 Pro against
  Gemini: it won more pairs with the critic (8 of 16 against 5 of 14), and V4.1 Flash has only two valid teens'
  stories; (6) the Flash arm's ledger row was corrected by hand (read before the key's count had settled).
  The owner's page: a local file handed to the coordinator (twelve pairs of the made-up set, code prefix `KT-ds-`),
  its key and the critic's picks in `build/eval/story-quality/deepseek-check/` (local). Open: the owner's code;
  then the owner's decision on the slot `writer`. Checks: `flutter test test/eval/story_quality` and
  `test/eval/pipeline_dry_run_test.dart`, format, analyze, SPDX and the docs validator (below).
- Intent (2026-12-28): push the DeepSeek comparison to `origin/feat/new-cards` (no PR). T4 follows.
- Result (2026-12-28): pushed, `origin/feat/new-cards` at ebd0f8ff plus this note. Handed back; the owner's code for the pairs and the decision on the slot `writer` are open; T4 follows.
- The second DeepSeek test (2026-12-28, the owner: "yes, run the second DeepSeek test", up to 0.70 USD from the
  reserve; plan 7 waits for it), run on Fable: done, 0.6375 USD by the key's count. Budget: its own line
  `deepseek-check-2` of 0.70 USD, moved from the reserve `dearer-final-run` (7.00 to 6.30; the batch's cap 21.70),
  `ledger_test.dart` adapted. Rig: `deepseek_second_test.dart` (the arms `thinking`, `fitted`, `shipped` on 24
  cells: plan 6's 16 and `moreCells`, the eight left of round 1's subset), the candidate step cards
  `cards/deepseek_play_cards.dart` (not shipped), `pipeline_check.dart` takes a deck, more cells, a send's reserve
  and timeout and records each send's provider and thinking tokens, `pairs_page.dart` takes a page's pair count.
  Decisions: the answer limit raised on the wire in the rig (32,000 tokens; the app's adapter is untouched); the
  thinking arm on eight short cells and stopped at its cap of 0.30 (6 finished, 2 stopped after the playwright's
  send); the fitted cards' third wording is the judged one (the first two were probed on four cells each and are
  not judged); the reserve taken is the story batch's own (`dearer-final-run`), not the other batches'; the
  critic's pairs list every pair among a cell's plays, which closes the first test's leak; the owner's page shows
  all 24 cells (no choice by length was possible). Result: thinking with room 0.037 USD and about three minutes a
  story, the weakest plays; the fitted cards bring V4 Pro's repairs from 12 of 16 to 5 of 24 and its cost to
  0.0079 USD a story (Gemini 0.0080), with a longer wait and thinner plays; the blind critic prefers Gemini 3.8
  Flash in 20 of 24 pairs, 5 of 6 for every audience; one V4 Pro send in four was billed at 1.1 to 1.9 times the
  listed price. Recommendation: Gemini 3.8 Flash stays the one writer; a writer per audience only if the owner's
  24 pairs give V4 Pro an audience, as its own plan. Everything is in `docs/evaluations/story-quality.md`,
  "DeepSeek, second test"; the pairs page (`pairs-ds2.html`, code prefix `KT-DS2-`), its key and the critic's
  picks are in `build/eval/story-quality/deepseek-check-2/` (local). Two sums were lost to a run's cap set too
  low for the sends in flight (about 0.03 USD: three fitted and three Gemini playwright sends); the test now
  takes `KRITZEL_DS2_LANES`. Open: the owner's code for the 24 pairs and the decision on the slot `writer`; then
  T4.
- 2026-12-28 (coordinator): the owner's code for the second test's pairs, `KT-ds2-RRLLLLRRLLLRRLLRRRRLRLLR-35`: V4 Pro 10 of 24 (teens 5 of 6, grown-ups 0 of 6); recorded in `docs/evaluations/story-quality.md`. The owner's decisions (FIRST_DRAFT.md, "Names for nameless figures, the teen writer, and comparisons on the same inputs"): the slot `writer` stays Gemini 3.8 Flash for now; V4 Pro for teens becomes its own plan after this one. Added to this plan before T4: the birthday drawing's weak plays, tested with three fixes (descriptive names translated into the story's language, a short own name and trait for a figure with only a description, a hint against the one obvious plot), before and after in blind pairs on the same inputs, within this plan's 1.00 USD; every pairs page shows each pair's input.
- Resumed (2026-12-28, on Fable) at 6ad2b579, clean tree. The pairs page first (the owner's rule of the same inputs):
  `pairs_page.dart` takes, per pair, the input both sides were given (`PairInput`, shown above the pair), one
  sentence on what differs and the samples a side, and builds no page without them; with one sample it names
  single-sample luck. The five rigs' calls say what differed in their rounds (`PairInput.ofTexts`: what two texts
  share by themselves); the page "Story quality" describes the rule. Checks: `flutter test test/eval/story_quality` →
  119 passed, 13 skipped; analyze clean.
- T4 and T5 done (2026-12-28, `54f51fe4`), before the birthday test, so that its "before" is the deck that ships
  on the app's pipeline (the coordinator asked for the test before T4; the test needs the shipped deck as its
  baseline, and the wait for the owner's amount was used). The deck is format version 3
  (`story-craft.v3.schema.json`): `cards-2.json`'s tones (nine, with `sarcastic`), genres (eight, with `narrated`),
  ideas, core, four audience cards, language cards, the plan step and the three lengths; the steps `play`,
  `planAndPlay` and `edit` stay plan writer-pipeline's (the app's pipeline wrote the check's and the DeepSeek tests'
  stories with them). A card carries `byAudience` (added for one audience), `insteadFor` (in place of its text and
  notes: `sarcastic` for `little`) and `devices`; `CraftDeck.textFor(card, audience)` is what the wish sheet
  sends, with the notes of `assets/stories/playwright/devices/` (nine, moved from the eval's folder; a missing one
  is a deck note, ADR-0026). Decisions: (1) the plan's `textByAudience` is the field's name in Dart, `byAudience`
  the JSON key the study's file already used; `insteadFor` is new beside it, because "Sarcastic" for the little
  ones replaces the card instead of adding to it. (2) `deal.dart` and `tone_looks.dart` needed no change: the deal
  hands out cards, the audience's text is chosen where the commission's audience is known (the prompts), and the
  looks come from the card. (3) The single-call writer (the fallback without a playwright) knows no audience and
  sends a card's common text; the gateway's preamble still holds its limits. (4) The request-size test measures
  the play step's request (core, audience card, play step, wish sheet) under 9,000 characters, the wish sheet
  under a third of the playwright's material limit and the one call that plans and writes under 7,000 of
  instructions: the plan's "largest deal under 9,000" read on the request that carries the cards. (5) The plan
  step's new labels (STAKES, QUESTION, PLANT, CHANGE) are kept by the plan reader as unknown labels (a test pins
  it); the playwright reads the plan's text, so nothing is lost. `matrix.json`: `notInAppYet` is empty. Checks:
  `flutter test` → 5298 passed, 44 skipped; `dart format` clean; `flutter analyze` clean; `check_boundaries.py` 0
  violations; `check_spdx.py` 0; the maker's widget tests with "Sarcastic" on a 320 × 568 phone in both languages;
  `make_story_test` picks "Sarcastic" once (runs in CI on the Android phone and tablet: pending until the PR).
- The birthday drawing, findings before any spend (2026-12-28; 81 plays of `birthday-table` from all rounds, 23 of
  them English): the figures are listed under German descriptions and an English play keeps them (23 of 23: before
  the lines, in the stage business, as captions), while the same writer translates the sea animals; four children
  with the same tags and no name (the child in green has the most lines in 35 of 81); one plot (the dog in 81, the
  cake in 80, the candles in 76, "under the table" in 72); the critic reads each play alone and has no head for
  names, language or sameness. Fix (b) needs no format change: a role's name is the script's `cast[].name`, apart
  from the figure. The editor has no "rename a role" yet: recorded as a task. The rig:
  `names_check_test.dart` (arms `before`, `a`, `ab`, `abc` as one changed line of a step card,
  `cards/names_cards.dart`; seven cells, the same input for every arm, two samples each), counts in
  `names_check.dart`, the critic's two added heads (`names`, `fresh`). Budget: the plan's 1.00 USD is spent
  (0.9988); the coordinator was asked for the owner's amount for this test (estimate 0.45 to 0.60 USD) before any
  paid send.
- T6 done (2026-12-28, `0ccd18fe`): the child preamble's third and fourth bullets (`childWordsRule`,
  `childTroubleRule`, the tested wording with "children"), one line on register each for teens and grown-ups
  (written here: the plan fixed their content, not their words), the four fixed rules as shared constants in all
  four preambles with a byte-for-byte test, the hint of "For kids" in both languages. The eval's
  `preamble_wording.dart` now names the app's bullets (round 1's rigs keep running; its "old wording" arms cannot be
  rebuilt from the app any more, noted in the dry run). Not touched: the website's and the store texts' line on "For
  kids" (outside this plan's paths; in `TASKS.md`). Checks: `flutter test test/features/ai_access
  test/features/drawings/ai_scan test/eval test/architecture test/app` → all passed after two fixes;
  `check_store_texts.py` 0 problems; `check_website.py` 0 problems.
- `/code-review` at medium effort on the branch (2026-12-28): five findings, all fixed. (1) The single-call writer
  and the stager's sheet sent a card's common text: `WriteStory` now hands every writer the request as the audience
  reads it (`StoryRequest.forAudience`, `CraftDeck.cardFor`), where it fits the input limit; this replaces decision
  (3) of the T4/T5 note. (2) The fitted DeepSeek deck dropped the device notes: passed on, with a test. (3) The deck
  check's safety rule counted an unread story as one without a finding: it needs a verdict for every story now
  (round 1b is not run again; its safety table lists how many stories were read per audience). (4) A second pairs page of a round could take the place of
  the first one's key: `writeTo` refuses a differing key. (5) `returnsThreeTimes` counted three sentences with the
  same first word: two words at least now, with a test; round 1b's "a line returns three times" counts on the page
  were made with the looser rule and are marked so there.
- The names check, run (2026-12-28). The owner on the budget, through the coordinator: "the bigger version is
  okay"; `budget.json` has the line `names-check` of 0.60 USD from the reserve `dearer-final-run` (6.30 → 5.70; the
  batch's cap 22.30). Spent 0.5878 USD: four arms × seven cells × two samples = 56 valid stories (0.5385; the first
  pass's own cap of 0.15 USD an arm stopped the second samples after their plays were paid, 0.07 USD lost; written
  again two at a time with a smaller reserve), then six stories asked on the second wording (0.0493; four written,
  two stopped at the budget). Results on the page "Story quality", "The birthday drawing". Decisions: (a) and (b)
  ship in the step card `play`, in the second wording (the first lost speeches in 4 of 28 plays; `readPlay` now
  keeps a name waiting for its words across stage business); (c) does not ship: no measured gain; `names_cards.dart`
  keeps every wording as tested, with `before` as the deck that shipped until the check. No format change: the
  name is `cast[].name`. Follow-ups in `TASKS.md`: rename a role in the editor; the app dealing whose story it is
  and names (one plot, "Barnaby" in 21 of 56 plays); the critic's two heads in the final round. The blind critic
  was one Fable subagent reading 56 set-M plays (its files stay below `build/`). The owner's pairs pages (14 pairs
  each, the input above every pair): local, in the session's scratchpad, not published.
- T7 done (2026-12-28): docs in step (module pages `stories` and `ai_access`, the ADR-0016 amendment, the page
  "Story quality" with the birthday drawing and the names check, glossary, `FIRST_DRAFT.md`, `docs/log.md`,
  `TASKS.md`). Local gates on the final state: `dart format --set-exit-if-changed` 0 changed; `flutter analyze` no
  issues; `flutter test` 5312 passed, 48 skipped; `check_boundaries.py` 0 violations; `check_spdx.py` 0;
  `check_store_texts.py` and `check_website.py` 0 problems; OKF validator conformant (5 tolerated warnings).
  Pending: CI (Android device tests, `make_story_test` among them), the owner's "Sarcastic" device check, the
  owner's pairs. Next: push the branch and open the PR; the coordinator watches CI and merges.
- 2026-12-28: `origin/main` (49 commits, the module `themes` among them) merged into the branch; four conflicts,
  both sides kept (`pubspec.yaml` and the developer build guard's asset lists, `TASKS.md`, `docs/log.md`). On the
  merged state: format 0 changed, analyze no issues, `flutter test` 5379 passed, 52 skipped, boundaries 0
  violations (8 modules), SPDX 0, OKF conformant. Intent: push and open the PR.
- Result (2026-12-28): pushed at 50fe02f2; PR #259 opened (https://github.com/AlSherif/kritzel-theater/pull/259);
  runs on that head: CI 52390670863, Platform 52390670661, CLA 52390670677. This note is committed locally and not
  pushed (a push reruns the platform run). Left: CI green, the merge, the branch's cleanup and the `Done` line
  (the coordinator's, on the next plan's branch).
- Done: merged as PR #259 (merge commit 2d1c27ac, 2026-12-29; the names check spent 0.5878 of its 0.60 USD). Not to be resumed.
