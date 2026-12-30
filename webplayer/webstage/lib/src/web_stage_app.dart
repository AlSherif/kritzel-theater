// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/theater/theater_stage.dart';
import 'package:material_ui/material_ui.dart';

import 'bench.dart';
import 'bundle.dart';
import 'page_port.dart';
import 'story_index.dart';
import 'voice_choice.dart';
import 'web_wiring.dart';

/// The web stage's app (plan web-stage-spike, Decision 8): the player page. A developer page in
/// plain English; the stage's own texts through the app's localizations.
class WebStageApp extends StatelessWidget {
  const WebStageApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Kritzel-Theater: web stage',
        debugShowCheckedModeBanner: false,
        // A bundled font, so the browser downloads none (Decision 11).
        theme: ThemeData(
            fontFamily: 'PlaypenSans',
            colorSchemeSeed: const Color(0xFFB4532A)),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const PlayerPage(),
      );
}

/// Whether this build runs as WebAssembly (dart2wasm) or JavaScript (dart2js).
const _renderer =
    bool.fromEnvironment('dart.tool.dart2wasm') ? 'wasm' : 'js (dart2js)';

/// The player page: a searchable list of the bundle's stories, grouped by input, and the chosen
/// story with its play button, voice picker and detail level. It opens the story the address
/// names (`#story-<id>`) and follows the address; `#bench-<id>` plays that story at once,
/// silent, measures it and sends the result to the local measuring server (Decision 10).
class PlayerPage extends ConsumerStatefulWidget {
  const PlayerPage({super.key, this.bundleRoot = 'bundle/'});

  /// The bundle's folder relative to the page.
  final String bundleRoot;

  @override
  ConsumerState<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends ConsumerState<PlayerPage> {
  late final StagePage _page = ref.read(stagePageProvider);
  late final FetchedBundle _bundle =
      FetchedBundle(_page.fetch, root: widget.bundleRoot);
  StreamSubscription<String>? _fragments;

  StoryIndex? _index;
  String? _problem;
  bool? _soundBeforeBench;
  String _query = '';
  IndexedStory? _selected;
  String? _missing;
  bool _listShown = true;
  bool _loading = false;
  StageDetail _detail = StageDetail.full;

  BenchRecorder? _bench;
  String? _benchNote;
  static bool _frameHooked = false;
  static BenchRecorder? _hookedBench;

  @override
  void initState() {
    super.initState();
    _fragments = _page.fragmentChanges.listen(_follow);
    unawaited(_load());
  }

  @override
  void dispose() {
    unawaited(_fragments?.cancel());
    super.dispose();
  }

  Future<void> _load() async {
    final firstFrame = _page.now();
    try {
      final index = await _bundle.index();
      if (!mounted) return;
      setState(() => _index = index);
      _follow(_page.fragment, firstFrameMs: firstFrame);
    } on Object catch (e) {
      if (mounted) {
        setState(() => _problem = 'The bundle could not be read: $e');
      }
    }
  }

  /// Opens what the address's [fragment] names.
  void _follow(String fragment, {double? firstFrameMs}) {
    final index = _index;
    if (index == null || !mounted) return;
    final bench = benchOf(fragment);
    final id = bench ?? storyOfFragment(fragment);
    if (id == null) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    final story = index.byId(id);
    setState(() {
      _selected = story;
      _missing = story == null ? id : null;
      // The chosen panel: the story, or the message that names the unknown id.
      _listShown = false;
    });
    if (bench != null && story != null) {
      _bench = BenchRecorder(id)..firstFrameMs = firstFrameMs;
      unawaited(_play(story, bench: true));
    }
  }

  void _select(IndexedStory story) {
    _page.showFragment('#story-${story.id}');
    setState(() {
      _selected = story;
      _missing = null;
      _listShown = false;
    });
  }

  Future<void> _play(IndexedStory entry, {bool bench = false}) async {
    if (_loading) return;
    setState(() => _loading = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final story = await _bundle.story(entry);
      final images = await _bundle.images(entry);
      final playable = playableScript(story);
      final script = playable.script;
      if (script == null) {
        messenger.showSnackBar(SnackBar(
            content: Text('This story breaks the script rules '
                '(${playable.issues.toSet().join(', ')}): not played.')));
        return;
      }
      if (bench) {
        // Measured silently; the family's switch comes back when the run ends.
        _soundBeforeBench = ref.read(voiceSettingsProvider).sound;
        ref.read(voiceSettingsProvider.notifier).sound(false);
        _startBench();
      } else if (ref.read(voiceSettingsProvider).sound) {
        // The voice list may still be coming (Chrome lists the system's voices late).
        await ref
            .read(browserVoicesProvider.future)
            .timeout(const Duration(seconds: 3), onTimeout: () => const []);
      }
      if (!mounted) return;
      await navigator.push(MaterialPageRoute<void>(
        builder: (_) => TheaterScreen(
          script: script,
          language: entry.voiceLanguage,
          images: images,
          audience: story.audience,
          // Passed, never read from the browser's storage (Decision 11): the app's defaults.
          detail: _detail,
          cueStyle: SpeakerCueStyle.glow,
          captionStyle: CaptionStyle.band,
          effectsLook: EffectsLook.automatic,
          weatherLooks: WeatherLooks.automatic,
        ),
      ));
    } on Object catch (e) {
      messenger.showSnackBar(
          SnackBar(content: Text('The story could not be loaded: $e')));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Starts measuring: frame intervals from now until the show's replay button appears.
  void _startBench() {
    final bench = _bench;
    if (bench == null) return;
    bench.start(_page.now());
    _hookedBench = bench;
    if (!_frameHooked) {
      _frameHooked = true;
      SchedulerBinding.instance
          .addPersistentFrameCallback((ts) => _hookedBench?.frame(ts));
    }
    final started = DateTime.now();
    Timer.periodic(const Duration(milliseconds: 500), (timer) async {
      final ended = _hasKey(const ValueKey('replay'));
      final tooLong =
          DateTime.now().difference(started) > const Duration(minutes: 15);
      if (!ended && !tooLong) return;
      timer.cancel();
      bench.end(_page.now());
      if (mounted) {
        ref
            .read(voiceSettingsProvider.notifier)
            .sound(_soundBeforeBench ?? true);
      }
      final json = bench.result(
          browser: _page.browser,
          renderer: _renderer,
          resources: _page.resources());
      final sent = await _page.postResult(json);
      if (mounted) {
        setState(() => _benchNote = sent
            ? 'Measured ${bench.story}: result sent.'
            : 'Measured ${bench.story}: no measuring server answered.');
      }
    });
  }

  static bool _hasKey(Key key) {
    var found = false;
    void visit(Element element) {
      if (found) return;
      if (element.widget.key == key) {
        found = true;
        return;
      }
      element.visitChildren(visit);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(visit);
    return found;
  }

  @override
  Widget build(BuildContext context) {
    final index = _index;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kritzel-Theater: web stage',
            overflow: TextOverflow.ellipsis),
        actions: [
          const Tooltip(message: 'Sound', child: Icon(Icons.volume_up)),
          Switch(
            key: const ValueKey('sound'),
            value: ref.watch(voiceSettingsProvider).sound,
            onChanged: ref.read(voiceSettingsProvider.notifier).sound,
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: _problem != null
          ? _note(_problem!)
          : index == null
              ? const Center(child: CircularProgressIndicator())
              : LayoutBuilder(builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 760;
                  if (wide) {
                    return Row(children: [
                      SizedBox(width: 380, child: _list(index)),
                      const VerticalDivider(width: 1),
                      Expanded(child: _chosen(wide: true)),
                    ]);
                  }
                  return _listShown ? _list(index) : _chosen(wide: false);
                }),
    );
  }

  Widget _note(String text) => Center(
      child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(text, textAlign: TextAlign.center)));

  Widget _list(StoryIndex index) {
    final groups = index.grouped(_query);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: TextField(
          key: const ValueKey('search'),
          decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              labelText: 'Search stories (input, title, language, audience)'),
          onChanged: (text) => setState(() => _query = text),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
                '${groups.fold<int>(0, (n, g) => n + g.stories.length)} of '
                '${index.stories.length} stories',
                key: const ValueKey('count'))),
      ),
      Expanded(
        child: ListView(children: [
          for (final group in groups) ...[
            ListTile(
              dense: true,
              title: Text(group.heading,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
            for (final story in group.stories)
              ListTile(
                key: ValueKey('story-${story.id}'),
                selected: identical(story, _selected),
                title: Text(story.label),
                subtitle: Text([
                  story.language,
                  if (story.audience != null) story.audience!,
                ].join(' · ')),
                onTap: () => _select(story),
              ),
          ],
        ]),
      ),
    ]);
  }

  Widget _chosen({required bool wide}) {
    final story = _selected;
    final back = wide
        ? const SizedBox.shrink()
        : Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const ValueKey('backToList'),
              onPressed: () => setState(() => _listShown = true),
              icon: const Icon(Icons.arrow_back),
              label: const Text('All stories'),
            ));
    if (_missing != null) {
      return Column(children: [
        back,
        Expanded(
            child: _note('No story "$_missing" in this bundle. '
                'Pick one from the list.')),
      ]);
    }
    if (story == null) {
      return _note('Pick a story from the list.');
    }
    final voices = ref.watch(browserVoicesProvider).value ?? const [];
    final settings = ref.watch(voiceSettingsProvider);
    final fitting = voicesFor(voices, story.language);
    final picked = settings.picked[story.language];
    final speaking = chooseVoice(voices, story.language, picked: picked)?.uri;
    return ListView(padding: const EdgeInsets.all(24), children: [
      back,
      Text(story.heading, style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 4),
      Text(story.label,
          key: const ValueKey('chosenTitle'),
          style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 4),
      Text([
        story.language == 'de' ? 'German' : 'English',
        if (story.audience != null) 'for ${story.audience}',
      ].join(' · ')),
      const SizedBox(height: 24),
      Wrap(spacing: 16, runSpacing: 12, children: [
        FilledButton.icon(
          key: const ValueKey('play'),
          onPressed: _loading ? null : () => _play(story),
          icon: const Icon(Icons.play_arrow, size: 32),
          label: const Text('Play'),
          style: FilledButton.styleFrom(
              minimumSize: const Size(160, 56),
              textStyle: const TextStyle(fontSize: 20)),
        ),
        DropdownButton<StageDetail>(
          key: const ValueKey('detail'),
          value: _detail,
          onChanged: (d) => setState(() => _detail = d ?? _detail),
          items: [
            for (final level in StageDetail.values)
              DropdownMenuItem(
                  value: level, child: Text('Detail: ${level.name}')),
          ],
        ),
      ]),
      const SizedBox(height: 24),
      if (fitting.isEmpty)
        const Text('No voice on this computer speaks this language: the show '
            'plays its captions at reading pace.')
      else
        DropdownButton<String>(
          key: const ValueKey('voice'),
          value: speaking,
          isExpanded: true,
          onChanged: (uri) {
            if (uri != null) {
              ref
                  .read(voiceSettingsProvider.notifier)
                  .pick(story.language, uri);
            }
          },
          items: [
            for (final v in fitting)
              DropdownMenuItem(value: v.uri, child: Text(_voiceLabel(v))),
          ],
        ),
      const SizedBox(height: 8),
      const Text('The voices are this computer\'s own: they speak here, and no '
          'text leaves the computer. Sound starts after a click on Play.'),
      if (_benchNote != null) ...[
        const SizedBox(height: 16),
        Text(_benchNote!, key: const ValueKey('benchNote')),
      ],
    ]);
  }

  static String _voiceLabel(BrowserVoiceInfo v) {
    final tag = switch (v.quality) {
      5 => 'Premium',
      4 => 'Enhanced',
      -1 => 'novelty',
      0 => 'Eloquence',
      _ when v.uri.contains('.super-compact.') => 'small',
      _ => '',
    };
    final named =
        tag.isNotEmpty && v.name.toLowerCase().contains(tag.toLowerCase());
    return [v.name, if (tag.isNotEmpty && !named) '($tag)', v.lang].join(' ');
  }
}
