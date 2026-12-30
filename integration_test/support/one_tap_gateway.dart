// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';

import 'package:kritzel_theater/features/ai_access/ai_access.dart';

import '../fixtures/photo_scan_answers.dart';
import 'pipeline_answers.dart';

/// The AI: a scan answers with the default model's recorded answer for the dog photo (or fails
/// with [failScans]); a drawing's parts request (the one-tap chain asks per drawing, plan
/// mouths) with a head and a mouth for every actor it lists (or fails with [failParts]); a story
/// casts the first figure, named after the prompt's "heißt …": first its play (the pipeline's
/// playwright, counted in [writes]), then its staging. When the family asked that everyone
/// plays (ADR-0035), the staging also casts every figure the request names for it and places
/// it in the scene, as a writer does that keeps to the wish; [stageTexts] are the stager's
/// requests.
class OneTapGateway implements AiGateway {
  var scans = 0, writes = 0, parts = 0, partsActors = 0;
  var _name = 'the dog';
  var failParts = false;
  final scanTexts = <String>[];
  final stageTexts = <String>[];
  var failScans = false;
  Completer<void>? holdWrites;

  /// Holds the staging (the request after the play) until completed: the playbill shows.
  Completer<void>? holdStage;

  @override
  Future<CostEstimate?> estimate(AiRequest request) async =>
      const CostEstimate(minUsd: 0.001, maxUsd: 0.004);

  @override
  Future<AiResult> complete(AiRequest request) async {
    final text = request.parts.whereType<AiText>().map((t) => t.text).join();
    if (request.schemaName == 'drawing_parts') {
      parts++;
      if (failParts) throw const AiOffline();
      // One entry per listed actor ("1: box [x0, y0, x1, y1], …"), in the actor's box.
      final listed = RegExp(
              r'^(\d+): box \[([\d.]+), ([\d.]+), ([\d.]+), ([\d.]+)\]',
              multiLine: true)
          .allMatches(text)
          .toList();
      partsActors += listed.length;
      List<double> inBox(Match m, double x0, double y0, double x1, double y1) {
        final b = [for (var i = 2; i <= 5; i++) double.parse(m.group(i)!)];
        return [
          b[0] + x0 * (b[2] - b[0]),
          b[1] + y0 * (b[3] - b[1]),
          b[0] + x1 * (b[2] - b[0]),
          b[1] + y1 * (b[3] - b[1]),
        ];
      }

      return AiResult(
          json: {
            'figures': [
              for (final m in listed)
                {
                  'figure': int.parse(m.group(1)!),
                  'parts': [
                    {
                      'label': 'head',
                      'summary': '',
                      'box': inBox(m, 0.2, 0.0, 0.8, 0.4),
                      'attach': inBox(m, 0.5, 0.4, 0.5, 0.4).sublist(0, 2),
                      'attachedTo': -1,
                      'link': 'joint',
                    },
                  ],
                  'mouth': inBox(m, 0.4, 0.25, 0.6, 0.32),
                },
            ],
          },
          model: 'fake/parts',
          usage: const AiUsage(
              inputTokens: 1500, outputTokens: 300, costUsd: 0.0005));
    }
    if (request.slot == AiModelSlot.vision) {
      scans++;
      scanTexts.add(text);
      if (failScans) throw const AiOffline();
      final recorded = photoScanAnswers['dog-on-a-rug-sideways']!;
      return AiResult(
          json: jsonDecode(recorded.raw) as Map<String, Object?>,
          model: recorded.model,
          usage: const AiUsage(
              inputTokens: 1500, outputTokens: 700, costUsd: 0.002));
    }
    final play = isPlayRequest(request);
    if (play) {
      writes++;
      final hold = holdWrites;
      if (hold != null) await hold.future;
      // The wish goes to the playwright only.
      _name = RegExp(r'heißt (\w+)').firstMatch(text)?.group(1) ?? 'the dog';
    }
    if (!play) stageTexts.add(text);
    // "Everyone plays": who else must be on stage, beside the dog.
    final others = [
      for (final alias in everyonePlaysAliases(text))
        if (alias != 'f1') alias
    ];
    final name = _name;
    Map<String, Object?> step(String who, String line) => {
          'action': 'say',
          'who': who,
          'text': line,
          'x': 0,
          'y': 0,
          'side': 'none',
          'seconds': 0,
          'amount': 0,
          'parts': [],
        };
    final story = <String, Object?>{
      'title': '$name im Garten',
      'mood': 'cheerful',
      'look': 'crayon',
      'outline': [
        {'scene': 1, 'id': '', 'place': 'p1', 'summary': '$name spielt.'},
      ],
      'cast': [
        {'role': 'dog', 'name': name, 'figure': 'f1', 'voice': 'normal'},
        for (final alias in others)
          {
            'role': 'thing-$alias',
            'name': 'Thing $alias',
            'figure': alias,
            'voice': 'normal'
          },
      ],
      'scenes': [
        {
          'scene': 1,
          'id': '',
          'place': 'p1',
          'transition': 'fade',
          'journey': false,
          'start': [
            {
              'role': 'dog',
              'figure': 'f1',
              'x': 0.5,
              'y': 0.85,
              'size': 1,
              'looks': 'right',
            },
            for (final (i, alias) in others.indexed)
              {
                'role': 'thing-$alias',
                'figure': alias,
                'x': 0.15 + 0.14 * (i % 6),
                'y': 0.9,
                'size': 1,
                'looks': 'right',
              },
          ],
          'steps': [
            step('narrator', 'Es war einmal $name.'),
            step('dog', 'Wuff!'),
          ],
          'stageWish': '',
        },
      ],
    };
    if (play) return playAnswerOf(story);
    final stage = holdStage;
    if (stage != null) await stage.future;
    return AiResult(
      json: story,
      model: 'fake/story',
      usage:
          const AiUsage(inputTokens: 1000, outputTokens: 500, costUsd: 0.001),
    );
  }
}
