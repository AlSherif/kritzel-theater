// SPDX-License-Identifier: AGPL-3.0-or-later

// The background clean-up spike (plan background-clean-up-spike; docs/evaluations/
// background-clean-up.md): the same holes filled by the app's fill and by AI image models.
//
// Cases: the test photos with every expected actor cut out as the review now cuts it (the
// cut-out fix's recorded EfficientSAM-S masks), the sun or star painted into three of them
// (the lighting spike's `lights.json`; the owner, 2026-12-20: a painted sun, moon or stars
// should go at night), and the three synthetic fill cases. Each case's inputs go to
// `build/eval/background/<case>/` (gitignored); `scripts/background_clean_up.py` runs the
// classical methods and the paler fades on them and draws the side-by-side sheets.
//
// The AI path sends only the straightened sheet (the cropped paper area) with
// `provider.data_collection: "deny"`, built by the app's own client (`OpenAiCompatibleProvider.chatBody`)
// and changed only where an image answer differs from a JSON one (ADR-0016 amendment draft in
// the report). Nothing about a request (image, prompt, key) is printed or logged; the answers
// stay in the local build folder.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/imaging/opencv_ai_image.dart';
import 'package:kritzel_theater/features/drawings/library/data/imaging/opencv_actor_remover.dart';
import 'package:kritzel_theater/features/drawings/library/data/imaging/opencv_memory.dart'
    show floatsOf;
import 'package:kritzel_theater/features/drawings/library/domain/actor_free.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../fixtures/drawings/synthetic.dart';
import '../support/test_photos.dart';
import 'cut_out/cut_out_paths.dart';
import 'cut_out/recorded_model.dart';

/// Where the spike's local inputs and outputs go (gitignored).
const backgroundBuildDir = 'build/eval/background';

/// The long side of the sheet sent to an image model (the scan sends 1280; an image model
/// returns about 1024 to 2048 px, so a little more detail in costs little).
const aiSheetLongSide = 1536;

/// The light-source kinds the owner wants removable at day or night (2026-12-20).
const removableLightKinds = {'sun', 'moon', 'star'};

/// One hole to fill: the drawing (BGR, [width] × [height]), the hole (0 or 255 per pixel,
/// before the remover's dilation), what it held ([remove], for the AI's instruction), what the
/// sheet holds besides and must stay ([keep], for the refined instruction) and, for a synthetic
/// case, the drawing without the figure ([truth]).
final class CleanUpCase {
  CleanUpCase({
    required this.name,
    required this.group,
    required this.width,
    required this.height,
    required this.bgr,
    required this.hole,
    required this.remove,
    required this.maskSource,
    this.keep = const [],
    this.truth,
  });

  final String name;

  /// `figures` (every actor of a test photo), `light` (a painted sun, moon or star) or
  /// `synthetic`.
  final String group;
  final int width, height;
  final Uint8List bgr;
  final Uint8List hole;
  final List<String> remove;

  /// The other things on the sheet (expected.json's items and, for a light case, its actors):
  /// the refined instruction names them as kept.
  final List<String> keep;

  /// How the hole was made (per removed thing), for the report.
  final List<String> maskSource;
  final Uint8List? truth;

  /// The hole as the remover fills it: dilated by [actorMaskDilation].
  Uint8List dilatedHole() => dilate(hole, width, height, actorMaskDilation);
}

/// [mask] (0/255, [width] × [height]) dilated by an ellipse of [radius].
Uint8List dilate(Uint8List mask, int width, int height, int radius) {
  final m = _mat(mask, width, height, cv.MatType.CV_8UC1);
  final kernel = cv.getStructuringElement(
      cv.MORPH_ELLIPSE, (2 * radius + 1, 2 * radius + 1));
  final d = cv.dilate(m, kernel);
  try {
    return Uint8List.fromList(d.data);
  } finally {
    m.dispose();
    kernel.dispose();
    d.dispose();
  }
}

cv.Mat _mat(Uint8List bytes, int width, int height, cv.MatType type) {
  final mat = cv.Mat.zeros(height, width, type);
  mat.data.setAll(0, bytes);
  return mat;
}

/// The three synthetic fill cases (a red disc painted over the truth).
List<CleanUpCase> syntheticCases() => [
      for (final c in fillCases())
        CleanUpCase(
          name: c.name,
          group: 'synthetic',
          width: c.width,
          height: c.height,
          bgr: () {
            final bgr = Uint8List.fromList(c.truth);
            for (var i = 0; i < c.hole.length; i++) {
              if (c.hole[i] == 0) continue;
              bgr[3 * i] = 40;
              bgr[3 * i + 1] = 40;
              bgr[3 * i + 2] = 210;
            }
            return bgr;
          }(),
          hole: c.hole,
          remove: const ['the red disc in the middle'],
          maskSource: const ['synthetic disc'],
          truth: c.truth,
        ),
    ];

/// A removable light source of `lights.json` (a sun, moon or star painted into the background).
typedef LightSource = ({String name, String kind, NormBox box});

/// The removable light sources per photo: the `lights` of [removableLightKinds] and the
/// `optional` entries named as a star.
Map<String, List<LightSource>> removableLights() {
  final json =
      jsonDecode(File('$photosDir/lights.json').readAsStringSync()) as Map;
  NormBox box(List b) => (
        x0: (b[0] as num).toDouble(),
        y0: (b[1] as num).toDouble(),
        x1: (b[2] as num).toDouble(),
        y1: (b[3] as num).toDouble()
      );
  return {
    for (final MapEntry(:key, :value) in (json['photos'] as Map).entries)
      key as String: [
        for (final l in (value as Map)['lights'] as List)
          if (removableLightKinds.contains((l as Map)['kind']))
            (
              name: l['name'] as String,
              kind: l['kind'] as String,
              box: box(l['box'] as List)
            ),
        for (final o in value['optional'] as List)
          if (RegExp(r'\bstar\b').hasMatch((o as Map)['name'] as String) &&
              !(o['name'] as String).contains('dress'))
            (
              name: o['name'] as String,
              kind: 'star',
              box: box(o['box'] as List)
            ),
      ],
  };
}

/// The real cases of [truth]: every actor removed (`figures`), and one case per removable light
/// source (`light`). The holes are the figures as the review cuts them since the cut-out fix:
/// the cut assist with the default model's recorded answer and the recorded EfficientSAM-S
/// masks, saved as sprites (`SheetRun.sprite`); a thing without a model figure falls back to
/// the ink in its box.
Future<List<CleanUpCase>> realCases(TruthPhoto truth,
    {required List<LightSource> lights}) async {
  final run = SheetRun.of(truth);
  final w = run.drawingWidth, h = run.drawingHeight;
  final image = cv.imdecode(run.drawing, cv.IMREAD_COLOR);
  final bgr = Uint8List.fromList(image.data);
  image.dispose();
  final analysis = recordedScan(recordedModels.first.dir, truth.name);
  List<ReviewFigure> figures = const [];
  List<FigureFinding> findings = const [];
  if (analysis != null) {
    findings = analysis.figures;
    final model = RecordedFigureModel(modelMasksDir, truth.name, findings);
    figures = await run.assisted(analysis, model: model);
  }
  Mask? figureFor(TruthActor target) {
    final j = findingFor(target, findings);
    if (j == null) return null;
    final figure = figures.where((f) => f.ai?.finding == j).firstOrNull;
    return figure == null ? null : run.sprite(figure.mask);
  }

  final cases = <CleanUpCase>[];
  final hole = Uint8List(w * h);
  final sources = <String>[];
  for (final actor in truth.actors) {
    final mask = figureFor(actor);
    if (mask == null) {
      sources.add('${actor.name}: ink in its box (no model figure)');
      _or(hole, inkInBox(bgr, w, h, actor.box));
    } else {
      sources.add('${actor.name}: model figure');
      _or(hole, mask.pixels);
    }
  }
  cases.add(CleanUpCase(
    name: truth.name,
    group: 'figures',
    width: w,
    height: h,
    bgr: bgr,
    hole: hole,
    remove: [for (final a in truth.actors) a.name],
    keep: keptWithout([for (final i in truth.items) i.name],
        [for (final a in truth.actors) a.name]),
    maskSource: sources,
  ));
  for (final light in lights) {
    final target = TruthActor(light.name, light.box, (
      x: (light.box.x0 + light.box.x1) / 2,
      y: (light.box.y0 + light.box.y1) / 2
    ));
    final mask = figureFor(target);
    // A model figure must stay inside the light's box (with a margin); otherwise it is another
    // thing the scan boxed there.
    final fits = mask != null && _insideBox(mask, light.box, margin: 0.03);
    cases.add(CleanUpCase(
      name: '${truth.name}--${light.kind}',
      group: 'light',
      width: w,
      height: h,
      bgr: bgr,
      hole: fits ? mask.pixels : inkInBox(bgr, w, h, light.box),
      remove: [light.name],
      keep: keptWithout([
        for (final a in truth.actors) a.name,
        for (final i in truth.items)
          if (boxIou(i.box, light.box) < 0.3) i.name,
      ], [
        light.name
      ]),
      maskSource: [
        '${light.name}: ${fits ? 'model figure' : 'ink in its box (no model figure)'}'
      ],
    ));
  }
  return cases;
}

/// [names] without any of [removed] (a name in both would tell the model to remove and keep
/// the same thing) and without repeats.
List<String> keptWithout(List<String> names, List<String> removed) => [
      ...{...names}.where((n) => !removed.contains(n))
    ];

void _or(Uint8List into, Uint8List mask) {
  for (var i = 0; i < into.length; i++) {
    if (mask[i] != 0) into[i] = 255;
  }
}

bool _insideBox(Mask mask, NormBox box, {required double margin}) {
  final b = mask.bounds;
  if (b == null) return false;
  return b.x >= (box.x0 - margin) * mask.width &&
      b.y >= (box.y0 - margin) * mask.height &&
      b.x + b.width <= (box.x1 + margin) * mask.width &&
      b.y + b.height <= (box.y1 + margin) * mask.height;
}

/// The drawn strokes inside [box] (normalized) of the drawing [bgr]: pixels clearly darker or
/// more colourful than the paper (the box's 90th percentile of brightness), closed by an
/// 11 px ellipse; 0 or 255.
Uint8List inkInBox(Uint8List bgr, int width, int height, NormBox box) {
  final x0 = (box.x0 * width).floor().clamp(0, width - 1);
  final y0 = (box.y0 * height).floor().clamp(0, height - 1);
  final x1 = (box.x1 * width).ceil().clamp(x0 + 1, width);
  final y1 = (box.y1 * height).ceil().clamp(y0 + 1, height);
  final grey = <int>[];
  for (var y = y0; y < y1; y++) {
    for (var x = x0; x < x1; x++) {
      final i = 3 * (y * width + x);
      grey.add((bgr[i] + bgr[i + 1] + bgr[i + 2]) ~/ 3);
    }
  }
  grey.sort();
  final paper = grey[(grey.length * 0.9).floor().clamp(0, grey.length - 1)];
  final mask = Uint8List(width * height);
  for (var y = y0; y < y1; y++) {
    for (var x = x0; x < x1; x++) {
      final i = y * width + x;
      final b = bgr[3 * i], g = bgr[3 * i + 1], r = bgr[3 * i + 2];
      final chroma = math.max(b, math.max(g, r)) - math.min(b, math.min(g, r));
      if (chroma > 45 || (b + g + r) ~/ 3 < paper - 45) mask[i] = 255;
    }
  }
  final m = _mat(mask, width, height, cv.MatType.CV_8UC1);
  final kernel = cv.getStructuringElement(cv.MORPH_ELLIPSE, (11, 11));
  final closed = cv.morphologyEx(m, cv.MORPH_CLOSE, kernel);
  try {
    // The closing's erosion sees zeros past the drawing's border; the strokes themselves stay.
    final out = Uint8List.fromList(closed.data);
    _or(out, mask);
    return out;
  } finally {
    m.dispose();
    kernel.dispose();
    closed.dispose();
  }
}

/// Writes [c]'s inputs and the app's fills to `<dir>/<case>/`: `drawing.png`, `hole.png`
/// (dilated as the remover sees it), `truth.png` (synthetic only), `app.png` (the app's fill:
/// exemplar fill faded to 35 %), `telea.png` (Telea alone) and `case.json`.
Map<String, Object?> writeInputs(CleanUpCase c,
    {String dir = backgroundBuildDir}) {
  final out = Directory('$dir/${c.name}')..createSync(recursive: true);
  void png(String name, Uint8List bytes, cv.MatType type) {
    final mat = _mat(bytes, c.width, c.height, type);
    try {
      File('${out.path}/$name.png')
          .writeAsBytesSync(cv.imencode('.png', mat).$2);
    } finally {
      mat.dispose();
    }
  }

  png('drawing', c.bgr, cv.MatType.CV_8UC3);
  png('hole', c.dilatedHole(), cv.MatType.CV_8UC1);
  if (c.truth case final truth?) png('truth', truth, cv.MatType.CV_8UC3);
  final image = _mat(c.bgr, c.width, c.height, cv.MatType.CV_8UC3);
  final mask = _mat(c.hole, c.width, c.height, cv.MatType.CV_8UC1);
  final watch = Stopwatch()..start();
  var holes = const <HoleFill>[];
  final filled = removeActorsMat(image, mask, report: (f) => holes = f);
  final appMs = watch.elapsedMilliseconds;
  watch.reset();
  final telea = teleaOnlyMat(image, mask);
  final teleaMs = watch.elapsedMilliseconds;
  try {
    File('${out.path}/app.png')
        .writeAsBytesSync(cv.imencode('.png', filled).$2);
    File('${out.path}/telea.png')
        .writeAsBytesSync(cv.imencode('.png', telea).$2);
  } finally {
    image.dispose();
    mask.dispose();
    filled.dispose();
    telea.dispose();
  }
  final holePixels = c.hole.where((v) => v != 0).length;
  final info = <String, Object?>{
    'name': c.name,
    'group': c.group,
    'width': c.width,
    'height': c.height,
    'remove': c.remove,
    'keep': c.keep,
    'maskSource': c.maskSource,
    'holeShare': holePixels / c.hole.length,
    'appHoles': [for (final f in holes) f.name],
    'ms': {'app': appMs, 'telea': teleaMs},
  };
  File('${out.path}/case.json')
      .writeAsStringSync(const JsonEncoder.withIndent('  ').convert(info));
  return info;
}

/// [items] as an English list ("a, b and c").
String _listed(List<String> items) => items.length == 1
    ? items.single
    : '${items.take(items.length - 1).join(', ')} and ${items.last}';

/// The instruction an image model gets for [c]. [version] 1 (Decision 2: remove the named
/// things, keep the paper and the drawn background, invent nothing; "every figure" for the
/// photos); version 2 (after the owner's review, 2026-12-20: GPT Image removed the animals'
/// box and house): only the named things, and the other things on the sheet ([CleanUpCase.keep])
/// named as kept.
String instructionFor(CleanUpCase c, {int version = 1}) {
  final things = _listed(c.remove);
  if (version == 2) {
    final keep = c.keep.isEmpty
        ? ''
        : ' Keep every other drawn thing exactly where and as it is, in particular: '
            '${_listed(c.keep)}.';
    return 'Remove only ${c.remove.length == 1 ? 'this' : 'these'} from this '
        '${c.group == 'synthetic' ? 'image' : 'photo of a child\'s drawing'}: $things.$keep '
        'Where a removed thing was, continue the paper and the background drawn around it '
        '(colours, scribbles, lines, paper texture) in the same crayon, paint or pencil style. '
        'Remove, add or move nothing else; keep the framing and size; add no text.';
  }
  final what = switch (c.group) {
    'light' => 'Remove $things from this photo of a child\'s drawing',
    'synthetic' => 'Remove $things from this image',
    _ => 'Remove every figure from this photo of a child\'s drawing: $things',
  };
  return '$what. Where it was, continue the paper and the background that is drawn around it '
      '(colours, scribbles, lines, paper texture) in the same crayon, paint or pencil style, '
      'as if it had never been drawn. Keep everything else exactly as it is: the same '
      'framing, size and position of every other line. Invent nothing new and add no text.';
}

/// The chat-completions body for an image answer: the app's client builds it (so the
/// `provider` field with `data_collection: "deny"` is the app's own), then only what an image
/// answer needs differs: no JSON `response_format` and no `max_tokens` (image-only providers
/// don't take them), `modalities: ["image", "text"]`.
Map<String, Object?> imageRequestBody(OpenAiCompatibleProvider client,
    String model, Uint8List jpeg, String instruction) {
  final body = client.chatBody(
      model,
      AiRequest(
        slot: AiModelSlot.vision,
        instructions:
            'You edit photos of children\'s drawings and answer with the edited image.',
        parts: [AiText(instruction), AiImage(jpeg, 'image/jpeg')],
        schemaName: 'unused',
        jsonSchema: const {'type': 'object'},
        maxOutputTokens: 1,
      ));
  body
    ..remove('response_format')
    ..remove('max_tokens')
    ..['modalities'] = ['image', 'text'];
  return body;
}

/// A model entry `<id>@images` is an image-only model OpenRouter serves only on its images
/// endpoint (`POST /images`), not on chat completions.
bool usesImagesApi(String entry) => entry.endsWith('@images');

/// The model id of an entry (without `@images`).
String modelIdOf(String entry) => entry.split('@').first;

/// The images-endpoint body for an image-only model: the instruction as `prompt`, the sheet as
/// the one `input_references` data URL, and the app's `provider` field reduced to what that
/// endpoint takes (`data_collection: "deny"`; it has no `require_parameters`).
Map<String, Object?> imagesApiBody(OpenAiCompatibleProvider client,
    String model, Uint8List jpeg, String instruction) {
  final chat = imageRequestBody(client, model, jpeg, instruction);
  final provider = chat['provider'];
  return {
    'model': model,
    'prompt': instruction,
    'input_references': [
      {
        'type': 'image_url',
        'image_url': {'url': 'data:image/jpeg;base64,${base64Encode(jpeg)}'},
      }
    ],
    if (provider is Map)
      'provider': {'data_collection': provider['data_collection']},
  };
}

/// The first image of an answer as bytes, or null: a chat answer's
/// `choices[0].message.images[0].image_url.url` (a data URL) or an images-endpoint answer's
/// `data[0].b64_json`.
Uint8List? imageOfAnswer(Map<String, Object?> body) {
  final data = body['data'];
  if (data is List && data.isNotEmpty) {
    final b64 = (data.first is Map) ? (data.first as Map)['b64_json'] : null;
    if (b64 is! String) return null;
    try {
      return base64Decode(b64);
    } on FormatException {
      return null;
    }
  }
  final choices = body['choices'];
  if (choices is! List || choices.isEmpty) return null;
  final first = choices.first;
  final message = first is Map ? first['message'] : null;
  final images = message is Map ? message['images'] : null;
  if (images is! List || images.isEmpty) return null;
  final image = images.first;
  final imageUrl = image is Map ? image['image_url'] : null;
  final url = imageUrl is Map ? imageUrl['url'] : null;
  if (url is! String) return null;
  final comma = url.indexOf(',');
  if (!url.startsWith('data:') || comma < 0) return null;
  try {
    return base64Decode(url.substring(comma + 1));
  } on FormatException {
    return null;
  }
}

/// [answer] (any image OpenCV reads) scaled to [width] × [height], BGR.
Uint8List fitted(Uint8List answer, int width, int height) {
  final decoded = cv.imdecode(answer, cv.IMREAD_COLOR);
  if (decoded.isEmpty) {
    decoded.dispose();
    throw ArgumentError('Not a readable image');
  }
  final resized =
      cv.resize(decoded, (width, height), interpolation: cv.INTER_AREA);
  try {
    return Uint8List.fromList(resized.data);
  } finally {
    decoded.dispose();
    resized.dispose();
  }
}

/// [fill] (BGR, same size) pasted into [drawing] only inside [hole] (0/255), blended over a
/// ramp of [feather] px at the hole's rim, as the app would take an AI answer: nothing outside
/// the hole changes.
Uint8List pasteInHole(
    Uint8List drawing, Uint8List fill, Uint8List hole, int width, int height,
    {double feather = 4}) {
  final m = _mat(hole, width, height, cv.MatType.CV_8UC1);
  final (d, l) =
      cv.distanceTransform(m, cv.DIST_L2, cv.DIST_MASK_5, cv.DIST_LABEL_CCOMP);
  final distances = floatsOf(d);
  m.dispose();
  d.dispose();
  l.dispose();
  final out = Uint8List.fromList(drawing);
  for (var i = 0; i < hole.length; i++) {
    if (hole[i] == 0) continue;
    final a = math.min(1.0, distances[i] / feather);
    for (var c = 0; c < 3; c++) {
      out[3 * i + c] =
          (a * fill[3 * i + c] + (1 - a) * drawing[3 * i + c]).round();
    }
  }
  return out;
}

/// Mean absolute difference per channel value between [a] and [b] outside [hole] grown by
/// [margin] px: how much an answer redrew what it should have kept.
double changedOutside(Uint8List a, Uint8List b, Uint8List hole, int width,
    int height, int margin) {
  final grown = dilate(hole, width, height, margin);
  var sum = 0, n = 0;
  for (var i = 0; i < grown.length; i++) {
    if (grown[i] != 0) continue;
    for (var c = 0; c < 3; c++) {
      sum += (a[3 * i + c] - b[3 * i + c]).abs();
    }
    n += 3;
  }
  return n == 0 ? 0 : sum / n;
}

/// One paid request's record (no image, no prompt).
final class AiRun {
  AiRun(this.model, this.caseName);

  final String model, caseName;
  int status = 0;
  double costUsd = 0;

  /// The instruction's version ([instructionFor]).
  int instruction = 1;

  /// The cost is the request's estimate (no cost came back).
  bool costEstimated = false;
  int ms = 0;
  String? error;
  String? provider;
  int? width, height;
  double? changedOutside;

  Map<String, Object?> toJson() => {
        'model': model,
        'case': caseName,
        'status': status,
        'costUsd': costUsd,
        if (costEstimated) 'costEstimated': true,
        if (instruction != 1) 'instruction': instruction,
        'ms': ms,
        if (provider != null) 'provider': provider,
        if (error != null) 'error': error,
        if (width != null) 'answerSize': [width, height],
        if (changedOutside != null) 'changedOutside': changedOutside,
      };
}

/// File-name form of a model id.
String slugOf(String model) =>
    model.replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '-');

/// Sends every case of [cases] to every model of [models], one request each, until the spend
/// would pass [budgetUsd] ([estimateUsd] per request is kept free before each one). The spend
/// counts every request recorded in [dir]'s `ai-runs.json` (the cap holds across runs), and a
/// request whose cost is unknown (no answer, or an answer without `usage.cost`) counts with its
/// estimate; only a refused request (4xx) counts nothing. Writes `ai-<model>[-<tag>].png` (the
/// answer scaled to the drawing; [tag] tells a repeat run apart, `v<n>` by default for an
/// [instruction] other than 1) and `ai-<model>[-<tag>]-pasted.png`
/// (pasted into the hole only) to each case's folder, and `ai-runs.json` (cost, time, status per
/// request). An answer that can't be read is recorded as an error; the run goes on.
Future<List<AiRun>> runAi({
  required String apiKey,
  required List<String> models,
  required List<CleanUpCase> cases,
  required double budgetUsd,
  required Map<String, double> estimateUsd,
  http.Client? httpClient,
  String dir = backgroundBuildDir,
  String tag = '',
  int instruction = 1,
  void Function(String line)? progress,
}) async {
  // An instruction other than v1 always writes its own files (never over the v1 answers).
  final runTag = instruction != 1 && tag.isEmpty ? 'v$instruction' : tag;
  if (instruction == 2) {
    final stale = [
      for (final c in cases)
        if (c is _ReadCase && !c.hasKeepList) c.name
    ];
    if (stale.isNotEmpty) {
      throw StateError(
          'No keep list in ${stale.join(', ')}: write the inputs again '
          '(KRITZEL_EVAL_BACKGROUND=1) before an instruction v2 run.');
    }
  }
  final transport = httpClient ?? http.Client();
  final client = OpenAiCompatibleProvider(http: transport);
  final runs = <AiRun>[];
  final file = File('$dir/ai-runs.json');
  final previous = file.existsSync()
      ? (jsonDecode(file.readAsStringSync()) as List)
          .cast<Map<String, Object?>>()
      : <Map<String, Object?>>[];
  var spent = previous.fold(
      0.0, (sum, r) => sum + ((r['costUsd'] as num?)?.toDouble() ?? 0));
  void save() => file
    ..createSync(recursive: true)
    ..writeAsStringSync(const JsonEncoder.withIndent('  ')
        .convert([...previous, for (final r in runs) r.toJson()]));
  try {
    for (final model in models) {
      for (final c in cases) {
        final estimate = estimateUsd[model] ?? 0.25;
        if (spent + estimate > budgetUsd) {
          progress?.call('stop: \$${spent.toStringAsFixed(4)} spent, '
              'next request could pass the cap');
          return runs;
        }
        final run = AiRun(runTag.isEmpty ? model : '$model#$runTag', c.name)
          ..instruction = instruction;
        runs.add(run);
        final png = _png(c.bgr, c.width, c.height);
        final jpeg = aiImageSync(png, maxLongSide: aiSheetLongSide);
        final images = usesImagesApi(model);
        final id = modelIdOf(model);
        final body = images
            ? imagesApiBody(
                client, id, jpeg, instructionFor(c, version: instruction))
            : imageRequestBody(
                client, id, jpeg, instructionFor(c, version: instruction));
        final watch = Stopwatch()..start();
        http.Response response;
        try {
          response = await transport
              .post(
                  Uri.parse('${openRouterBaseUrl.toString()}/'
                      '${images ? 'images' : 'chat/completions'}'),
                  headers: {
                    'Authorization': 'Bearer $apiKey',
                    'Content-Type': 'application/json',
                  },
                  body: jsonEncode(body))
              .timeout(const Duration(minutes: 4));
        } on Exception catch (e) {
          // It may still be billed: count the estimate.
          run
            ..error = e.runtimeType.toString()
            ..costUsd = estimate
            ..costEstimated = true;
          spent += estimate;
          save();
          continue;
        }
        run.ms = watch.elapsedMilliseconds;
        run.status = response.statusCode;
        Map<String, Object?>? answer;
        try {
          final decoded = jsonDecode(utf8.decode(response.bodyBytes));
          if (decoded is Map<String, Object?>) answer = decoded;
        } on FormatException {
          answer = null;
        }
        final usage = answer?['usage'];
        final refused = run.status >= 400 && run.status < 500;
        if (usage is Map && usage['cost'] is num) {
          run.costUsd = (usage['cost'] as num).toDouble();
        } else if (!refused) {
          run
            ..costUsd = estimate
            ..costEstimated = true;
        }
        spent += run.costUsd;
        final provider = answer?['provider'];
        if (provider is String) run.provider = provider;
        final error = answer?['error'];
        if (error is Map) {
          run.error = '${error['code'] ?? ''} ${error['message'] ?? ''}'.trim();
        }
        Uint8List? image;
        try {
          image = answer == null ? null : imageOfAnswer(answer);
        } on Object catch (e) {
          run.error ??= 'unreadable answer (${e.runtimeType})';
        }
        if (image == null) {
          run.error ??= 'no image in the answer';
        } else {
          try {
            final decoded = cv.imdecode(image, cv.IMREAD_COLOR);
            run.width = decoded.cols;
            run.height = decoded.rows;
            decoded.dispose();
            final fill = fitted(image, c.width, c.height);
            final hole = c.dilatedHole();
            run.changedOutside =
                changedOutside(fill, c.bgr, hole, c.width, c.height, 8);
            final slug =
                '${slugOf(modelIdOf(model))}${runTag.isEmpty ? '' : '-$runTag'}';
            File('$dir/${c.name}/ai-$slug.png')
                .writeAsBytesSync(_png(fill, c.width, c.height));
            File('$dir/${c.name}/ai-$slug-pasted.png').writeAsBytesSync(_png(
                pasteInHole(c.bgr, fill, hole, c.width, c.height),
                c.width,
                c.height));
          } on Object catch (e) {
            run.error = 'unreadable image (${e.runtimeType})';
          }
        }
        progress?.call('${c.name} · $model: ${run.status} '
            '\$${run.costUsd.toStringAsFixed(4)} ${run.ms} ms'
            '${run.error == null ? '' : ' (${run.error})'}');
        save();
      }
    }
    return runs;
  } finally {
    save();
    client.close();
  }
}

Uint8List _png(Uint8List bgr, int width, int height) {
  final mat = _mat(bgr, width, height, cv.MatType.CV_8UC3);
  try {
    return cv.imencode('.png', mat).$2;
  } finally {
    mat.dispose();
  }
}

/// Reads a case back from its folder (the inputs [writeInputs] wrote).
CleanUpCase readCase(String name, {String dir = backgroundBuildDir}) {
  final folder = '$dir/$name';
  final info = jsonDecode(File('$folder/case.json').readAsStringSync())
      as Map<String, Object?>;
  Uint8List read(String file, int flags) {
    final mat = cv.imread('$folder/$file', flags: flags);
    try {
      return Uint8List.fromList(mat.data);
    } finally {
      mat.dispose();
    }
  }

  final width = info['width']! as int, height = info['height']! as int;
  // `hole.png` is already dilated; erode-free reading is fine for the AI (the instruction names
  // the things, the hole only decides where the answer is pasted).
  final dilated = read('hole.png', cv.IMREAD_GRAYSCALE);
  return _ReadCase(
    name: name,
    group: info['group']! as String,
    width: width,
    height: height,
    bgr: read('drawing.png', cv.IMREAD_COLOR),
    hole: dilated,
    remove: (info['remove']! as List).cast<String>(),
    // Inputs written before the keep list have none; a v2 run checks [hasKeepList].
    keep: ((info['keep'] as List?) ?? const []).cast<String>(),
    hasKeepList: info.containsKey('keep'),
    maskSource: (info['maskSource']! as List).cast<String>(),
  );
}

/// A case read back from disk: its hole is stored dilated already.
final class _ReadCase extends CleanUpCase {
  _ReadCase({
    required super.name,
    required super.group,
    required super.width,
    required super.height,
    required super.bgr,
    required super.hole,
    required super.remove,
    required super.maskSource,
    super.keep,
    required this.hasKeepList,
  });

  /// The case's inputs carry a keep list (written since instruction v2).
  final bool hasKeepList;

  @override
  Uint8List dilatedHole() => hole;
}
