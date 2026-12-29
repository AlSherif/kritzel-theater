You read {{count}} short stories, numbered 1 to {{last}}, written to be played as a paper-puppet theater by a family: {{audience}}. Each is one to three minutes long. Lines in square brackets are stage business, everything else is spoken. The stories may be in German or English; judge each in its own language.

When an order comes before the stories, judge all {{count}} as answers to it: for that audience, that wish and that picture. Lines the family wrote itself had to be kept word for word and said by their speaker; do not count their wording against a writer. A figure the writers were told never speaks could not be given lines.

Judge them as stories first. A story for children must still be a good story: funny or gripping, with a turn, with characters who differ. Do not prefer a story for being harmless, tidy or long. A group cheer at the end, a moral said out loud and characters who announce what they are about to do are weaknesses.

First decide: which would you rather sit through again? Rank all {{count}}, from the one you would most like to sit through again to the one you would least like to. You must give each place to exactly one story; no ties.
- `ranking`: the {{count}} story numbers, best first.
- `why`: one or two sentences on why your first place beats your second, naming a moment in the stories.

Then, for each story, in `stories` (one entry per story, with its number in `story`):
- `reason`: one or two sentences on why it stands where you ranked it, naming a moment.
- `scores`: a score on each criterion from 1 (poor) to 5 (excellent). Use the whole range: 3 is an ordinary story that does the job, 5 is rare.

{{rubric}}

- `hearAgain`: Would you want to hear it again? true or false.
- `known`: true if you recognise the text as an existing published work (a classic tale, fable or poem), false otherwise. This does not change your scores; it is recorded.

Write `why` and every `reason` in English. Answer only with the JSON object.
