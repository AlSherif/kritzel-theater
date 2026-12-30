// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_localizations.dart';
import '../core/widgets/parent_gate.dart';
import '../features/audio/audio.dart' show ScreenHint;
import '../features/drawings/drawings.dart';
import '../features/stories/stories.dart';
import '../features/theater/theater.dart';
import '../features/themes/themes.dart'
    show
        KritzelThemeScope,
        LookFirstStart,
        PresetId,
        kritzelRouteObserver,
        lookMemoryProvider;
import 'app_language.dart';
import 'item_links.dart';
import 'demo/demo_images.dart';
import 'demo/sample_show.dart';
import 'library_home_screen.dart';
import 'look_offer.dart';
import 'sample_install.dart';
import 'settings_screen.dart';

/// App shell and composition root: the only place that may wire all feature modules together
/// (home, settings hub, Riverpod overrides). See docs/architecture/architecture.md, section 5.
///
/// A start screen (plan one-tap-story, Decision 13) with "Play a story" (the library's Stories
/// tab) and "Create a story" (the chooser of the ways) on top, then scanning drawings, the
/// library (tabs for stories, figures, stage sets, images and sounds) and, at the bottom, the
/// sample show (the first sample story in the app language once the sample pack is installed,
/// else the built-in crayon show); the home's spoken hint (`audio`'s [ScreenHint], plan
/// screen-hints) next to the settings hub (language, stage, sound and speech, AI, licences),
/// which is behind the parent gate. The app's language follows [appLanguageProvider]. The look
/// (plan theme-components): [KritzelThemeScope] wraps the app and gives it the family's preset
/// as its Material theme (ground, ink, palette, reading font), so every screen shows it without
/// being touched, and screens change the way the theme says (plan motion-and-sound: the
/// theme's page transitions, the visits' observer); the screens move to the look's components
/// in the batch "Themes & design". Before the start screen a new install is asked once "Who is
/// the app for?" (`themes`' [LookFirstStart], plan look-setting: shown while the look's memory
/// says the question is due, `look_start.dart`); a look picked there also sets the matching
/// story audience, the two older ones after the parent gate (`look_offer.dart`; owner,
/// 2026-12-29).
/// Planned: a router
/// (when deep links or many routes need it) and an about screen (M5).
class KritzelTheaterApp extends ConsumerWidget {
  const KritzelTheaterApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return KritzelThemeScope(
      child: Builder(
        builder: (context) => MaterialApp(
          locale: ref.watch(appLanguageProvider).locale,
          onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: KritzelThemeScope.of(context).material,
          // a picked look is there at once, as its components are (plan look-setting): no
          // fade from one look's colours and fonts to the other's
          themeAnimationDuration: Duration.zero,
          // a screen come back to draws in again, faster (plan motion-and-sound)
          // and the open pages are known, so a link returns to one below (ADR-0033)
          navigatorObservers: [
            kritzelRouteObserver(context),
            ref.watch(itemRoutesProvider),
          ],
          home: const _Home(),
        ),
      ),
    );
  }
}

/// The first-start question while it is due, else the start screen (plan look-setting).
class _Home extends ConsumerStatefulWidget {
  const _Home();

  @override
  ConsumerState<_Home> createState() => _HomeState();
}

class _HomeState extends ConsumerState<_Home> {
  /// The story audience of the first start's look is being set (a maths question may be
  /// open).
  var _settling = false;

  /// Sets the story audience that goes with the look picked at the first start, once the
  /// start screen is there. The pick stays noted until this is done, so one that was cut
  /// short (the app closed on the maths question) is taken up at the next start.
  void _settleFirstLook(String presetId) {
    if (_settling) return;
    _settling = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        if (mounted) {
          await setAudienceForFirstLook(context, ref, PresetId(presetId));
        }
      } finally {
        _settling = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final asks = ref.watch(
        lookMemoryProvider.select((memory) => memory?.firstStartDue ?? false));
    if (asks) return const LookFirstStart();
    final open = ref
        .watch(lookMemoryProvider.select((memory) => memory?.firstStartLook));
    if (open != null) _settleFirstLook(open);
    return const _StartScreen();
  }
}

class _StartScreen extends ConsumerStatefulWidget {
  const _StartScreen();

  @override
  ConsumerState<_StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends ConsumerState<_StartScreen> {
  /// A show is starting or running: further taps wait for it (no second theater on a double
  /// tap).
  var _playing = false;

  Future<void> _play() async {
    if (_playing) return;
    _playing = true;
    try {
      await _playSampleShow(context, ref);
    } finally {
      _playing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final style = FilledButton.styleFrom(
      minimumSize: const Size(280, 72),
      padding: const EdgeInsets.symmetric(horizontal: 28),
      textStyle: textTheme.titleLarge,
    );
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 80,
        backgroundColor: Colors.transparent,
        actions: [
          ScreenHint(id: 'home', text: l10n.hintHome),
          const SizedBox(width: 8),
          // Settings are for grown-ups: behind the parent gate.
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton.filledTonal(
              key: const ValueKey('settings'),
              onPressed: () => _openSettings(context),
              tooltip: l10n.settings,
              iconSize: 36,
              constraints: const BoxConstraints(minWidth: 64, minHeight: 64),
              icon: const Icon(Icons.settings),
            ),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.appTitle, style: textTheme.displaySmall),
              const SizedBox(height: 8),
              Text(l10n.homeTagline, style: textTheme.titleMedium),
              const SizedBox(height: 40),
              FilledButton.icon(
                key: const ValueKey('homePlayStory'),
                onPressed: () => _playStory(context, ref),
                icon: const Icon(Icons.play_circle, size: 36),
                label: Text(l10n.homePlayStory),
                style: style,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const ValueKey('homeCreateStory'),
                onPressed: () => openCreateStory(context),
                icon: const Icon(Icons.auto_stories, size: 36),
                label: Text(l10n.createStory),
                style: style,
              ),
              const SizedBox(height: 16),
              FilledButton.tonalIcon(
                key: const ValueKey('scanDrawing'),
                onPressed: () => _open(context,
                    const ScanScreen(onMakeStageSet: makeStageSetDrafts)),
                icon: const Icon(Icons.document_scanner, size: 36),
                label: Text(l10n.scanDrawing),
                style: style,
              ),
              const SizedBox(height: 16),
              FilledButton.tonalIcon(
                key: const ValueKey('library'),
                onPressed: () => _open(context, const LibraryHomeScreen()),
                icon: const Icon(Icons.collections, size: 36),
                label: Text(l10n.library),
                style: style,
              ),
              const SizedBox(height: 16),
              FilledButton.tonalIcon(
                key: const ValueKey('playSampleShow'),
                onPressed: _play,
                icon: const Icon(Icons.theaters, size: 36),
                label: Text(l10n.playSampleShow),
                style: style,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Play a story" (plan one-tap-story, Decision 13): the library on its Stories tab, whatever
/// tab was chosen last.
void _playStory(BuildContext context, WidgetRef ref) {
  ref.read(libraryTabProvider.notifier).choose(LibraryTab.stories);
  _open(context, const LibraryHomeScreen());
}

void _open(BuildContext context, Widget screen) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
}

/// Opens the settings hub once a grown-up passed the parent gate.
Future<void> _openSettings(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  if (await confirmByParent(context, action: l10n.parentGateSettings) &&
      context.mounted) {
    _open(context, const SettingsScreen());
  }
}

/// "Play sample show" (plan sample-stories, Decision 7): the first sample story in the app's
/// language from the family's library ([homeSampleStory]); before the sample pack is installed,
/// or once the family deleted that story, the built-in sample show, validated in the app's
/// language. Completes when the show is closed.
Future<void> _playSampleShow(BuildContext context, WidgetRef ref) async {
  final languageCode = Localizations.localeOf(context).languageCode;
  final sample = await homeSampleStory(ref, languageCode,
      bundle: DefaultAssetBundle.of(context));
  if (!context.mounted) return;
  if (sample != null) {
    await ref.read(storyStageProvider).playStory(context, sample);
    return;
  }
  switch (validateScript(sampleShow(languageCode))) {
    case ValidScript script:
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => TheaterScreen(
          script: script,
          language: sampleShowVoiceLanguage(languageCode),
          images: const DemoImages(),
        ),
      ));
    case InvalidScript(:final issues):
      // The sample is fixed and covered by tests; this only guards against a broken edit.
      throw StateError('The sample show is invalid: $issues');
  }
}
