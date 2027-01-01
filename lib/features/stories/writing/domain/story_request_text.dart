// SPDX-License-Identifier: AGPL-3.0-or-later

// The request's input text as the writer reads it (review "Easy AI access & content safety", G3:
// moved out of story_request.dart unchanged, a part so its private helpers stay private).
part of 'story_request.dart';

const _drawnTechniques = {
  'crayon',
  'pencil',
  'coloured_pencil',
  'felt_pen',
  'ballpoint_pen',
  'chalk',
  'ink',
};

/// One facts entry per drawing (by title and words) of the figures and plates the request holds.
Iterable<FigureFacts> _drawingFacts(StoryRequest request) {
  final seen = <String>{};
  return [
    for (final f in [
      ...request.figures.map((f) => f.facts).whereType<FigureFacts>(),
      ...request._plates.values,
    ])
      if (seen.add('${f.drawingTitle}|${f.drawingStyle}|${f.drawingTechnique}'))
        f,
  ];
}

/// How the stager's sheet says a figure's noise: marked as making one of its own, or nothing.
/// Who has lines is the play's, and any figure may have some (ADR-0015 as amended
/// 2026-12-29, the reversal): the sheet calls no figure silent.
String _noiseOf(bool makesSounds) => makesSounds ? ', makes a noise' : '';

String _num(double v) => v.toStringAsFixed(2);

/// The usual size of [figure] in a scene on [place], as a stage scale: its placement there
/// (the first, when it stands there more than once), else its first placement in the request's
/// stage sets, else its size class's start size, else 1.
///
/// It is the unit of every size the writer reads and writes: the request shows a placed
/// figure's size over it ([sizeOverUsual]), the instructions call it size 1, and the answer's
/// mapping multiplies a start, entering or grow size by it. The three must use this one
/// function, or a writer that copies the number it was shown plays the figure at another size.
double usualScale(FigureRef figure, StoryRequest request, StoryPlace? place) {
  final here = place?.screen.figures.where((p) => p.figure == figure);
  if (here != null && here.isNotEmpty) return here.first.scale;
  for (final p in request.places) {
    for (final placed in p.screen.figures) {
      if (placed.figure == figure) return placed.scale;
    }
  }
  final facts =
      request.figures.where((f) => f.ref == figure).firstOrNull?.facts;
  return facts?.startScale ?? 1.0;
}

/// [placed]'s size on [place] as the writer's format counts it: over its figure's usual size
/// there ([usualScale]), so a figure standing at its usual size reads 1, whatever its scale on
/// the stage is.
double sizeOverUsual(
    PlacedFigure placed, StoryRequest request, StoryPlace place) {
  final usual = usualScale(placed.figure, request, place);
  return usual > 0 ? placed.scale / usual : 1.0;
}

String _quote(String? s) => s == null || s.isEmpty ? '(none)' : '"$s"';

String _languageName(String language) =>
    language == 'de' ? 'German' : 'English';

/// [request]'s input text. With [stage] the stager's sheet (plan writer-pipeline): what a
/// figure is and how it stands, without its tags and its placement's description (they tell a
/// playwright who it is, not a stager where it goes), a figure in [brief] without its
/// description too, and the staging wish ([describeStaging]) in place of the family's.
String _describe(
        StoryRequest request, ({Set<String> places, Set<String> figures})? only,
        {bool stage = false, Set<String> brief = const {}}) =>
    _sections(request, only, stage: stage, brief: brief).text;

/// The sections of a request's input text, in order (review "Lights & stage", H2: each has its
/// budget): the family's [material] (the places, the figures, the drawings' look), the
/// [vocabulary] (the looks and the effects the writer may name) and the [wish] (the family's,
/// or the staging wish). [text] is the three in a row.
typedef RequestSections = ({String material, String vocabulary, String wish});

extension RequestSectionsText on RequestSections {
  String get text => '$material$vocabulary$wish';
}

RequestSections _sections(
    StoryRequest request, ({Set<String> places, Set<String> figures})? only,
    {bool stage = false, Set<String> brief = const {}}) {
  final out = StringBuffer();
  final figureByRef = {for (final f in request.figures) f.ref: f};
  String aliasOf(FigureRef ref) => figureByRef[ref]?.alias ?? '?';

  // A placed figure's size is shown as the format counts it (1 = its usual size there), never
  // as its stage scale: a writer copies the number into "start", where the mapping multiplies
  // it by the usual size.
  String placedText(PlacedFigure p, StoryPlace place) {
    final size = _num(sizeOverUsual(p, request, place));
    final f = figureByRef[p.figure];
    final name = p.name ?? f?.facts?.name;
    // A brief sheet doesn't repeat what the figures' list says of the figure.
    if (f != null &&
        brief.contains(f.alias) &&
        (p.name == null || p.name == f.facts?.name) &&
        f.facts?.role == p.role &&
        f.facts?.makesSounds == p.makesSounds) {
      return '${f.alias} at x ${_num(p.x)}, y ${_num(p.y)}, '
          'size $size';
    }
    return '${aliasOf(p.figure)} ${_quote(name)} '
        '(${p.role.name}${_noiseOf(p.makesSounds)}'
        '${stage || p.description == null ? '' : ', ${_quote(p.description)}'}'
        '${stage || p.tags.isEmpty ? '' : ', tags ${p.tags.join(', ')}'}) '
        'at x ${_num(p.x)}, y ${_num(p.y)}, size $size';
  }

  if (request.places.isEmpty) {
    out.writeln('No stage set: every scene plays on "$paperPlace" (an empty '
        'paper stage).');
  } else {
    out.writeln('${only == null ? 'Places' : 'Places (those the story uses)'}'
        ' (a scene plays on one; "$paperPlace" is an empty paper stage):');
    StageSet? current;
    for (final place in request.places) {
      final set = place.stageSet;
      if (!identical(set, current)) {
        current = set;
        out.writeln('${place.optional ? 'Optional stage set from the '
                'family\'s library' : 'Stage set'} ${_quote(set.title)}, '
            'setting ${_quote(set.setting)}'
            '${stage || set.tags.isEmpty ? '' : ', tags ${set.tags.join(', ')}'}. '
            'Its screens are places in path order; a story usually plays '
            'them in order (it may use fewer or come back).');
      }
      if (only != null && !only.places.contains(place.alias)) continue;
      final plateTitle = switch (place.screen.base) {
        PlateScreenBase(:final plate) => request._plates[plate]?.drawingTitle,
        _ => null,
      };
      final way = place.wayIn;
      out.writeln('- ${place.alias}: screen ${place.number}'
          '${way == null ? '' : ', the way in goes ${way.name} from screen ${place.number - 1}'}'
          '${switch (place.screen.base) {
        PlateScreenBase() => ', painted from the drawing ${_quote(plateTitle)}',
        _ => ', plain paper',
      }}.');
      if (place.lights.isNotEmpty) {
        out.writeln('  Its lights (name one as "kind" or "kind N", N counting '
            'that kind from 1): ${describeLights(place.lights)}.'
            '${place.skyTime == null ? '' : ' $skyNightNote'}');
      }
      final live = [
        for (final p in place.screen.figures)
          if (p.isLive) p
      ];
      final painted = [
        for (final p in place.screen.figures)
          if (!p.isLive) p
      ];
      if (live.isNotEmpty) {
        out.writeln('  Standing on it (shown only when cast; put them in '
            '"start" near their place): ${live.map((p) => placedText(p, place)).join('; ')}.');
      }
      if (painted.isNotEmpty) {
        out.writeln('  Painted into the picture (cast one only when the play '
            'gives it lines or moves it): ${painted.map((p) => placedText(p, place)).join('; ')}.');
      }
    }
  }
  out.writeln();
  if (request.figures.isEmpty) {
    out.writeln('No figures: the narrator tells the story alone.');
  } else {
    out.writeln('${only == null ? 'Figures' : 'Figures (those the story uses)'}'
        ' (id: name; what it is; default role, and whether it makes a noise; '
        'size in its world; drawn looking; description${stage ? '' : '; tags'}):');
    var optionalHeading = false;
    for (final figure in request.figures) {
      if (only != null && !only.figures.contains(figure.alias)) continue;
      if (figure.optional && !optionalHeading) {
        optionalHeading = true;
        out.writeln('Optional figures from the family\'s library (use only '
            'those that fit the idea; leave the rest out):');
      }
      final d = figure.facts;
      if (d == null) {
        out.writeln('- ${figure.alias}: (no description)');
        continue;
      }
      out.writeln('- ${figure.alias}: ${_quote(d.name)}; ${d.what ?? '?'}; '
          '${d.role.name}${_noiseOf(d.makesSounds)}; '
          '${d.sizeClass ?? '?'}; looks ${d.looks ?? '?'}'
          '${brief.contains(figure.alias) ? '' : '; ${d.summary ?? ''}'}'
          '${stage ? '' : '; ${d.tags.join(', ')}'}'
          '${d.light == null ? '' : '; lightsource:${_lightText(LightTags(d.light!, glow: d.glow))}'}');
    }
  }
  if (only != null) {
    // Narrowed for size, but every id stays choosable: a repair of an unknown id or a change
    // that brings in a new place or figure needs them.
    final otherPlaces = [
      for (final p in request.places)
        if (!only.places.contains(p.alias)) '${p.alias} screen ${p.number}',
    ];
    final otherFigures = [
      for (final f in request.figures)
        if (!only.figures.contains(f.alias))
          '${f.alias} ${_quote(f.facts?.name)}',
    ];
    if (otherPlaces.isNotEmpty) {
      out.writeln();
      out.writeln('Other places it may use: ${otherPlaces.join('; ')}.');
    }
    if (otherFigures.isNotEmpty) {
      out.writeln();
      out.writeln('Other figures it may use: ${otherFigures.join('; ')}.');
    }
  }
  final style = <String>{}, technique = <String>{};
  for (final f in _drawingFacts(request)) {
    style.addAll(f.drawingStyle);
    technique.addAll(f.drawingTechnique);
  }
  out.writeln();
  out.writeln('The drawings: technique '
      '${technique.isEmpty ? 'unknown' : technique.join(', ')}; style '
      '${style.isEmpty ? 'unknown' : style.join(', ')} (suggested look: '
      '${suggestedLook(request).name}).');
  final material = out.toString();
  out.clear();
  final looks = describeLookChoices(request.looks);
  if (looks.isNotEmpty) {
    out.writeln();
    out.writeln(looks);
  }
  final effects = describeEffectMenu(request.effects);
  if (effects.isNotEmpty) {
    out.writeln();
    out.writeln(effects);
  }
  out.writeln();
  return (
    material: material,
    vocabulary: out.toString(),
    wish: stage ? describeStaging(request) : describeWish(request),
  );
}

/// What the stager is told in place of the family's wish (plan writer-pipeline): the play has
/// the wish, the tone and the genre in it already; the tone's mood and looks still start the
/// staging, and the cast's names are the play's.
String describeStaging(StoryRequest request) {
  final out = StringBuffer();
  if (request.tone case final tone?) {
    out.writeln('The play is written in the tone "${tone.label('en')}": '
        'choose the looks, the light and the weather that fit it.');
  }
  if (request.mood case final mood?) out.writeln('Mood: ${mood.name}.');
  if (request.startLooks case final looks?) {
    out.writeln('Looks to start from (the tone\'s; where the play names a '
        'time of day, a weather or a light, the play decides): mood look '
        '${looks.mood.id}; weather ${looks.weather.id}; time ${looks.time.id}'
        '${looks.note == null ? '' : ' (${looks.note})'}; the look picks the '
        'variants ${looks.variants.map((v) => v.id).join(', ')}.');
  }
  out.writeln('The play is in ${_languageName(request.language)}: a role\'s '
      'name is the name the play gives the figure.');
  _writeEveryonePlays(out, request);
  return out.toString();
}

/// "Everyone plays" (ADR-0035): the figures that must be on stage at least once
/// ([requiredCast]), by id and name; nothing when the family didn't ask.
void _writeEveryonePlays(StringBuffer out, StoryRequest request) {
  final required = requiredCast(request);
  if (required.isEmpty) return;
  out.writeln('Everyone plays: the family asks that each of these figures is '
      'on stage at least once in the story (cast it and place it in a scene '
      'or let it enter; it need not speak, it can simply be there, be looked '
      'at or do something small): '
      '${[
    for (final f in required) '${f.alias} ${_quote(f.facts?.name)}'
  ].join('; ')}.');
}

/// The family's wish as the request's last lines: the prompt (or that there is none), the own
/// lines, then the writer inputs picked (story modifiers spike): a story idea, a tone with its
/// mood, a genre; and the story's language.
String describeWish(StoryRequest request) {
  final out = StringBuffer();
  final language = _languageName(request.language);
  final prompt = request.brief.prompt?.trim() ?? '';
  if (prompt.isEmpty) {
    out.writeln('The family gave no prompt. Make up a story that fits these '
        'figures and places.');
  } else {
    out.writeln('The family asks for: $prompt');
  }
  if (request.ownLines.isNotEmpty) {
    out.writeln('The family wrote these lines; keep each word for word, in '
        'this order, said by this speaker (add only staging and other lines '
        'around them):');
    for (final line in askedLines(request)) {
      out.writeln('- ${saidByOf(line.names, line.anyone, 'narrator')}: '
          '${line.text}');
    }
  }
  for (final (label, modifier) in [
    ('Story idea', request.seed),
    ('Tone (how the story feels)', request.tone),
    ('Genre (what kind of story)', request.genre),
  ]) {
    if (modifier == null) continue;
    out.writeln('$label: ${modifier.label('en')}. ${modifier.text}');
  }
  if (request.mood case final mood?) out.writeln('Mood: ${mood.name}.');
  if (request.startLooks case final looks?) {
    out.writeln('Looks to start from (the tone\'s; change them per scene where '
        'the story asks): mood look ${looks.mood.id}; weather '
        '${looks.weather.id}; time ${looks.time.id}'
        '${looks.note == null ? '' : ' (${looks.note})'}; the look picks the '
        'variants ${looks.variants.map((v) => v.id).join(', ')}.');
  }
  // Decision 9 (owner, 2026-12-22): one picture and no prompt, more than one scene.
  if (prompt.isEmpty && request.places.where((p) => !p.optional).length == 1) {
    out.writeln('There is one place and no prompt: where the story allows it, '
        'tell it in two or three scenes on this place, for example as time '
        'passes (morning to evening or night), so each scene has its own look.');
  }
  _writeEveryonePlays(out, request);
  out.writeln('Write every text of the story in $language, whatever the '
      'language of the names and descriptions above (keep the figures\' names '
      'as the family wrote them).');
  return out.toString();
}

/// The placed figures painted into their screens (fixed and silent) that [script] casts in a
/// scene playing on that screen (Decision 8): the figure of a role on stage or acting there, or
/// one a role turns into. In scene order, each once.
List<BackgroundFigure> figuresTakenFromBackground(
    StoryScript script, StoryRequest request) {
  final castFigure = {for (final c in script.cast) c.id: c.figure};
  final taken = <BackgroundFigure>[];
  for (final scene in script.scenes) {
    final place = switch (scene.backdrop) {
      ScreenBackdrop(:final screen) => request.placeOf(screen),
      _ => null,
    };
    if (place == null) continue;
    final figures = <FigureRef>{};
    for (final p in scene.onStage) {
      if (p.figure ?? castFigure[p.role] case final f?) figures.add(f);
    }
    void visit(TimelineStep step) {
      switch (step) {
        case TogetherStep(:final steps):
          steps.forEach(visit);
        case TransformStep(:final to):
          figures.add(to);
        case EnterStep(:final role):
          if (castFigure[role] case final f?) figures.add(f);
        default:
          break;
      }
    }

    [...?scene.travel?.during, ...scene.timeline].forEach(visit);
    for (final placed in place.screen.figures) {
      if (placed.isLive || !figures.contains(placed.figure)) continue;
      final found = BackgroundFigure(
          place.stageSet.id, place.screen.id, placed.id, placed.figure);
      if (!taken.contains(found)) taken.add(found);
    }
  }
  return taken;
}

/// What the writer reads beside a place whose picture shows a moon or stars and no sun
/// ([skyTimeHint]; owner, 2026-12-31): a hint, never a rule.
const skyNightNote =
    'Drawn moon or stars: a night scene, unless the play wants '
    'another time.';

/// A place's [lights] as text: `lamp; window 1 (optional); window 2`, a kind numbered only when
/// it is there more than once.
String describeLights(List<LightTags> lights) {
  final counts = <String, int>{};
  for (final l in lights) {
    counts.update(lightKindWord(l.kind), (n) => n + 1, ifAbsent: () => 1);
  }
  final seen = <String, int>{};
  return [
    for (final l in lights)
      () {
        final kind = lightKindWord(l.kind);
        final n = seen.update(kind, (n) => n + 1, ifAbsent: () => 1);
        final name = counts[kind]! > 1 ? '$kind $n' : kind;
        return _lightText(l, name: name, ofPlace: true);
      }(),
  ].join('; ');
}

/// [light] as text: its kind as a lighting step names it ([name] when given), whether it is
/// optional and its colour words (every glow word but `optional`). An optional window of a
/// place ([ofPlace]) glows by itself at dusk and at night (owner, 2026-12-31), so its note
/// says that; a figure's window keeps the note of every optional light.
String _lightText(LightTags light, {String? name, bool ofPlace = false}) {
  final colour = [
    for (final g in light.glow)
      if (g != LightTags.optionalWord) g
  ];
  final optional = !light.optional
      ? ''
      : ofPlace && lightKindWord(light.kind) == 'window'
          ? ' (glows at night)'
          : ' (optional: glows only with a glow step)';
  return '${name ?? lightKindWord(light.kind)}'
      '$optional'
      '${colour.isEmpty ? '' : ' (${colour.join(', ')})'}';
}

/// A light word as a lighting step names its kind, as the theater matches light sources
/// ([lightSourceKindOf]).
String lightKindWord(String word) => lightSourceKindOf(word);
