---
type: Glossary
title: "Glossary"
description: The app's terms in English and German as the UI shows them, what each means and which code type holds it; decided but not yet shipped terms and inconsistent uses are marked.
tags: [glossary, terminology, i18n, ui, stage-sets, figures]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-14T12:00:00Z }
---

# Glossary
Asked for by the owner on 2026-12-14 after the phone check, because the words for a stage set and its scenes weren't
clear. Columns:
- **English and German:** the words the UI uses (`app_en.arb`, `app_de.arb`).
- **Meaning:** what the term means in the product.
- **Code:** the type that holds it.

A word marked **planned** is decided but not yet in the UI; until the change lands, the column also shows the
current word.

## Images and figures (`drawings`)
| English | German | Meaning | Code |
|---|---|---|---|
| Image | Bild | A scanned photo of a drawing, cropped to the paper. Library tab "Images" / "Bilder". The UI sometimes says "drawing" / "Zeichnung" too (e.g. "Cut out a figure from a drawing first"); prefer "image" / "Bild". | `Drawing` |
| Figure, cut-out | Figur, Ausschnitt | A part cut out of an image: mask, name, tags, orientation, default role, "makes sounds". "Edit cut-outs" / "Ausschnitte bearbeiten" edits an image's figures. | `Figure` |
| Background (plate) | Hintergrund | An image with chosen parts painted out, kept as a special figure that remembers how it was made (its recipe). Made automatically by the review or by "Make a stage set". | `Figure` with `plate` (`isPlate`), `PlateRecipe` |
| Default role | Fest / Beweglich / Spielt mit | How a figure starts when placed in a stage set: fixed (part of the scenery), movable (a prop), actor. Pre-sorted offline, changed in the figure sheet. | `DefaultRole` |
| Part (of a figure) | Teil | A piece of a figure the AI suggests on request ("Find parts (AI)" / "Teile finden (KI)"): a label, a short description, a rough box and an attach point on the sprite, what it hangs on (the body or another part) and how (joint, held, worn, fixed). The family removes or undoes them; groundwork for animating parts (M6). | `PartFinding`, `FigureParts`, `StoredParts` |
| Mouth (of a figure) | Mund | The box around a figure's drawn mouth (a mouth, a beak, a snout's mouth) that the parts request finds together with the parts (plan mouths); shown on the parts overlay as "Mouth" / "Mund" and removable like a part. On stage it opens and closes while the figure speaks; a figure without one wobbles a little instead. Set by hand only once an improved figure editor exists. | `FigureParts.mouth`, `FigureDescription.mouth`, `FigureImage.mouth` (`SpriteBox`) |
| Assessment (ask the AI again) | Die KI nochmal fragen | The AI's fresh look at one cut-out figure the family changed ("Ask the AI again" / "Die KI nochmal fragen"): name, default role, makes sounds, orientation, size class, what, description and tags, applied so that the family's values win, with the same undo as the AI scan's results; the latest one is kept per figure. | `FigureAssessment`, `StoredAssessment`, `ReassessFigure` |
| Makes sounds | Spricht / macht Geräusche | The figure can speak or make sounds, so it glows while it talks. | `Figure.makesSounds` |
| Orientation | Wie ist es gemalt? | View (side, top, front) and heading (left, right), so the theater can turn the figure. | `FigureOrientation` |

## Stage sets (`stories`)
| English | German | Meaning | Code |
|---|---|---|---|
| Stage set | Kulisse | A reusable setting for stories: one to six scenes joined by ways, with title, setting text and tags. Library tab "Stage sets" / "Kulissen". | `StageSet` |
| Scene | Szene | One stage-wide view inside a stage set. It has its own background and its own placed figures, and plays as one scene; hence the name (owner, 2026-12-14). If a scene ever spans several of them, the word changes. The code keeps the name `StageScreen`. | `StageScreen` |
| Add scene | Szene hinzufügen | Adds a scene after the current one: which way (left or right), then its background: the same as now, a figure (filtered by default role) or an image through "Make a stage set"'s screen. | `showAddSceneDialog` |
| Several images → one stage set | Mehrere Bilder → eine Kulisse | In the Images tab: pick up to six images in the scenes' order; each goes through "Make a stage set"'s screen, then one stage set opens with a scene per image. | `makeStageSetFromImages` |
| Background of a scene | Hintergrund | Paper (a fill such as meadow or sky) or a figure, usually a background plate. The list filters by default role. | `ScreenBase`: `PaperScreenBase`, `PlateScreenBase` |
| Placed figure, stage role | Fest / Beweglich / Spielt mit | A figure placed in a scene. Its role in this stage set starts as the default role and is the only one a story uses. | `Placement`, `StageRole` |
| Way | Der Weg hierher | How the stage moves from one scene to the next: direction (left or right; up and down come with M4), optional tile, length in scenes. | `ScreenWay` |
| Tile | Eine Strecke, die sich unterwegs wiederholt | A paper fill or a figure repeated along a way. | `ScreenWay.loop`, `loopScreens` |
| Play through | Durchspielen | Plays a stage set's scenes one after another, joined by pans. | `stage_set_show.dart` |
| Stage set from an image | Kulisse daraus machen | Choose which parts of an image stand on the stage (none is fine: the whole image becomes the background). The rest becomes the background plate, and the editor opens with those parts placed. | `stage_set_from_image_screen.dart` |
| Stage set from the AI's results | Kulisse daraus machen | "Make a stage set from these" on the last page of "Check the AI's results": the same "Make a stage set" screen per image, with the figures the AI didn't call fixed already taken out and the AI's stage set title and setting; "One stage set per picture" / "Eine Kulisse pro Bild" saves one stage set per image at once. | `makeStageSetDrafts` |
| Start size | – | The height a figure placed from the editor's list starts at, from its size class (a mouse smaller than a house). Not shown as a word in the UI. | `StartSize`, `startScale` |
| Let the AI describe this stage set | Kulisse von der KI beschreiben lassen | One request with all scenes as one picture and the figures' names: a description, tags, and a title and setting where the family left them empty; "Described by the AI" / "Von der KI beschrieben" marks the card; each field has an undo in the editor. | `describeStageSetWithAi`, `StageSetAnalysis` |
| Existing figures, existing stage sets | Vorhandene Figuren, Vorhandene Kulissen | In an image's menu: the Figures or Stage sets tab, sorted by image, at this image. | `showFiguresOf`, `showStageSetsOf` |

## Theater and stories (`theater`, `stories`)
| English | German | Meaning | Code |
|---|---|---|---|
| Story | Geschichte | A saved story with its content (today a script). Library tab "Stories". | `Story`, `StoryContent` |
| Make a story | Geschichte machen | The screen where the family asks the writer for a story ("Write the story" / "Geschichte schreiben"): picked stage sets and figures, "Your idea" / "Deine Idee" or "My own lines" / "Eigene Sätze", tone, genre, a story idea ("Surprise me" / "Überrasch mich"), the story's language. From the Stories tab, a stage set, picked figures or a picture. | `StoryMakerScreen` |
| One idea, one tap (story type c) | Eine Idee, ein Fingertipp | The chooser's second way: an idea typed or said (or none, for a surprise), and the AI builds the story from the library's figures and stage sets. Needs at least one cut-out figure ("Scan a picture first" / "Erst ein Bild scannen"). Mark `made-from-idea`. | `StoryMaking.idea`, `OneTapStory.runIdea` |
| More from the library (story type b) | Mehr aus der Bibliothek | The switch "The AI may add more from the library" on "One picture, one tap" and in "Build from your library": the writer may also use things the family didn't pick. Remembered per way. Mark `with-library-things`. | `withLibrarySwitch`, `MakerInputs.withLibrary` |
| Candidate | — | A library figure or stage set the device pre-selects for the writer by its text metadata and sends as optional (text only); the writer uses those that fit. | `libraryCandidates`, `FigureCandidate`, `StageSetCandidate` |
| Trip into the library | Ausflug in die Bibliothek | "Get more from the library" / "Mehr aus der Bibliothek holen" in the builder: the library with "Add to my story" / "Zu meiner Geschichte" and "Back to my story" / "Zurück zu meiner Geschichte"; what was added comes back picked, what is new is marked "New" / "Neu". | `VisitLibrary`, `LibraryTripCollector` |
| Your story (review) | Deine Geschichte | The screen after writing: "Play the story" / "Geschichte abspielen", a change field per scene and for the whole story, "Change the story" / "Geschichte ändern", "Done" / "Fertig", "Write again", "Make a new story from this" / "Neue Geschichte daraus machen", "Throw away this draft" / "Diesen Entwurf wegwerfen". | `StoryReviewScreen` |
| Version | Version | One story of a chain, numbered from the chain's start ("Version 3"); "Make a new story from this", an edit of a newer app's story and a translation each make the next. The card's chip "Version n" opens "Versions" / "Versionen". | `StoryVersion`, `storyVersionNumber` |
| Chain (of versions) | — | The stories linked by "based on"; the Stories tab shows one card per chain under "All" (the newest version, "EN · DE" when both languages are in it). Not a stored object: grouped on the device. | `StoryChain`, `storyChains` |
| Translate into English / German | Ins Englische / Ins Deutsche übersetzen | Makes a new draft story in the other language from a story (the AI translates its texts, role names that are words included; recordings are dropped); the original stays. In a card's menu, the versions sheet and the review. | `TranslateStory`, `StoryTranslator`, `TranslateStoryScreen` |
| Draft, Sample | Entwurf, Beispiel | System marks on a story card and filters on the Stories tab: a written story not yet "Done", a sample that came with the app. Set by the app only, never a tag. | `SystemMark` |
| Script | — | The validated play: cast, scenes, timed steps. The contract between LLM, player and editor (ADR-0003). | `stories` (part `script`) |
| Scene (script) | — | One part of a script on one background. Each scene of a stage set plays as one script scene. | `Scene` |
| Try on stage | Auf der Bühne ausprobieren | A short show with up to four figures of one image on plain paper or the whole image. Its background is labelled "Backdrop" / "**Kulisse**", which clashes with the stage set in German. | `try_on_stage_screen.dart`, `Backdrop` |
| Speaker cue | Wer spricht gerade? | How the speaking figure is marked: nothing, glow, wiggle, spotlight, breathe, hop. | `SpeakerCueStyle` |
| Caption | Text auf der Bühne | Band at the bottom or speech bubble. | `CaptionStyle` |
| Sample show | Beispiel-Theater | The built-in demo show. | `lib/app/demo/` |
| Effects look | Wie sehen die Effekte aus? | Stage setting: effects drawn as the story chose (automatic), always as paper cut-outs, or always in crayon. | `EffectsLook` |
| Weather looks | Wetterstimmung | Stage setting: the story's weather, season and mood colour the stage ("As the story says"), or no tints ("Off"; rain, snow, thunder and the night stay). | `WeatherLooks` |
| Light source (tag category) | Lichtquelle | What kind of light source a figure is (sun, moon, star, lamp, candle, fire, window, rainbow, magic, other light): it glows on stage and the writer names it as `lightsource:<word>`. Renamed from `light:` (label "Light" / "Licht") in plan effects-round-2 so it can't be confused with a light effect; a stored `light:` reads as `lightsource:`, and the AI scan keeps its wire key `light` until its wording is measured again. | `TagCategory.lightsource` |
| Glow (tag category) | Leuchten | How a light glows: `optional` (only when the story says so) and a colour hint. | `TagCategory.glow` |
| Effect, look, change of light, scene change | – (not shown as words) | Terms of the [effects catalog](effects-catalog.md): an *effect* plays on the stage or a figure (rain, sparkle, a bow); a *look* is a scene's weather, time of day, season and mood; a *change of light* (`transition:*`) changes the time within a scene while it plays on (night falls, a sunset, the lights go out), unlike a *state* (`time:evening`, `dark:room`), which sets a scene's light for the whole scene or from a point on; a *scene change* is how one scene turns into the next (cut, pan, fade, iris …). A *light effect* (`light:*`) lights from a source with a tint and never darkens; the *directed light* (`light` step) is a beam onto a target. | `StageEffectStep`, `SceneLook`, `SceneTransition`, `LightStep` |
| Effect id | – (not shown) | An effect's open name, from general to specific: `weather:storm:rain`, `light:lamp`, `transition:sunset`. The first word is its category; the stage plays the most specific id it knows and keeps the rest ([ADR-0030](architecture/adr/0030-effects-are-open-hierarchical-ids.md)). Words after it set its settings (`light:lamp red flickering`). | `EffectId`, `EffectSettings`, `resolveEffect` |
| Dark room | – (not shown) | A time of the scene's light that is no time of day: an unlit room, dark without sky; drawn lamps, candles, fire and windows still glow and light a pool (`dark:room`; the lights go out: `transition:lights-out`). | `darkRoom` (`times.json`), `SceneTime.darkRoom` |
| Shadow area | – (not shown) | A darkened soft area around a role, at a point or over the ground, sky or stage (`shadow:area`); cast, looming and passing shadows are their own effects. | `shadow:area` (`effects.json`) |
| Cast shadow | – (not shown) | A figure's own shadow on the ground, away from a light: real from the low sun, the moon, a beam or a placed light, mild under the feet when a sun is visible or the weather is sunny, none otherwise; `shadow:cast` forces it, `shadow:none` takes it away. | `castShadowOf`, `StageShadows`, `shadow:cast`, `shadow:none` |
| Looming shadow | – (not shown) | A role's big silhouette (or a shape) growing on the back wall, also before the role comes in. | `shadow:looming`, `LoomingShadow` |
| Passing shadow | – (not shown) | A shape's shadow (a bird, wings, a cloud, a blob) sweeping across the stage. | `shadow:passing`, `PassingShadow` |

## Settings and AI (`app`, `ai_access`)
| English | German | Meaning | Code |
|---|---|---|---|
| Settings | Einstellungen | The grown-ups' settings hub behind the parent gate: Theater (stage and voices) and AI (OpenRouter). | `SettingsScreen` |
| AI (OpenRouter) | KI (OpenRouter) | The parent's own OpenRouter account the app uses for AI: connect by signing in or by pasting a key, see the key's limit and usage, choose the models, disconnect (ADR-0016). | `AiSettingsScreen`, `AiConnectionState` |
| Key | Schlüssel | The OpenRouter key; kept only in the device's secure storage. | `KeyStore` |
| Consent | Zustimmung | The parent's one-time consent to send data to OpenRouter (what, to whom, when, cost, withdrawing); given after connecting or before a first send behind the parent gate, withdrawable in the AI settings; without it nothing is sent. | `AiConsent`, `ensureAiConsent` |
| Cost gate | Kostenschranke | The parent's opt-in setting in the AI settings ("Ask a parent before paid requests", off by default): a paid AI request that would take today's spend over the daily limit (0.50 USD unless changed) asks for the parent gate first; free models never ask. | `CostGate`, `ensureAiSend` |
| Audience | Für wen | Whom the stories are for, picked by a parent in the AI settings ("Who are the stories for?" / "Für wen sind die Geschichten?"): "Young children" / "Kleine Kinder" (the default), "Older children and teens" / "Größere Kinder und Jugendliche", "Grown-ups" / "Erwachsene"; sets the rules every AI request goes out under, plus the family's own extra rules. Each story records the audience it was written under and shows it as a chip; a story for young children plays gentle effects. | `AiAudience`, `AudienceRules`, `StoryAudience`, `AudienceLimits` |
| Language check | Sprachprüfung | The word check on everything the family sends to the AI and on every answer, by the audience: young children are spared mild and strong words, older children and teens strong ones, grown-ups none. A blocked text says where it is ("This can't be sent for young children" / "Das kann für kleine Kinder nicht gesendet werden") and opens the screen that changes it; a parent may mark a word as fine on this device. An answer that still holds words after one retry is kept and shown only behind the parent gate ("Show anyway" / "Trotzdem anzeigen"). Hand-written German and English lists (plan language-check, ADR-0016). | `WordCheck`, `AiUnsuitableInput`, `AiUnsuitableContent`, `resolveUnsuitableInput`, `confirmShowAnyway` |
| Fine words | Erlaubte Wörter | Words a parent marked as fine for this family behind the parent gate; they pass the language check on this device only, listed in the AI settings to remove them. | `FineWords`, `FineWordsCard` |
| Report this | Melden | A parent reports an AI text that shouldn't have come: behind the parent gate a mail draft to the project with the app version, model and audience, and the text only when "Include the text" is ticked; nothing leaves until the family sends the mail. | `reportAiOutput`, `reportStory` |
| Parent gate | Elternschranke | The question before settings, costs, sharing and deleting: a multiplication asked in words ("What is seven times eight?"), answered on a number pad; three wrong answers bring a new question. | `confirmByParent` |
| Send notice | Hinweis beim Senden | The small line at a send button: what goes to OpenRouter and the estimated cost. | `AiSendNotice` |
| Analyse (AI scan) | Von der KI analysieren lassen | Sends an image to the AI, which names and describes its figures (name, default role, "makes sounds", orientation, description) and the image; it fills only what the family hasn't set. At the end of a scan ("Let the AI analyze and name the figures" / "Von der KI analysieren und benennen lassen") or from an image's menu; an analysed image carries a small mark ("Analyzed by the AI"), a name from the AI says "Named by the AI" / "Von der KI benannt" until the family changes it. The UI writes "analyze" (US English). | `DrawingAnalyzer`, `AiScanRun`, `DrawingLibrary.applyAnalysis` |
| AI results | KI-Ergebnisse | After an analysis the family checks the AI's results ("Check the AI's results" / "KI-Ergebnisse prüfen"): one page per picture and per figure; each field the AI set can be edited in place and has a small undo ("Back to before the AI" / "Zurück zum Stand vor der KI") while it still holds the AI's value. Opened from the analysis result ("Check the results" / "Ergebnisse prüfen"), after reviewing analysed photos, and from an image's menu ("AI results" / "KI-Ergebnisse"). | `AiResultsPager`, `FigureFields`, `DrawingFields`, `AppliedFigure.canUndo` |
| Model slot ("Pictures") | Modell ("Bilder") | A capability a consumer asks the AI for, with one model chosen per slot: today `vision` (image and text in, structured answer out), shown as "Pictures" / "Bilder"; `text` joins in M4. | `AiModelSlot` |
