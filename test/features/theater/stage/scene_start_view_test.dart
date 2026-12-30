// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flame/game.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart';
import 'package:kritzel_theater/features/theater/looks/looks.dart'
    show LookCatalog, lookCatalogProvider;
import 'package:kritzel_theater/features/theater/stage/domain/stage_style.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/placeholder_sprite.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/stage_readouts.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'scene_looks_test.dart' show catalog;
import '../lighting/stage_lights_test.dart'
    show LightImages, screen, screenLights;
import 'theater_game_test.dart' show pngBytes;
import 'theater_screen_test.dart' show NoImages;

/// A stage set screen's 16:9 flat image whose plate lies from x 0.36 to 0.64 (plan
/// lighting-part).
const _flat = DrawingRef('flat');

class _FlatImages extends NoImages {
  const _FlatImages(this.bytes);

  final Uint8List bytes;

  @override
  Future<Uint8List?> drawing(DrawingRef drawing) async =>
      drawing == _flat ? bytes : null;

  @override
  Future<SpriteBox?> picture(DrawingRef drawing) async =>
      drawing == _flat ? const SpriteBox(0.36, 0, 0.64, 1) : null;
}

const fox = RoleId('fox');
const owl = RoleId('owl');
const hedgehog = RoleId('hedgehog');

const sizes = [
  (Size(390, 844), 'phone portrait'),
  (Size(844, 390), 'phone landscape'),
  (Size(820, 1180), 'tablet portrait'),
  (Size(1366, 1024), 'tablet landscape'),
];

/// The fox in the middle at size 1, the owl on the right at size 2 looking left, played by its
/// scene figure; the hedgehog enters later.
StoryScript script() => StoryScript(
      cast: const [
        CastMember(id: fox, name: 'Fox', figure: FigureRef('f-fox')),
        CastMember(id: owl, name: 'Owl', figure: FigureRef('f-owl')),
        CastMember(id: hedgehog, name: 'Hedgehog', figure: FigureRef('f-hh')),
      ],
      scenes: [
        Scene(
          id: 's',
          transition: Change.between,
          onStage: const [
            Placement(role: fox, at: StagePoint(0.4, 0.8)),
            Placement(
                role: owl,
                at: StagePoint(0.8, 0.7),
                scale: 2,
                facing: Facing.left,
                figure: FigureRef('f-owl-night')),
          ],
          timeline: const [
            EnterStep(hedgehog, StagePoint(0.2, 0.9)),
            WaitStep(Duration(seconds: 1)),
          ],
        ),
      ],
    );

/// A parent like the editor: applies each reported change with the script's edit operations
/// (a refused one changes nothing) and selects the tapped role.
class _Harness extends StatefulWidget {
  const _Harness({
    super.key,
    required this.initial,
    required this.log,
    this.images = const NoImages(),
    this.weatherLooks,
    this.audience = StoryAudience.child,
  });

  final StoryScript initial;
  final List<String> log;
  final TheaterImages images;
  final WeatherLooks? weatherLooks;
  final StoryAudience audience;

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  late StoryScript script = widget.initial;
  RoleId? selected;

  /// Refuses every change (as a rule of the script would).
  var refuse = false;

  void edit(EditResult result) =>
      setState(() => script = (result as Edited).script);

  /// Gives the scene the look [look] (the editor can't change it yet; another screen may).
  void setLook(SceneLook look) {
    final scene = script.scenes.single;
    setState(() => script = StoryScript(
          cast: script.cast,
          mood: script.mood,
          look: script.look,
          scenes: [
            Scene(
              id: scene.id,
              transition: scene.transition,
              look: look,
              backdrop: scene.backdrop,
              onStage: scene.onStage,
              timeline: scene.timeline,
            ),
          ],
        ));
  }

  void _apply(String entry, EditResult result) {
    if (refuse) result = EditRefused(EditRefusal.breaksRule);
    widget.log.add('$entry ${result is Edited ? 'edited' : 'refused'}');
    if (result case Edited(script: final edited)) {
      setState(() => script = edited);
    }
  }

  @override
  Widget build(BuildContext context) => Center(
        child: SceneStartView(
          cast: script.cast,
          scene: script.scenes.single,
          images: widget.images,
          audience: widget.audience,
          look: script.look,
          mood: script.mood,
          weatherLooks: widget.weatherLooks,
          selected: selected,
          onTap: (role) {
            widget.log.add('tap ${role?.value}');
            setState(() => selected = role);
          },
          onMove: (role, at) => _apply('move ${role.value} ${at.x} ${at.y}',
              moveStart(script, 's', role, at)),
          onScale: (role, scale) => _apply('scale ${role.value} $scale',
              scaleStart(script, 's', role, scale)),
        ),
      );
}

void main() {
  late List<String> log;
  late GlobalKey<_HarnessState> harness;

  setUp(() {
    log = [];
    harness = GlobalKey();
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pump(WidgetTester tester, Size size,
      {StoryScript? initial,
      TheaterImages images = const NoImages(),
      WeatherLooks? weatherLooks,
      StoryAudience audience = StoryAudience.child,
      Future<LookCatalog> Function()? looks}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        lookCatalogProvider
            .overrideWith((ref) => looks?.call() ?? Future.value(catalog)),
      ],
      child: MaterialApp(
          home: Scaffold(
              body: _Harness(
                  key: harness,
                  initial: initial ?? script(),
                  log: log,
                  images: images,
                  weatherLooks: weatherLooks,
                  audience: audience))),
    ));
    await tester.pumpAndSettle();
    // Real images decode outside the fake clock: wait until the view shows its first frame.
    for (var i = 0;
        i < 50 &&
            find.byKey(const ValueKey('sceneStartRole-fox')).evaluate().isEmpty;
        i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pumpAndSettle();
    }
  }

  TheaterGame game(WidgetTester tester) => tester
      .widget<GameWidget<TheaterGame>>(find.byType(GameWidget<TheaterGame>))
      .game!;

  Rect view(WidgetTester tester) =>
      tester.getRect(find.byKey(const ValueKey('sceneStartView')));

  Offset roleCenter(WidgetTester tester, RoleId role) =>
      tester.getCenter(find.byKey(ValueKey('sceneStartRole-${role.value}')));

  Placement placed(RoleId role) =>
      harness.currentState!.script.scenes.single.onStage
          .singleWhere((p) => p.role == role);

  for (final (size, label) in sizes) {
    group('on a $label', () {
      testWidgets(
          'shows the scene\'s start as the show\'s first frame: places, sizes, '
          'looks and figures', (tester) async {
        await pump(tester, size);
        final rect = view(tester);
        expect(rect.width / rect.height, closeTo(16 / 9, 0.01));
        final figures = game(tester).figures;
        // Placed roles only: the hedgehog enters later.
        expect(figures.keys, unorderedEquals([fox, owl]));
        expect(
            figures[fox]!.position.x, closeTo(0.4 * StageGeometry.width, 1e-6));
        expect(figures[fox]!.position.y,
            closeTo(0.8 * StageGeometry.height, 1e-6));
        expect(figures[fox]!.sizeFactor, 1);
        expect(
            figures[owl]!.position.x, closeTo(0.8 * StageGeometry.width, 1e-6));
        expect(figures[owl]!.sizeFactor, 2);
        expect(figures[owl]!.facing, Facing.left);
        // The base figure height, at the placement's size.
        expect(figures[owl]!.currentHeight,
            closeTo(2 * StageGeometry.figureHeight, 1e-6));
        // The owl plays its scene figure (a placeholder here, labelled with its name).
        final art =
            figures[owl]!.descendants().whereType<PlaceholderSprite>().single;
        expect(art.figure, const FigureRef('f-owl-night'));

        // The same as a show's stage after a cut into the scene.
        final show = TheaterGame(
            cast: script().cast,
            scenes: [script().scenes.single],
            images: const NoImages());
        await tester.runAsync(() async {
          await show.onLoad();
          await show.beginScene(
              0,
              Scene(
                  id: 's',
                  transition: const Cut(),
                  onStage: script().scenes.single.onStage));
        });
        for (final role in [fox, owl]) {
          expect(show.figures[role]!.position, figures[role]!.position);
          expect(show.figures[role]!.sizeFactor, figures[role]!.sizeFactor);
          expect(show.figures[role]!.facing, figures[role]!.facing);
        }
      });

      testWidgets(
          'a tap chooses a role or none; dragging reports the start '
          'place in stage shares', (tester) async {
        await pump(tester, size);
        final rect = view(tester);
        await tester.tapAt(roleCenter(tester, owl));
        await tester.pumpAndSettle();
        expect(log, ['tap owl']);
        expect(
            find.byKey(const ValueKey('sceneStartSelected')), findsOneWidget);
        await tester.tapAt(rect.topLeft + const Offset(4, 4));
        await tester.pumpAndSettle();
        expect(log.last, 'tap null');
        expect(find.byKey(const ValueKey('sceneStartSelected')), findsNothing);

        // Drag the fox a quarter of the stage to the right and a tenth up.
        log.clear();
        await tester.dragFrom(
            roleCenter(tester, fox), Offset(rect.width / 4, -rect.height / 10));
        await tester.pumpAndSettle();
        expect(log, ['tap fox', 'move fox 0.65 0.7 edited']);
        expect(placed(fox).at.x, closeTo(0.65, 0.002));
        expect(placed(fox).at.y, closeTo(0.7, 0.002));
        expect(game(tester).figures[fox]!.position.x,
            closeTo(0.65 * StageGeometry.width, 4));
        expect(
            find.byKey(const ValueKey('sceneStartSelected')), findsOneWidget);
      });

      testWidgets(
          'pinching sizes a role; a pinch beside it sizes the chosen '
          'one; sizes stay within the stage\'s limits', (tester) async {
        await pump(tester, size);
        Future<void> pinch(Offset center, double from, double to) async {
          final a =
              await tester.startGesture(center - Offset(from, 0), pointer: 1);
          final b =
              await tester.startGesture(center + Offset(from, 0), pointer: 2);
          await tester.pump();
          for (var i = 1; i <= 4; i++) {
            final d = from + (to - from) * i / 4;
            await a.moveTo(center - Offset(d, 0));
            await b.moveTo(center + Offset(d, 0));
            await tester.pump();
          }
          await a.up();
          await b.up();
          await tester.pumpAndSettle();
        }

        final fox0 = game(tester).figures[fox]!.position.clone();
        await pinch(roleCenter(tester, fox), 30, 60);
        expect(log.last, startsWith('scale fox 2.0'));
        expect(placed(fox).scale, closeTo(2, 0.05));
        // A pinch sizes about the foot point: the place is unchanged.
        expect(placed(fox).at.x, 0.4);
        expect(game(tester).figures[fox]!.position, fox0);

        // The owl chosen, a pinch in an empty corner makes it smaller, down to the stage's
        // limit: 0.10 of the stage height (plan figure-balancing; rounded to 0.29).
        await tester.tapAt(roleCenter(tester, owl));
        await tester.pumpAndSettle();
        final corner = view(tester).topLeft + const Offset(60, 30);
        await pinch(corner, 40, 1);
        expect(log.last, 'scale owl 0.29 edited');
        expect(placed(owl).scale, 0.29);
        expect(game(tester).figures[owl]!.sizeFactor, closeTo(0.29, 1e-6));
        // Still easy to touch: at least 48 pixels.
        final target =
            tester.getRect(find.byKey(const ValueKey('sceneStartRole-owl')));
        expect(target.width, greaterThanOrEqualTo(48));
        expect(target.height, greaterThanOrEqualTo(48));
      });
    });
  }

  testWidgets('a refused change puts the figure back', (tester) async {
    await pump(tester, const Size(844, 390));
    harness.currentState!.refuse = true;
    final before = game(tester).figures[fox]!.position.clone();
    await tester.dragFrom(
        roleCenter(tester, fox), Offset(view(tester).width / 4, 0));
    await tester.pumpAndSettle();
    expect(log.last, startsWith('move fox'));
    expect(log.last, endsWith('refused'));
    expect(placed(fox).at.x, 0.4);
    expect(game(tester).figures[fox]!.position, before);
  });

  testWidgets('dragging past the edge stops on the stage', (tester) async {
    await pump(tester, const Size(1366, 1024));
    await tester.dragFrom(roleCenter(tester, fox), const Offset(0, 900));
    await tester.pumpAndSettle();
    expect(placed(fox).at.y, 1.0);
    expect(game(tester).figures[fox]!.position.y,
        closeTo(StageGeometry.height, 1e-6));
  });

  testWidgets('a swapped figure and a swapped backdrop show', (tester) async {
    await pump(tester, const Size(820, 1180));
    FigureRef shown(RoleId role) => game(tester)
        .figures[role]!
        .descendants()
        .whereType<PlaceholderSprite>()
        .single
        .figure;
    expect(shown(fox), const FigureRef('f-fox'));
    harness.currentState!.edit(swapRoleFigure(
        harness.currentState!.script, fox, const FigureRef('f-cub')));
    await tester.pumpAndSettle();
    expect(shown(fox), const FigureRef('f-cub'));
    expect(game(tester).figures[fox]!.position.x,
        closeTo(0.4 * StageGeometry.width, 1e-6));
    harness.currentState!
        .edit(swapSceneFigure(harness.currentState!.script, 's', owl, null));
    await tester.pumpAndSettle();
    expect(shown(owl), const FigureRef('f-owl'));
    harness.currentState!.edit(swapBackdrop(harness.currentState!.script, 's',
        const ImageBackdrop(DrawingRef('d-room'))));
    await tester.pumpAndSettle();
    expect(game(tester).views.single.backdrop, isA<ImageBackdrop>());
    expect(game(tester).figures.keys, unorderedEquals([fox, owl]));
  });

  testWidgets(
      'a drag beside the figures moves nothing, even with a role '
      'chosen', (tester) async {
    await pump(tester, const Size(1366, 1024));
    await tester.tapAt(roleCenter(tester, owl));
    await tester.pumpAndSettle();
    log.clear();
    final corner = view(tester).topLeft + const Offset(40, 40);
    await tester.dragFrom(corner, const Offset(200, 0));
    await tester.pumpAndSettle();
    expect(log, isEmpty);
    expect(placed(owl).at.x, 0.8);
  });

  testWidgets(
      'lifting a finger of a pinch and dragging on moves by the drag '
      'only', (tester) async {
    await pump(tester, const Size(1366, 1024));
    final center = roleCenter(tester, fox);
    final a =
        await tester.startGesture(center - const Offset(30, 0), pointer: 1);
    final b =
        await tester.startGesture(center + const Offset(30, 0), pointer: 2);
    await tester.pump();
    for (var i = 1; i <= 4; i++) {
      await a.moveTo(center - Offset(30.0 + 5 * i, 0));
      await b.moveTo(center + Offset(30.0 + 5 * i, 0));
      await tester.pump();
    }
    await b.up();
    await tester.pump();
    // The remaining finger drags on: 40 px in small steps.
    for (var i = 1; i <= 8; i++) {
      await a.moveTo(center - const Offset(50, 0) + Offset(5.0 * i, 0));
      await tester.pump();
    }
    await a.up();
    await tester.pumpAndSettle();
    expect(log.where((e) => e.startsWith('scale fox')), hasLength(1));
    final width = view(tester).width;
    // The drag was recognised after the touch slop: at most 40 px of it count, never the
    // fingers' earlier spread.
    final moved = (placed(fox).at.x - 0.4) * width;
    expect(moved, inInclusiveRange(0, 40.5));
    expect(placed(fox).scale, greaterThan(1));
  });

  testWidgets('a scene changed while the stage loads shows as changed',
      (tester) async {
    await pump(tester, const Size(820, 1180));
    final state = harness.currentState!;
    state.edit(swapRoleFigure(state.script, fox, const FigureRef('f-cub')));
    await tester.pump();
    state.edit(moveStart(state.script, 's', fox, const StagePoint(0.1, 0.9)));
    await tester.pumpAndSettle();
    expect(game(tester).figures[fox]!.position.x,
        closeTo(0.1 * StageGeometry.width, 1e-6));
  });

  group('a stage set screen\'s plate (plan lighting-part)', () {
    late Uint8List flatPng;
    setUpAll(() async => flatPng = await pngBytes(1600, 900));

    /// [script]'s scene on the flat image: the owl at x 0.8 stands beside the plate.
    StoryScript plateScript() {
      final scene = script().scenes.single;
      return StoryScript(cast: script().cast, scenes: [
        Scene(
            id: 's',
            backdrop: const ImageBackdrop(_flat),
            onStage: scene.onStage,
            timeline: scene.timeline),
      ]);
    }

    for (final (size, label) in sizes) {
      testWidgets(
          'on a $label the opening is the plate; a role beside it and one '
          'dragged beside it rest inside it with their whole width',
          (tester) async {
        await pump(tester, size,
            initial: plateScript(), images: _FlatImages(flatPng));
        final g = game(tester);
        expect(
            g.openingMask.openings, const [Rect.fromLTRB(576, 0, 1024, 900)]);
        final standing = g.figures[owl]!;
        expect(standing.stageBounds.right, lessThanOrEqualTo(1024 + 1e-6));
        // Drag the owl far to the left, beside the plate: it rests inside its left edge.
        final rect = view(tester);
        await tester.dragFrom(
            roleCenter(tester, owl), Offset(-rect.width * 0.6, 0));
        await tester.pumpAndSettle();
        expect(log.last, startsWith('move owl'), reason: '$log');
        final dragged = g.figures[owl]!;
        expect(dragged.stageBounds.left, greaterThanOrEqualTo(576 - 1e-6));
        expect(placed(owl).at.x * StageGeometry.width,
            closeTo(dragged.position.x, 2));
      });
    }
  });

  group('the scene\'s look (plan editor-scene-looks)', () {
    late Uint8List png;
    setUpAll(() async => png = await pngBytes(40, 40));

    /// [script]'s scene with [look] on the stage set screen with a sun, a moon and a lamp.
    StoryScript lookScript(SceneLook look,
        {StoryLook story = StoryLook.plain}) {
      final scene = script().scenes.single;
      return StoryScript(cast: script().cast, look: story, scenes: [
        Scene(
            id: 's',
            look: look,
            backdrop: const ImageBackdrop(screen),
            onStage: scene.onStage,
            timeline: scene.timeline),
      ]);
    }

    ({double shown, bool glows}) source(TheaterGame game, String word) =>
        game.lights.sources
            .where((s) => s.light.kind == word)
            .map((s) => (shown: s.shown, glows: s.glows))
            .first;

    for (final (size, label) in sizes) {
      testWidgets(
          'on a $label a night scene\'s start shows the night and hides the '
          'drawn sun', (tester) async {
        await pump(tester, size,
            initial: lookScript(SceneLook(time: LookIds.night)),
            images: LightImages(png, sources: {screen: screenLights}));
        final g = game(tester);
        expect(g.lookState.defined, isTrue);
        expect(g.stageLook.night, isTrue);
        expect(g.stageLook.darkness, greaterThan(0.3));
        expect(g.grade.darknessTarget, g.stageLook.darkness);
        // The drawn lights as the show draws them at night: the sun hides, the moon and the
        // lamp glow.
        expect(source(g, 'sun').shown, 0);
        expect(source(g, 'moon'), (shown: 1.0, glows: true));
        expect(source(g, 'lamp').glows, isTrue);
        // Gestures work as before.
        await tester.tapAt(roleCenter(tester, owl));
        await tester.pumpAndSettle();
        expect(log, ['tap owl']);
      });
    }

    for (final (size, label) in sizes) {
      testWidgets(
          'on a $label a pitch black start shows the figures\' glows and the lit '
          'lamp (plan light-sources-and-shapes)', (tester) async {
        await pump(tester, size,
            initial: lookScript(SceneLook(time: const LookId('pitchBlack'))),
            images: LightImages(png, sources: {screen: screenLights}),
            audience: StoryAudience.adult);
        final g = game(tester);
        expect(g.grade.shownRig.ambientLuminance, lessThan(0.05));
        expect(source(g, 'lamp').glows, isTrue);
        expect(
            g.lights.litNames.any((n) => n.startsWith('drawn:lamp')), isTrue);
        expect(g.figures.values.where((f) => f.light.contourGlow != null),
            isNotEmpty);
      });
    }

    testWidgets('the plain look stays a plain day', (tester) async {
      await pump(tester, const Size(844, 390),
          initial: lookScript(SceneLook()),
          images: LightImages(png, sources: {screen: screenLights}));
      final g = game(tester);
      expect(g.stageLook.night, isFalse);
      expect(g.stageLook.darkness, 0);
      expect(source(g, 'sun').shown, 1);
    });

    testWidgets('"Weather looks: off" drops the weather tint, keeps the night',
        (tester) async {
      final look =
          SceneLook(time: LookIds.night, weather: const LookId('sunny'));
      await pump(tester, const Size(844, 390),
          initial: lookScript(look,
              story: const StoryLook(season: LookId('summer'))));
      expect(game(tester).stageLook.graded, isTrue);
      final night = game(tester).stageLook.darkness;

      await tester.pumpWidget(const SizedBox());
      await pump(tester, const Size(844, 390),
          initial: lookScript(look,
              story: const StoryLook(season: LookId('summer'))),
          weatherLooks: WeatherLooks.off);
      expect(game(tester).stageLook.graded, isFalse);
      expect(game(tester).stageLook.darkness, night);
    });

    testWidgets('the weather\'s streams show their first, still frame',
        (tester) async {
      await pump(tester, const Size(1366, 1024),
          initial: lookScript(SceneLook(weather: const LookId('rainy'))));
      expect(game(tester).effects.playing, contains(EffectKind.rain));
    });

    testWidgets('unreadable definitions still show the scene, neutral',
        (tester) async {
      await pump(tester, const Size(820, 1180),
          initial: lookScript(SceneLook(time: LookIds.night)),
          looks: () => Future.error(StateError('unreadable')));
      expect(tester.takeException(), isA<StateError>());
      final g = game(tester);
      expect(g.figures.keys, unorderedEquals([fox, owl]));
      expect(g.lookState.defined, isFalse);
      expect(g.stageLook.darkness, 0);
    });

    testWidgets('a change of the scene\'s look shows it at once',
        (tester) async {
      await pump(tester, const Size(844, 390),
          initial: lookScript(SceneLook()));
      final before = game(tester);
      expect(before.stageLook.night, isFalse);
      harness.currentState!.setLook(SceneLook(time: LookIds.night));
      await tester.pumpAndSettle();
      // The same stage begins the scene again, with its new look.
      expect(game(tester), same(before));
      expect(game(tester).stageLook.night, isTrue);
      expect(game(tester).figures.keys, unorderedEquals([fox, owl]));
    });

    group('the story\'s audience (review G1: as in the show)', () {
      // A storm asks for the scary storm clouds and the diagonal lightning.
      final storm = SceneLook(weather: const LookId('stormy'));
      for (final (size, label) in sizes) {
        testWidgets(
            'on a $label a little ones\' story\'s storm plays its gentle '
            'variants', (tester) async {
          await pump(tester, size,
              initial: lookScript(storm), audience: StoryAudience.little);
          final g = game(tester);
          expect(g.looks.limits, same(AudienceLimits.youngChildren));
          expect(g.stageLook.variants['clouds'], 'clouds.rain');
          expect(g.stageLook.variants['lightning'], 'lightning.sheet');
          expect(g.stageLook.lightning.flash, lessThanOrEqualTo(0.6));
        });
      }

      testWidgets('a kids\' story\'s storm plays as written', (tester) async {
        await pump(tester, const Size(844, 390),
            initial: lookScript(storm), audience: StoryAudience.child);
        final g = game(tester);
        expect(g.looks.limits, same(AudienceLimits.asWritten));
        expect(g.stageLook.variants['clouds'], 'clouds.storm');
        expect(g.stageLook.variants['lightning'], 'lightning.diagonal');
      });

      testWidgets('a grown-up story\'s storm plays as written', (tester) async {
        await pump(tester, const Size(1366, 1024),
            initial: lookScript(storm), audience: StoryAudience.adult);
        final g = game(tester);
        expect(g.looks.limits, same(AudienceLimits.asWritten));
        expect(g.stageLook.variants['clouds'], 'clouds.storm');
        expect(g.stageLook.variants['lightning'], 'lightning.diagonal');
      });

      testWidgets('an audience this version doesn\'t know plays gentle',
          (tester) async {
        await pump(tester, const Size(390, 844),
            initial: lookScript(storm),
            audience: const StoryAudience('someone-new'));
        final g = game(tester);
        expect(g.looks.limits, same(AudienceLimits.youngChildren));
        expect(g.stageLook.variants['clouds'], 'clouds.rain');
      });
    });
  });
}
