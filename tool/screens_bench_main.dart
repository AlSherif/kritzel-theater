// SPDX-License-Identifier: AGPL-3.0-or-later

// The screens bench (plan design-speed-check, T1; debug and profile builds): the real app, wired
// as lib/main.dart wires it, walks every screen of the look's screen list
// (`themes_gallery/bench_screens.dart`) in every preset by itself and prints one line per case,
// `[screens-bench] {…}`: a first visit, a later visit, and a scroll, a drag or typing where the
// screen has one, each with the frames' build and raster p50, p90 and max (docs/evaluations/design-speed.md).
// It lives outside lib/ and is built as the developer lab, beside the app; no store build holds it.
//
//   flutter run --profile --flavor lab -t tool/screens_bench_main.dart -d <device>
//
// Always with `--flavor lab`, on iOS too: the lab is an app of its own beside Kritzel-Theater. The
// bench fills the library and sets the consent and the look, so it refuses to start as the
// family's app.
//
// The first start only fills the library (the sample pack and 200 made-up figures, no real
// drawing) and ends with `[screens-bench] filled`: start it again to measure. AI is faked, the
// stage's voice is silent, no request leaves the device. Leave the device's animations on.
//
//   --dart-define=BENCH_LOOKS=kids,teens       only these presets
//   --dart-define=BENCH_SCREENS=home,review    only these screens
//   --dart-define=BENCH_FALLBACK=off           draws in on a device the slow-device rule would
//                                              spare (the rows after it fired: `slow_device`)
//   --dart-define=BENCH_FRAMES=stageSetEditor  prints every frame's build time of this screen too
//   --dart-define=BENCH_MODE=memory            no frame times: opens every screen once in each
//                                              preset and prints the app's memory after each

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show appFlavor;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/app/app.dart';
import 'package:kritzel_theater/app/app_language.dart';
import 'package:kritzel_theater/app/app_overrides.dart';
import 'package:kritzel_theater/app/store_build.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_model.dart';
import 'package:kritzel_theater/features/ai_access/settings/presentation/model_slot_tile.dart';
import 'package:kritzel_theater/features/audio/audio.dart';
import 'package:kritzel_theater/features/audio/hints/hints.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart'
    show registerCutOutModelLicence, registerImageCheckModelLicence;
import 'package:kritzel_theater/features/stories/playwright/playwright.dart'
    show playwrightProvider;
import 'package:kritzel_theater/features/stories/stories.dart'
    show scriptAuthorProvider;
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/features/drawings/ai_scan/fake_analyzer.dart'
    show aiTestConsent;
import '../test/features/stories/playwright/fake_playwright.dart';
import '../test/features/stories/writing/fake_script_author.dart';
import 'screens_bench/frames.dart';
import 'screens_bench/library.dart';
import 'screens_bench/walk.dart';
import 'themes_gallery/bench_screens.dart';
import 'themes_gallery/bench_stats.dart';

const _looksDefine = String.fromEnvironment('BENCH_LOOKS');
const _screensDefine = String.fromEnvironment('BENCH_SCREENS');
const _fallback = String.fromEnvironment('BENCH_FALLBACK');
const _framesOf = String.fromEnvironment('BENCH_FRAMES');
const _memoryOnly = String.fromEnvironment('BENCH_MODE') == 'memory';

/// The presets, the grown-ups' with graphite by content: shaded where a picture is the point of
/// the screen, line elsewhere, the same in every run (the app's own default is at random).
const _looks = ['little', 'kids', 'teens', 'grown'];

void _say(Object line) {
  // ignore: avoid_print
  print('[screens-bench] $line');
}

Future<void> main() async {
  if (kReleaseMode) {
    throw StateError(
        'tool/screens_bench_main.dart is for debug and profile runs only.');
  }
  if (appFlavor != 'lab') {
    throw StateError(
        'The screens bench writes into the library: build it with --flavor lab.');
  }
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  for (final MapEntry(:key, :value) in aiTestConsent.entries) {
    await (value is int
        ? prefs.setInt(key, value)
        : prefs.setString(key, '$value'));
  }
  final author = FakeScriptAuthor()..hold();
  final playwright = FakePlaywright()..hold();
  final container = ProviderContainer(overrides: [
    initialAppLanguageProvider.overrideWithValue(AppLanguage.en),
    initialLookMemoryProvider
        .overrideWithValue(const LookMemory(firstStartDone: true)),
    ...appOverrides(storeBuild: StoreBuild.fdroid),
    aiAccountConnectedProvider.overrideWith((ref) async => true),
    aiModelsProvider.overrideWith((ref) async => _models),
    scriptAuthorProvider.overrideWithValue(author),
    playwrightProvider.overrideWithValue(playwright),
    hintMemoryProvider.overrideWithValue(InMemoryHintMemory.allHeard()),
    deviceVoiceProvider.overrideWithValue(_SilentVoice.new),
  ]);
  registerVoiceLicences(container.read(voicePacksProvider));
  registerCutOutModelLicence();
  registerImageCheckModelLicence();
  registerThemeLicences();
  final shown = ValueNotifier<int>(0);
  runApp(UncontrolledProviderScope(
    container: container,
    child: ValueListenableBuilder<int>(
      valueListenable: shown,
      // another key: the app as after a start, with no visit counted and no picture kept
      builder: (context, run, _) => run == 0
          ? const SizedBox.shrink()
          : KritzelTheaterApp(key: ValueKey(run)),
    ),
  ));
  FlutterError.onError = (details) => _say('error ${details.exception}');
  try {
    if (!await BenchLibrary.isFilled(container)) {
      await BenchLibrary.fill(container);
      _say('filled');
      return;
    }
    final library = await BenchLibrary.fill(container);
    await _Bench(container, library, shown).run();
  } on Object catch (e, stack) {
    _say('failed $e\n$stack');
  }
}

class _Bench {
  _Bench(this.container, this.library, this.shown);

  final ProviderContainer container;
  final BenchLibrary library;

  /// Counted up to start the app again.
  final ValueNotifier<int> shown;
  final FrameWatch _watch = FrameWatch();
  var _look = '';

  MediaHost get _host =>
      PictureCacheScope.of(findAll((e) => e.widget is Navigator).first);

  NavigatorState get _navigator =>
      (findAll((e) => e.widget is Navigator).first as StatefulElement).state
          as NavigatorState;

  Future<void> run() async {
    _say('device ${jsonEncode(_device())}');
    final screens = _screensDefine.isEmpty ? null : _screensDefine.split(',');
    for (final look in _looks) {
      if (_looksDefine.isNotEmpty && !_looksDefine.split(',').contains(look)) {
        continue;
      }
      _look = look;
      shown.value = 0;
      await container.read(lookChoiceProvider.notifier).choose(
          LookChoice(preset: PresetId(look), graphite: GraphiteUse.byContent));
      await pause(1000);
      _watch.clear();
      shown.value = look.codeUnitAt(0) * 1000 + look.length;
      await pause(50);
      if (_fallback == 'off') _keepDrawingIn(_host);
      await untilStill();
      if (screens == null || screens.contains('home')) {
        if (!_memoryOnly) await _report('home', 'first');
        final floor = _blank();
        unawaited(_navigator.push(floor));
        await untilStill();
        _watch.clear();
        _navigator.pop();
        await untilStill();
        if (!_memoryOnly) await _report('home', 'later');
      }
      unawaited(_navigator.push(_blank()));
      await untilStill();
      for (final screen in benchScreens) {
        if (screen.name == 'home') continue;
        if (screens != null && !screens.contains(screen.name)) continue;
        // the parents' area looks the same in every preset: measured once
        if (screen.parents && look != 'kids' && !_memoryOnly) continue;
        try {
          await _measure(screen);
        } on Object catch (e) {
          _say('error $look ${screen.name}: $e');
        }
        await _back();
      }
      await pause(3000);
      _say('memory ${jsonEncode({
            'look': look,
            'rss_mb': _mb(ProcessInfo.currentRss),
            'max_rss_mb': _mb(ProcessInfo.maxRss),
            'cache_mb': _mb(_host.cache.bytes),
            'image_cache_mb':
                _mb(PaintingBinding.instance.imageCache.currentSizeBytes),
          })}');
    }
    _say('done ${jsonEncode(_device())}');
  }

  /// Keeps the slow-device rule from switching drawing in off: it is told of so many quick
  /// frames that its decision can't go against this device. Through the host's own calls, so the
  /// app carries no switch for the bench.
  static void _keepDrawingIn(MediaHost host) {
    host.drawingStarted();
    for (var i = 0; i < 20000; i++) {
      host.drawingFrame(Duration(milliseconds: i * 16));
    }
    host.drawingEnded();
  }

  Route<void> _blank() => PageRouteBuilder<void>(
      settings: const RouteSettings(name: 'bench-blank'),
      transitionDuration: Duration.zero,
      pageBuilder: (_, __, ___) =>
          const ColoredBox(key: ValueKey('benchBlank'), color: Colors.white));

  /// Closes whatever is open above the blank page.
  Future<void> _back() async {
    FocusManager.instance.primaryFocus?.unfocus();
    _navigator.popUntil((route) => route.settings.name == 'bench-blank');
    await untilStill(atMost: 3);
  }

  Future<void> _measure(BenchScreen screen) async {
    final name = screen.name;
    final step = steps[name];
    final context = findKey('benchBlank')!;
    final below = step == null || step.$1.isEmpty ? null : openers[step.$1];
    for (final visit in ['first', if (!_memoryOnly) 'later']) {
      if (visit == 'later') await _back();
      if (below != null) {
        await below(context, library);
        await untilStill();
      }
      _watch.clear();
      await (step == null
          ? openers[name]!(context, library)
          : step.$2(context));
      await untilStill(atMost: name == 'theater' ? 10 : 8);
      if (!_memoryOnly) await _report(name, visit);
    }
    if (_memoryOnly) return;
    if (drags[name] case (final tap, final drag)?) {
      if (tap != null) {
        await tapKey(tap);
        await untilStill(atMost: 3);
      }
      _watch.clear();
      await dragKey(drag);
      await _report(name, 'drag');
    }
    if (name == 'library:figures') await _find();
    if (name == 'theater') return;
    _watch.clear();
    if (await scrollDown()) await _report(name, 'scroll');
  }

  /// The two cases of usability round 5: five letters typed into the search field above the
  /// 200 made-up figures, and the filters opened there (a side panel on a tablet).
  Future<void> _find() async {
    _watch.clear();
    await typeInto('filterBarSearch', 'tiger');
    await _report('library:figures', 'typing');
    await typeInto('filterBarSearch', ' ');
    await typeInto('filterBarSearch', '');
    FocusManager.instance.primaryFocus?.unfocus();
    await pause(500);
    await untilStill(atMost: 3);
    _watch.clear();
    await tapKey('filterBarFilter');
    await untilStill();
    await _report('library:figures', 'filters');
    _navigator.pop();
    await untilStill(atMost: 3);
  }

  Future<void> _report(String screen, String visit) async {
    final frames = await _watch.read();
    final row = benchStats(
        look: _look,
        visit: visit,
        seconds: FrameWatch.secondsOf(frames),
        frames: [
          for (final f in frames)
            (
              build: f.buildDuration.inMicroseconds / 1000,
              raster: f.rasterDuration.inMicroseconds / 1000
            ),
        ]);
    if (screen == _framesOf) {
      // in parts: Android cuts a long line of its log
      for (var i = 0; i < frames.length; i += 60) {
        _say('frames $_look $visit $i ${[
          for (final f in frames.skip(i).take(60))
            (f.buildDuration.inMicroseconds / 100).round() / 10
        ].join(' ')}');
      }
    }
    final host = _host;
    _say(jsonEncode({
      'screen': screen,
      ...row,
      'cache_mb': _mb(host.cache.bytes),
      'rss_mb': _mb(ProcessInfo.currentRss),
      if (host.slowDevice) 'slow_device': true,
    }));
  }

  double _mb(int bytes) => (bytes / 104857.6).round() / 10;

  Map<String, Object> _device() {
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    return {
      'os': '${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
      'size': '${view.physicalSize.width.round()} x '
          '${view.physicalSize.height.round()} px at ${view.devicePixelRatio}',
      'refresh_rate': view.display.refreshRate,
      'mode': kProfileMode ? 'profile' : 'debug',
      'animations_off': WidgetsBinding
          .instance.platformDispatcher.accessibilityFeatures.disableAnimations,
      'figures': library.figures,
      'pictures': library.pictures,
    };
  }
}

/// Forty made-up AI models for the picker.
final _models = [
  for (var i = 1; i <= 40; i++)
    AiModelInfo(
      id: 'made-up/model-$i',
      name: 'Made-up model $i',
      takesImages: true,
      structuredOutputs: true,
      promptUsdPerToken: i * 1e-7,
      completionUsdPerToken: i * 4e-7,
    ),
];

/// A voice that says nothing and takes as long as a person would.
class _SilentVoice implements VoiceSource {
  Completer<void>? _line;

  @override
  Future<void> prepare(Iterable<SpokenLine> lines) async {}

  @override
  Future<void> speak(SpokenLine line) async {
    final done = _line = Completer<void>();
    Timer(Duration(milliseconds: 600 + line.text.length * 50), () {
      if (!done.isCompleted) done.complete();
    });
    await done.future;
  }

  @override
  Future<void> stop() async {
    final line = _line;
    if (line != null && !line.isCompleted) line.complete();
  }

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}
}
