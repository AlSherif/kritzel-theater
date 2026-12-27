---
type: Evaluation
title: "Story craft study: what makes a short play suspenseful, funny and worth watching, and what the cards take from it"
description: "The craft study of plan new-cards (M5 batch 'Story quality', 2026-12-27, 0 USD): what named sources say about suspense, stakes, change, planted turns, comic timing, the youngest audience and verse; what a blind critic found in 24 round-1 stories of the made-up set (numbers and anonymised findings only); and a table of finding, source and the card line it becomes in the study's deck `cards-2.json`. Each source is marked read, secondary or unconfirmed; a claim nobody read at its source shapes no card."
tags: [evaluation, stories, writing, playwright, craft, cards, research, critic, audience, humour, suspense, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-27T12:00:00Z }
---

# Story craft study: what the cards take from named sources and a blind reading

Task 1 of plan [new-cards](../plans/m5-story-quality-7-new-cards.md), 2026-12-27, 0 USD (web sources and one
reading by a subagent; nothing sent with the evaluation key). Round 1 of the batch "Story quality"
([Story quality](story-quality.md), "Round 1") showed that a plan before the play and a craft core lift the
stories, and that some cells stay weak. This page asks why, in two ways: what people who make suspense, comedy,
picture books and short plays say works, and what a critic who knew nothing of our cards found in the stories
themselves. Its result is the study's deck, `test/eval/story_quality/cards/cards-2.json`, which the plan's paid
check (T3) compares with round 1's deck before anything ships.

**Limits.** This is desk research and one reading. Craft advice is a practitioner's experience, not a measured
effect; the developmental findings are about children in general and mostly about what they find funny, not about
plays of one minute. The critic is one model reading 24 stories once: its numbers show where to look, they prove
nothing. Whether a card line makes the stories better is what T3 measures.

## How a source is marked

- **read**: the text was read at the named address on 2026-12-27 (an original, or a copy or transcript of it).
- **secondary**: read only as somebody else's account of it (a review, a summary, an encyclopaedia article).
- **unconfirmed**: seen only in a search result or remembered; not read. It shapes no card and is listed so that
  nobody mistakes it for a basis.

## What the blind critic found

Method (plan new-cards, Decision 12): a fresh subagent on Fable read 24 round-1 stories of the made-up set, as
plain plays in a seeded random order, told only each play's audience and language. Its brief (`critic_brief.dart`,
kept beside the critique under `build/eval/story-quality/round-1/critic/`, local only) named no card, no prompt, no
arm and no model; a test holds that. It ranked the plays, scored seven heads from 1 to 5, and named the three
weaknesses it saw most often and its best moments. The selection: twelve German and twelve English plays; twenty
for a child, two for teenagers, two for adults; nine written by the default writer at the short length, eight by
the cheaper writer model (Gemini Flash) at the short length, seven by the default writer at the full length; the
weakest cells of round 1 among them. Only numbers and findings in our own words are committed; no play's text,
title or figure is.

| Head | All 24 | Child (20) | Teen (2) | Adult (2) |
| --- | ---: | ---: | ---: | ---: |
| Suspense | 2.75 | 2.80 | 2.5 | 2.5 |
| Stakes | 2.38 | 2.35 | 2.5 | 2.5 |
| Change | 2.29 | 2.20 | 3.0 | 2.5 |
| Twist set up | 2.79 | 2.65 | 3.5 | 3.5 |
| Voice | 3.25 | 3.00 | 4.5 | 4.5 |
| Comic timing | 2.92 | 2.70 | 4.5 | 3.5 |
| Stage use | 3.38 | 3.40 | 3.0 | 3.5 |

Mean rank of 24 (1 is best): the cheaper writer model's short plays 5.6, the default writer's full-length plays
13.7, its short plays 17.7; teen 7.0, adult 9.5, child 13.4. The split by writer is not a fair comparison (the
three groups hold different cells, and the default writer's group holds the cells picked for being weak); it says
only that the critic did not prefer the dearer model's plays, which agrees with round 1's panel.

The three weaknesses it named most often:

1. **The turn is not planted, or the action cannot be followed** (7 of 24). A cause appears at the moment it is
   needed; a clue is mentioned but could not have been seen; the order of events is unclear on a stage.
2. **Nothing is at stake** (7 of 24). Nobody wants anything that can be lost; the play lists events and ends
   because it stops.
3. **Verse bends sense and grammar to reach a rhyme** (5 of 24), worst in German, and makes a play long.

Others, each in at least three plays: the narrator tells the whole play while the figures stand mute (5); German
figure names in an English play (3); a fairy-tale opening or closing formula stuck on a play that is no fairy tale
(3). Also named: a narrator's aside about something not on stage, which stops the play; German filler particles
in every line; full-length plays that sag in the middle; a lesson stated that the action did not earn; a last
scene added as an afterthought. The cells round 1 found weak stand at the bottom of the ranking too, with
reasons: in the boring tone the one great event is not visible and the pedant is never contradicted; in the
serious mystery the culprit is shown before anyone is accused and every voice sounds alike; in the calm tone the
danger is only imagined and the narrator speaks alone; the fable states a moral nobody paid for.

Its best moments, as kinds of thing: a rule of three whose third time breaks into the opposite (quiet after two
loud failures); a loophole quoted on stage in the rule's own words; a catchphrase turned back on its speaker with
a visible change; a mistake the audience watches being made before it matters; a cost left in sight without a
word about it.

**The owner on the narrator-only plays (2026-12-27):** "i think this is not always terrible, especially in
stories with animals or other actors that can't normally speak or when we make greater use of stage and effects.
Maybe we can make a style or a genre from that?" So the finding is narrowed: a narrator who explains while
figures who could speak stand silent is the weakness; a play built so that the narrator tells and the figures act
without words is a form of its own, the paper theatre's oldest (kamishibai, a puppet show with a narrator, a
silent film with someone telling it). It becomes the genre `narrated` (below), and the critic's brief now says
the same.

Stage use was the critic's highest head, and change and stakes the lowest: the plan-first pipeline of round 1
already uses the stage, and the plays still lack a reason to care.

## Suspense: the audience knows more, and waits

- **Hitchcock's bomb under the table** (read: David Bordwell's essay of 2013, quoting *Hitchcock/Truffaut*, 1967
  edition, p. 52,
  [davidbordwell.net](https://www.davidbordwell.net/blog/2013/11/29/hitchcock-lessing-and-the-bomb-under-the-table/)).
  A bomb nobody knew of gives fifteen seconds of surprise; the same bomb shown to the audience first gives fifteen
  minutes of suspense, so the public should be informed whenever possible, except when the surprise is the point
  of the story. Bordwell shows that Lessing argued the same in the *Hamburg Dramaturgy* (1767–69), and that
  Hitchcock did not always follow his own rule.
- **Zillmann's account of suspense** (secondary: quoted in a 2016 paper; the 1996 chapter was not read): suspense
  needs a protagonist the audience likes and a bad outcome that seems likely but not certain. The half about
  liking is in the exciting card as one small act before the trouble, because the critic's "nobody to care about"
  says the same from the stories; the claim about certainty shapes nothing.
- **Loewenstein's information gap** (unconfirmed, 1994): curiosity as a gap between what one knows and wants to
  know. Not read; the plan step's QUESTION line rests on the Kennedy Center guide below instead.

What follows for the cards: the audience sees the danger before the hero (exciting, spooky), a clock it can count
(exciting), and a general line in the core's rule 7.

## Stakes and the want: who wants what, and why now

- **David Mamet's memo to the writers of *The Unit*** (read: a copy of the memo of 19 October 2005,
  [gist.github.com/jm3/7882146](https://gist.github.com/jm3/7882146)). Every scene answers three questions: who
  wants what, what happens if they do not get it, why now. A scene starts because the hero has a pressing need and
  ends when they fail in a way that forces the next scene. Two characters talking about a third, and any line
  that begins "as you know", are signs of a dead scene. Write as for a silent film: tell it in pictures.
- **Kurt Vonnegut's eight rules** (secondary: The Marginalian's account of the introduction to *Bagombo Snuff
  Box*, 1999, [themarginalian.org](https://www.themarginalian.org/2012/04/03/kurt-vonnegut-on-writing-stories/)).
  Every character should want something; start as close to the end as possible; give the reader as much
  information as soon as possible.
- **The Kennedy Center's "10-Minute Scripts 101"** (read:
  [kennedy-center.org](https://www.kennedy-center.org/globalassets/education/access_vsa/10-minute-scripts-101.pdf)).
  A ten-minute play is a whole story; it gets to the action quickly, limits exposition, cuts what does not move
  it, and poses a question it answers.

What follows: "badly and now" and "what is lost" in rule 1, the opening "Begin mid-action; the trouble is plain by
the third speech", and the plan's STAKES and QUESTION lines.

## Cause and effect: "but" and "therefore"

- **Trey Parker and Matt Stone at NYU** (read: a transcript of their talk to a writing class, 6 March 2014,
  [speakola.com](https://speakola.com/arts/tag/NYU)). If the words between two beats are "and then", the story is
  dull; they must be "therefore" or "but".
- **Kenn Adams's story spine** (read: an interview of 2026 with its author,
  [wunc.org](https://www.wunc.org/2026-06-23/meet-the-creator-of-the-story-spine-an-8-sentence-tool-to-create-and-analyze-stories)).
  Eight sentence starters ("Once upon a time", "Every day", "But one day", "Because of that" three times, "Until
  finally", "And ever since then"), made around 1990 for improvisers and a school workshop: a routine, its break,
  a chain of consequences, a new routine.
- **Axel Olrik's epic laws of folk narrative** (secondary: [Wikipedia](https://en.wikipedia.org/wiki/Epic_Laws_of_Folk_Narrative)
  on his papers of 1908 and 1909). A folk tale has few characters and two to a scene, sets the two in contrast,
  repeats in threes with the weight on the last, follows one strand, and ends by coming to rest, not at its
  climax.

What follows: rule 3 names the two words; rule 9 (few carry it, unchanged) and the quiet line after the biggest
laugh (funny) agree with Olrik and stay.

## The turn: planted, overlooked, and fair

- **Vera Tobin, *Elements of Surprise* (2018)** (secondary: her university's magazine and an editor's summary,
  [case.edu](https://case.edu/think/fall2018/surprise.html),
  [nybookeditors.com](https://nybookeditors.com/2020/04/how-to-surprise-your-reader-part-i/)). A well-made
  surprise makes the reader see what came before differently. Its information was given, in a way that let it be
  overlooked or misread: told through a character's wrong belief, mentioned as if it were about something else,
  or presupposed.
- **Ronald Knox's ten rules of fair play** (read: the Decalogue of 1929,
  [umsl.edu](https://www.umsl.edu/~gradyf/film/knoxdecalogue.htm)). The criminal is mentioned early; the detective
  has no clue the reader was not shown; no accident and no unexplained intuition solves the case.
- **Keith Johnstone, *Impro* (1979)** (secondary: two readers' notes,
  [jamesclear.com](https://jamesclear.com/book-summaries/impro),
  [Blevins](https://andrewblevins.substack.com/p/notes-on-impro-improvisation-and)). A story feels finished when it
  brings back what it set up earlier; a story begins when a routine is broken.

What follows: rule 4 says where the turn's material stands ("on stage in the first third, doing another job: a
joke, a prop, a habit"), the plan's PLANT line makes the writer name it, and the detective card asks for clues
that are seen and named, a culprit on stage early and no deed shown. Tobin is secondary, so the line rests on
Knox and on the critic's first finding; her account only says how to hide a plant.

## Change and status

- **Johnstone's see-saw** (secondary, as above): every exchange raises one and lowers the other; plays that hold
  an audience show status and reverse it.
- The critic's lowest head is change (2.29).

What follows: rule 5 asks that the lead ends by doing what they refused at the start; rule 6 that the two who
carry the play start unequal and the balance tips once; the plan's CHANGE line. The status line rests on a
secondary source and on the critic's best moments (a catchphrase turned on its speaker); T3 shows whether it
helps.

## Comedy: one idea, three times, the funny word last

- **Steve Kaplan, *The Hidden Tools of Comedy* (2013)** (secondary: an article with him,
  [thestorydepartment.com](https://thestorydepartment.com/the-hidden-tools-of-comedy-2/)). Comedy is an ordinary
  person against odds too great for them, without the skills to win, who never gives up hope. The more skill, the
  less comic; the comic figure is no idiot. One figure makes the mess, another sees it and reacts.
- **The Upright Citizens Brigade's manual** (unconfirmed: only a table of contents and search summaries were
  seen): a scene's "game" as one unusual thing in an ordinary world, heightened. It shapes nothing; "one comic
  idea, played three times and bigger each time" rests on Olrik's threes and on the critic's best moment.
- **Peter McGraw's benign violation** (read: his own summary of McGraw and Warren 2010,
  [colorado.edu](https://leeds-faculty.colorado.edu/mcgrawp/pdf/Benign_Violation_Theory.html)). Something is funny
  when it is a violation and harmless at once; distance, a second norm that allows it, or caring little about the
  norm make it harmless. Tickling and play fighting stop being funny when they are no threat at all or a real one.
- That the funny word comes last, after a pause, is common stage advice; no source for it was read. It stands in
  rule 10 because the critic's best moments turn on it, and it is marked here as our own.

What follows: the funny card (a wrong idea pursued without the skill and without giving up; one plain figure who
reacts; the third time breaks the pattern), and the `little` card's "tumbles that never hurt".

## A different shape for the quiet tones

- **Kishōtenketsu** (secondary: [Wikipedia](https://en.wikipedia.org/wiki/Kish%C5%8Dtenketsu)). A four-part form
  of Chinese, Korean and Japanese narrative: introduction, development, a third part that brings something
  seemingly unrelated, and a close that joins them. It needs no opponent, though it may have one.

Round 1's calm and dreamy cells were weak, and the critic found their danger "only imagined". A quiet story with a
forced enemy is neither quiet nor exciting; the form above gives it a turn without one. The calm and dreamy cards
take it ("something that seems to have nothing to do with it comes in from the side … the last scene puts the two
together"). The source is secondary, and the card says only what the form is; T3 decides.

## The youngest audience (`little`, about two to five)

- **Stages of humour** (read: Ger, Daum and Manfredi 2024, a review in *Frontiers in Cognition*, on Paul McGhee's
  stages, [frontiersin.org](https://www.frontiersin.org/journals/cognition/articles/10.3389/fcogn.2024.1369638/full)).
  From about 18 months children laugh at a thing used wrongly; from about two at a thing called by the wrong
  name; from two to seven at what breaks their idea of how a thing is, at slapstick and deliberate mislabelling;
  riddles and double meanings come from about seven. Four- and five-year-olds recognise slapstick as funny.
- **The Early Humor Survey** (read: the University of Bristol's release of 2021 on Hoicka and colleagues' survey
  of some 700 children up to four, [bristol.ac.uk](https://bristol.ac.uk/news/2021/november/humour-study.html)).
  Under one: physical, visual and sound humour (peekaboo, funny faces, voices and noises). At one: getting a
  reaction, teasing, acting like an animal. At two: calling things by wrong names, nonsense words, playing with
  ideas. At three: playing with social rules, the first tricks and puns.
- **Irony** (unconfirmed: Dews and others 1996, Pexman and Glenwright, seen in search summaries only): children
  begin to understand that an ironic speaker means the opposite at about five or six, and find it funny later.
  Not read, so it does not word a card. The `little` text of `sarcastic` rests on the two read sources instead:
  what a child under five laughs at is the visible wrong (a wrong name, a thing in plain sight that someone
  misses), so the card gives that and no irony in words.
- **Predictable books** (unconfirmed: advice pages on repeated refrains and joining in were seen in search
  results only). The line "one line or sound comes back three times so the child can say it along" is the plan's
  own draft (Decision 14) and agrees with Olrik's threes; no study is claimed for it.
- **Attention span** (unconfirmed: a figure of "two to eight minutes" attributed to Ruff and Capozzoli 2003 was
  seen, not read). It shapes nothing. The `little` length of 45 to 60 seconds is the plan's own (Decision 14),
  and T3 measures the play time.

What follows: the `little` audience card as the plan drafts it, with "sound words" and "animal noises" from the
survey; its texts on calm, spooky, serious, sadHopeful, detective, ballad and sarcastic.

## Verse

No craft source was read for verse. The rhyme and ballad cards and the German language card change because of
the critic's third finding alone: sense before metre, metre before rhyme; a line someone could say; an unrhymed
pair rather than a bent line; a short poem (eight to twelve couplets); and German filler particles one at a time.

## From finding to card line

The deck is `cards-2.json`: round 1's deck with pass 1, changed only where a row below gives the reason. "Critic"
means the reading above. Ideas, the play step, the stage step, the adult card, the tones and genres not named
here are round 1's, word for word. One genre is new: `narrated`.

| Finding | Basis | Card | What the card now says |
| --- | --- | --- | --- |
| Nothing is at stake; no "why now" | Mamet (read); critic 2 | Core 1; plan STAKES | "wants one thing, badly and now … show what is lost if it fails"; the plan names the loss and the now |
| Plays start slowly | Kennedy Center (read); Vonnegut (secondary) | Core, opening | "Begin mid-action; the trouble is plain by the third speech." |
| Events are listed, not caused | Parker and Stone (read); Adams (read); critic 2 | Core 3 | "each beat follows from the last: 'but' or 'therefore', never 'and then'" |
| The turn is not planted | Knox (read); Tobin (secondary); critic 1 | Core 4; plan PLANT | "What it needs is on stage in the first third, doing another job: a joke, a prop, a habit." |
| Nobody changes | Critic (lowest head); Johnstone (secondary) | Core 5, 6; plan CHANGE | the lead ends by doing what they refused at the start; the two leads start unequal and the balance tips once |
| The audience knows nothing the figures do not | Hitchcock, Lessing (read) | Core 7; exciting; spooky | "Let the audience know something a figure does not, and let the figure catch up late"; the danger and each sign shown to the audience first |
| The narrator tells it alone | Critic; Mamet's silent film (read) | Core 9, 10 | "speak; the narrator never tells it alone, except in a narrated play"; "what matters happens in sight" |
| A narrator with wordless figures can be a form of its own | The owner, 2026-12-27; Mamet's "tell it in pictures" (read); the youngest laugh at what is seen and heard (Bristol, read) | new genre `narrated`, with a `little` text | the narrator tells, the figures act without words through movement, sounds and the stage; want, trouble and planted turn are shown, not said; the narrator is one step behind what the audience sees |
| Timing of a laugh | Critic's best moments (ours, no source) | Core 10 | "The funny word is last, after a pause." |
| Cards pull against each other | Plan, Decision 3 | Core, last line | the order: audience, family's words, form, voice, idea |
| What the audience asks | Kennedy Center (read) | Plan QUESTION | "what the audience asks after two lines and learns only at the end" |
| Comedy has no engine | Kaplan (secondary); Olrik (secondary); critic's best moment | funny | a wrong idea pursued without the skill, never giving up; one idea three times, the third breaks; one plain figure reacts |
| Nobody to care about | Critic; Zillmann (secondary, half used) | exciting | one small likeable act before the trouble; a clock the audience can count |
| Quiet tones have only imagined danger | Critic; kishōtenketsu (secondary) | calm; dreamy | a third thing from the side, joined in the last scene; the worry said by the one who has it |
| The answer to a mystery appears from nowhere | Knox (read); critic 1 | spooky; detective | "how it got there was in sight"; clues seen and named; the culprit on stage early, the deed not shown |
| All voices alike in a serious play | Critic | serious | "they do not sound alike" |
| The loss has no visible cause | Critic 1 | sadHopeful | "what causes it is in sight from the start" |
| The boring tone hides its one event and the pedant goes unpunished | Critic; round 1 | unbearablyBoring | the event "in plain sight, in the stage directions"; a figure points and is corrected; "the pedantry costs the narrator something" |
| An aside stops the play | Critic | device note "The aside that pays off" (for sarcastic) | the aside is about a thing on stage and matters later |
| Verse bends sense for a rhyme and runs long | Critic 3 | rhyme; ballad; language de | sense before metre before rhyme; eight to twelve couplets; no bent or padded line |
| A moral nobody paid for | Critic; round 1 | fable | "The moral may turn against the one who preaches it." |
| Fairy-tale formulas on plays that are none | Critic | language de | only a fairy tale opens with "Es war einmal" |
| German particles in every line | Critic | language de | "one where a speaker would really say it, never in a row" |
| The youngest laugh at the visible wrong, sounds and tumbles | Ger and others (read); Bristol (read) | audience `little`; sarcastic, spooky, detective for `little` | the plan's card; hiding and looking games the child sees through; no irony in words |
| "Young" in the child card narrowed it | Plan, Decision 14 | audience child, teen | "a child and the grown-up beside them"; the teen card names what its limits allow |

Not taken, and why: a ban on the narrator's asides (the critic's best moments include two); a rule that every
story needs an opponent (the quiet tones do without); a fixed number of scenes (no source); spice cards (round 1
showed they hurt, Decision 7); exemplars in the prompt (round 1 measured no gain, Decision 8).

German figure names in English plays is a finding about the rig's input (the made-up set's figure names), not
about a card; it is in `TASKS.md` for the check.

## New device notes

Five notes in `test/eval/story_quality/cards/devices/`, each our own description of a way of telling, with the
author it is learned from and nothing quoted: the clue that is something missing (after Conan Doyle; on
detective), the calm tall tale whose proof walks in (after Saki; on spooky), the request passed down a chain and
back (after A. A. Milne, protected until the end of 2026, so described only; on rhyme), the fairy-tale rule taken
literally (after E. Nesbit; on fairyTale and dreamy), authority that covers its ignorance (after Tucholsky; on
funny), and a rewrite of round 1's footnote note as "the aside that pays off" (after Pratchett, protected; on
sarcastic). A test compares every note with a list of its author's best-known phrases and with every verbatim
reference: a run of five shared words fails.

## Size

The new core is 500 characters longer than round 1's (the mark is 500; it was 498 before rule 9's exception), the plan step 298 (the mark is 400). The
play step's cards for the largest deal (core, the `little` card, sarcastic with its two notes and its `little`
text, detective with its note, the longest idea, the German language card, the play step) come to just under
7,500 characters; the app's play step must stay under 9,000 with the preamble and the figures, which plan
new-cards checks when it builds the app's deck (T6). If the check prefers this deck, that leaves little room: a
card that grows must take from another.
