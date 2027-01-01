// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/audio/audio.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/library_model.dart'
    show FigureParts, NormRect;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/performance/presentation/stage_theater_images.dart';
import 'package:kritzel_theater/features/theater/stage/domain/stage_style.dart'
    show SpeakerCueStyle;
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import '../test/fixtures/drawings/synthetic.dart';
import '../test/support/stage_sound.dart';
import 'support/quiet_hints.dart';
import 'support/stage_orientation.dart' show takeStageScreenshot;

/// Mouths on stage on a real device (plan mouths): a drawing's fox has a mouth stored by the
/// parts request (as the one-tap chain or "Find parts of figures" stores it), the hedgehog none.
/// A story plays from the library through the stage's real images: while the fox's line plays
/// the probe reports it talking with its mouth, which opens and closes, and after the line it is
/// closed; the hedgehog's line makes it wobble. Screenshot `mouth-talking`.
///
/// The test ends each line itself ([_HeldVoice]): a CI emulator draws this stage at times only
/// every one to three seconds (screenshot surface), so a line of a fixed length could pass with
/// only a sample or two of the mouth. Each line lasts until the test has watched enough.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  // The Flame stage animates continuously: show every frame.
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('a figure with a stored mouth talks with it; one without wobbles',
      (tester) async {
    await binding.convertFlutterSurfaceToImage();
    final root = await Directory.systemTemp.createTemp('mouths_test');
    addTearDown(() => root.delete(recursive: true));
    final library = DriftDrawingLibrary(
        DrawingsDatabase(NativeDatabase.memory()),
        DrawingFiles(() async => root));
    addTearDown(library.close);

    final sheet = await blankSheet(width: 600);
    final drawing = await library.addDrawing(sheet.jpeg);
    final sprite = await _spritePng(120, 200);
    FigureDraft draft(String name, int x) => FigureDraft(
          spritePng: sprite,
          maskPng: sprite,
          box: PixelBox(x: x, y: 20, width: 120, height: 200),
          defaultRole: DefaultRole.actor,
          name: name,
        );
    final saved = await library
        .saveFigures(drawing.id, [draft('Fox', 20), draft('Hedgehog', 300)]);
    final foxFigure = saved.firstWhere((f) => f.name == 'Fox');
    final hogFigure = saved.firstWhere((f) => f.name == 'Hedgehog');
    await library.applyParts(
        foxFigure.id,
        FigureParts(
            formatVersion: 2,
            model: 'test/model',
            language: 'en',
            parts: const [],
            mouth: NormRect(0.4, 0.3, 0.6, 0.38)));

    const fox = RoleId('fox'), hog = RoleId('hedgehog');
    final script = switch (validateScript(StoryScript(
      cast: [
        CastMember(id: fox, name: 'Fox', figure: FigureRef(foxFigure.id.value)),
        CastMember(
            id: hog, name: 'Hedgehog', figure: FigureRef(hogFigure.id.value)),
      ],
      scenes: [
        Scene(
          id: 'one',
          onStage: const [
            Placement(role: fox, at: StagePoint(0.3, 0.85)),
            Placement(role: hog, at: StagePoint(0.7, 0.85)),
          ],
          timeline: const [
            SayStep(RoleSpeaker(fox), 'Hello, I am the fox!'),
            SayStep(RoleSpeaker(hog), 'And I am the hedgehog.'),
            WaitStep(Duration(milliseconds: 300)),
          ],
        ),
      ],
    ))) {
      ValidScript() && final valid => valid,
      InvalidScript(:final issues) => throw StateError('$issues'),
    };

    final voice = _HeldVoice();
    TheaterProbe? probe;
    await tester.pumpWidget(ProviderScope(
      overrides: stageSoundOverrides(),
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        // CI's emulators start with animations off, which the stage reads as reduced
        // motion (nothing moves); this test is about the motion, so it turns them on.
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: false),
          child: child!,
        ),
        home: TheaterScreen(
          script: script,
          language: 'en-US',
          images: StageTheaterImages(library, _NoStageSets()),
          voice: voice,
          cueStyle: SpeakerCueStyle.glow,
          onProbe: (p) => probe = p,
        ),
      ),
    ));

    Future<void> until(String what, bool Function() found) async {
      final clock = Stopwatch()..start();
      while (!found()) {
        if (clock.elapsed > const Duration(seconds: 60)) fail(what);
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    await until('stage loaded', () => probe != null);
    final stage = probe!;
    await until('the fox speaks', () => stage.talkOf(fox)?.talking ?? false);
    expect(stage.talkOf(fox)!.hasMouth, isTrue);
    expect(stage.talkOf(fox)!.motion, TalkMotion.mouth);
    expect(stage.talkOf(hog)!.hasMouth, isFalse);
    // Watch the fox's line (held open by the voice) until the mouth has opened wide and then
    // closed again: below a third of the widest opening seen, which an open mouth never is
    // (it opens to 60–100 % of its stretch and closes to under 10 %).
    var widest = 0.0, closedAgain = false;
    await until('the mouth opens and closes again', () {
      final talk = stage.talkOf(fox)!;
      expect(talk.talking, isTrue, reason: 'the fox talks until its line ends');
      if (talk.mouthOpen > widest) widest = talk.mouthOpen;
      if (widest > 0.15 && talk.mouthOpen < widest / 3) closedAgain = true;
      return closedAgain;
    });
    await takeStageScreenshot(binding, tester, 'mouth-talking');
    expect(widest, greaterThan(0.15), reason: 'the mouth opened');
    expect(closedAgain, isTrue, reason: 'and closed again');
    voice.endLine();

    await until('the hedgehog speaks', () => stage.talkOf(hog)!.talking);
    expect(stage.talkOf(hog)!.motion, TalkMotion.wobble);
    expect(stage.talkOf(fox)!.talking, isFalse);
    expect(stage.talkOf(fox)!.mouthOpen, 0, reason: 'closed after its line');

    voice.release();
    await tester.pumpWidget(const SizedBox());
  });
}

/// Speaks each line until the test calls [endLine] (or [release]).
class _HeldVoice implements VoiceSource {
  Completer<void>? _line;
  var _released = false;

  @override
  Future<void> prepare(Iterable<SpokenLine> lines) async {}

  @override
  Future<void> speak(SpokenLine line) async {
    if (_released) return;
    await (_line = Completer<void>()).future;
  }

  /// Ends the line being spoken.
  void endLine() {
    final line = _line;
    if (line != null && !line.isCompleted) line.complete();
  }

  @override
  Future<void> stop() async => endLine();

  /// Ends the line being spoken and every later one at once.
  void release() {
    _released = true;
    endLine();
  }

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}
}

class _NoStageSets implements StageSetCatalog {
  @override
  Future<Uint8List?> flatBytes(DrawingRef flat) async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// An opaque brown figure with a darker band where its mouth is.
Future<Uint8List> _spritePng(int width, int height) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder)
    ..drawRect(Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
        Paint()..color = const Color(0xFFB5651D))
    ..drawRect(
        Rect.fromLTWH(width * 0.4, height * 0.3, width * 0.2, height * 0.08),
        Paint()..color = const Color(0xFF3E1F0A));
  final image = await recorder.endRecording().toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}
