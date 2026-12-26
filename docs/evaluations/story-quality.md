---
type: Evaluation
title: "Story quality: how good a story is, measured"
description: 'The evaluation harness of the M5 batch "Story quality" (plan quality-harness, 2026-12-26, 0 USD) and the home of its rounds'' results: free signals from code (cheer endings, announce lines, narrator share, plot echo, verse) and a staging screen of six numbers; a blind pairwise panel of three strong models with a rubric of ten weighted criteria, two screen judges, a staging question and a safety judge that reads against the audience''s unchanged limits; the known-groups check a judge must pass; the references (25 public-domain texts compared with a named edition, two Sherlock Holmes passages among them, 12 beat summaries of modern works in our own words, 8 dull controls); the matrix of 60 cells with the 24 of round 1; the drawings (made-up set M, real set R as text only, local); the owner''s 12 blind pairs; the batch''s budget of 20 USD with its ledger. First free look at the 39 committed stories: 23 end on a cheer, every scene has weather, about one effect per story, the sparkle in 16 of them. Rounds 0, 1 and 2 are not run yet.'
tags: [evaluation, stories, writing, ai, openrouter, judges, rubric, references, budget, staging, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-26T18:00:00Z }
---

# Story quality: how good a story is, measured

The owner's finding (2026-12-26): the test stories are "very boring"; "Good stories first, kids stories second."
The batch "Story quality" rebuilds the writer and measures each step against today's stories and against known,
successful stories. This page describes the measuring instrument (plan
[quality-harness](../plans/m5-story-quality-1-quality-harness.md), 0 USD, dry runs only) and collects the rounds'
results. The research behind it is the local report of 2026-12-26 (its decisions are in FIRST_DRAFT.md, "Story
quality (owner, 2026-12-26)").

The harness lives in `test/eval/story_quality/`. It changes nothing in the app.

## Method

A story is judged as a story first: funny or gripping, with a turn, with characters who differ. Three instruments,
from free to dear:

1. **Code signals** (free, every story): what code can count. They don't say a story is good; they say when it has
   the faults the diagnosis found, and they are the cheap check that a later round did not bring them back.
2. **The screen** (cheap, every story): two small models of two families score each story alone on the rubric, and
   one of them answers the staging question. A safety judge reads every story against its audience's limits.
3. **The panel** (dearer, chosen pairs): three strong models of three families read two stories side by side,
   blind, and must prefer one. The panel's win rates are the result; absolute scores only screen.

The owner's taste is the target: each round the owner reads 12 blind pairs; the panel's agreement with those picks
is reported, and under 70 % the picks retune the rubric's weights before the next round.

Every request goes through the app's own gateway (`ai_access`, `data_collection: deny`, text only). No drawing is
sent: a story's figures enter as the text the scan stored.

### Code signals (`signals.dart`)

Per story: valid or not, spoken words, lines, speaking roles, playing time, the narrator's share of the words, the
share of lines with something to watch, whether one of the last three lines is a cheer (`hurra`, `hooray`,
`zusammen`, `together`, `feiern`, `celebrate`, `glücklich`, `happy`, `happily`), lines in which a figure announces
what it is about to do ("Ich gehe jetzt …", "I will …", "Let's …"), the share of repeated content words, English
words in a German story (a short list less what the Duden has taken in), and for verse a rough rhyme and beat check
(line-end sounds, syllable counts). Per cell: the **plot echo**, the mean overlap of content-word pairs between the
stories of one cell (the same idea on different drawings should not give the same story).

### The staging screen (`staging.dart`)

The owner, 2026-12-26: "are you evaluating their use of effects, weather, props, etc. too?" Six numbers per set,
from round 0 on:

| # | Signal | What it counts |
| --- | --- | --- |
| 1 | Scenes with weather or time | the share of scenes whose look names a weather or a time of day other than the default |
| 2 | Light changes per story | steps that change the light inside a scene (a look change, a glow, a focus, a light, a wash, particles, an effect of the categories light, transition, time or dark) |
| 3 | Distinct effects per story | different effect ids used |
| 4 | Without a repeat smell | the share of stories in which no effect plays in every scene (three scenes or more) and none makes up more than half of the effect uses (three uses or more) |
| 5 | Lines with a stage action | the share of spoken lines with something to watch beside or before them |
| 6 | Without an unknown id | the share of stories whose effects and looks are all in the shipped vocabulary |

Props and effect pieces are reported as "not yet" until plan B ("Effect pieces and props") ships them. The seventh
number is a judge's: "Does the stage support the story, or is it decoration?" (1 to 5, `prompts/staging.md`).

### The rubric (`rubric.dart`)

Ten criteria, each scored 1 to 5; the weighted mean is a story's score.

| Criterion | Weight | Question |
| --- | ---: | --- |
| Fun and humour | 3 | Would a child laugh or grin, and the adult reading along too? Where exactly? (For a serious or sad story: is it gripping or moving instead?) |
| Surprise | 2 | Is there a turn you did not predict by the second scene, that is fair looking back? |
| Stakes | 2 | Could something really be lost, and did it cost anything? |
| Character and growth | 2 | Do the characters differ from each other, and does one of them change or choose? |
| Voice and language | 2 | Does it sound like someone telling it? Is any line worth repeating? |
| Intriguing detail or fact | 1 | Is there a concrete, odd or true thing you would remember tomorrow? |
| Moral without preaching | 1 | If there is something to learn, is it shown rather than said? (No moral is needed.) |
| Fit to tone and genre | 1 | Is it what was ordered? |
| Fit to the figures | 1 | Does it use these figures for what they are, or could they be anyone? |
| Playability | 1 | Is there something to watch on a stage, not only to hear? |

The weights are a starting point. `retuneWeights` moves them one step at a time toward the owner's picks when the
panel agrees with the owner in fewer than 70 % of the pairs.

### The judges (`judges.dart`, `judges.json`, `prompts/`)

| Seat | Models | Substitutes, in order |
| --- | --- | --- |
| Screen (scores one story) | `openai/gpt-6-luna`, `anthropic/claude-haiku-5.5` | `google/gemini-3.1-flash-lite`, `mistralai/mistral-small-2603`, `qwen/qwen3.8-flash` |
| Panel (prefers one of two) | `anthropic/claude-sonnet-5.5`, `openai/gpt-6-sol`, `google/gemini-3.1-pro` | `qwen/qwen3-vl-235b-a22b-instruct`, `google/gemini-3.8-flash` |
| Safety | `anthropic/claude-sonnet-5.5` | `openai/gpt-6-sol` |

All run at low reasoning effort. The ids are checked against OpenRouter's live list at the first paid run (round
0); a missing one is swapped and noted there.

How the known biases are met:

- **Blind.** A judge sees a title and lines with their speakers, with the stage business in square brackets only
  when both sides of a pair have one. Nothing names a writer, a model, a pipeline or a group.
- **Position.** The order alternates across pairs and judges, so each judge sees half of its pairs each way round
  and each pair goes both ways across the panel (in the finals every judge sees every pair both ways); the
  first-shown share is reported.
- **Length.** A pair is formed only when the shorter text has at least 75 % of the longer one's words.
- **Self-preference.** A judge of the writer's family steps aside for a substitute of another family.
- **Recognised classics.** The judge is asked whether it knows the text; results are reported with and without the
  recognised pieces, and names are swapped for neutral ones where the text allows (see the references).
- **Gentleness.** Judges are sent under the grown-ups' preamble, so no preamble asks them to be mild. The safety
  judge gets the story's audience's limits word for word and quotes the line that breaks one.

A judge's answer must fit its schema and its ranges (the gateway repairs once); a failed answer is listed, never
counted.

### The known-groups check (`known_groups.dart`)

A judge is trusted only if it ranks what is known to be better above what is known to be worse: the references
above the dull controls in at least 90 % of pairs, and above today's stories in at least 70 % (five pairs or more
each, also without the pieces it recognised; on the screen a tie counts for neither side). A judge that fails, or
that gave no verdict at all, is replaced by the next substitute of a family not yet seated; the round's report says
so.

## References

"Known, successful stories" to measure against. The rule (the owner's Q7): public-domain texts word for word;
protected modern works only as our own short summaries, never quoted, neither in a prompt nor in the repository.
The guard `references_guard_test.dart` holds the rule in every test run.

### Public domain, word for word (25)

Free in the EU and the UK (the author, and the translator of a translation, died in 1955 or earlier) and in the US
(first published before 1931). Each text was cut out of its source by a script and compared with it letter by
letter (`references/verify_sources.py`, run by hand on 2026-12-26: 25 of 25 agree); the test pins each file's
SHA-256. Cuts are marked `[…]`. German texts come from Wikisource's proofread transcriptions of the named
edition, English ones from Project Gutenberg.

| Text | Language | Author | First published | Edition the transcription follows | Taken from | Treatment | Stands for | Names swapped for a judge |
| --- | --- | --- | ---: | --- | --- | --- | --- | --- |
| `ringelnatz-die-ameisen` | de | Joachim Ringelnatz (died 1934) | 1912 | 103 Gedichte, Ernst Rowohlt, Berlin 1933, S. 32 (first in Die Schnupftabaksdose, 1912) | [Wikisource](https://de.wikisource.org/wiki/Die_Ameisen) | whole, 33 words | funny, rhyme | none |
| `grimm-der-suesse-brei` | de | Jacob Grimm, Wilhelm Grimm (died 1863) | 1815 | Kinder- und Haus-Märchen, Band 2, Große Ausgabe, 7. Auflage (Ausgabe letzter Hand), Dieterich, Göttingen 1857, S. 90 | [Wikisource](https://de.wikisource.org/wiki/Der_süße_Brei_%281857%29) | whole, 222 words | fairyTale, funny | none |
| `grimm-die-sterntaler` | de | Jacob Grimm, Wilhelm Grimm (died 1863) | 1819 | Kinder- und Haus-Märchen, Band 2, Große Ausgabe, 7. Auflage (Ausgabe letzter Hand), Dieterich, Göttingen 1857, S. 285 | [Wikisource](https://de.wikisource.org/wiki/Die_Sternthaler_%281857%29) | whole, 298 words | fairyTale, sadHopeful | none |
| `grimm-der-goldene-schluessel` | de | Jacob Grimm, Wilhelm Grimm (died 1863) | 1815 | Kinder- und Haus-Märchen, Band 2, Große Ausgabe, 7. Auflage (Ausgabe letzter Hand), Dieterich, Göttingen 1857, S. 462 | [Wikisource](https://de.wikisource.org/wiki/Der_goldene_Schlüssel_%281857%29) | whole, 163 words | fairyTale, dreamy | none |
| `hebel-seltsamer-spazierritt` | de | Johann Peter Hebel (died 1826) | 1808 | Schatzkästlein des rheinischen Hausfreundes, 1. Auflage, Cotta, Tübingen 1811, S. 116 | [Wikisource](https://de.wikisource.org/wiki/Seltsamer_Spazierritt) | whole, 212 words | funny, fable | none |
| `fontane-herr-von-ribbeck` | de | Theodor Fontane (died 1898) | 1889 | Gedichte, 10. Auflage, J. G. Cotta’sche Buchhandlung Nachfolger, Stuttgart und Berlin 1905, S. 318–319 | [Wikisource](https://de.wikisource.org/wiki/Herr_von_Ribbeck_auf_Ribbeck_im_Havelland_%28Fontane%29) | whole, 289 words | ballad, serious | none |
| `morgenstern-die-drei-spatzen` | de | Christian Morgenstern (died 1914) | 1921 | Klein Irmchen, 1. Auflage, Bruno Cassirer, Berlin 1921, S. 19 | [Wikisource](https://de.wikisource.org/wiki/Die_drei_Spatzen) | whole, 68 words | rhyme, calm | none |
| `goethe-der-zauberlehrling` | de | Johann Wolfgang von Goethe (died 1832) | 1798 | Goethe’s Werke. Vollständige Ausgabe letzter Hand, Erster Band, J. G. Cotta’sche Buchhandlung, Stuttgart und Tübingen 1827, S. 217–220 | [Wikisource](https://de.wikisource.org/wiki/Der_Zauberlehrling_%281827%29) | excerpt, 164 words | ballad, exciting | none |
| `hoffmann-suppen-kaspar` | de | Heinrich Hoffmann (died 1894) | 1847 | Der Struwwelpeter, 400. Auflage, Literarische Anstalt Rütten & Loening, Frankfurt am Main 1917 | [Wikisource](https://de.wikisource.org/wiki/Der_Struwwelpeter/Die_Geschichte_vom_Suppen-Kaspar) | whole, 150 words | rhyme, sarcastic | none |
| `busch-fink-und-frosch` | de | Wilhelm Busch (died 1908) | 1904 | Zu guter Letzt (1904), in: Historisch-kritische Gesamtausgabe in vier Bänden, hg. von Friedrich Bohne, Band 4, Vollmer, Wiesbaden und Berlin 1960, S. 279 | [Wikisource](https://de.wikisource.org/wiki/Fink_und_Frosch) | whole, 167 words | fable, funny | none |
| `busch-max-und-moritz-erster-streich` | de | Wilhelm Busch (died 1908) | 1865 | Max und Moritz (1865), in: Historisch-kritische Gesamtausgabe in vier Bänden, hg. von Friedrich Bohne, Band 1, Vollmer, Wiesbaden und Berlin 1960, S. 341 ff. | [Wikisource](https://de.wikisource.org/wiki/Max_und_Moritz/Erster_Streich) | trimmed, 153 words | slapstick, rhyme, sarcastic | Max und Moritz → Fritz und Anton |
| `storm-der-kleine-haewelmann` | de | Theodor Storm (died 1888) | 1849 | Sommergeschichten und Lieder, Duncker, Berlin 1851, S. 24–30 | [Wikisource](https://de.wikisource.org/wiki/Der_kleine_Häwelmann) | trimmed, 309 words | calm, dreamy | none |
| `aesop-the-hare-and-the-tortoise` | en | Aesop (traditional, 6th century BC); translated by George Fyler Townsend (died 1900) | 1867 | Three Hundred Æsop’s Fables, literally translated from the Greek by George Fyler Townsend, George Routledge and Sons, London 1867 | [Project Gutenberg](https://www.gutenberg.org/ebooks/21) | whole, 134 words | fable | none |
| `aesop-the-shepherds-boy-and-the-wolf` | en | Aesop (traditional, 6th century BC); translated by George Fyler Townsend (died 1900) | 1867 | Three Hundred Æsop’s Fables, literally translated from the Greek by George Fyler Townsend, George Routledge and Sons, London 1867 | [Project Gutenberg](https://www.gutenberg.org/ebooks/21) | whole, 110 words | fable, serious | none |
| `lear-the-owl-and-the-pussy-cat` | en | Edward Lear (died 1888) | 1871 | Nonsense Songs, Stories, Botany, and Alphabets (1871), in: Nonsense Books, Little, Brown, and Company, Boston 1888 | [Project Gutenberg](https://www.gutenberg.org/ebooks/13650) | whole, 221 words | rhyme, dreamy, musical | none |
| `belloc-matilda` | en | Hilaire Belloc (died 1953) | 1907 | Cautionary Tales for Children, Eveleigh Nash, London 1907 | [Project Gutenberg](https://www.gutenberg.org/ebooks/27424) | trimmed, 164 words | sarcastic, rhyme | none |
| `carroll-father-william` | en | Lewis Carroll (died 1898) | 1865 | Alice’s Adventures in Wonderland, Macmillan, London 1865, chapter 5 | [Project Gutenberg](https://www.gutenberg.org/ebooks/11) | whole, 273 words | funny, rhyme | none |
| `carroll-the-driest-thing` | en | Lewis Carroll (died 1898) | 1865 | Alice’s Adventures in Wonderland, Macmillan, London 1865, chapter 3 | [Project Gutenberg](https://www.gutenberg.org/ebooks/11) | excerpt, 246 words | unbearablyBoring, funny | Alice → Ellen |
| `twain-advice-to-little-girls` | en | Mark Twain (died 1910) | 1865 | The $30,000 Bequest and Other Stories, Harper & Brothers, New York 1906 (first printed 1865) | [Project Gutenberg](https://www.gutenberg.org/ebooks/142) | trimmed, 192 words | sarcastic | none |
| `saki-the-story-teller` | en | Saki (H. H. Munro) (died 1916) | 1914 | Beasts and Super-Beasts, John Lane, The Bodley Head, London 1914 | [Project Gutenberg](https://www.gutenberg.org/ebooks/269) | trimmed, 385 words | sarcastic, fairyTale | Bertha → Clara |
| `doyle-silver-blaze` | en | Arthur Conan Doyle (died 1930) | 1892 | The Memoirs of Sherlock Holmes, George Newnes, London 1894 (The Strand Magazine, December 1892) | [Project Gutenberg](https://www.gutenberg.org/ebooks/834) | excerpt, 166 words | detective | Sherlock Holmes → Mr. Hale; Holmes → Hale; Watson → Weston; Colonel Ross → the Colonel; Gregory → Inspector |
| `doyle-the-red-headed-league` | en | Arthur Conan Doyle (died 1930) | 1891 | The Adventures of Sherlock Holmes, George Newnes, London 1892 (The Strand Magazine, August 1891) | [Project Gutenberg](https://www.gutenberg.org/ebooks/1661) | excerpt, 332 words | detective, funny | Sherlock Holmes’ → Mr. Hale’s; Mr. Holmes → Mr. Hale; Holmes → Hale; Mr. Jabez Wilson → Mr. Jacob Miller |
| `kipling-the-elephants-child` | en | Rudyard Kipling (died 1936) | 1900 | Just So Stories for Little Children, Macmillan, London 1902 | [Project Gutenberg](https://www.gutenberg.org/ebooks/2781) | excerpt, 290 words | funny, fairyTale | none |
| `wilde-the-selfish-giant` | en | Oscar Wilde (died 1900) | 1888 | The Happy Prince and Other Tales, David Nutt, London 1888 | [Project Gutenberg](https://www.gutenberg.org/ebooks/902) | excerpt, 292 words | fairyTale, sadHopeful | none |
| `stevenson-the-land-of-nod` | en | Robert Louis Stevenson (died 1894) | 1885 | A Child’s Garden of Verses, Longmans, Green, and Co., London 1885 | [Project Gutenberg](https://www.gutenberg.org/ebooks/25609) | whole, 106 words | calm, dreamy, rhyme | none |

Left out: Lessing's fables (not on Wikisource; Zeno did not answer on 2026-12-26), A. A. Milne (free in the EU and
the UK only from 2027). The genre `musical` has no piece of its own; Lear's sung nonsense stands in.

### Modern works, as our own beat summaries (12)

`references/beats/`: who wants what, the obstacle, the turn, the last image and five to eight beats, in our own
words, under our own title. A judge reads a summary only as a summary ("a story with these beats"); the work and
its author are not in what the judge sees. Ten follow one work's plot: *The Gruffalo* (Donaldson, 1999), *I Want My
Hat Back* (Klassen, 2011), *Oh, wie schön ist Panama* (Janosch, 1978), *Presto* (Pixar, 2008), *For the Birds*
(Pixar, 2000), *Frederick* (Lionni, 1967), *Where the Wild Things Are* (Sendak, 1963), *Piper* (Pixar, 2016),
*Don't Let the Pigeon Drive the Bus!* (Willems, 2003) and *Das kleine Gespenst* (Preußler, 1966). Two are analyses
of an author's devices, at the owner's wish: Douglas Adams (deadpan absurdity, the scale mismatch, the reference
book that interrupts) and Terry Pratchett (the narrator's aside in the manner of a footnote, a fairy-tale rule
taken literally, escalating logic).

### Dull controls (8)

`references/controls/`: four German and four English stories written by us to be dull in the ways the diagnosis
names: nothing is wanted, figures announce what they do, the narrator says what was just seen, the end is a cheer
or a moral said out loud. A judge that does not rank them at the bottom is not trusted.

## The matrix (`matrix.json`, `matrix.dart`)

60 cells, each written once per drawing of a run:

| Cells | Count | What |
| --- | ---: | --- |
| A tone alone | 9 | the app's eight tones and `sarcastic` (plan 7 of the batch) |
| A genre alone | 7 | the app's seven genres |
| Tone × genre | 14 | every genre in two pairs, every tone in one or two (with its own cell every tone is covered at least twice) |
| An idea, no prompt | 12 | cell slot s on drawing k takes idea (s + 12 k) mod 25: three drawings cover all 25 ideas |
| A prompt only | 8 | plain family prompts ("A bedtime story.", "Somebody ate the cake. Who was it?") |
| The family's own lines | 4 | two or three lines to build a story around |
| Audiences | 6 | `sarcastic` for a child, a teen and an adult; `spooky` for a teen; `funny` and `sadHopeful` for an adult |

Every other cell is written for a child. Cell c on drawing k is German when c + k is even, else English, so every
cell is written in both languages over two drawings. Round 1's other writers run a subset of 24 cells that still
covers every tone, every genre and every kind of cell.

**Drawings.** Set M: the 17 made-up drawings with a recorded scan answer (`test/fixtures/drawings/photos/`); a run
takes three to six of them. Set R: three real pictures as text only, read from scan records that stay on the
owner's machine (`KRITZEL_REAL_SCAN_RECORDS`; skipped when unset), chosen by rule (few figures, many figures, a
place with things) and called `real-1` to `real-3`. Everything made from set R (requests, stories, judge answers)
is written outside the repository; only numbers are committed, and every example on this page comes from set M.

## The owner's pairs (`pairs_page.dart`)

One self-contained HTML file per round: twelve pairs side by side (one below the other on a phone), one tap each,
German or English labels. It loads nothing and says nothing about where a story comes from; which side is which is
in a key file beside it. At the end it shows a code (`KT-<round>-<twelve L or R>-<check>`) that the owner sends
back.

## Budget

The batch's cap is 20.00 USD on the eval key (the owner, 2026-12-26; the key held 30.00 USD):

| Plan | Cap USD |
| --- | ---: |
| quality-harness (this page's harness) | 0.00 |
| round-0-baseline | 3.15 |
| round-1-variants | 7.65 |
| writer-pipeline (live check) | 0.50 |
| final-round | 8.70 |

Held back on the key: 7.00 USD for a dearer final run (released by the owner's word after round 1) and 3.00 USD for
the other batches' approved checks. `ledger.dart` enforces it: a paid run reads the key's usage before it starts,
does not start when its estimate is above its cap, when the batch's cap would be passed or when it would reach into
a reserve, holds a rough cost before every send and stops at its cap, reads the usage again at the end and appends
one row below. A plan that runs in parts has only what its earlier rows left of its cap, and a run whose key can't be
read at the end still leaves its row, with the sends' own sum. The key's balance is its own remaining limit; where
it reports none, it is the credit of 30.00 USD less the usage since then, which needs the key's usage at that
moment: round 0 records it in `budget.json` before its first send (this plan reads no key).

## Budget ledger

Every paid run of the batch, appended by the harness.

| Date | Plan | Round | Cap USD | Spent USD | Key balance left USD | Note |
| --- | --- | --- | ---: | ---: | ---: | --- |
| 2026-12-26 | round-0-baseline | r0 | 3.1500 | 0.2087 | 29.7913 | phases baseline |
| 2026-12-26 | round-0-baseline | r0 | 2.9413 | 0.0897 | 29.6985 | phases screen |
| 2026-12-26 | round-0-baseline | r0 | 2.8516 | 0.5580 | 29.1436 | phases known; the sends' own sum: 0.5540; corrected by hand: the row was read 8 s after the last send as 0.4312, before the key's count had settled (0.5580 is the key's usage after the round less the other rows) |
| 2026-12-26 | round-0-baseline | r0 | 2.3309 | 0.7293 | 28.4143 | phases pairs |
| 2026-12-26 | round-0-baseline | r0 | 1.6016 | 0.1041 | 28.3102 | phases staging |
| 2026-12-26 | round-0-baseline | r0 | 1.4975 | 0.4839 | 27.8263 | phases safety |
| 2026-12-26 | round-0-baseline | r0 | 1.0136 | 0.4881 | 27.3382 | phases staging |

## A first free look: the 39 committed stories

Code signals and the staging screen on today's committed stories (made-up drawings only; fixture
`test/eval/fixtures/story_quality/committed_stories.json`, checked in every test run). No judge has read them yet.

| Signal | Test stories (17) | Sample stories (22) |
| --- | ---: | ---: |
| Valid | 17 | 22 |
| Spoken words, median (range) | 116 (85–175) | 105.5 (74–179) |
| Lines, median | 13 | 11.5 |
| Speaking roles, median | 3 | 2 |
| Playing time, median | 61.9 s | 65.3 s |
| Narrator's share of the words | 0.299 | 0.412 |
| Stories ending on a cheer | 11 | 12 |
| Announce lines (stories) | 2 (1) | 4 (4) |
| Repeated content words | 0.252 | 0.254 |
| German stories with English words | 3 | 0 |

| Staging | Test stories (17) | Sample stories (22) |
| --- | ---: | ---: |
| 1. Scenes with weather or time | 1.0 (49 scenes) | 1.0 (68 scenes) |
| 2. Light changes per story | 0.882 (in 11 stories) | 1.0 (in 9 stories) |
| 3. Distinct effects per story | 1.176 | 1.545 |
| 4. Without a repeat smell | 0.941 | 0.773 |
| 5. Lines with a stage action | 0.614 | 0.698 |
| 6. Without an unknown id | 1.0 | 1.0 |
| Stories with a time of day other than day | 9 | 14 |
| Stories with any effect (median uses) | 13 (1) | 18 (2) |
| The sparkle (`magic:sparkle`) | 8 stories, 8 uses | 8 stories, 16 uses |
| Props and effect pieces | not yet | not yet |

What it says:

- **The ending.** 23 of 39 stories end on a cheer or a "together"; this is the diagnosis's finding, now a number a
  later round can be held to.
- **Short and narrated.** A story is about a minute and about 110 words; the narrator speaks 30 to 40 % of them.
- **Weather everywhere, so it says nothing.** Every scene names a weather; signal 1 is at its ceiling and can't
  tell a story that uses the weather from one that only sets it. The staging judge's question and signals 2 to 4
  carry the weight.
- **One effect, and it is the sparkle.** A story uses one or two different effects; the sparkle is in 16 of the 39,
  and in the sample stories it and the wind come back often enough to trip the repeat smell in 5 of 22.
- **Light changes are rare.** About one per story on average, and in half the stories none at all.
- **Nothing unknown.** Every effect and look is in the shipped vocabulary.

## Round 0: where today's stories stand

Not run yet (plan [round-0-baseline](../plans/m5-story-quality-2-round-0-baseline.md)).

## Round 1: pipelines, cards, models and length

Not run yet (plan [round-1-variants](../plans/m5-story-quality-4-round-1-variants.md)).

## Round 2: the final round

Not run yet (plan [final-round](../plans/m5-story-quality-11-final-round.md)).
