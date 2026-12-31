// SPDX-License-Identifier: AGPL-3.0-or-later

// The playbill (plan playbill, T2) at phone and tablet sizes, portrait and landscape: every
// state, driven by made-up steps and the test's clock; no overflow with a long title, a long
// first line and the largest text scale the app's tests use; "Stop waiting" always in view;
// reduced motion; one live region that says each text once. With the Material styles (no
// look above it) and with the look's written heading.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/stories/maker/presentation/playbill.dart';
import 'package:kritzel_theater/features/stories/maker/presentation/playbill_controller.dart';
import 'package:kritzel_theater/features/stories/maker/presentation/playbill_text.dart';
import 'package:kritzel_theater/features/stories/playwright/playwright.dart';
import 'package:kritzel_theater/features/themes/themes.dart'
    show LookScope, PictureCacheScope, WaitingMark, WrittenText;
import 'package:material_ui/material_ui.dart';

import '../../../support/look.dart';
import '../../../support/media.dart';
import '../../../support/finding.dart';

const _sizes = [
  (Size(390, 844), 'phone portrait'),
  (Size(844, 390), 'phone landscape'),
  (Size(1024, 1366), 'tablet portrait'),
  (Size(1366, 1024), 'tablet landscape'),
];

/// The largest text scale the app's widget tests use.
const _largestScale = 3.1;

const _longTitle = 'The night the moon forgot how to shine'; // 38 characters
final _longLine = ('Once there was a fox who had lost his ball and looked for it '
        'in every corner of the garden, under the bench and behind the old shed '
        'where the hedgehog slept.')
    .padRight(160, '!');

final _tone = CraftCard(
    kind: CardKinds.tone,
    id: 'funny',
    labels: const {'en': 'Funny', 'de': 'Lustig'});
final _genre = CraftCard(
    kind: CardKinds.genre,
    id: 'fairy',
    labels: const {'en': 'A fairy tale', 'de': 'Ein Märchen'});
final _fact = FactCard(id: 'fox-ears', subjects: const [
  'fox'
], texts: const {
  'en': 'A fox can hear a mouse under the snow.',
  'de': 'Ein Fuchs hört eine Maus unter dem Schnee.',
});

final _brief = PlaybillBrief(
    names: const ['Mia', 'the red knight', 'the dragon'],
    tone: _tone,
    genre: _genre,
    wish: 'The fox looks for his ball.');

/// The steps the playbill under test is given; the test adds to them.
class _Host extends StatefulWidget {
  const _Host(
      {super.key,
      this.brief = PlaybillBrief.none,
      this.changing = false,
      this.title,
      this.onStop,
      this.stop = true});

  final PlaybillBrief brief;
  final bool changing;
  final String? title;
  final VoidCallback? onStop;
  final bool stop;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  var steps = <WriteProgress>[];
  late var brief = widget.brief;

  void add(WriteProgress step) => setState(() => steps = [...steps, step]);
  void know(PlaybillBrief known) => setState(() => brief = known);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: Stack(children: [
          const Center(child: Text('the screen below')),
          PlaybillCover(
            playbill: widget.changing
                ? Playbill.changing(
                    title: widget.title, message: l10n.reviewChanging)
                : Playbill(
                    steps: steps, brief: brief, message: l10n.makerWriting),
            onStop: widget.stop ? (widget.onStop ?? () {}) : null,
          ),
        ]),
      ),
    );
  }
}

void main() {
  final hostKey = GlobalKey<_HostState>();

  Future<void> pump(WidgetTester tester, Size size, Widget host,
      {String locale = 'en',
      double textScale = 1,
      bool disableAnimations = false}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // The playbill stands in the look (its wait is the look's mark, its action the look's).
    final media = await loadTestMedia(tester);
    final look = testLook('kids');
    await tester.pumpWidget(PictureCacheScope(
      resources: media,
      child: LookScope(
        look: look,
        child: MaterialApp(
          theme: look.material,
          locale: Locale(locale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, app) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(textScale),
                disableAnimations: disableAnimations),
            child: app!,
          ),
          home: host,
        ),
      ),
    ));
    await tester.pump();
  }

  /// The same under the look's scope (the kids' preset), as in the app.
  Future<void> pumpThemed(WidgetTester tester, Size size, Widget host,
      {double textScale = 1,
      bool disableAnimations = false,
      bool lessMotion = false}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final media = await loadTestMedia(tester);
    final look = testLook('kids');
    await tester.pumpWidget(PictureCacheScope(
      resources: media,
      lessMotion: lessMotion,
      child: LookScope(
        look: look,
        child: MaterialApp(
          theme: look.material,
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, app) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(textScale),
                disableAnimations: disableAnimations),
            child: app!,
          ),
          home: host,
        ),
      ),
    ));
    await tester.pump();
  }

  Finder line(String kind) => find.byKey(ValueKey('playbill-$kind'));
  PlaybillLine lineOf(WidgetTester tester, Finder finder) =>
      tester.widget<PlaybillLine>(finder);

  /// The text of the line at [finder] that can be read now (what is not yet written is there,
  /// but transparent).
  String readable(WidgetTester tester, Finder finder) {
    // A heading is the look's written text: the theme draws it in at its own pace.
    final written =
        find.descendant(of: finder, matching: find.byType(WrittenText));
    if (written.evaluate().isNotEmpty) {
      return tester.widget<WrittenText>(written).text;
    }
    final rich = tester.widget<RichText>(
        find.descendant(of: finder, matching: find.byType(RichText)));
    final out = StringBuffer();
    rich.text.visitChildren((span) {
      if (span is TextSpan &&
          span.text != null &&
          span.style?.color != const Color(0x00000000)) {
        out.write(span.text);
      }
      return true;
    });
    return out.toString();
  }

  double opacityOf(WidgetTester tester, Finder finder) {
    final found = find.descendant(of: finder, matching: find.byType(Opacity));
    return found.evaluate().isEmpty ? 1 : tester.widget<Opacity>(found).opacity;
  }

  /// "Stop waiting" is a big target, whole inside the view and takes a tap there.
  void expectStopInView(WidgetTester tester, Size size) {
    final stop = find.byKey(const ValueKey('writingStop'));
    final rect = tester.getRect(stop);
    expect(rect.height, greaterThanOrEqualTo(48));
    expect(rect.top, greaterThanOrEqualTo(0));
    expect(rect.bottom, lessThanOrEqualTo(size.height));
    expect(rect.left, greaterThanOrEqualTo(0));
    expect(rect.right, lessThanOrEqualTo(size.width));
    expect(stop.hitTestable(), findsOneWidget);
  }

  for (final (size, name) in _sizes) {
    testWidgets('every state as the steps arrive ($name)', (tester) async {
      await pump(tester, size, _Host(key: hostKey, brief: _brief));
      final host = hostKey.currentState!;

      // 1. At once: the message, "Stop waiting" and the family's own material.
      expect(saying('Writing your story…'), findsOneWidget);
      expect(find.byType(WaitingMark), findsOneWidget);
      expectStopInView(tester, size);
      expect(lineOf(tester, find.byKey(const ValueKey('playbillNames'))).text,
          'With Mia, the red knight and the dragon');
      // 2. The tone and the genre the family chose.
      expect(lineOf(tester, find.byKey(const ValueKey('playbillCards'))).text,
          'Funny · A fairy tale');
      expect(line('title'), findsNothing);

      // 3. The title, written out in the heading style.
      host.add(ProgressDealt(DealtCards(tone: _tone, genre: _genre, facts: [
        _fact,
      ])));
      await tester.pump(const Duration(seconds: 2));
      host.add(const ProgressPlanned('The lost ball'));
      await tester.pump();
      final title = lineOf(tester, line('title'));
      expect((title.text, title.style, title.writeOut),
          ('The lost ball', PlaybillStyle.heading, true));
      // The look writes it in with the pen (the theme's own pace, tested there).
      expect(
          tester
              .widget<WrittenText>(find.descendant(
                  of: line('title'), matching: find.byType(WrittenText)))
              .showPenTip,
          isTrue);
      await tester.pump(const Duration(milliseconds: 1100));
      expect(readable(tester, line('title')), 'The lost ball');

      // 4. The first line under it, with its speaker.
      host.add(const ProgressPlayed('Where is my ball?', speaker: 'Mia'));
      await tester.pump();
      final first = lineOf(tester, line('firstLine'));
      expect((first.text, first.lead, first.style, first.writeOut),
          ('Where is my ball?', 'Mia: ', PlaybillStyle.body, true));
      expect(readable(tester, line('firstLine')), 'Mia: ');
      expect(tester.getTopLeft(line('firstLine')).dy,
          greaterThan(tester.getTopLeft(line('title')).dy));
      await tester.pump(const Duration(milliseconds: 1500));
      expect(readable(tester, line('firstLine')), 'Mia: Where is my ball?');

      // 5. Quiet for 8 s: one more fitting text, then another, each once.
      await tester.pump(const Duration(milliseconds: 7800));
      expect(line('wish'), findsNothing);
      await tester.pump(const Duration(milliseconds: 300));
      expect(lineOf(tester, line('wish')).text,
          'You asked for: The fox looks for his ball.');
      expect(lineOf(tester, line('wish')).writeOut, isFalse);
      await tester.pump(const Duration(seconds: 8));
      expect(lineOf(tester, line('fact')).text,
          'Did you know? A fox can hear a mouse under the snow.');
      await tester.pump(const Duration(seconds: 8));
      expect(lineOf(tester, line('stage')).text, 'Now the stage is being set…');
      await tester.pump(const Duration(seconds: 30));
      expect(find.byType(PlaybillLine), findsNWidgets(7));
      expectStopInView(tester, size);
      expect(tester.takeException(), isNull);
    });

    for (final themed in [false, true]) {
      testWidgets(
          'no overflow with a long title, a long first line and the largest '
          'text scale; "Stop waiting" stays in view ($name, '
          '${themed ? 'the look\'s heading' : 'Material styles'})',
          (tester) async {
        final host = _Host(
            key: hostKey,
            brief: PlaybillBrief(
                names: const [
                  'Mia',
                  'the red knight',
                  'the dragon',
                  'the hedgehog',
                  'the owl'
                ],
                tone: _tone,
                genre: _genre,
                wish: 'The fox looks for his ball. ' * 8));
        await (themed
            ? pumpThemed(tester, size, host, textScale: _largestScale)
            : pump(tester, size, host, textScale: _largestScale));
        final state = hostKey.currentState!;
        state
          ..add(ProgressDealt(DealtCards(facts: [_fact])))
          ..add(const ProgressPlanned(_longTitle))
          ..add(ProgressPlayed(_longLine, speaker: 'The red knight'));
        await tester.pump();
        expectStopInView(tester, size);
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(seconds: 4));
          expect(tester.takeException(), isNull);
          expectStopInView(tester, size);
        }
        // Everything is there: the names, the cards, the title, the line and three more.
        expect(find.byType(PlaybillLine), findsNWidgets(7));
        expect(lineOf(tester, line('wish')).text, endsWith('…'));
        // The newest text is in view.
        final view = tester.getRect(find.byType(SingleChildScrollView));
        expect(tester.getRect(line('stage')).bottom,
            lessThanOrEqualTo(view.bottom + 0.5));
        if (themed) {
          // the message and the title are written
          expect(find.byType(WrittenText), findsNWidgets(2));
        }
      });
    }

    testWidgets('a change round: the message and the title it has ($name)',
        (tester) async {
      await pump(
          tester, size, const _Host(changing: true, title: 'The lost ball'));
      expect(saying('Changing your story…'), findsOneWidget);
      final title = lineOf(tester, line('title'));
      expect((title.text, title.style, title.writeOut),
          ('The lost ball', PlaybillStyle.heading, false));
      await tester.pump(PlaybillLine.fade);
      expect(readable(tester, line('title')), 'The lost ball');
      await tester.pump(const Duration(seconds: 60));
      expect(find.byType(PlaybillLine), findsOneWidget);
      expectStopInView(tester, size);
    });
  }

  testWidgets('a change of the staging only shows the message', (tester) async {
    await pump(tester, _sizes[0].$1, const _Host(changing: true));
    expect(saying('Changing your story…'), findsOneWidget);
    await tester.pump(const Duration(seconds: 60));
    expect(find.byType(PlaybillLine), findsNothing);
  });

  testWidgets('the fallback writer: the own material, then the extra texts',
      (tester) async {
    await pump(tester, _sizes[0].$1, _Host(key: hostKey, brief: _brief));
    expect(find.byKey(const ValueKey('playbillNames')), findsOneWidget);
    expect(find.byKey(const ValueKey('playbillCards')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 7900));
    expect(line('wish'), findsNothing);
    await tester.pump(const Duration(milliseconds: 200));
    expect(line('wish'), findsOneWidget);
    await tester.pump(const Duration(seconds: 60));
    // No fact was dealt and no play is written.
    expect(find.byType(PlaybillLine), findsNWidgets(3));
  });

  testWidgets('the own material may come a moment after the wait began',
      (tester) async {
    await pump(tester, _sizes[0].$1, _Host(key: hostKey));
    expect(find.byType(PlaybillLine), findsNothing);
    hostKey.currentState!.know(_brief);
    await tester.pump();
    expect(find.byKey(const ValueKey('playbillNames')), findsOneWidget);
    await tester.pump(const Duration(seconds: 9));
    expect(line('wish'), findsOneWidget);
  });

  testWidgets('the names: one, two, four, and more than four', (tester) async {
    Future<String> names(List<String> names, [String locale = 'en']) async {
      await pump(tester, _sizes[0].$1,
          _Host(key: UniqueKey(), brief: PlaybillBrief(names: names)),
          locale: locale);
      return lineOf(tester, find.byKey(const ValueKey('playbillNames'))).text;
    }

    expect(await names(['Mia']), 'With Mia');
    expect(await names(['Mia', 'Ball']), 'With Mia and Ball');
    expect(await names(['Mia', 'Ball', 'Fox', 'Owl']),
        'With Mia, Ball, Fox and Owl');
    expect(await names(['Mia', 'Ball', 'Fox', 'Owl', 'Bee', 'Ant']),
        'With Mia, Ball, Fox, Owl and others');
    expect(await names(['Mia', 'Ball', 'Fox'], 'de'),
        'Mit dabei: Mia, Ball und Fox');
    expect(await names(['Mia', 'Ball', 'Fox', 'Owl', 'Bee'], 'de'),
        'Mit dabei: Mia, Ball, Fox, Owl und andere');
  });

  testWidgets('German: every fixed text', (tester) async {
    await pump(tester, _sizes[0].$1, _Host(key: hostKey, brief: _brief),
        locale: 'de');
    hostKey.currentState!
      ..add(ProgressDealt(DealtCards(facts: [_fact])))
      ..add(const ProgressPlayed('Wo ist mein Ball?'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 30));
    expect(saying('Deine Geschichte wird geschrieben …'), findsOneWidget);
    expect(lineOf(tester, find.byKey(const ValueKey('playbillCards'))).text,
        'Lustig · Ein Märchen');
    expect(lineOf(tester, line('wish')).text,
        'Euer Wunsch: The fox looks for his ball.');
    expect(lineOf(tester, line('fact')).text,
        'Wusstet ihr schon? Ein Fuchs hört eine Maus unter dem Schnee.');
    expect(
        lineOf(tester, line('stage')).text, 'Jetzt wird die Bühne aufgebaut …');
    expect(actionSaying('Nicht mehr warten'), findsOneWidget);
  });

  testWidgets('reduced motion: every text is whole at once and fades in',
      (tester) async {
    await pump(tester, _sizes[0].$1, _Host(key: hostKey, brief: _brief),
        disableAnimations: true);
    hostKey.currentState!
      ..add(const ProgressPlanned('The lost ball'))
      ..add(const ProgressPlayed('Where is my ball?', speaker: 'Mia'));
    await tester.pump();
    // Nothing waits for writing: the line is there with the title.
    expect(readable(tester, line('title')), 'The lost ball');
    expect(readable(tester, line('firstLine')), 'Mia: Where is my ball?');
    expect(opacityOf(tester, line('firstLine')), lessThan(1));
    await tester.pump(PlaybillLine.fade);
    expect(opacityOf(tester, line('title')), 1);
    expect(opacityOf(tester, line('firstLine')), 1);
    // The next text follows the quiet, not a writing time.
    await tester.pump(const Duration(milliseconds: 7700));
    expect(line('wish'), findsOneWidget);
  });

  testWidgets('motion switched off while a line is written: whole at once',
      (tester) async {
    await pump(tester, _sizes[0].$1, _Host(key: hostKey));
    hostKey.currentState!.add(const ProgressPlayed('Where is my ball?'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(readable(tester, line('firstLine')), 'Whe');
    await pump(tester, _sizes[0].$1, _Host(key: hostKey),
        disableAnimations: true);
    expect(readable(tester, line('firstLine')), 'Where is my ball?');
  });

  testWidgets('one live region: each text is said once, when it is complete',
      (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, _sizes[0].$1, _Host(key: hostKey, brief: _brief));
    final host = hostKey.currentState!;
    final said = <String>[];
    void listen() {
      final node = tester.getSemantics(find.byKey(const ValueKey('playbill')));
      expect(node.flagsCollection.isLiveRegion, isTrue);
      if (said.isEmpty || said.last != node.label) said.add(node.label);
    }

    listen();
    host.add(const ProgressPlanned('The lost ball'));
    await tester.pump();
    listen();
    await tester.pump(const Duration(milliseconds: 500));
    listen();
    await tester.pump(const Duration(milliseconds: 700));
    listen();
    host.add(const ProgressPlayed('Where is my ball?', speaker: 'Mia'));
    await tester.pump();
    listen();
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 500));
      listen();
    }
    expect(said, [
      'Writing your story… With Mia, the red knight and the dragon '
          'Funny · A fairy tale',
      'The lost ball',
      'Mia: Where is my ball?',
      'You asked for: The fox looks for his ball.',
      'Now the stage is being set…',
    ]);
    // One region, and no text of the playbill beside it: nothing is read per character.
    expect(
        find.byWidgetPredicate(
            (w) => w is Semantics && w.properties.liveRegion == true),
        findsOneWidget);
    for (final text in ['The lost ball', 'Where is my ball', 'With Mia']) {
      expect(find.bySemanticsLabel(RegExp(text)), findsNothing);
    }
    handle.dispose();
  });

  testWidgets(
      '"Stop waiting" stops; a wait that can\'t be stopped has no button',
      (tester) async {
    var stopped = 0;
    await pump(tester, _sizes[0].$1, _Host(onStop: () => stopped++));
    await tester.tap(find.byKey(const ValueKey('writingStop')));
    expect(stopped, 1);
    await pump(tester, _sizes[0].$1, const _Host(stop: false));
    expect(find.byKey(const ValueKey('writingStop')), findsNothing);
    expect(saying('Stop waiting'), findsNothing);
  });

  testWidgets('a new wait on the same screen starts from the beginning',
      (tester) async {
    await pump(tester, _sizes[0].$1, _Host(key: hostKey, brief: _brief));
    final host = hostKey.currentState!;
    host.add(const ProgressPlanned('The lost ball'));
    await tester.pump(const Duration(seconds: 20));
    expect(line('title'), findsOneWidget);
    expect(line('wish'), findsOneWidget);
    // ignore: invalid_use_of_protected_member
    host.setState(() => host.steps = []);
    await tester.pump();
    expect(line('title'), findsNothing);
    expect(line('wish'), findsNothing);
    await tester.pump(const Duration(seconds: 9));
    expect(line('wish'), findsOneWidget);
  });

  group('with the look above it', () {
    testWidgets('the title is the look\'s written heading, with the pen',
        (tester) async {
      await pumpThemed(tester, _sizes[2].$1, _Host(key: hostKey));
      hostKey.currentState!.add(const ProgressPlanned('The lost ball'));
      await tester.pump();
      final written = tester.widget<WrittenText>(find.descendant(
          of: line('title'), matching: find.byType(WrittenText)));
      expect((written.text, written.showPenTip), ('The lost ball', true));
      // The theme draws it in at its own pace; the other lines stay the reading text.
      hostKey.currentState!.add(const ProgressPlayed('Where is my ball?'));
      await tester.pump();
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(
          find.descendant(
              of: line('firstLine'), matching: find.byType(WrittenText)),
          findsNothing);
      expect(readable(tester, line('firstLine')), 'Where is my ball?');
      expect(tester.takeException(), isNull);
    });

    testWidgets('the family\'s "less motion": every text whole at once',
        (tester) async {
      await pumpThemed(tester, _sizes[0].$1, _Host(key: hostKey),
          lessMotion: true);
      hostKey.currentState!
        ..add(const ProgressPlanned('The lost ball'))
        ..add(const ProgressPlayed('Where is my ball?'));
      await tester.pump();
      expect(readable(tester, line('firstLine')), 'Where is my ball?');
    });

    testWidgets('a change round\'s title is simply there (no pen)',
        (tester) async {
      await pumpThemed(tester, _sizes[0].$1,
          const _Host(changing: true, title: 'The lost ball'));
      final written = tester.widget<WrittenText>(find.descendant(
          of: line('title'), matching: find.byType(WrittenText)));
      expect((written.text, written.showPenTip), ('The lost ball', false));
    });
  });
}
