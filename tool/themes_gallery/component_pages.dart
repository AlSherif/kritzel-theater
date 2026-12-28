// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import 'component_demos.dart';
import 'made_up.dart';

/// The switches every component page has: the preset (the grown-ups' in either graphite), the
/// text scale and how things draw in. "Less motion" is the gallery's own switch on its list.
class LookSwitches {
  const LookSwitches({
    this.preset = 'kids',
    this.shaded = true,
    this.textScale = 1,
    this.drawIn = DrawIn.finished,
  });

  final String preset;
  final bool shaded;
  final double textScale;
  final DrawIn drawIn;

  LookSwitches copyWith(
          {String? preset, bool? shaded, double? textScale, DrawIn? drawIn}) =>
      LookSwitches(
          preset: preset ?? this.preset,
          shaded: shaded ?? this.shaded,
          textScale: textScale ?? this.textScale,
          drawIn: drawIn ?? this.drawIn);
}

/// The list of component pages and the caption page.
class ComponentsHome extends StatefulWidget {
  const ComponentsHome({super.key, required this.catalog, required this.icons});

  final LookCatalog catalog;
  final IconLibrary icons;

  @override
  State<ComponentsHome> createState() => _ComponentsHomeState();
}

class _ComponentsHomeState extends State<ComponentsHome> {
  LookSwitches _switches = const LookSwitches();
  RawImageProvider? _figure;

  @override
  void initState() {
    super.initState();
    madeUpFigureImage(width: 360, height: 480).then((image) {
      if (mounted) {
        setState(() => _figure = RawImageProvider(image));
      } else {
        image.dispose();
      }
    });
  }

  @override
  void dispose() {
    _figure?.image.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final demos = componentDemos(_figure);
    void open(Widget Function(LookSwitches) page) =>
        Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => _SwitchedPage(
                catalog: widget.catalog,
                icons: widget.icons,
                initial: _switches,
                onChanged: (s) => _switches = s,
                builder: page)));
    final undrawn = [
      for (final id in KIcons.all)
        if (!widget.icons.draws(id)) id.id,
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Components')),
      body: ListView(
        children: [
          for (final demo in demos)
            ListTile(
              key: ValueKey('component-${demo.id}'),
              title: Text(demo.title),
              onTap: () => open((_) => Builder(builder: demo.builder)),
            ),
          ListTile(
            key: const ValueKey('component-captions'),
            title: const Text('CaptionPlate, SpeechBubbleFrame'),
            subtitle: const Text('Tone, fill and a made-up picture behind'),
            onTap: () => open((_) => const _CaptionsBoard()),
          ),
          const Divider(),
          ListTile(
            key: const ValueKey('undrawn-icons'),
            title: Text('${KIcons.all.length} icon ids, '
                '${undrawn.length} without any drawing'),
            subtitle: Text(undrawn.isEmpty
                ? 'Every id has at least the common form. An id nothing '
                    'draws shows a plain Material glyph.'
                : 'Shown as plain Material glyphs: ${undrawn.join(', ')}'),
          ),
          if (widget.icons.problems.isNotEmpty)
            ListTile(
                title:
                    Text('${widget.icons.problems.length} icon file problems'),
                subtitle: Text(widget.icons.problems.join('\n'))),
        ],
      ),
    );
  }
}

/// One page under the look's switches, on the look's ground.
class _SwitchedPage extends StatefulWidget {
  const _SwitchedPage({
    required this.catalog,
    required this.icons,
    required this.initial,
    required this.onChanged,
    required this.builder,
  });

  final LookCatalog catalog;
  final IconLibrary icons;
  final LookSwitches initial;
  final ValueChanged<LookSwitches> onChanged;
  final Widget Function(LookSwitches) builder;

  @override
  State<_SwitchedPage> createState() => _SwitchedPageState();
}

class _SwitchedPageState extends State<_SwitchedPage> {
  late LookSwitches _s = widget.initial;
  int _again = 0;

  void _set(LookSwitches s) {
    setState(() => _s = s);
    widget.onChanged(s);
  }

  @override
  Widget build(BuildContext context) {
    final preset = widget.catalog.presetOrDefault(PresetId(_s.preset));
    final look = KritzelLook.of(widget.catalog, preset,
        icons: widget.icons,
        variant: _s.shaded ? GraphiteVariant.shaded : GraphiteVariant.line,
        drawIn: _s.drawIn);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Component'),
        actions: [
          IconButton(
              key: const ValueKey('again'),
              tooltip: 'Draw again',
              onPressed: () {
                PictureCacheScope.of(context).cache.clear();
                setState(() => _again++);
              },
              icon: const Icon(Icons.replay)),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final p in widget.catalog.presets)
                    ChoiceChip(
                        key: ValueKey('preset-${p.id.id}'),
                        label: Text(p.nameFor('en')),
                        selected: _s.preset == p.id.id,
                        onSelected: (_) => _set(_s.copyWith(preset: p.id.id))),
                  if (preset.shadedMedium != null)
                    FilterChip(
                        label: const Text('Shaded'),
                        selected: _s.shaded,
                        onSelected: (v) => _set(_s.copyWith(shaded: v))),
                  for (final scale in const [1.0, 1.3, 2.0])
                    ChoiceChip(
                        key: ValueKey('text-$scale'),
                        label: Text('Text $scale'),
                        selected: _s.textScale == scale,
                        onSelected: (_) => _set(_s.copyWith(textScale: scale))),
                  for (final (name, pace) in const [
                    ('Finished', DrawIn.finished),
                    ('First visit', DrawIn.first),
                    ('Later', DrawIn.later),
                  ])
                    ChoiceChip(
                        key: ValueKey('pace-${pace.name}'),
                        label: Text(name),
                        selected: _s.drawIn == pace,
                        onSelected: (_) => _set(_s.copyWith(drawIn: pace))),
                ]),
          ),
          Expanded(
            child: LookScope(
              look: look,
              themed: true,
              child: Localizations.override(
                context: context,
                delegates: AppLocalizations.localizationsDelegates,
                child: MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(_s.textScale)),
                  child: PaperGround(
                    child: Material(
                      type: MaterialType.transparency,
                      child: SingleChildScrollView(
                        key: ValueKey(
                            '${_s.preset}-${_s.shaded}-${_s.drawIn}-$_again'),
                        padding: const EdgeInsets.all(12),
                        child: SizedBox(
                            width: double.infinity, child: widget.builder(_s)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The caption components with their switches: the tone, the fill and the picture behind.
class _CaptionsBoard extends StatefulWidget {
  const _CaptionsBoard();

  @override
  State<_CaptionsBoard> createState() => _CaptionsBoardState();
}

class _CaptionsBoardState extends State<_CaptionsBoard> {
  CaptionTone _tone = CaptionTone.day;
  double? _fill; // null: soft
  bool _dark = false;
  Offset _tip = const Offset(40, 96);

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(spacing: 8, children: [
            ChoiceChip(
                label: const Text('Night tone'),
                selected: _tone == CaptionTone.night,
                onSelected: (v) => setState(
                    () => _tone = v ? CaptionTone.night : CaptionTone.day)),
            ChoiceChip(
                label: const Text('Dark picture'),
                selected: _dark,
                onSelected: (v) => setState(() => _dark = v)),
            for (final (label, fill) in [
              ('Soft', null),
              ('Solid', CaptionFill.solid),
              ('Text only', CaptionFill.none),
            ])
              ChoiceChip(
                  label: Text(label),
                  selected: _fill == fill,
                  onSelected: (_) => setState(() => _fill = fill)),
          ]),
          const SizedBox(height: 8),
          GestureDetector(
            // drag to move the tail's tip: only the tail is painted again
            onPanUpdate: (d) => setState(() => _tip += d.delta),
            child: SizedBox(
              height: 260,
              child: CaptionDemo(
                  tone: _tone,
                  fill: _fill,
                  darkPicture: _dark,
                  fontSize: 20,
                  tailTip: _tip),
            ),
          ),
          const Text('Drag on the picture to move the bubble\'s tail.'),
        ],
      );
}
