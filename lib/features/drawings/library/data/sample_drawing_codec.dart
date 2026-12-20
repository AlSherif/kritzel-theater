// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:typed_data';

import 'package:kritzel_theater/features/resources/resources.dart'
    show SampleFiles;

import '../domain/figure.dart';
import '../domain/figure_orientation.dart';
import '../domain/ids.dart';
import '../domain/sample_drawings.dart';
import 'analysis_codec.dart';
import 'row_codec.dart'
    show
        defaultRoleFromStored,
        defaultRoleToStored,
        familyEditedFromStored,
        familyEditedToStored;

// A sample drawing in the app's sample pack (plan sample-stories, Decision 3): `<id>.json` in
// the pack's `drawings/` folder with the drawing's own images beside it, `<id>.jpg` (the
// drawing), `<figure id>.png` and `<figure id>.mask.png` (a cut-out's sprite and mask, as the
// library stores them) and `<plate id>.jpg` (a plate). The scan record is the library's own
// `result_json` (analysis codec); names, roles and views are the library's stored strings.
// Strict: unknown or missing keys, unknown values and a newer [sampleDrawingFormat] are a
// [FormatException].

/// The version of a sample drawing's JSON this code writes and reads.
const sampleDrawingFormat = 1;

const _views = {
  FigureView.side: 'side',
  FigureView.top: 'top',
  FigureView.front: 'front',
  FigureView.none: 'none',
};

/// The file names of the sample drawing [id]'s image, a cut-out's sprite and mask, a plate.
String sampleDrawingImage(String id) => '$id.jpg';
String sampleSprite(String figure) => '$figure.png';
String sampleMask(String figure) => '$figure.mask.png';
String samplePlateImage(String plate) => '$plate.jpg';

/// [drawing] as the pack keeps it: its JSON (`<id>.json`) and its images by file name.
({Map<String, Object?> json, Map<String, Uint8List> files}) encodeSampleDrawing(
    SampleDrawing drawing) {
  final id = drawing.id.value;
  final files = <String, Uint8List>{sampleDrawingImage(id): drawing.jpeg};
  for (final c in drawing.cutOuts) {
    files[sampleSprite(c.id.value)] = c.draft.spritePng;
    files[sampleMask(c.id.value)] = c.draft.maskPng;
  }
  for (final p in drawing.plates) {
    files[samplePlateImage(p.id.value)] = p.jpeg;
  }
  return (
    json: {
      'format': sampleDrawingFormat,
      'id': id,
      'analysis': switch (drawing.analysis) {
        null => null,
        final analysis => {
            'analysedAt': drawing.analysedAt!.toUtc().toIso8601String(),
            'result': jsonDecode(encodeAnalysis(analysis)),
          },
      },
      'cutOuts': [
        for (final c in drawing.cutOuts)
          {
            'id': c.id.value,
            'box': [
              c.draft.box.x,
              c.draft.box.y,
              c.draft.box.width,
              c.draft.box.height
            ],
            'defaultRole': defaultRoleToStored(c.draft.defaultRole),
            'name': c.draft.name,
            'makesSounds': c.draft.makesSounds,
            'view': _views[c.draft.orientation.view],
            'headingDeg': c.draft.orientation.headingDeg,
            'familyEdited': familyEditedToStored(c.draft.familyEdited),
            'foundByAi': c.draft.foundByAi,
            'finding': c.finding,
          },
      ],
      'plates': [
        for (final p in drawing.plates)
          {
            'id': p.id.value,
            'removed': [for (final r in p.removed) r.value]..sort(),
          },
      ],
    },
    files: files,
  );
}

/// Reads the sample drawing [id] from [files] (the pack's `drawings/` folder). Throws a
/// [FormatException] for a document this code can't read, and whatever [files] throws for a
/// missing file.
Future<SampleDrawing> readSampleDrawing(SampleFiles files, String id) async {
  final o = _object(jsonDecode(utf8.decode(await files('$id.json'))),
      const {'format', 'id', 'analysis', 'cutOuts', 'plates'}, 'drawing');
  if (o['format'] != sampleDrawingFormat) {
    throw FormatException('format: ${o['format']} is not $sampleDrawingFormat');
  }
  if (o['id'] != id) throw FormatException('id: ${o['id']} is not $id');
  final analysis = switch (o['analysis']) {
    null => null,
    final json => _object(json, const {'analysedAt', 'result'}, 'analysis'),
  };
  final cutOuts = <SampleCutOut>[];
  for (final json in _list(o['cutOuts'], 'cutOuts')) {
    final c = _object(
        json,
        const {
          'id',
          'box',
          'defaultRole',
          'name',
          'makesSounds',
          'view',
          'headingDeg',
          'familyEdited',
          'foundByAi',
          'finding',
        },
        'cutOut');
    final figure = _string(c['id'], 'cutOut.id');
    final box = [for (final v in _list(c['box'], 'box')) _int(v, 'box')];
    if (box.length != 4) throw const FormatException('box: four numbers');
    final role = _string(c['defaultRole'], 'defaultRole');
    if (defaultRoleToStored(defaultRoleFromStored(role)) != role) {
      throw FormatException('defaultRole: $role');
    }
    final view =
        _views.entries.where((e) => e.value == c['view']).firstOrNull?.key;
    if (view == null) throw FormatException('view: ${c['view']}');
    final heading = c['headingDeg'];
    if (heading != null && heading is! int) {
      throw FormatException('headingDeg: $heading');
    }
    final edited = _string(c['familyEdited'], 'familyEdited');
    if (familyEditedToStored(familyEditedFromStored(edited)) != edited) {
      throw FormatException('familyEdited: $edited');
    }
    final makesSounds = c['makesSounds'];
    if (makesSounds != null && makesSounds is! bool) {
      throw FormatException('makesSounds: $makesSounds');
    }
    final foundByAi = c['foundByAi'];
    if (foundByAi is! bool) throw FormatException('foundByAi: $foundByAi');
    final finding = c['finding'];
    if (finding != null && finding is! int) {
      throw FormatException('finding: $finding');
    }
    final name = c['name'];
    if (name != null && name is! String) throw FormatException('name: $name');
    final FigureOrientation orientation;
    try {
      orientation = FigureOrientation.of(view, heading as int?);
    } on ArgumentError catch (e) {
      throw FormatException('orientation: ${e.message}');
    }
    cutOuts.add((
      id: FigureId(figure),
      draft: FigureDraft(
        spritePng: await files(sampleSprite(figure)),
        maskPng: await files(sampleMask(figure)),
        box: _checked(() =>
            PixelBox(x: box[0], y: box[1], width: box[2], height: box[3])),
        defaultRole: defaultRoleFromStored(role),
        name: name as String?,
        makesSounds: makesSounds as bool?,
        orientation: orientation,
        familyEdited: familyEditedFromStored(edited),
        foundByAi: foundByAi,
      ),
      finding: finding as int?,
    ));
  }
  final plates = <SamplePlate>[];
  for (final json in _list(o['plates'], 'plates')) {
    final p = _object(json, const {'id', 'removed'}, 'plate');
    final plate = _string(p['id'], 'plate.id');
    plates.add((
      id: FigureId(plate),
      jpeg: await files(samplePlateImage(plate)),
      removed: {
        for (final r in _list(p['removed'], 'removed'))
          FigureId(_string(r, 'removed')),
      },
    ));
  }
  final jpeg = await files(sampleDrawingImage(id));
  return _checked(() => SampleDrawing(
        id: DrawingId(id),
        jpeg: jpeg,
        analysis: analysis == null
            ? null
            : decodeAnalysis(jsonEncode(analysis['result'])),
        analysedAt: analysis == null
            ? null
            : DateTime.tryParse(_string(analysis['analysedAt'], 'analysedAt'))
                    ?.toUtc() ??
                (throw const FormatException('analysedAt: not a date')),
        cutOuts: cutOuts,
        plates: plates,
      ));
}

Map<String, Object?> _object(Object? json, Set<String> keys, String what) {
  if (json is! Map<String, Object?>) {
    throw FormatException('$what: not an object');
  }
  final unknown = json.keys.where((k) => !keys.contains(k));
  if (unknown.isNotEmpty) throw FormatException('$what: unknown $unknown');
  final missing = keys.where((k) => !json.containsKey(k));
  if (missing.isNotEmpty) throw FormatException('$what: missing $missing');
  return json;
}

List<Object?> _list(Object? json, String what) =>
    json is List<Object?> ? json : throw FormatException('$what: not a list');

String _string(Object? json, String what) =>
    json is String ? json : throw FormatException('$what: not a string');

int _int(Object? json, String what) =>
    json is int ? json : throw FormatException('$what: not an integer');

/// Builds a domain value, turning its [ArgumentError] into a [FormatException].
T _checked<T>(T Function() build) {
  try {
    return build();
  } on ArgumentError catch (e) {
    throw FormatException('${e.message}');
  }
}
