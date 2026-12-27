---
type: Evaluation
title: "Fact cards: the checking record of the 180 facts"
description: "The record behind assets/stories/playwright/facts.json (plan fact-cards, 2026-12-27, 0 USD): how the 180 facts the playwright may be given were found and checked (two pages of different organisations each, read against the final wording), every fact with its two sources, the 150 candidates that were dropped and why, the reserve, the second pass with its rewordings, and the 20 facts picked for the owner's spot check."
tags: [evaluation, stories, playwright, facts, sources, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-27T12:00:00Z }
---

# Fact cards: the checking record of the 180 facts

The record of plan [fact-cards](../plans/m5-story-quality-8-fact-cards.md), tasks T1 and T2, 2026-12-27. Cost
0 USD: web reading only, no AI request on the evaluation key, no drawing involved. The list is
`assets/stories/playwright/facts.json`; its guard is `test/features/stories/playwright/fact_cards_guard_test.dart`.

## Result

- **180 facts**, each in German and English (180 texts per language, none over 140 characters), each with two
  sources and the check date 2026-12-27. 339 candidates were drafted: 180 kept, 9 kept as a reserve, 150 dropped.
- **Audiences** (the four of the proposed plan story-audiences, PR #236): 54 facts suit
  `little` and everyone older, 124 suit `child` and older, 2 only `teen` and `adult`. So a `little` story can draw on
  54 facts, a `child` story on 178, a `teen` or `adult` story on all 180.
- **Groups** (at least six, at most 30 each): pets 8, farm animals 7, wild animals 28, sea animals 18, insects and other small animals 13, birds 12, dinosaurs 7, weather 9, sky and space 14, plants and seasons 7, vehicles 7, buildings and things 7, food 10, the body 11, knights, pirates and other history 7, music 7, colours 8.
- **Subjects:** 231 subjects in the file's synonym table, each with its English and German words and, where one
  exists, the tag that means it (`kind:cat`, `lightsource:moon`).
- **Sources:** 360 links on 143 hosts; the most used are animals.sandiegozoo.org (26), nationalgeographic.com (24), livescience.com (13), kids.nationalgeographic.com (13), scientificamerican.com (11), nationalzoo.si.edu (9), wwf.org.uk (9), nhm.ac.uk (9).

## Method

1. **Candidates.** Drafted group by group from what children draw, as hypotheses only: no candidate counted for
   anything until it was found on real pages. Pages were found with a web search (one topic per query) and from
   institutions' own fact pages (zoos, museums, space agencies, weather services, universities, science magazines).
2. **Two sources.** A script fetched each page, cut the text around the claim, and the passage was read. A fact was
   kept only when two pages of **different organisations** state it. Two hosts of one organisation count as one
   (the guard test compares the registered domain, so `kids.nationalgeographic.com` and `nationalgeographic.com`
   never pair). Wikipedia pointed to sources and is not one; no fact rests on the model's memory.
3. **Own wording.** Both language versions were written for this list; no sentence of a source is translated or
   copied. Where the two sources give different figures, the text says only what both support ("around 18 to 20
   hours", "many tonnes", "more than 160 years ago").
4. **Numbers.** No text carries a number more precise than three digits (the guard test checks it); years are
   written as "more than 160 years ago" and the like.
5. **Audiences.** A fact is marked for `little` (about 2 to 5) only when it is one short, concrete thing a
   three-year-old can picture: an animal, a sound, a size, a colour. Facts that need a concept (a planet, a
   century, a measure, a word's origin) start at `child`. Two facts (the asteroid that ended the dinosaurs, the
   falcon's hunting dive) are `teen` and `adult` only.
6. **The second pass (T2).** After the wording was final, every fact's two sources were fetched again and the
   passages re-read against the final German and English text; see "The second pass".

**What "confirmed by both" means here:** the claim as worded stands in the text of both pages as fetched on
2026-12-27 (for two pages, in the page's title: Classic FM and Open Culture on Mozart's first pieces). It does not
mean a scientific review, and a page may change later; the links and the date let anyone recheck.

**Pages that could not be read** and are therefore no source of any fact: Britannica (the plan named it), the
Library of Congress, Smithsonian Magazine, the American Museum of Natural History, Kew, All About Birds, The
Wildlife Trusts, WWF, NPR, Merriam-Webster and others answer an automated reader with "403". One site answered
with an unrelated page and was not used.

## The facts and their sources

Every row: confirmed by both sources on 2026-12-27 (first reading and second pass). L, C and T are the youngest
audience: `little`, `child`, `teen`.

### Pets (8)

| Id | Fact (English) | From | Source 1 | Source 2 | Check |
| --- | --- | --- | --- | --- | --- |
| `dogSweat` | Dogs sweat mostly through their paws. To cool down, they pant. | C | [akc.org](https://www.akc.org/expert-advice/health/do-dogs-sweat/) | [petmd.com](https://www.petmd.com/dog/general-health/do-dogs-sweat) | confirmed by both |
| `dogColour` | Dogs do see colours, but mainly blue and yellow. | C | [akc.org](https://www.akc.org/expert-advice/health/are-dogs-color-blind/) | [vcahospitals.com](https://vcahospitals.com/know-your-pet/do-dogs-see-color) | confirmed by both |
| `rabbitBinky` | A happy rabbit leaps into the air and twists. This jump is called a binky. | L | [rspca.org.uk](https://www.rspca.org.uk/adviceandwelfare/pets/rabbits/behaviour) | [pdsa.org.uk](https://www.pdsa.org.uk/pet-help-and-advice/looking-after-your-pet/rabbits/rabbit-body-language) | confirmed by both |
| `guineapigAndes` | Guinea pigs are not pigs, and they do not come from Guinea. They come from South America. | C | [rspca.org.uk](https://www.rspca.org.uk/adviceandwelfare/pets/rodents/guineapigs) | [vcahospitals.com](https://vcahospitals.com/know-your-pet/guinea-pigs-owning) | confirmed by both |
| `yawnDog` | Yawning is catching, even for dogs: a dog may yawn when it sees a person yawn. | C | [journals.plos.org](https://journals.plos.org/plosone/article?id=10.1371/journal.pone.0071365) | [akc.org](https://www.akc.org/expert-advice/lifestyle/why-do-dogs-yawn/) | confirmed by both |
| `rabbitTeeth` | A rabbit's teeth never stop growing. Chewing hay wears them down. | C | [rspca.org.uk](https://www.rspca.org.uk/adviceandwelfare/pets/rabbits/diet) | [vcahospitals.com](https://vcahospitals.com/know-your-pet/dental-disease-in-rabbits) | confirmed by both |
| `catWhiskers` | A cat's whiskers are feelers. With them it senses things close by. | L | [vcahospitals.com](https://vcahospitals.com/know-your-pet/why-do-cats-have-whiskers) | [cats.org.uk](https://www.cats.org.uk/cats-blog/why-do-cats-have-whiskers) | confirmed by both |
| `dogSmell` | A dog's nose is thousands of times more sensitive than ours. | C | [pbs.org](https://www.pbs.org/wgbh/nova/article/dogs-sense-of-smell/) | [vcahospitals.com](https://vcahospitals.com/know-your-pet/how-dogs-use-smell-to-perceive-the-world) | confirmed by both |

### Farm animals (7)

| Id | Fact (English) | From | Source 1 | Source 2 | Check |
| --- | --- | --- | --- | --- | --- |
| `pigGame` | Pigs are clever: scientists taught pigs to play a simple video game with a joystick. | C | [bbc.co.uk](https://www.bbc.co.uk/news/technology-56023720) | [frontiersin.org](https://www.frontiersin.org/journals/psychology/articles/10.3389/fpsyg.2021.631755/full) | confirmed by both |
| `sheepFaces` | Sheep can recognise faces, even people's faces in photos. | C | [cam.ac.uk](https://www.cam.ac.uk/research/news/sheep-are-able-to-recognise-human-faces-from-photographs) | [bbc.co.uk](https://www.bbc.co.uk/news/science-environment-41905652) | confirmed by both |
| `horseSleep` | Horses can doze standing up. They lock their legs so that they do not fall over. | L | [scientificamerican.com](https://www.scientificamerican.com/article/horses-stand-up-to-sleep-but-lie-down-perchance-to-dream/) | [livescience.com](https://www.livescience.com/animals/land-mammals/why-do-horses-sleep-standing-up) | confirmed by both |
| `cowStomach` | A cow has one stomach with four chambers. That is how it can live on grass. | C | [extension.msstate.edu](https://extension.msstate.edu/publications/understanding-the-ruminant-animal-digestive-system) | [countryfile.com](https://www.countryfile.com/farm-animals/how-many-stomachs-does-a-cow-have) | confirmed by both |
| `pigMud` | Pigs can hardly sweat. They roll in mud to cool down. | L | [rspca.org.uk](https://www.rspca.org.uk/adviceandwelfare/farm/pigs) | [livescience.com](https://www.livescience.com/13953-pigs-evolved-mud-wallowing.html) | confirmed by both |
| `foalStand` | A newborn foal stands up within about an hour of its birth. | L | [horses.extension.org](https://horses.extension.org/care-of-the-newborn-foal/) | [vetmedbiosci.colostate.edu](https://vetmedbiosci.colostate.edu/erl/2024/02/15/foaling-1-2-3/) | confirmed by both |
| `goatPupils` | Look a goat in the eye: its pupils are not round. They are rectangles lying on their side. | C | [mentalfloss.com](https://www.mentalfloss.com/animals/why-do-goats-have-such-weird-eyes) | [livescience.com](https://www.livescience.com/animals/why-do-animals-have-different-pupil-shapes) | confirmed by both |

### Wild animals (28)

| Id | Fact (English) | From | Source 1 | Source 2 | Check |
| --- | --- | --- | --- | --- | --- |
| `zebra` | No two zebras have the same stripes. Each pattern is one of a kind, like a fingerprint. | L | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/zebra) | [kids.nationalgeographic.com](https://kids.nationalgeographic.com/animals/mammals/facts/zebra) | confirmed by both |
| `tigerSwim` | Tigers like water. They are strong swimmers and cool off in rivers and ponds. | L | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/tiger) | [kids.nationalgeographic.com](https://kids.nationalgeographic.com/animals/mammals/facts/tiger) | confirmed by both |
| `lionRoar` | A lion's roar is so loud that you can hear it up to eight kilometres away. | C | [kids.nationalgeographic.com](https://kids.nationalgeographic.com/animals/mammals/facts/lion) | [nationalzoo.si.edu](https://nationalzoo.si.edu/animals/lion) | confirmed by both |
| `koalaSleep` | Koalas sleep for most of the day: around 18 to 20 hours. | L | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/koala) | [natgeokids.com](https://www.natgeokids.com/uk/discover/animals/general-animals/ten-facts-about-koalas/) | confirmed by both |
| `slothAlgae` | Sloths move so slowly that green algae grow in their fur. That helps them hide among the leaves. | C | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/two-toed-sloth) | [nationalzoo.si.edu](https://nationalzoo.si.edu/animals/southern-two-toed-sloth) | confirmed by both |
| `joey` | A newborn kangaroo is tiny, about as big as a grape. It grows up in its mother's pouch. | L | [kids.nationalgeographic.com](https://kids.nationalgeographic.com/animals/mammals/facts/kangaroo) | [australian.museum](https://australian.museum/learn/animals/mammals/red-kangaroo/) | confirmed by both |
| `rhinoHorn` | A rhino's horn is made of keratin, the same stuff as your fingernails and hair. | C | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/rhinoceros) | [wwf.org.uk](https://www.wwf.org.uk/learn/fascinating-facts/rhinos) | confirmed by both |
| `orangutanNest` | Orangutans build themselves a fresh nest of branches and leaves high in the trees every evening. | L | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/orangutan) | [wwf.org.uk](https://www.wwf.org.uk/learn/fascinating-facts/orangutans) | confirmed by both |
| `cheetahPurr` | Cheetahs cannot roar. They purr like a house cat. | L | [kids.nationalgeographic.com](https://kids.nationalgeographic.com/animals/mammals/facts/cheetah) | [nationalzoo.si.edu](https://nationalzoo.si.edu/animals/cheetah) | confirmed by both |
| `pandaThumb` | Giant pandas have an extra "thumb": a wrist bone that helps them hold bamboo. | C | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/giant-panda) | [nationalzoo.si.edu](https://nationalzoo.si.edu/animals/giant-panda) | confirmed by both |
| `platypusEggs` | The platypus is a mammal that lays eggs. | C | [australian.museum](https://australian.museum/learn/animals/mammals/platypus/) | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/platypus) | confirmed by both |
| `elephantSnorkel` | Elephants are good swimmers. They hold their trunk above the water like a snorkel. | L | [wwf.org.uk](https://www.wwf.org.uk/learn/fascinating-facts/elephants) | [kids.nationalgeographic.com](https://kids.nationalgeographic.com/animals/mammals/facts/african-elephant) | confirmed by both |
| `wolfHowl` | Wolves howl to talk to each other. A howl carries a very long way. | L | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/wolf) | [kids.nationalgeographic.com](https://kids.nationalgeographic.com/animals/mammals/facts/gray-wolf) | confirmed by both |
| `giraffeTongue` | A giraffe's tongue is about half a metre long. With it the giraffe plucks leaves from between thorns. | L | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/giraffe) | [natgeokids.com](https://www.natgeokids.com/uk/discover/animals/general-animals/ten-giraffe-facts/) | confirmed by both |
| `hippoSweat` | Hippos ooze a reddish, oily fluid from their skin. It works like sunscreen. | C | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/hippo) | [awf.org](https://www.awf.org/wildlife-conservation/hippopotamus) | confirmed by both |
| `batFly` | Bats are the only mammals that can truly fly. | C | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/bat) | [ifaw.org](https://www.ifaw.org/animals/bats) | confirmed by both |
| `wombatCubes` | Wombats do cube-shaped poo. | L | [pbs.org](https://www.pbs.org/wgbh/nova/article/wombats-poop-cubes) | [chemistry.gatech.edu](https://chemistry.gatech.edu/news/why-wombats-have-cubed-shaped-poop) | confirmed by both |
| `arcticFox` | The Arctic fox changes its coat: white in the snowy winter, brown or grey in summer. | L | [ifaw.org](https://www.ifaw.org/animals/arctic-foxes) | [seaworld.org](https://seaworld.org/animals/facts/mammals/arctic-fox/) | confirmed by both |
| `camel` | A camel's hump stores fat, not water. | L | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/camel) | [nationalgeographic.com](https://www.nationalgeographic.com/animals/mammals/facts/arabian-camel) | confirmed by both |
| `reindeer` | Reindeer are the only deer whose females grow antlers too. | C | [natgeokids.com](https://www.natgeokids.com/uk/discover/animals/general-animals/reindeer-facts/) | [wdfw.wa.gov](https://wdfw.wa.gov/species-habitats/species/rangifer-tarandus#desc-range) | confirmed by both |
| `beaverTeeth` | A beaver's front teeth are orange and never stop growing. Gnawing wood keeps them short. | C | [nwf.org](https://www.nwf.org/Educational-Resources/Wildlife-Guide/Mammals/American-Beaver) | [nationalzoo.si.edu](https://nationalzoo.si.edu/animals/beaver) | confirmed by both |
| `tortoise` | A tortoise cannot climb out of its shell. The shell is part of its skeleton, joined to spine and ribs. | C | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/turtle-and-tortoise) | [seaworld.org](https://seaworld.org/animals/all-about/sea-turtles/characteristics/) | confirmed by both |
| `chameleonEyes` | A chameleon can move each eye by itself and look in two directions at once. | C | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/chameleon) | [nationalgeographic.com](https://www.nationalgeographic.com/animals/reptiles/facts/chameleons) | confirmed by both |
| `snakeTongue` | Snakes smell with their tongue. They flick it out to pick up scents from the air. | C | [seaworld.org](https://seaworld.org/animals/facts/reptiles/snakes/) | [nationalgeographic.com](https://www.nationalgeographic.com/animals/reptiles/facts/snakes-1) | confirmed by both |
| `giraffeNeck` | A giraffe has only seven bones in its long neck, the same number as you. | C | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/giraffe) | [savegiraffesnow.org](https://savegiraffesnow.org/how-many-vertebrae-do-giraffes-have/) | confirmed by both |
| `polarBear` | Under its fur a polar bear's skin is black, and its hairs are see-through, not white. | C | [wwf.org.uk](https://www.wwf.org.uk/learn/fascinating-facts/polar-bears) | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/polar-bear) | confirmed by both |
| `pandaEat` | A giant panda spends about half of every day eating bamboo. | L | [nationalzoo.si.edu](https://nationalzoo.si.edu/animals/giant-panda) | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/giant-panda) | confirmed by both |
| `beaverDam` | Beavers build dams across streams. The pond behind a dam becomes a home for many other animals. | L | [nationalzoo.si.edu](https://nationalzoo.si.edu/animals/beaver) | [wwf.ca](https://wwf.ca/stories/when-beaver-met-salmon-how-fish-friendly-flow-devices-keep-their-relationship-moving-forward/) | confirmed by both |

### Sea animals (18)

| Id | Fact (English) | From | Source 1 | Source 2 | Check |
| --- | --- | --- | --- | --- | --- |
| `seahorseDad` | Seahorse fathers carry the babies: the eggs grow in a pouch on the father's belly until they hatch. | L | [oceanservice.noaa.gov](https://oceanservice.noaa.gov/facts/seahorse.html) | [kids.nationalgeographic.com](https://kids.nationalgeographic.com/animals/fish/facts/seahorse) | confirmed by both |
| `turtleBeach` | Sea turtle mothers swim back to the beach where they once hatched to lay their own eggs. | C | [wwf.org.uk](https://www.wwf.org.uk/learn/fascinating-facts/marine-turtles) | [kids.nationalgeographic.com](https://kids.nationalgeographic.com/animals/reptiles/facts/green-sea-turtle) | confirmed by both |
| `starfishRegrow` | If a sea star loses an arm, it can grow a new one. | L | [oceanservice.noaa.gov](https://oceanservice.noaa.gov/facts/starfish.html) | [natgeokids.com](https://www.natgeokids.com/uk/discover/animals/sea-life/starfish-facts/) | confirmed by both |
| `clownfish` | Clownfish live among the stinging arms of sea anemones. A slimy coat protects them from the stings. | C | [kids.nationalgeographic.com](https://kids.nationalgeographic.com/animals/fish/facts/clown-anemonefish) | [montereybayaquarium.org](https://www.montereybayaquarium.org/animals/animals-a-to-z/clownfish) | confirmed by both |
| `otterPocket` | Sea otters have pockets of loose skin under their arms, where they keep food and a favourite stone. | L | [montereybayaquarium.org](https://www.montereybayaquarium.org/animals/animals-a-to-z/sea-otter) | [ifaw.org](https://www.ifaw.org/animals/sea-otters) | confirmed by both |
| `dolphinSleep` | Dolphins sleep with only half of their brain at a time. The other half stays awake. | C | [wwf.org.uk](https://www.wwf.org.uk/learn/fascinating-facts/dolphins) | [scientificamerican.com](https://www.scientificamerican.com/article/how-do-whales-and-dolphin/) | confirmed by both |
| `sharkCartilage` | Sharks have no bones. Their skeleton is made of cartilage, like your ears and the tip of your nose. | C | [wwf.org.uk](https://www.wwf.org.uk/learn/fascinating-facts/sharks) | [ifaw.org](https://www.ifaw.org/animals/sharks) | confirmed by both |
| `narwhalTusk` | The narwhal's long tusk is really a tooth that grows right through its upper lip. | C | [fisheries.noaa.gov](https://www.fisheries.noaa.gov/species/narwhal) | [oceana.org](https://oceana.org/marine-life/narwhal/) | confirmed by both |
| `coralAnimal` | Corals look like plants or rocks, but they are animals. | C | [oceanservice.noaa.gov](https://oceanservice.noaa.gov/facts/coral.html) | [epa.gov](https://www.epa.gov/coral-reefs/basic-information-about-coral-reefs) | confirmed by both |
| `seaSalty` | The sea is salty because rain washes tiny bits of salt out of rocks, and rivers carry them to the ocean. | C | [oceanservice.noaa.gov](https://oceanservice.noaa.gov/facts/whysalty.html) | [usgs.gov](https://www.usgs.gov/special-topics/water-science-school/science/why-ocean-salty) | confirmed by both |
| `octopusHearts` | An octopus has three hearts and blue blood. | C | [nhm.ac.uk](https://www.nhm.ac.uk/discover/octopuses-keep-surprising-us-here-are-eight-examples-how.html) | [livescience.com](https://www.livescience.com/55478-octopus-facts.html) | confirmed by both |
| `whaleBig` | The blue whale is the largest animal that has ever lived. | L | [oceana.org](https://oceana.org/marine-life/blue-whale/) | [nationalgeographic.com](https://www.nationalgeographic.com/animals/mammals/facts/blue-whale) | confirmed by both |
| `hermit` | A hermit crab lives in an empty snail shell. When it grows, it moves into a bigger one. | L | [montereybayaquarium.org](https://www.montereybayaquarium.org/animals/animals-a-to-z/hermit-crab) | [nationalgeographic.com](https://www.nationalgeographic.com/animals/invertebrates/facts/hermit-crabs) | confirmed by both |
| `anglerfish` | Deep in the dark sea the anglerfish carries its own little light on a rod to lure prey. | C | [oceana.org](https://oceana.org/marine-life/deep-sea-anglerfish/) | [nationalgeographic.com](https://www.nationalgeographic.com/animals/fish/facts/anglerfish) | confirmed by both |
| `flyingfish` | Flying fish leap out of the sea and glide over the waves on fins that look like wings. | L | [nwf.org](https://www.nwf.org/Educational-Resources/Wildlife-Guide/Fish/Flying-Fish) | [nationalgeographic.com](https://www.nationalgeographic.com/animals/fish/facts/flying-fish) | confirmed by both |
| `parrotfish` | Parrotfish bite off bits of coral and poo them out as fine white sand. | C | [nature.org](https://www.nature.org/en-us/get-involved/how-to-help/animals-we-protect/parrotfish/) | [nationalgeographic.com](https://www.nationalgeographic.com/animals/fish/facts/parrotfish) | confirmed by both |
| `crabSideways` | Most crabs walk sideways, because their legs bend that way. | L | [utmsi.utexas.edu](https://utmsi.utexas.edu/science-and-the-sea/print-article/why-crabs-scuttle-sideways/) | [sciencefocus.com](https://www.sciencefocus.com/nature/why-do-crabs-walk-sideways) | confirmed by both |
| `sharkTrees` | Sharks swam in the seas before there were any trees on land. | C | [nhm.ac.uk](https://www.nhm.ac.uk/discover/shark-evolution-a-450-million-year-timeline.html) | [sharktrust.org](https://www.sharktrust.org/shark-evolution) | confirmed by both |

### Insects and other small animals (13)

| Id | Fact (English) | From | Source 1 | Source 2 | Check |
| --- | --- | --- | --- | --- | --- |
| `ladybirdWarn` | A ladybird's bright colours are a warning to birds: I taste horrible! | L | [kids.nationalgeographic.com](https://kids.nationalgeographic.com/animals/invertebrates/facts/ladybug) | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/ladybug) | confirmed by both |
| `beeDance` | Honeybees dance to tell each other where the best flowers are. | L | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/bee) | [wwf.org.uk](https://www.wwf.org.uk/learn/fascinating-facts/bees) | confirmed by both |
| `ant` | An ant can carry many times its own weight. | L | [natgeokids.com](https://www.natgeokids.com/uk/discover/animals/insects/ant-facts/) | [nwf.org](https://www.nwf.org/Educational-Resources/Wildlife-Guide/Invertebrates/Ants) | confirmed by both |
| `dragonflyBack` | Dragonflies can hover in one spot and even fly backwards. | L | [nationalgeographic.com](https://www.nationalgeographic.com/animals/invertebrates/facts/dragonflies-insects) | [ucmp.berkeley.edu](https://ucmp.berkeley.edu/arthropoda/uniramia/odonatoida.html) | confirmed by both |
| `firefly` | Fireflies are not flies. They are beetles that make their own light. | C | [nationalgeographic.com](https://www.nationalgeographic.com/animals/invertebrates/facts/fireflies) | [nwf.org](https://www.nwf.org/Educational-Resources/Wildlife-Guide/Invertebrates/Fireflies) | confirmed by both |
| `cricketTemp` | Crickets chirp faster when it is warm. Counting the chirps tells you roughly how warm it is. | C | [scientificamerican.com](https://www.scientificamerican.com/article/bring-science-home-cricket-temperature/) | [almanac.com](https://www.almanac.com/predict-temperature-cricket-chirps) | confirmed by both |
| `monarch` | Monarch butterflies fly up to 3,000 miles across North America to spend the winter in Mexico. | C | [fs.usda.gov](https://www.fs.usda.gov/wildflowers/pollinators/Monarch_Butterfly/migration/index.shtml) | [nationalgeographic.com](https://www.nationalgeographic.com/animals/invertebrates/facts/monarch-butterfly) | confirmed by both |
| `snailTeeth` | A snail has a tongue covered with thousands of tiny teeth, like a file. | C | [sciencefocus.com](https://www.sciencefocus.com/nature/do-snails-have-teeth) | [dnr.illinois.gov](https://dnr.illinois.gov/education/wildaboutpages/wildaboutinvertebrates/wildaboutillinoissnails/walscompoundcoil.html) | confirmed by both |
| `beeFemale` | All the worker bees in a hive are female. | C | [natgeokids.com](https://www.natgeokids.com/uk/discover/animals/insects/honey-bees/) | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/bee) | confirmed by both |
| `honeybeeSpoon` | In her whole life one honeybee makes only about a twelfth of a teaspoon of honey. | C | [natgeokids.com](https://www.natgeokids.com/uk/discover/animals/insects/honey-bees/) | [ontariohoney.ca](https://www.ontariohoney.ca/kids-zone/bee-facts) | confirmed by both |
| `butterflyTaste` | Butterflies taste with their feet. | L | [fs.usda.gov](https://www.fs.usda.gov/wildflowers/pollinators/animals/butterflies.shtml) | [amentsoc.org](https://www.amentsoc.org/insects/fact-files/orders/lepidoptera.html) | confirmed by both |
| `chrysalis` | Inside its chrysalis a caterpillar's body dissolves almost completely and is rebuilt as a butterfly. | C | [scientificamerican.com](https://www.scientificamerican.com/article/caterpillar-butterfly-metamorphosis-explainer/) | [askdruniverse.wsu.edu](https://askdruniverse.wsu.edu/2015/04/06/caterpillar-soup/) | confirmed by both |
| `spiderLegs` | Spiders are not insects. An insect has six legs, a spider has eight. | C | [discoverwildlife.com](https://discoverwildlife.com/animal-facts/insects-invertebrates/arachnids-guide) | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/arthropods) | confirmed by both |

### Birds (12)

| Id | Fact (English) | From | Source 1 | Source 2 | Check |
| --- | --- | --- | --- | --- | --- |
| `penguinEgg` | An emperor penguin father balances the egg on his feet for about two months to keep it warm. | L | [kids.nationalgeographic.com](https://kids.nationalgeographic.com/animals/birds/facts/emperor-penguin) | [wwf.org.uk](https://www.wwf.org.uk/learn/fascinating-facts/emperor-penguins) | confirmed by both |
| `hummingbirdBack` | Hummingbirds can fly backwards. | L | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/hummingbird) | [nationalzoo.si.edu](https://nationalzoo.si.edu/migratory-birds/hummingbirds) | confirmed by both |
| `ostrichEye` | An ostrich's eye is bigger than its brain. | C | [ifaw.org](https://www.ifaw.org/animals/ostriches) | [nationalzoo.si.edu](https://nationalzoo.si.edu/animals/ostrich) | confirmed by both |
| `owlHead` | An owl cannot roll its eyes. Instead it can turn its head three quarters of the way round. | C | [audubon.org](https://www.audubon.org/news/13-fun-facts-about-owls) | [nationalgeographic.com](https://www.nationalgeographic.com/animals/birds/facts/owls) | confirmed by both |
| `owlSilent` | Owls fly almost without a sound. Soft, fringed feathers muffle their wingbeats. | L | [rspb.org.uk](https://www.rspb.org.uk/birds-and-wildlife/barn-owl) | [audubon.org](https://www.audubon.org/news/the-silent-flight-owls-explained) | confirmed by both |
| `tern` | The Arctic tern flies from the Arctic to the Antarctic and back every year, farther than any other bird. | C | [audubon.org](https://www.audubon.org/field-guide/bird/arctic-tern) | [nationalgeographic.com](https://www.nationalgeographic.com/animals/birds/facts/arctic-tern) | confirmed by both |
| `cuckoo` | The cuckoo lays its eggs in other birds' nests and lets them raise its chicks. | C | [rspb.org.uk](https://www.rspb.org.uk/birds-and-wildlife/cuckoo) | [woodlandtrust.org.uk](https://www.woodlandtrust.org.uk/trees-woods-and-wildlife/animals/birds/cuckoo/) | confirmed by both |
| `storkClatter` | White storks clatter loudly with their bills. A German nickname for the bird is "Klapperstorch", clatter-stork. | C | [nabu.de](https://www.nabu.de/tiere-und-pflanzen/voegel/portraets/weissstorch/) | [bbc.com](https://www.bbc.com/news/uk-england-sussex-52675922) | confirmed by both |
| `penguinFly` | Penguins are birds that cannot fly. They use their wings as flippers and "fly" under water. | L | [nationalgeographic.com](https://www.nationalgeographic.com/animals/birds/facts/penguins-1) | [antarctica.gov.au](https://www.antarctica.gov.au/about-antarctica/animals/penguins/) | confirmed by both |
| `peregrine` | A peregrine falcon dives on its prey at more than 300 kilometres per hour. | T | [audubon.org](https://www.audubon.org/field-guide/bird/peregrine-falcon) | [nationalgeographic.com](https://www.nationalgeographic.com/animals/birds/facts/peregrine-falcon) | confirmed by both |
| `parrotAge` | Some large parrots can live for 60 years or more. | C | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/parrot) | [nationalgeographic.com](https://www.nationalgeographic.com/animals/birds/facts/parrots) | confirmed by both |
| `duckWaterproof` | Water rolls off a duck's back. Ducks spread oil over their feathers with their bill to stay dry. | L | [kqed.org](https://www.kqed.org/science/1968261/what-actually-makes-water-roll-off-a-ducks-back) | [mdc.mo.gov](https://mdc.mo.gov/blogs/discover-nature-notes/water-ducks-back) | confirmed by both |

### Dinosaurs (7)

| Id | Fact (English) | From | Source 1 | Source 2 | Check |
| --- | --- | --- | --- | --- | --- |
| `dinoName` | The word dinosaur means "terrible lizard". | C | [nhm.ac.uk](https://www.nhm.ac.uk/discover/how-dinosaurs-got-their-name.html) | [livescience.com](https://www.livescience.com/3945-history-dinosaurs.html) | confirmed by both |
| `titanosaur` | The biggest dinosaurs ate plants. One giant weighed about 70 tonnes, as much as ten elephants. | C | [bbc.co.uk](https://www.bbc.co.uk/programmes/p03dwy5z) | [pbs.org](https://www.pbs.org/newshour/science/massive-titanosaur-biggest-dinosaur-ever-found-squeezes-into-museum-of-natural-hi) | confirmed by both |
| `triceratops` | The name Triceratops means "three-horned face". | C | [nhm.ac.uk](https://www.nhm.ac.uk/discover/dino-directory/triceratops.html) | [nationalgeographic.com](https://www.nationalgeographic.com/animals/facts/triceratops-horridus) | confirmed by both |
| `velociraptor` | Velociraptor had feathers. | C | [nhm.ac.uk](https://www.nhm.ac.uk/discover/dino-directory/velociraptor.html) | [nationalgeographic.com](https://www.nationalgeographic.com/animals/facts/velociraptor-mongoliensis) | confirmed by both |
| `birdsDinos` | Birds are living dinosaurs. Even a pigeon is a distant relative of Tyrannosaurus rex. | C | [ucmp.berkeley.edu](https://ucmp.berkeley.edu/diapsids/avians.html) | [nhm.ac.uk](https://www.nhm.ac.uk/discover/how-dinosaurs-evolved-into-birds.html) | confirmed by both |
| `stegoBrain` | Stegosaurus was huge, but it had a very small brain, about the size of a plum. | C | [nhm.ac.uk](https://www.nhm.ac.uk/discover/dino-directory/stegosaurus.html) | [livescience.com](https://www.livescience.com/24184-stegosaurus-facts.html) | confirmed by both |
| `asteroid` | About 66 million years ago a huge asteroid hit the Earth. After that the big dinosaurs died out. | T | [nhm.ac.uk](https://www.nhm.ac.uk/discover/how-an-asteroid-caused-extinction-of-dinosaurs.html) | [nationalgeographic.com](https://www.nationalgeographic.com/science/article/dinosaur-extinction) | confirmed by both |

### Weather (9)

| Id | Fact (English) | From | Source 1 | Source 2 | Check |
| --- | --- | --- | --- | --- | --- |
| `rainbowCircle` | A rainbow is really a full circle. From the ground we only see the upper part. | L | [metoffice.gov.uk](https://www.metoffice.gov.uk/weather/learn-about/weather/optical-effects/rainbows) | [weather.gov](https://www.weather.gov/fgz/Rainbow) | confirmed by both |
| `doubleRainbow` | In a double rainbow the colours of the second bow are in reverse order. | C | [metoffice.gov.uk](https://www.metoffice.gov.uk/weather/learn-about/weather/optical-effects/rainbows) | [weather.gov](https://www.weather.gov/fgz/Rainbow) | confirmed by both |
| `seasonsTilt` | We have seasons because the Earth is tilted, not because it is nearer the Sun in summer. | C | [spaceplace.nasa.gov](https://spaceplace.nasa.gov/seasons/en/) | [metoffice.gov.uk](https://www.metoffice.gov.uk/weather/learn-about/weather/seasons) | confirmed by both |
| `antarcticaDesert` | Antarctica is a desert: it is covered in ice, but hardly any rain or snow falls there. | C | [spaceplace.nasa.gov](https://spaceplace.nasa.gov/antarctica/en/) | [discoveringantarctica.org.uk](https://discoveringantarctica.org.uk/oceans-atmosphere-landscape/atmosphere-weather-and-climate/key-factors-behind-antarcticas-climate/) | confirmed by both |
| `petrichor` | The smell of rain on dry ground has a name: petrichor. | C | [bbc.co.uk](https://www.bbc.co.uk/news/science-environment-44904298) | [news.mit.edu](https://news.mit.edu/2015/rainfall-can-release-aerosols-0114) | confirmed by both |
| `lightningHot` | A flash of lightning is about five times hotter than the surface of the Sun. | C | [weather.gov](https://www.weather.gov/safety/lightning-temperature) | [weather.metoffice.gov.uk](https://weather.metoffice.gov.uk/learn-about/weather/types-of-weather/thunder-and-lightning) | confirmed by both |
| `snowflakeSix` | Every snowflake has six sides or six arms. | L | [nsidc.org](https://nsidc.org/learn/parts-cryosphere/snow/science-snow) | [weather.metoffice.gov.uk](https://weather.metoffice.gov.uk/learn-about/weather/types-of-weather/snow/snowflake) | confirmed by both |
| `fogCloud` | Fog is a cloud that touches the ground. | L | [metoffice.gov.uk](https://www.metoffice.gov.uk/weather/learn-about/weather/types-of-weather/fog) | [wxguys.ssec.wisc.edu](https://wxguys.ssec.wisc.edu/2018/02/19/icefog/) | confirmed by both |
| `raindrop` | Raindrops are not shaped like tears. A falling drop looks more like the top of a burger bun. | L | [gpm.nasa.gov](https://gpm.nasa.gov/education/videos/anatomy-raindrop) | [usgs.gov](https://www.usgs.gov/special-topics/water-science-school/science/are-raindrops-shaped-teardrops) | confirmed by both |

### Sky and space (14)

| Id | Fact (English) | From | Source 1 | Source 2 | Check |
| --- | --- | --- | --- | --- | --- |
| `moonSameside` | From the Earth we always see the same side of the Moon. | C | [spaceplace.nasa.gov](https://spaceplace.nasa.gov/all-about-the-moon/en/) | [rmg.co.uk](https://www.rmg.co.uk/stories/topics/interesting-facts-about-moon) | confirmed by both |
| `sun8min` | Sunlight takes about eight minutes to travel from the Sun to the Earth. | C | [spaceplace.nasa.gov](https://spaceplace.nasa.gov/all-about-the-sun/en/) | [skyatnightmagazine.com](https://www.skyatnightmagazine.com/space-science/how-long-does-take-get-sun) | confirmed by both |
| `sunStar` | The Sun is a star. It is the star closest to us. | L | [spaceplace.nasa.gov](https://spaceplace.nasa.gov/all-about-the-sun/en/) | [asc-csa.gc.ca](https://www.asc-csa.gc.ca/eng/astronomy/solar-system/sun.asp) | confirmed by both |
| `marsRust` | Mars is red because its dust is full of rusty iron. | C | [rmg.co.uk](https://www.rmg.co.uk/stories/space-astronomy/planet-mars) | [science.nasa.gov](https://science.nasa.gov/mars/facts/) | confirmed by both |
| `venusDay` | On Venus a day lasts longer than a year: the planet spins more slowly than it circles the Sun. | C | [rmg.co.uk](https://www.rmg.co.uk/stories/space-astronomy/interesting-facts-about-venus) | [spaceplace.nasa.gov](https://spaceplace.nasa.gov/all-about-venus/en/) | confirmed by both |
| `uranusSide` | The planet Uranus is tipped over: it travels around the Sun lying on its side. | C | [skyatnightmagazine.com](https://www.skyatnightmagazine.com/astrophotography/planets/uranus) | [spaceplace.nasa.gov](https://spaceplace.nasa.gov/all-about-uranus/en/) | confirmed by both |
| `jupiterSpot` | Jupiter's Great Red Spot is a storm bigger than the Earth. It has raged for hundreds of years. | C | [science.nasa.gov](https://science.nasa.gov/jupiter/facts/) | [asc-csa.gc.ca](https://www.asc-csa.gc.ca/eng/astronomy/solar-system/jupiter.asp) | confirmed by both |
| `saturnRings` | Saturn's rings are made of countless pieces of ice and rock, from tiny grains to chunks as big as a house. | C | [asc-csa.gc.ca](https://www.asc-csa.gc.ca/eng/astronomy/solar-system/saturn.asp) | [science.nasa.gov](https://science.nasa.gov/saturn/facts/) | confirmed by both |
| `issSunrises` | Astronauts on the space station see 16 sunrises and sunsets every day. | C | [nasa.gov](https://www.nasa.gov/international-space-station/space-station-facts-and-figures/) | [esa.int](https://www.esa.int/ESA_Multimedia/Videos/2018/07/Horizons_mission_timelapse_an_orbital_sunrise) | confirmed by both |
| `twinkle` | Stars twinkle because moving air bends their light on its way down to us. | C | [skyatnightmagazine.com](https://www.skyatnightmagazine.com/space-science/why-do-stars-twinkle) | [starchild.gsfc.nasa.gov](https://starchild.gsfc.nasa.gov/docs/StarChild/questions/question26.html) | confirmed by both |
| `starColours` | Stars have colours: the hottest shine blue, cooler ones red. | C | [skyatnightmagazine.com](https://www.skyatnightmagazine.com/space-science/beginners-guide-stars) | [atnf.csiro.au](https://www.atnf.csiro.au/outreach/education/senior/astrophysics/photometry_colour.html) | confirmed by both |
| `goldenRecord` | Two Voyager space probes each carry a golden record with greetings in 55 languages, for anyone out there. | C | [skyatnightmagazine.com](https://www.skyatnightmagazine.com/space-missions/voyager-golden-records) | [airandspace.si.edu](https://airandspace.si.edu/stories/editorial/space-jamz-making-and-legacy-voyager-golden-record) | confirmed by both |
| `greatWall` | You cannot see the Great Wall of China from the Moon. Even from a spacecraft it is very hard to spot. | C | [nasa.gov](https://www.nasa.gov/image-article/great-wall/) | [scientificamerican.com](https://www.scientificamerican.com/article/is-chinas-great-wall-visible-from-space/) | confirmed by both |
| `moonSixth` | On the Moon everything weighs only a sixth of what it weighs on Earth. | C | [spaceplace.nasa.gov](https://spaceplace.nasa.gov/all-about-the-moon/en/) | [esa.int](https://www.esa.int/Science_Exploration/Human_and_Robotic_Exploration/The_toxic_side_of_the_Moon) | confirmed by both |

### Plants and seasons (7)

| Id | Fact (English) | From | Source 1 | Source 2 | Check |
| --- | --- | --- | --- | --- | --- |
| `redwood` | The tallest trees on Earth are the coast redwoods of California. | C | [nps.gov](https://www.nps.gov/redw/faqs.htm) | [savetheredwoods.org](https://www.savetheredwoods.org/redwoods/coast-redwoods/) | confirmed by both |
| `treeRings` | A tree grows a new ring every year. Count the rings on a stump and you know how old the tree was. | C | [oceanservice.noaa.gov](https://oceanservice.noaa.gov/education/dyw-tree-detective.html) | [mdc.mo.gov](https://mdc.mo.gov/magazines/conservationist/1996-10/tree-rings) | confirmed by both |
| `bamboo` | Bamboo is the fastest-growing plant: some kinds can grow 91 centimetres in one day. | C | [guinnessworldrecords.com](https://www.guinnessworldrecords.com/world-records/fastest-growing-plant) | [discoverwildlife.com](https://www.discoverwildlife.com/plant-facts/fastest-growing-plant) | confirmed by both |
| `flytrap` | The Venus flytrap can count: it snaps shut only when an insect touches its hairs twice. | C | [depts.washington.edu](https://depts.washington.edu/plant-behavior/the-venus-flytrap-a-plant-that-can-count/) | [news.uzh.ch](https://www.news.uzh.ch/en/articles/2020/Venus-Flytrap.html) | confirmed by both |
| `fungi` | Mushrooms are not plants. Fungi are more closely related to animals. | C | [asm.org](https://asm.org/articles/2021/january/three-reasons-fungi-are-not-plants) | [discoverwildlife.com](https://www.discoverwildlife.com/fungi/fungi-vs-plants) | confirmed by both |
| `sunflower` | Young sunflowers turn to follow the Sun across the sky. Grown ones stay facing east. | L | [kqed.org](https://www.kqed.org/science/900592/the-mystery-of-why-sunflowers-turn-to-follow-the-sun-solved) | [ripleys.com](https://www.ripleys.com/stories/sunflowers-face-the-sun) | confirmed by both |
| `dandelion` | The dandelion is named after a lion: its name comes from the French "dent de lion", lion's tooth. | C | [plantlife.org.uk](https://www.plantlife.org.uk/plants-and-fungi/dandelion/) | [hort.extension.wisc.edu](https://hort.extension.wisc.edu/articles/dandelion-taraxacum-officinale/) | confirmed by both |

### Vehicles (7)

| Id | Fact (English) | From | Source 1 | Source 2 | Check |
| --- | --- | --- | --- | --- | --- |
| `balloonAnimals` | The first passengers in a hot-air balloon were a sheep, a duck and a rooster. | L | [en.chateauversailles.fr](https://en.chateauversailles.fr/discover/history/key-dates/first-hot-air-balloon-flight) | [space.com](https://www.space.com/16595-montgolfiers-first-balloon-flight.html) | confirmed by both |
| `saturnV` | The Saturn V rocket that carried people to the Moon was 111 metres tall, taller than the Statue of Liberty. | C | [nasa.gov](https://www.nasa.gov/learning-resources/for-kids-and-students/what-was-the-saturn-v-grades-5-8/) | [space.com](https://www.space.com/saturn-v-rocket-guide-apollo) | confirmed by both |
| `bertha` | Bertha Benz made the first long trip in a car. When the fuel ran low, she bought more at a pharmacy. | C | [lindahall.org](https://www.lindahall.org/bertha-benz/) | [group.mercedes-benz.com](https://group.mercedes-benz.com/company/tradition/founders-pioneers/bertha-benz.html) | confirmed by both |
| `draisine` | The first bicycle had no pedals. Riders pushed themselves along with their feet. | L | [cyclinguk.org](https://www.cyclinguk.org/cycle/draisienne-1817-2017-200-years-cycling-innovation-design) | [livescience.com](https://www.livescience.com/44765-who-invented-the-bicycle.html) | confirmed by both |
| `blackbox` | The "black box" of an aeroplane is not black. It is bright orange. | C | [airbus.com](https://www.airbus.com/en/newsroom/stories/2024-05-what-is-a-black-box-and-how-does-it-work) | [pbs.org](https://www.pbs.org/newshour/science/unpacking-black-box) | confirmed by both |
| `metro` | The world's first underground railway opened in London more than 160 years ago. Its trains ran on steam. | C | [guinnessworldrecords.com](https://www.guinnessworldrecords.com/world-records/first-underground-railway-system) | [collection.sciencemuseumgroup.org.uk](https://collection.sciencemuseumgroup.org.uk/people/ap27611/metropolitan-railway) | confirmed by both |
| `shipsFloat` | A steel ship floats because it is hollow: with all the air inside, it is lighter than the same amount of water. | C | [scientificamerican.com](https://www.scientificamerican.com/article/bring-science-home-how-metal-boats-float/) | [van.physics.illinois.edu](https://van.physics.illinois.edu/ask/listing/2174) | confirmed by both |

### Buildings and things (7)

| Id | Fact (English) | From | Source 1 | Source 2 | Check |
| --- | --- | --- | --- | --- | --- |
| `burj` | The tallest building in the world, the Burj Khalifa in Dubai, is 828 metres high. | C | [guinnessworldrecords.com](https://www.guinnessworldrecords.com/world-records/tallest-building) | [skyscrapercenter.com](https://www.skyscrapercenter.com/building/burj-khalifa/3) | confirmed by both |
| `lighthouse` | Every lighthouse flashes in its own rhythm. That is how sailors tell which one they are seeing. | C | [parks.ca.gov](https://parks.ca.gov/?page_id=22010) | [uslhs.org](https://uslhs.org/gr/light_lists/glossary.php) | confirmed by both |
| `eiffel` | On hot summer days the iron of the Eiffel Tower expands, and the tower grows a little taller. | C | [interestingengineering.com](https://interestingengineering.com/culture/the-eiffel-tower-grow-taller-each-summer) | [livescience.com](https://www.livescience.com/29391-eiffel-tower.html) | confirmed by both |
| `pisa` | The tower of Pisa leans because it stands on soft ground. | C | [popsci.com](https://www.popsci.com/leaning-tower-pisa-soil) | [mentalfloss.com](https://www.mentalfloss.com/article/28544/why-does-leaning-tower-pisa-lean) | confirmed by both |
| `libertyGreen` | The Statue of Liberty is made of copper. It was shiny brown at first and slowly turned green. | C | [nps.gov](https://www.nps.gov/stli/faqs.htm) | [snopes.com](https://www.snopes.com/fact-check/statue-liberty-different-color/) | confirmed by both |
| `igloo` | An igloo is built of snow, and yet it is warm inside: the snow keeps the warmth in. | L | [thecanadianencyclopedia.ca](https://www.thecanadianencyclopedia.ca/en/article/igloo) | [mentalfloss.com](https://www.mentalfloss.com/science/physics/how-igloos-stay-warm) | confirmed by both |
| `pyramidBlocks` | The Great Pyramid in Egypt was built from about 2.3 million blocks of stone. | C | [ebsco.com](https://ebsco.com/research-starters/history/great-pyramid) | [mentalfloss.com](https://www.mentalfloss.com/culture/architecture/12-wondrous-facts-about-great-pyramid-giza) | confirmed by both |

### Food (10)

| Id | Fact (English) | From | Source 1 | Source 2 | Check |
| --- | --- | --- | --- | --- | --- |
| `bananaBerry` | To a botanist a banana is a berry, and a strawberry is not. | C | [stanfordmag.org](https://stanfordmag.org/contents/bananas-are-berries) | [mcgill.ca](https://www.mcgill.ca/oss/article/did-you-know/bananas-are-berries-raspberries-are-not) | confirmed by both |
| `carrotPurple` | Not all carrots are orange. There are purple, white and yellow ones too. | L | [rhs.org.uk](https://www.rhs.org.uk/vegetables/carrots) | [news.bbc.co.uk](http://news.bbc.co.uk/2/hi/health/7188969.stm) | confirmed by both |
| `breadYeast` | Bread rises because yeast makes bubbles of gas in the dough. | C | [exploratorium.edu](https://www.exploratorium.edu/explore/cooking/bread-science) | [fao.org](https://www.fao.org/4/y4011e/y4011e0w.htm) | confirmed by both |
| `carrotDark` | Carrots do not make you see in the dark. That tale was spread in wartime to fool the enemy. | C | [scientificamerican.com](https://www.scientificamerican.com/article/fact-or-fiction-carrots-improve-your-vision/) | [sciencefocus.com](https://www.sciencefocus.com/the-human-body/do-carrots-really-help-you-see-in-the-dark) | confirmed by both |
| `popcorn` | Popcorn pops because a drop of water inside the kernel turns to steam and bursts the shell. | L | [popcorn.org](https://www.popcorn.org/All-About-Popcorn/What-Makes-Popcorn-Pop) | [livescience.com](https://www.livescience.com/32098-why-does-popcorn-pop.html) | confirmed by both |
| `honey` | Honey in a closed jar does not go bad, even after many years. | C | [askdruniverse.wsu.edu](https://askdruniverse.wsu.edu/2022/10/07/honey-last-forever/) | [discovermagazine.com](https://discovermagazine.com/planet-earth/honeys-eternal-shelf-life-explained) | confirmed by both |
| `chocolate` | Chocolate grows on trees: it is made from the seeds in the big pods of the cacao tree. | L | [botanicalgarden.berkeley.edu](https://botanicalgarden.berkeley.edu/learn/garden-stories/does-chocolate-grow-on-trees/) | [fieldmuseum.org](https://www.fieldmuseum.org/blog/chocolates-natural-roots-cacao-tree) | confirmed by both |
| `tomato` | To a botanist the tomato is a fruit, because it grows from a flower and has seeds inside. | C | [yardandgarden.extension.iastate.edu](https://yardandgarden.extension.iastate.edu/faq/tomato-fruit-or-vegetable) | [eufic.org](https://www.eufic.org/en/healthy-living/article/is-a-tomato-a-fruit-or-a-vegetable-and-why) | confirmed by both |
| `potato` | Potatoes come from the Andes mountains of South America. | C | [cipotato.org](https://cipotato.org/potato/potato-facts-and-figures/) | [nhm.ac.uk](https://www.nhm.ac.uk/discover/news/2019/august/how-did-potatoes-adapt-to-europe.html) | confirmed by both |
| `watermelon` | A watermelon is more than nine tenths water. | C | [watermelon.org](https://www.watermelon.org/watermelon-101/facts-faqs/) | [health.clevelandclinic.org](https://health.clevelandclinic.org/benefits-of-watermelon) | confirmed by both |

### The body (11)

| Id | Fact (English) | From | Source 1 | Source 2 | Check |
| --- | --- | --- | --- | --- | --- |
| `heartFist` | Your heart is a muscle about as big as your fist. | L | [bhf.org.uk](https://www.bhf.org.uk/informationsupport/how-a-healthy-heart-works) | [nhlbi.nih.gov](https://www.nhlbi.nih.gov/health/heart) | confirmed by both |
| `heartBeats` | Your heart beats about 100,000 times every day. | C | [bhf.org.uk](https://www.bhf.org.uk/informationsupport/how-a-healthy-heart-works) | [pbs.org](https://www.pbs.org/wgbh/nova/heart/heartfacts.html) | confirmed by both |
| `fingerprints` | Nobody has the same fingerprints as you, not even an identical twin. | C | [medlineplus.gov](https://medlineplus.gov/genetics/understanding/traits/fingerprints/) | [scientificamerican.com](https://www.scientificamerican.com/article/are-ones-fingerprints-sim/) | confirmed by both |
| `enamel` | The enamel on your teeth is the hardest material in your whole body. | C | [kidshealth.org](https://kidshealth.org/en/kids/teeth.html) | [my.clevelandclinic.org](https://my.clevelandclinic.org/health/body/24798-tooth-enamel) | confirmed by both |
| `milkTeeth` | Children have 20 milk teeth. Later they fall out and make room for the grown-up teeth. | C | [kidshealth.org](https://kidshealth.org/en/kids/teeth.html) | [mouthhealthy.org](https://www.mouthhealthy.org/all-topics-a-z/baby-teeth) | confirmed by both |
| `goosebumps` | Goosebumps are a leftover from animals with fur: fluffed-up fur keeps an animal warm. | C | [scientificamerican.com](https://www.scientificamerican.com/article/why-do-humans-get-goosebu/) | [nih.gov](https://www.nih.gov/news-events/nih-research-matters/what-goosebumps-are) | confirmed by both |
| `tickle` | You cannot tickle yourself: your brain already knows what is coming. | L | [scientificamerican.com](https://www.scientificamerican.com/article/why-cant-a-person-tickle/) | [bbc.com](https://www.bbc.com/future/article/20150109-why-you-cant-tickle-yourself) | confirmed by both |
| `wrinkle` | Fingers go wrinkly in the bath. The wrinkles give a better grip on wet things. | L | [scientificamerican.com](https://www.scientificamerican.com/article/why-do-our-fingers-and-toes-wrinkle-during-a-bath/) | [bbc.com](https://www.bbc.com/future/article/20220620-why-humans-evolved-to-have-fingers-that-wrinkle-in-the-bath) | confirmed by both |
| `brainFreeze` | The quick headache from ice cream comes from blood vessels in your head reacting to the cold. | C | [my.clevelandclinic.org](https://my.clevelandclinic.org/health/diseases/21478-brain-freeze) | [livescience.com](https://www.livescience.com/19834-brain-freeze-blood-flow-migraines.html) | confirmed by both |
| `skinOrgan` | Your skin is the largest organ of your body. | C | [kidshealth.org](https://kidshealth.org/en/kids/skin.html) | [my.clevelandclinic.org](https://my.clevelandclinic.org/health/body/10978-skin) | confirmed by both |
| `bones` | A grown-up's skeleton has about 206 bones. | C | [my.clevelandclinic.org](https://my.clevelandclinic.org/health/body/25176-bones) | [livescience.com](https://www.livescience.com/22537-skeletal-system.html) | confirmed by both |

### Knights, pirates and other history (7)

| Id | Fact (English) | From | Source 1 | Source 2 | Check |
| --- | --- | --- | --- | --- | --- |
| `grimm` | The Brothers Grimm did not make up their fairy tales. They collected stories that people told. | C | [grimmwelt.de](https://www.grimmwelt.de/en/) | [nationalgeographic.com](https://www.nationalgeographic.com/history/history-magazine/article/brothers-grimm-fairy-tales) | confirmed by both |
| `vikingsAmerica` | Vikings sailed all the way to North America about a thousand years ago. | C | [parks.canada.ca](https://parks.canada.ca/lhn-nhs/nl/meadows) | [historicacanada.ca](https://www.historicacanada.ca/productions/minutes/vikings) | confirmed by both |
| `vikingHelmets` | Real Vikings did not wear horns on their helmets. | C | [en.natmus.dk](https://en.natmus.dk/historical-knowledge/denmark/prehistoric-period-until-1050-ad/the-viking-age/weapons/helmets/) | [snopes.com](https://www.snopes.com/articles/459569/vikings-horns-helmets) | confirmed by both |
| `pirateTreasure` | Real pirates hardly ever buried their treasure. | C | [rmg.co.uk](https://www.rmg.co.uk/stories/topics/pirates-fact-fiction) | [nationalgeographic.com](https://www.nationalgeographic.com/history/history-magazine/article/pirate-portrayals-are-more-fantasy-than-fact) | confirmed by both |
| `unicorn` | Scotland's national animal is the unicorn. | C | [visitscotland.com](https://www.visitscotland.com/inspiration/culture/national-animal-unicorn) | [nationalgeographic.com](https://www.nationalgeographic.com/travel/article/unicorn-national-animal-trail) | confirmed by both |
| `tut` | Tutankhamun became pharaoh of Egypt when he was only about nine years old. | C | [livescience.com](https://www.livescience.com/54090-tutankhamun-king-tut.html) | [natgeokids.com](https://www.natgeokids.com/uk/discover/history/egypt/tutankhamun-facts/) | confirmed by both |
| `lego` | The name LEGO comes from the Danish words "leg godt". They mean "play well". | C | [lego.com](https://www.lego.com/en-us/aboutus/lego-group/the-lego-group-history) | [blogs.loc.gov](https://blogs.loc.gov/law/2018/01/60-years-of-lego-building-blocks-and-danish-patent-law/) | confirmed by both |

### Music (7)

| Id | Fact (English) | From | Source 1 | Source 2 | Check |
| --- | --- | --- | --- | --- | --- |
| `fluteOldest` | The oldest known musical instruments are flutes of bird bone and mammoth ivory, about 40,000 years old. | C | [nationalgeographic.com](https://www.nationalgeographic.com/culture/article/bone-flute-is-oldest-instrument--study-says) | [bbc.co.uk](https://www.bbc.co.uk/news/science-environment-18196349) | confirmed by both |
| `pianoKeys` | A piano has 88 keys: 52 white ones and 36 black ones. | C | [hyperphysics.gsu.edu](https://hyperphysics.gsu.edu/hbase/Music/pianof.html) | [classicfm.com](https://www.classicfm.com/discover-music/instruments/piano/) | confirmed by both |
| `pianoName` | "Piano" is short for "pianoforte", Italian for "soft-loud", because it can play both. | C | [yamaha.com](https://www.yamaha.com/en/musical_instrument_guide/piano/structure/) | [classicfm.com](https://www.classicfm.com/discover-music/instruments/piano/) | confirmed by both |
| `violinBow` | The bow of a violin is strung with hair from a horse's tail. | L | [yamaha.com](https://www.yamaha.com/en/musical_instrument_guide/violin/mechanism/mechanism003.html) | [classicfm.com](https://www.classicfm.com/discover-music/instruments/violin/) | confirmed by both |
| `beethoven` | Beethoven was deaf when he wrote his Ninth Symphony. At its first concert he could not hear the cheering. | C | [cbsnews.com](https://www.cbsnews.com/news/the-defiance-of-ludwig-van-beethoven-and-his-ode-to-joy) | [classicfm.com](https://www.classicfm.com/composers/beethoven/guides/deaf-hearing-loss-composing/) | confirmed by both |
| `birthday` | The tune of "Happy Birthday to You" began as a morning song for a kindergarten: "Good Morning to All". | C | [bbc.co.uk](https://www.bbc.co.uk/news/world-us-canada-34332853) | [billboard.com](https://www.billboard.com/music/music-news/happy-birthday-to-you-history-hand-washing-song-9335034) | confirmed by both |
| `mozart` | Mozart made up his first little pieces of music when he was only five years old. | C | [classicfm.com](https://www.classicfm.com/composers/mozart/guides/first-composition-minuet-trio/) | [openculture.com](https://openculture.com/2017/09/hear-the-pieces-mozart-composed-when-he-was-only-five-years-old.html) | confirmed by both |

### Colours (8)

| Id | Fact (English) | From | Source 1 | Source 2 | Check |
| --- | --- | --- | --- | --- | --- |
| `flamingoPink` | Flamingos are pink because of their food: tiny shrimps and algae colour their feathers. | L | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/flamingo) | [kids.nationalgeographic.com](https://kids.nationalgeographic.com/animals/birds/facts/flamingo) | confirmed by both |
| `blueSky` | Sunlight holds all colours. The air scatters the blue light most, so the sky looks blue. | C | [spaceplace.nasa.gov](https://spaceplace.nasa.gov/blue-sky/en/) | [metoffice.gov.uk](https://www.metoffice.gov.uk/weather/learn-about/weather/optical-effects/why-is-the-sky-blue) | confirmed by both |
| `autumnLeaves` | Yellow and orange are in the leaves all summer, hidden by green. In autumn the green fades and they show. | L | [nps.gov](https://www.nps.gov/articles/why-do-leaves-change-in-the-fall.htm) | [pbs.org](https://www.pbs.org/newshour/science/why-do-leaves-change-color) | confirmed by both |
| `ultramarine` | A famous deep blue paint, ultramarine, was made from the ground stone lapis lazuli. It was very costly. | C | [nationalgallery.org.uk](https://www.nationalgallery.org.uk/paintings/sassoferrato-the-virgin-in-prayer) | [bodleian.ox.ac.uk](https://www.bodleian.ox.ac.uk/about/libraries/our-work/conservation/exploring-ultramarine) | confirmed by both |
| `cochineal` | The red colouring carmine, used in some foods and cosmetics, is made from tiny insects. | C | [livescience.com](https://www.livescience.com/36292-red-food-dye-bugs-cochineal-carmine.html) | [federalregister.gov](https://www.federalregister.gov/documents/2009/01/05/E8-31253/listing-of-color-additives-exempt-from-certification-foo) | confirmed by both |
| `chameleonColour` | A chameleon's colours show its mood: it changes colour when it is angry or afraid, for example. | C | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/chameleon) | [nationalgeographic.com](https://www.nationalgeographic.com/animals/reptiles/facts/chameleons) | confirmed by both |
| `tyrian` | In ancient times purple dye was made from sea snails. It was so costly that purple became the colour of rulers. | C | [bbc.com](https://www.bbc.com/future/article/20231122-tyrian-purple-the-lost-ancient-pigment-that-was-more-valuable-than-gold) | [utmsi.utexas.edu](https://utmsi.utexas.edu/science-and-the-sea/radio-program/royal-colors/) | confirmed by both |
| `colourBlind` | About one in twelve boys and men sees colours differently from most people. | C | [colourblindawareness.org](https://www.colourblindawareness.org/colour-blindness/) | [nei.nih.gov](https://www.nei.nih.gov/learn-about-eye-health/eye-conditions-and-diseases/color-blindness) | confirmed by both |

## The reserve

Checked the same way and confirmed by both sources, kept out only to hold the list at 180 and the groups in
balance. If the owner's spot check or a later recheck drops a fact, its replacement comes from here.

| Fact (English) | Source 1 | Source 2 |
| --- | --- | --- |
| In English a baby hedgehog has a name of its own: it is called a hoglet. | [woodlandtrust.org.uk](https://www.woodlandtrust.org.uk/trees-woods-and-wildlife/animals/mammals/hedgehog/) | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/hedgehog) |
| Oceans cover about 70 percent of the Earth's surface. | [oceanservice.noaa.gov](https://oceanservice.noaa.gov/facts/exploration.html) | [usgs.gov](https://www.usgs.gov/special-topics/water-science-school/science/how-much-water-there-earth) |
| Only the male is a peacock. The female is a peahen, and together they are called peafowl. | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/peafowl) | [nationalgeographic.com](https://www.nationalgeographic.com/animals/birds/facts/peacocks) |
| Only female mosquitoes bite. The males never do. | [bbc.co.uk](https://www.bbc.co.uk/news/science-environment-27765974) | [epa.gov](https://www.epa.gov/mosquitocontrol/mosquito-life-cycle) |
| Cats sleep for more than half the day. | [petmd.com](https://www.petmd.com/cat/behavior/why-do-cats-sleep-so-much) | [sciencefocus.com](https://www.sciencefocus.com/nature/why-do-cats-sleep-so-much/) |
| Clouds look light as feathers, but the water in a single cloud weighs many tonnes. | [usgs.gov](https://www.usgs.gov/special-topics/water-science-school/science/how-much-does-cloud-weigh) | [sciencefocus.com](https://www.sciencefocus.com/planet-earth/how-much-does-a-cloud-weigh) |
| The Wright brothers' first powered flight went only about 120 feet, less than 40 metres. | [nps.gov](https://www.nps.gov/wrbr/learn/historyculture/thefirstflight.htm) | [nationalgeographic.com](https://www.nationalgeographic.com/science/article/air-travel-wright-brothers-history) |
| Jellyfish have no brain. | [oceanservice.noaa.gov](https://oceanservice.noaa.gov/facts/jellyfish.html) | [ucmp.berkeley.edu](http://www.ucmp.berkeley.edu/cnidaria/cubozoamm.html) |
| Astronauts grow a little taller in space, because their spine stretches without gravity. | [space.com](https://www.space.com/19116-astronauts-taller-space-spines.html) | [scientificamerican.com](https://www.scientificamerican.com/article/astronauts-get-taller-in-space/) |

## Dropped candidates

150 candidates did not make it. The bar was never lowered to reach 180; more candidates were drafted instead.

| Reason | Number |
| --- | --- |
| Only one source, or the second page did not say it | 71 |
| No source that could be read | 60 |
| The sources disagree | 4 |
| A popular claim without a find behind it | 4 |
| Too gory or sad for a card | 4 |
| Not understandable at five | 7 |

**Only one source, or the second page did not say it (71).** The claim may well be true; a second page of another organisation that states it could not be read. cat cannot taste sweet; goldfish remember for months; hamster cheek pouches; guinea pigs 'popcorn'; puppies are born with closed eyes; the rooster's inner clock; bulls do not see red; dalmatians and fire engines; a crocodile cannot stick out its tongue; squirrels forget their nuts; a million Earths fit into the Sun; three cars stand on the Moon; counting seconds to the thunder; the woodpecker's tongue; crows remember faces; robins sing at night under street lamps; an eagle's eyesight; cygnets ride on their parents; dragonflies are older than dinosaurs; spider silk and steel; earthworms breathe through their skin; a saguaro's first arm; Velcro and burrs; the baobab's water; the first windscreen wiper; maglev trains float; the teddy bear's name; Faraday's rubber balloons; vanilla is an orchid; the smallest bone; the funny bone; why onions make you cry; a pumpkin is a fruit; spinning a boiled egg; taller in the morning; the mantis shrimp's eyes; a zebra's black skin; bees see ultraviolet; an organ's thousands of pipes; pterosaurs were not dinosaurs; tadpoles grow legs; cows have best friends; why a hot-air balloon rises; ochre paint 100,000 years ago; children painted in caves; dragons and fossil bones; a penguin's pebble; owl pellets; the bee hummingbird; a cricket's ears; maple seeds spin; the cuckoo clock; Neuschwanstein; Leonardo's helicopter; a giraffe's short sleep; jays plant oaks; fossil poo; the Moon shines with borrowed light; shooting stars are dust; a comet's tail points away from the Sun; lightning strikes twice; the largest hailstone; castle toilets; the oldest trees; where wind comes from; sound is faster in water; mermaids and manatees; raining fish; the gummy bear's birthday; the pyramids' age; a knight's armour.

**No source that could be read (60).** Often the good sources are among the pages that refuse an automated reader. a dog's nose print; goats climb trees; ducks sleep with one eye open; ducklings follow the first thing they see; a hen talks to her eggs; why geese fly in a V; a woodpecker's drumming; swifts sleep in the air; Stegosaurus and T. rex never met; what colour dinosaurs were; dinosaurs in Antarctica; dinosaur eggs; spiders travel by balloon; a bumblebee's buzz; the daisy's name; a cactus's spines are leaves; the largest flower; an oak's acorns; coconuts swim; the first submarine; the longest railway; the first steam locomotive; Big Ben is a bell; the kite's age; the pencil's lead; why bubbles are round; glass is made of sand; the first Ferris wheel; the Golden Gate's colour; cocoa beans as money; why apples float; potatoes grown in space; peanuts are not nuts; a pineapple takes two years; maple syrup; children grow in their sleep; pirates' flags; pirates voted; narwhal tusks sold as unicorn horns; Gutenberg's press; the olive wreath; the oldest lived-in castle; the xylophone's name; the didgeridoo and termites; talking drums; the ukulele's name; orange, the fruit before the colour; the first crayon box; the oldest pencil factory; footprints on the Moon; space is silent; moonbows; a blue sunset on Mars; why snow is white; an octopus squeezes through a coin-sized hole; honeycomb's hexagons; termite mounds; pigs find truffles; a rabbit sees behind itself; gorilla nose prints.

**The sources disagree (4).** what makes the holes in cheese (two explanations); how long the Great Pyramid was the tallest building (3,800 or 4,000 years, 1221 or 1311); the oldest cave painting (the record changes with every find); a frog drinks through its skin (the sources say absorbs).

**A popular claim without a find behind it (4).** edible honey from Egyptian tombs (repeated everywhere, no find on record; cut from the honey fact); Velociraptor as big as a turkey (one source; cut from the feather fact).

**Too gory or sad for a card (4).** Blackbeard's burning fuses; Tyrannosaurus rex's teeth and bite; the pirate queen Ching Shih; a queen at six days old (her father had just died).

**Not understandable at five (7).** Needs too much explaining to matter in a story. Roman floor heating; coats of arms; Newton's seven colours and the musical scale; why ships count knots; an aeroplane's white trails; white light and the prism; pages and squires.

Popular myths were not drafted at all (a goldfish's three-second memory, bats being blind, the Great Wall seen
from space, lightning never striking twice as a rule); where a candidate carried a popular extra that only one page
or none supported, the extra was cut and the supported part kept (honey keeps; "found edible in tombs" is gone).

## The second pass

On 2026-12-27, after the wording was final, the two sources of all facts were fetched again and read against the
German and the English text. Most stood as written. These were changed, each to what both pages say:

| Fact | Change | Why |
| --- | --- | --- |
| `koalaSleep` | "around 18 to 20 hours" | one page says up to 18 hours, the other 18 to 22 |
| `joey` | "about as big as a grape" | one page says a grape, the other a jellybean |
| `wolfHowl` | only that wolves howl to talk and that it carries far | narrowed to what both pages say |
| `giraffeTongue` | the colour removed | both pages give the length (46 and 53 centimetres); the colour was not on both |
| `peregrine` | the superlative removed | both pages give the dive's speed (200 miles per hour) |
| `storkClatter` | "greet" removed | narrowed to the bill clattering both pages describe |
| `cochineal` | "some foods and cosmetics" | the draft named sweets and lipsticks; narrowed to what both pages say |
| `tyrian` | "so costly that purple became the colour of rulers" | narrowed to what both pages say |
| `goosebumps` | "a leftover from animals with fur" | narrowed to what both pages say |
| `beethoven` | the Ninth Symphony and the cheering he could not hear | made concrete, as both pages tell it |
| `bones` | "about 206" | one page gives 206, the other 206 to 213 |
| `dogSweat` | "mostly through their paws" | both pages say most, not all, sweat glands are in the paw pads |
| `giraffeNeck` | sources replaced | two pages that both give the seven neck bones |
| `chrysalis` | a source replaced | one first-round page did not describe what happens inside |
| `spiderLegs` | a source replaced | one first-round page is gone (404) |
| `bertha` | sources replaced | a science library's page and the car maker's own page both tell the trip |
| `dandelion` | a source replaced | one page gave "lion's tooth" only as a name, without the French origin |

Reworded in the second pass and then moved to the reserve: the mosquito (only "female mosquitoes bite" stands on
both pages), the cloud's weight ("many tonnes": the pages give very different figures) and the Wright brothers'
first flight ("less than 40 metres").

No fact fell in the second pass for being wrong; the changes above are wording made narrower and sources replaced.

## The owner's spot check

Plan decision 5: the owner reads 20 facts picked at random, ten in German and ten in English, before the plan
merges. A fact the owner doubts is rechecked or dropped; if more than two of the 20 fall, the whole list gets a
third pass. Picked with Python's `random.Random(20261227).sample(sorted(ids), 20)`: the first ten are read in
German, the next ten in English. **Open: the owner's step.**

| # | Id | The fact as the playwright gets it | Sources |
| --- | --- | --- | --- |
| 1 | `cheetahPurr` | Geparde können nicht brüllen. Sie schnurren wie eine Hauskatze. | [kids.nationalgeographic.com](https://kids.nationalgeographic.com/animals/mammals/facts/cheetah), [nationalzoo.si.edu](https://nationalzoo.si.edu/animals/cheetah) |
| 2 | `birthday` | Die Melodie von „Happy Birthday to You“ war zuerst ein Morgenlied für einen Kindergarten: „Good Morning to All“. | [bbc.co.uk](https://www.bbc.co.uk/news/world-us-canada-34332853), [billboard.com](https://www.billboard.com/music/music-news/happy-birthday-to-you-history-hand-washing-song-9335034) |
| 3 | `stegoBrain` | Der Stegosaurus war riesig, hatte aber ein sehr kleines Gehirn, etwa so groß wie eine Pflaume. | [nhm.ac.uk](https://www.nhm.ac.uk/discover/dino-directory/stegosaurus.html), [livescience.com](https://www.livescience.com/24184-stegosaurus-facts.html) |
| 4 | `monarch` | Monarchfalter fliegen bis zu 4800 Kilometer weit durch Nordamerika, um in Mexiko zu überwintern. | [fs.usda.gov](https://www.fs.usda.gov/wildflowers/pollinators/Monarch_Butterfly/migration/index.shtml), [nationalgeographic.com](https://www.nationalgeographic.com/animals/invertebrates/facts/monarch-butterfly) |
| 5 | `chameleonEyes` | Ein Chamäleon kann jedes Auge einzeln bewegen und in zwei Richtungen zugleich schauen. | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/chameleon), [nationalgeographic.com](https://www.nationalgeographic.com/animals/reptiles/facts/chameleons) |
| 6 | `flamingoPink` | Flamingos sind rosa, weil ihr Futter sie färbt: winzige Krebse und Algen. | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/flamingo), [kids.nationalgeographic.com](https://kids.nationalgeographic.com/animals/birds/facts/flamingo) |
| 7 | `guineapigAndes` | Meerschweinchen sind keine Schweine, und ihr englischer Name „Guinea pig“ täuscht: Sie stammen aus Südamerika. | [rspca.org.uk](https://www.rspca.org.uk/adviceandwelfare/pets/rodents/guineapigs), [vcahospitals.com](https://vcahospitals.com/know-your-pet/guinea-pigs-owning) |
| 8 | `pandaEat` | Ein Großer Panda frisst ungefähr den halben Tag lang Bambus. | [nationalzoo.si.edu](https://nationalzoo.si.edu/animals/giant-panda), [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/giant-panda) |
| 9 | `giraffeNeck` | Eine Giraffe hat in ihrem langen Hals nur sieben Wirbel, genauso viele wie du. | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/giraffe), [savegiraffesnow.org](https://savegiraffesnow.org/how-many-vertebrae-do-giraffes-have/) |
| 10 | `butterflyTaste` | Schmetterlinge schmecken mit den Füßen. | [fs.usda.gov](https://www.fs.usda.gov/wildflowers/pollinators/animals/butterflies.shtml), [amentsoc.org](https://www.amentsoc.org/insects/fact-files/orders/lepidoptera.html) |
| 11 | `venusDay` | On Venus a day lasts longer than a year: the planet spins more slowly than it circles the Sun. | [rmg.co.uk](https://www.rmg.co.uk/stories/space-astronomy/interesting-facts-about-venus), [spaceplace.nasa.gov](https://spaceplace.nasa.gov/all-about-venus/en/) |
| 12 | `flytrap` | The Venus flytrap can count: it snaps shut only when an insect touches its hairs twice. | [depts.washington.edu](https://depts.washington.edu/plant-behavior/the-venus-flytrap-a-plant-that-can-count/), [news.uzh.ch](https://www.news.uzh.ch/en/articles/2020/Venus-Flytrap.html) |
| 13 | `uranusSide` | The planet Uranus is tipped over: it travels around the Sun lying on its side. | [skyatnightmagazine.com](https://www.skyatnightmagazine.com/astrophotography/planets/uranus), [spaceplace.nasa.gov](https://spaceplace.nasa.gov/all-about-uranus/en/) |
| 14 | `hummingbirdBack` | Hummingbirds can fly backwards. | [animals.sandiegozoo.org](https://animals.sandiegozoo.org/animals/hummingbird), [nationalzoo.si.edu](https://nationalzoo.si.edu/migratory-birds/hummingbirds) |
| 15 | `otterPocket` | Sea otters have pockets of loose skin under their arms, where they keep food and a favourite stone. | [montereybayaquarium.org](https://www.montereybayaquarium.org/animals/animals-a-to-z/sea-otter), [ifaw.org](https://www.ifaw.org/animals/sea-otters) |
| 16 | `fluteOldest` | The oldest known musical instruments are flutes of bird bone and mammoth ivory, about 40,000 years old. | [nationalgeographic.com](https://www.nationalgeographic.com/culture/article/bone-flute-is-oldest-instrument--study-says), [bbc.co.uk](https://www.bbc.co.uk/news/science-environment-18196349) |
| 17 | `tomato` | To a botanist the tomato is a fruit, because it grows from a flower and has seeds inside. | [yardandgarden.extension.iastate.edu](https://yardandgarden.extension.iastate.edu/faq/tomato-fruit-or-vegetable), [eufic.org](https://www.eufic.org/en/healthy-living/article/is-a-tomato-a-fruit-or-a-vegetable-and-why) |
| 18 | `sheepFaces` | Sheep can recognise faces, even people's faces in photos. | [cam.ac.uk](https://www.cam.ac.uk/research/news/sheep-are-able-to-recognise-human-faces-from-photographs), [bbc.co.uk](https://www.bbc.co.uk/news/science-environment-41905652) |
| 19 | `narwhalTusk` | The narwhal's long tusk is really a tooth that grows right through its upper lip. | [fisheries.noaa.gov](https://www.fisheries.noaa.gov/species/narwhal), [oceana.org](https://oceana.org/marine-life/narwhal/) |
| 20 | `catWhiskers` | A cat's whiskers are feelers. With them it senses things close by. | [vcahospitals.com](https://vcahospitals.com/know-your-pet/why-do-cats-have-whiskers), [cats.org.uk](https://www.cats.org.uk/cats-blog/why-do-cats-have-whiskers) |

## What the deal needs to know (T3)

- A fact names **subject ids**; the words to match are in the file's `subjects` section (`en`, `de`, and `tags`
  such as `kind:cat`). The same German word can belong to two subjects ("Eis" is ice and ice cream,
  "Schildkröte" a tortoise and a turtle): never deal two facts through one matched word.
- `audiences` lists the audiences a fact suits; an audience the reader does not know reads as `child`.
- `group` and the top-level `groups` are for the people who keep the list; the deal does not read them.
- Plan new-cards, revision 2, drops the spice cards: a fact is dealt by its subject match alone and is carried by
  the craft core's rule 11; no spice id is stored.
