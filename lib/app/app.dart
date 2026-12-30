// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:math' as math;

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
        ActionRank,
        DrawnLogo,
        IconAction,
        KIcons,
        KritzelButton,
        KritzelThemeScope,
        LookFirstStart,
        PaperGround,
        PresetId,
        ReadingLabel,
        VisitLog,
        WrittenSize,
        WrittenText,
        componentScaleOf,
        kritzelRouteObserver,
        lookMemoryProvider,
        themedRoute;
import '../features/resources/resources.dart' show ResourceKind, ResourceRef;
import 'app_language.dart';
import 'item_links.dart';
import 'made_together_wiring.dart';
import 'demo/demo_images.dart';
import 'demo/sample_show.dart';
import 'home_figures.dart';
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
/// which is behind the parent gate; in the same bar "Carry on" while there is unfinished work
/// (plan made-together). The app's language follows [appLanguageProvider]. The look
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
    return const StartScreen();
  }
}

class StartScreen extends ConsumerStatefulWidget {
  const StartScreen({super.key});

  @override
  ConsumerState<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends ConsumerState<StartScreen> {
  final _figuresKey = GlobalKey();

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
    // Home counts its visits like a screen with a heading: the logo and the name draw in
    // slowly the first time and faster afterwards (design system section 6).
    final route = ModalRoute.of(context);
    if (route != null) {
      VisitLog.maybeOf(context)?.declare(route, 'home', pictures: true);
    }
    return Scaffold(
      body: PaperGround(
        child: SafeArea(
          child: Builder(
            builder: (context) => LayoutBuilder(
              builder: (context, box) => _layout(context, box.biggest),
            ),
          ),
        ),
      ),
    );
  }

  /// Home in the room [size]: the small actions in a row on top; below it the title (logo,
  /// the written name, the tagline) above the actions, or, where the screen is wider than
  /// high, the title on the left and the actions on the right (usability U13: "Library" is on
  /// the first screen of a phone held sideways). A tablet has a larger logo and larger
  /// figures, and its actions keep a strip's width instead of stretching.
  Widget _layout(BuildContext context, Size size) {
    final l10n = AppLocalizations.of(context);
    final k = componentScaleOf(context);
    final sideways = size.width > size.height;
    // The small actions' row is as high with "Carry on" as without it: the main actions
    // below never move when it comes or goes.
    final small = Padding(
      padding: EdgeInsets.fromLTRB(12 * k, 6, 8 * k, 0),
      child: SizedBox(
        height: 64 * math.min(k, 1.25),
        child: Row(children: [
          const Expanded(child: _CarryOn()),
          ScreenHint(id: 'home', text: l10n.hintHome),
          SizedBox(width: 4 * k),
          // Settings are for grown-ups: behind the parent gate.
          IconAction(
            key: const ValueKey('settings'),
            icon: KIcons.settings,
            label: l10n.settings,
            onPressed: () => _openSettings(context),
            size: 38,
            target: 56,
          ),
        ]),
      ),
    );
    final title = _HomeTitle(
        logo: (sideways ? 96 : 116) * k,
        // sideways the title stands beside the actions: logo above the name
        stacked: sideways);
    // One state both ways round: turning the phone moves the figures, it doesn't read
    // them again.
    final figures =
        HomeFigures(key: _figuresKey, height: (sideways ? 72 : 88) * k);
    final actions = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: 360 * k),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KritzelButton(
            key: const ValueKey('homePlayStory'),
            label: l10n.homePlayStory,
            icon: KIcons.storyPlay,
            onPressed: () => _playStory(context, ref),
          ),
          SizedBox(height: 12 * k),
          KritzelButton(
            key: const ValueKey('homeCreateStory'),
            label: l10n.createStory,
            icon: KIcons.storyCreate,
            onPressed: () => openCreateStory(context),
          ),
          SizedBox(height: 12 * k),
          KritzelButton(
            key: const ValueKey('library'),
            label: l10n.library,
            icon: KIcons.library,
            onPressed: () => _open(context, const LibraryHomeScreen()),
          ),
          SizedBox(height: 14 * k),
          // the two smaller ways in
          KritzelButton(
            key: const ValueKey('scanDrawing'),
            label: l10n.scanDrawing,
            icon: KIcons.scan,
            rank: ActionRank.secondary,
            onPressed: () => _open(
                context, const ScanScreen(onMakeStageSet: makeStageSetDrafts)),
          ),
          SizedBox(height: 8 * k),
          KritzelButton(
            key: const ValueKey('playSampleShow'),
            label: l10n.playSampleShow,
            icon: KIcons.stage,
            rank: ActionRank.secondary,
            onPressed: _play,
          ),
        ],
      ),
    );
    final Widget body;
    // The actions are fitted from 1.4 times a phone's sizes on, where the smaller ones
    // stay large enough, and only without enlarged text.
    final fits = sideways &&
        k >= 1.4 &&
        MediaQuery.textScalerOf(context).scale(1) <= 1.3;
    if (sideways) {
      body = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20 * k, 4, 8 * k, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [title, SizedBox(height: 10 * k), figures],
              ),
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, side) => SingleChildScrollView(
                key: const ValueKey('homeActions'),
                padding: EdgeInsets.fromLTRB(8 * k, 4, 20 * k, 12),
                child: Center(
                  // A tablet held sideways shows all five actions on the first screen:
                  // they are drawn smaller until they fit. A phone keeps its sizes and
                  // scrolls, and so does a screen with enlarged text.
                  child: fits
                      ? SizedBox(
                          height: math.max(side.maxHeight - 16, 0),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.topCenter,
                            child: actions,
                          ),
                        )
                      : actions,
                ),
              ),
            ),
          ),
        ],
      );
    } else {
      body = Center(
        child: SingleChildScrollView(
          key: const ValueKey('homeActions'),
          padding: EdgeInsets.symmetric(horizontal: 24 * k, vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              title,
              SizedBox(height: 22 * k),
              actions,
              SizedBox(height: 18 * k),
              figures,
            ],
          ),
        ),
      );
    }
    return Column(children: [small, Expanded(child: body)]);
  }
}

/// Home's title: the preset's logo and the app's name written on two lines, with the tagline
/// below. One heading for the screen reader.
class _HomeTitle extends StatelessWidget {
  const _HomeTitle({required this.logo, required this.stacked});

  /// The logo's size in points.
  final double logo;

  /// The logo above the name (beside the actions); else beside it.
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final name = l10n.appTitle;
    // "Kritzel-" / "Theater": the name breaks after its hyphen.
    final cut = name.indexOf('-') + 1;
    final lines = cut > 0 && cut < name.length
        ? [name.substring(0, cut), name.substring(cut)]
        : [name];
    final written = Semantics(
      header: true,
      label: name,
      excludeSemantics: true,
      child: Column(
        key: const ValueKey('homeName'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment:
            stacked ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        children: [
          for (final line in lines)
            WrittenText(line, size: WrittenSize.heading, maxLines: 1),
        ],
      ),
    );
    final mark = DrawnLogo(size: logo);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (stacked) ...[
          mark,
          written,
        ] else
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              mark,
              const SizedBox(width: 8),
              Flexible(child: written)
            ],
          ),
        const SizedBox(height: 6),
        ReadingLabel(l10n.homeTagline,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium),
      ],
    );
  }
}

/// "Carry on" (plan made-together; usability round 5, P10): shown while there is something to
/// carry on with, as `stories`' [MadeTogether.carryOn] decides (the newest draft story, else
/// the newest of the last pictures with an open step); a draft opens its review, a picture
/// its "Made together" page. Home only shows it: the rule is the chain's.
class _CarryOn extends ConsumerStatefulWidget {
  const _CarryOn();

  @override
  ConsumerState<_CarryOn> createState() => _CarryOnState();
}

class _CarryOnState extends ConsumerState<_CarryOn> {
  late final MadeTogether _chain = ref.read(madeTogetherProvider);
  StreamSubscription<void>? _changes;
  ResourceRef? _target;

  /// A read goes on; [_again]: something changed meanwhile, so it reads once more.
  var _reading = false;
  var _again = false;

  @override
  void initState() {
    super.initState();
    _changes = _chain.changes.listen((_) => _read());
    _read();
  }

  @override
  void dispose() {
    _changes?.cancel();
    super.dispose();
  }

  Future<void> _read() async {
    if (_reading) {
      _again = true;
      return;
    }
    _reading = true;
    try {
      do {
        _again = false;
        ResourceRef? target;
        try {
          target = await _chain.carryOn();
        } on Object {
          // The libraries can't be read: nothing is offered.
        }
        if (!mounted) return;
        if (target != _target) setState(() => _target = target);
      } while (_again);
    } finally {
      _reading = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final target = _target;
    if (target == null) return const SizedBox.shrink();
    // A small action with its label (plan design-home-library): the drawn mark and the
    // word, as wide as the word needs and never wider than the bar leaves it (the button
    // fits its label itself and keeps its height).
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: KritzelButton(
        key: const ValueKey('homeCarryOn'),
        label: AppLocalizations.of(context).carryOn,
        icon: KIcons.carryOn,
        rank: ActionRank.secondary,
        onPressed: () => target.kind == ResourceKind.story
            ? openItem(context, target)
            : openMadeTogetherPage(context, target),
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
  Navigator.of(context).push(themedRoute<void>((_) => screen));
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
      await Navigator.of(context).push(themedRoute<void>(
        (_) => TheaterScreen(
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
