// SPDX-License-Identifier: AGPL-3.0-or-later

// The helpers every AI consumer shares (architecture review A5): the portable schema and its
// check, the answer reader, the problems with their messages and ways out.

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/request_limits.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

enum _Colour { red, blue }

void main() {
  group('the portable schema', () {
    test('the builders make closed objects with every field required', () {
      final schema = PortableSchema.object({
        'name': PortableSchema.text,
        'role': PortableSchema.choice(['actor', 'fixed'], orUnknown: true),
        'box': PortableSchema.numbers,
        'tags': PortableSchema.list(PortableSchema.choice(['round'])),
        'loud': PortableSchema.boolean,
        'heading': PortableSchema.integer,
      });
      expect(schema['required'],
          ['name', 'role', 'box', 'tags', 'loud', 'heading']);
      expect(schema['additionalProperties'], false);
      expect((schema['properties']! as Map)['role'], {
        'type': 'string',
        'enum': ['actor', 'fixed', 'unknown'],
      });
      checkPortableSchema(schema);
    });

    test('anything outside the subset is refused', () {
      Map<String, Object?> withName(Map<String, Object?> name) => {
            'type': 'object',
            'properties': {'name': name},
            'required': ['name'],
            'additionalProperties': false,
          };
      for (final (what, schema) in <(String, Map<String, Object?>)>[
        ('maxLength', withName({'type': 'string', 'maxLength': 40})),
        ('minLength', withName({'type': 'string', 'minLength': 1})),
        (
          'maxItems',
          withName({
            'type': 'array',
            'items': {'type': 'string'},
            'maxItems': 3
          })
        ),
        ('minimum', withName({'type': 'number', 'minimum': 0})),
        (
          'a nullable type',
          withName({
            'type': ['string', 'null']
          })
        ),
        ('the null type', withName({'type': 'null'})),
        (
          'null in an enum',
          withName({
            'type': 'string',
            'enum': ['a', null]
          })
        ),
        (
          'anyOf',
          withName({
            'anyOf': [
              {'type': 'string'}
            ]
          })
        ),
        (
          'an open object',
          {
            'type': 'object',
            'properties': {'name': PortableSchema.text},
            'required': ['name'],
          }
        ),
        (
          'an optional field',
          {
            'type': 'object',
            'properties': {
              'name': PortableSchema.text,
              'what': PortableSchema.text
            },
            'required': ['name'],
            'additionalProperties': false,
          }
        ),
      ]) {
        expect(() => checkPortableSchema(schema), throwsArgumentError,
            reason: what);
      }
    });

    test('the gateway refuses a request whose schema leaves the subset', () {
      final request = AiRequest(
        slot: AiModelSlot.vision,
        instructions: 'x',
        parts: const [AiText('y')],
        schemaName: 's',
        jsonSchema: const {
          'type': 'object',
          'properties': {
            'name': {'type': 'string', 'maxLength': 10},
          },
          'required': ['name'],
          'additionalProperties': false,
        },
        maxOutputTokens: 10,
      );
      expect(() => checkRequestLimits(request), throwsArgumentError);
      checkRequestLimits(visionRequest());
    });
  });

  group('the answer reader', () {
    test('reads texts, choices, flags, integers and numbers; keeps the rest',
        () {
      final read = AnswerReader({
        'name': '  Hoppel ',
        'empty': '  ',
        'wrongText': 42,
        'colour': 'blue',
        'odd': 'green',
        'unknown': 'unknown',
        'colours': ['red', 'red', 'pink'],
        'loud': true,
        'notFlag': 'yes',
        'heading': 90.0,
        'notInt': 1.5,
        'box': [0.1, 0.2, 0.3, 0.4],
        'shortBox': [0.1],
        'notRead': 'kept',
      });
      expect(read.text('name'), 'Hoppel');
      expect(read.text('empty'), isNull);
      expect(read.text('wrongText'), isNull);
      expect(read.choice('colour', _Colour.values), _Colour.blue);
      expect(read.choice('odd', _Colour.values), isNull);
      expect(read.choice('unknown', _Colour.values), isNull);
      expect(read.choices('colours', _Colour.values), [_Colour.red]);
      expect(read.flag('loud'), isTrue);
      expect(read.flag('notFlag'), isNull);
      expect(read.integer('heading'), 90);
      expect(read.integer('notInt'), isNull);
      expect(read.numbers('box', 4), [0.1, 0.2, 0.3, 0.4]);
      expect(read.numbers('shortBox', 4), isNull);
      expect(read.extras, {
        'notRead': 'kept',
        'wrongText': 42,
        'odd': 'green',
        'colours': ['pink'],
        'notFlag': 'yes',
        'notInt': 1.5,
        'shortBox': [0.1],
      });
    });

    test(
        'word lists: numbers as text, a single word as a list, objects and '
        'lists among the words kept as written', () {
      final read = AnswerReader({
        'tags': {
          'kind': ['cat', 3, true, null],
          'mood': 'happy',
          'form': [
            'round',
            {'odd': 1},
            ['x']
          ],
        },
        'notTags': ['a'],
      });
      expect(read.wordLists('tags'), {
        'kind': ['cat', '3', 'true'],
        'mood': ['happy'],
        'form': ['round'],
      });
      expect(read.wordLists('notTags'), isEmpty);
      expect(read.extras, {
        'tags': {
          'form': [
            'round',
            {'odd': 1},
            ['x']
          ],
        },
        'notTags': ['a'],
      });
    });
  });

  group('problems', () {
    setUpAll(initializeDateFormatting);
    final en = lookupAppLocalizations(const Locale('en'));
    final de = lookupAppLocalizations(const Locale('de'));

    test('every AI failure has its problem', () {
      final kept = AiResult(
          json: const {},
          model: 'm',
          usage: const AiUsage(inputTokens: 0, outputTokens: 0));
      expect([
        for (final failure in <AiFailure>[
          AiNotConnected(),
          AiNoConsent(),
          AiInvalidKey(),
          AiNoCredit(),
          AiRateLimited(),
          AiRateLimited(freeModelBusy: true),
          AiOffline(),
          AiProviderUnavailable(),
          AiModelUnsupported(),
          AiInvalidOutput(),
          AiUnsuitableInput(const [], audience: AiAudience.child),
        ])
          AiProblem.of(failure)
      ], AiProblem.values);
      expect(AiProblem.of(AiUnsuitableContent(const ['x'], kept)),
          AiProblem.unsuitable);
    });

    test('every problem has its own message; some lead to the AI settings', () {
      for (final l10n in [en, de]) {
        final messages = {
          for (final p in AiProblem.values) aiProblemMessage(l10n, p, 'en')
        };
        expect(messages, hasLength(AiProblem.values.length));
      }
      expect([
        for (final p in AiProblem.values) aiProblemNeedsSettings(p)
      ], [
        true,
        false,
        true,
        true,
        false,
        true,
        false,
        false,
        true,
        false,
        false
      ]);
      final resets = DateTime.utc(2026, 12, 18);
      expect(
          aiProblemMessage(en, AiProblem.rateLimited, 'en',
              dailyLimitResetsAt: resets),
          contains('daily limit'));
      expect(
          aiProblemNeedsSettings(AiProblem.rateLimited,
              dailyLimitResetsAt: resets),
          isTrue);
    });

    testWidgets('the AI writes in the app\'s language, else in English',
        (tester) async {
      final seen = <String>[];
      for (final locale in const [Locale('de'), Locale('en'), Locale('fr')]) {
        await tester.pumpWidget(Localizations(
          locale: locale,
          delegates: const [DefaultWidgetsLocalizations.delegate],
          child: Builder(builder: (context) {
            seen.add(aiTextLanguageOf(context));
            return const SizedBox();
          }),
        ));
      }
      expect(seen, ['de', 'en', 'en']);
    });
  });
}
