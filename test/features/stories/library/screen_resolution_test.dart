// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/stories/library/data/stage_set_screen_resolver.dart';
import 'package:kritzel_theater/features/stories/library/domain/screen_resolution.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/screen_refs.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_flats.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_library.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';

/// Resolves the screens in [screens]; throws for `broken`.
class MapResolver implements ScreenResolver {
  MapResolver(this.screens);

  final Map<String, ResolvedScreen> screens;
  final List<String> asked = [];

  @override
  Future<ResolvedScreen?> resolve(ScreenRef screen) async {
    asked.add(screen.id);
    if (screen.id == 'broken') throw const FileSystemException('unreadable');
    return screens[screen.id];
  }
}

class FakePainter implements FlatPainter {
  var paints = 0;

  @override
  Future<String> stamp(FlatRecipe recipe) async => 'v1';

  @override
  Future<Uint8List> paint(FlatRecipe recipe) async {
    paints++;
    return Uint8List.fromList([0xFF, 0xD8, 0xFF, paints]);
  }
}

/// A catalog that knows one plate figure and its drawing's measured colours.
class PlateCatalog implements FigureCatalog {
  @override
  Future<Figure?> figure(FigureId id) async => id.value == 'plate'
      ? Figure(
          id: id,
          drawing: const DrawingId('meadow'),
          defaultRole: DefaultRole.fixed,
          box: PixelBox(x: 0, y: 0, width: 10, height: 10),
          createdAt: DateTime.utc(2026),
        )
      : null;

  @override
  Future<DrawingMetadata?> drawingMetadata(DrawingId id) async => id.value ==
          'meadow'
      ? DrawingMetadata(
          measured: MeasuredDrawing(
          colours: [
            ColourShare(argb: 0xFF3E8E2A, share: 0.6, word: ColourWord.green),
            ColourShare(argb: 0xFF5DA9DD, share: 0.4, word: ColourWord.blue),
          ],
          brightness: 60,
          paperArgb: 0xFFFFFFFF,
          inkShare: 0.5,
        ))
      : null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('resolveScreens', () {
    StoryScript screens() => StoryScript(cast: const [], scenes: [
          Scene(
              id: 'a',
              backdrop: const ScreenBackdrop(ScreenRef('set/one')),
              stageWish: 'a rainbow'),
          Scene(
            id: 'b',
            backdrop: const ScreenBackdrop(ScreenRef('set/gone')),
            travel: Travel(
                tile: const ScreenBackdrop(ScreenRef('set/one')),
                screens: 2,
                toward: StageDirection.up),
          ),
          Scene(id: 'c', backdrop: const ScreenBackdrop(ScreenRef('broken'))),
          Scene(id: 'd', backdrop: const ImageBackdrop(DrawingRef('own'))),
        ], mood: StoryMood.calm);

    test(
        'a screen becomes its flat image, a lost one paper; each is asked once',
        () async {
      final resolver = MapResolver({
        'set/one':
            const ResolvedScreen(DrawingRef('flat-1'), palette: [0xFF112233]),
      });
      final original = screens();
      final (:script, :palettes) = await resolveScreens(original, resolver);
      expect(resolver.asked, ['set/one', 'set/gone', 'broken']);
      expect((script.scenes[0].backdrop as ImageBackdrop).drawing.id, 'flat-1');
      expect(script.scenes[0].stageWish, 'a rainbow');
      expect(script.scenes[1].backdrop, same(Backdrop.paper));
      final travel = script.scenes[1].travel!;
      expect((travel.tile as ImageBackdrop).drawing.id, 'flat-1');
      expect((travel.screens, travel.toward), (2, StageDirection.up));
      expect(script.scenes[2].backdrop, same(Backdrop.paper));
      expect((script.scenes[3].backdrop as ImageBackdrop).drawing.id, 'own');
      expect(script.mood, StoryMood.calm);
      expect(palettes, {
        const DrawingRef('flat-1'): [0xFF112233]
      });
      // The stored script keeps its references.
      expect(original.scenes[0].backdrop, isA<ScreenBackdrop>());
    });

    test('a script without screens is returned as it is', () async {
      final plain = StoryScript(cast: const [], scenes: [Scene(id: 'a')]);
      final resolved = await resolveScreens(plain, MapResolver(const {}));
      expect(resolved.script, same(plain));
      expect(resolved.palettes, isEmpty);
    });
  });

  test('screen references name a stage set and a screen', () {
    final ref = screenRefOf(const StageSetId('s1'), const ScreenId('c2'));
    expect(ref.id, 's1/c2');
    expect(screenOfRef(ref),
        (set: const StageSetId('s1'), screen: const ScreenId('c2')));
    for (final bad in ['', 's1', 's1/', '/c2', 'a/b/c']) {
      expect(screenOfRef(ScreenRef(bad)), isNull, reason: bad);
    }
  });

  group('StageSetScreenResolver', () {
    late Directory temp;
    late DriftStageSetLibrary library;
    late FakePainter painter;
    late StageSetScreenResolver resolver;

    setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('screens_test');
      library = DriftStageSetLibrary(StoriesDatabase(NativeDatabase.memory()),
          () async => Directory('${temp.path}/stories'));
      painter = FakePainter();
      resolver = StageSetScreenResolver(
          library, StageSetFlats(library, painter), PlateCatalog());
      await library.save(StageSet(
        id: const StageSetId('set'),
        screens: [
          StageScreen(
              id: const ScreenId('plate'),
              base: const PlateScreenBase(FigureRef('plate'))),
          StageScreen(
              id: const ScreenId('paper'),
              base: const PaperScreenBase(
                  GradientFill(topArgb: 0xFF000011, bottomArgb: 0xFF000099)),
              way: ScreenWay(toward: ScreenDirection.down)),
        ],
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ));
    });

    tearDown(() async {
      await library.close();
      await temp.delete(recursive: true);
    });

    test('a plate screen: its stored flat image and its drawing\'s colours',
        () async {
      final ref = screenRefOf(const StageSetId('set'), const ScreenId('plate'));
      final first = (await resolver.resolve(ref))!;
      expect(first.palette, [0xFF3E8E2A, 0xFF5DA9DD]);
      final bytes = await library.flatBytes(FlatId(first.flat.id));
      expect(bytes, isNotNull);
      // Painted once, then the stored one is used while the screen is unchanged.
      final again = (await resolver.resolve(ref))!;
      expect(again.flat, first.flat);
      expect(painter.paints, 1);
    });

    test('a paper screen: its fill\'s colours', () async {
      final screen = (await resolver.resolve(
          screenRefOf(const StageSetId('set'), const ScreenId('paper'))))!;
      expect(screen.palette, [0xFF000011, 0xFF000099]);
    });

    test('a deleted stage set or screen, or a foreign reference: none',
        () async {
      expect(
          await resolver.resolve(
              screenRefOf(const StageSetId('set'), const ScreenId('gone'))),
          isNull);
      expect(
          await resolver.resolve(
              screenRefOf(const StageSetId('other'), const ScreenId('plate'))),
          isNull);
      expect(await resolver.resolve(const ScreenRef('no-slash')), isNull);
      await library.delete(const StageSetId('set'));
      expect(
          await resolver.resolve(
              screenRefOf(const StageSetId('set'), const ScreenId('plate'))),
          isNull);
    });
  });
}
