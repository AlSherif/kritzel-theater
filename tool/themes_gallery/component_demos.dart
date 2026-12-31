// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import 'made_up.dart';

// One demo per component of the look (plan theme-components, T6): what the gallery's
// component pages show and what the components' goldens are put together from. German sample
// texts with umlauts, as a family sees them; made-up pictures only.

/// One component's demo: its page in the gallery.
class ComponentDemo {
  const ComponentDemo(this.id, this.title, this.builder);

  final String id, title;
  final WidgetBuilder builder;
}

void _nothing() {}

const demoTabs = [
  TabSpec(label: 'Geschichten', icon: KIcons.stories, count: 3),
  TabSpec(label: 'Bilder', icon: KIcons.pictures),
  TabSpec(label: 'Figuren', icon: KIcons.figures),
  TabSpec(label: 'Kulissen', icon: KIcons.stageSets),
  TabSpec(label: 'Töne', icon: KIcons.sounds),
];

/// A written heading with the back mark and an action.
class HeadingDemo extends StatelessWidget {
  const HeadingDemo({super.key});

  @override
  Widget build(BuildContext context) => const Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ScreenHeading('Meine Geschichten',
              leading: DrawnIcon(KIcons.back, size: 34),
              actions: [DrawnIcon(KIcons.settings, size: 34)]),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: WrittenText('Größe: Überschrift, Äpfel',
                size: WrittenSize.title),
          ),
        ],
      );
}

/// The primary and the secondary action, with and without an icon, and one that can't be
/// taken.
class ButtonDemo extends StatelessWidget {
  const ButtonDemo({super.key, this.long = false});

  final bool long;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          KritzelButton(
              key: const ValueKey('demoPrimary'),
              label: long
                  ? 'Geschichte aus der Bibliothek zusammenbauen'
                  : 'Geschichte erstellen',
              icon: KIcons.storyCreate,
              onPressed: _nothing),
          const SizedBox(height: 10),
          const Wrap(
            spacing: 12,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              KritzelButton(
                  label: 'Nochmal',
                  icon: KIcons.undo,
                  rank: ActionRank.secondary,
                  onPressed: _nothing),
              KritzelButton(
                  label: 'Löschen',
                  rank: ActionRank.secondary,
                  onPressed: null),
            ],
          ),
        ],
      );
}

/// Tiles with an icon and with a picture.
class TileDemo extends StatelessWidget {
  const TileDemo({super.key});

  @override
  Widget build(BuildContext context) {
    final k = componentScaleOf(context);
    return Wrap(spacing: 10, runSpacing: 10, children: [
      SizedBox(
          width: 112 * k,
          height: 112 * k,
          child: const DrawnTile(
              label: 'Bild scannen', icon: KIcons.scan, onTap: _nothing)),
      SizedBox(
          width: 112 * k,
          height: 112 * k,
          child: const DrawnTile(
              label: 'Scheinwerfer', icon: KIcons.spotlight, onTap: _nothing)),
      SizedBox(
          width: 112 * k,
          height: 112 * k,
          child: DrawnTile(
              label: 'Wiese mit Sonne',
              picture: ClipRect(child: const MadeUpScene(dark: false)),
              onTap: _nothing)),
    ]);
  }
}

/// The library's tabs, a row or a side rail.
class TabsDemo extends StatefulWidget {
  const TabsDemo({super.key, this.axis = Axis.horizontal});

  final Axis axis;

  @override
  State<TabsDemo> createState() => _TabsDemoState();
}

class _TabsDemoState extends State<TabsDemo> {
  int _index = 0;

  @override
  Widget build(BuildContext context) => DrawnTabs(
      tabs: demoTabs,
      index: _index,
      axis: widget.axis,
      onChanged: (i) => setState(() => _index = i));
}

/// A dialog's surface as it lies on the screen (not shown as a route).
class DialogDemo extends StatelessWidget {
  const DialogDemo({super.key});

  @override
  Widget build(BuildContext context) => const PaperDialog(
        title: 'Geschichte verlassen?',
        body: Text('Was du geändert hast, geht sonst verloren.'),
        actions: [
          ActionSpec(
              label: 'Verlassen',
              rank: ActionRank.secondary,
              onPressed: _nothing),
          ActionSpec(
              label: 'Bleiben',
              icon: KIcons.done,
              rank: ActionRank.secondary,
              onPressed: _nothing),
        ],
      );
}

/// The surface kinds side by side, and the ways to open a sheet and a dialog.
class SurfacesDemo extends StatelessWidget {
  const SurfacesDemo({super.key, this.openers = true});

  final bool openers;

  @override
  Widget build(BuildContext context) {
    final shapes = KritzelThemeScope.of(context).shapes;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
            child: shapes.surface(
                SurfaceKind.card, const Text('Eine Karte mit etwas Text.'))),
        const SizedBox(width: 10),
        Expanded(
            child: shapes.surface(SurfaceKind.note,
                const Text('Ein Zettel: Lege das Bild flach hin.'))),
      ]),
      if (openers) ...[
        const SizedBox(height: 10),
        KritzelButton(
            key: const ValueKey('openSheet'),
            label: 'Blatt öffnen',
            rank: ActionRank.secondary,
            onPressed: () => showPaperSheet<void>(context,
                builder: (context) => const SheetContentDemo())),
        KritzelButton(
            key: const ValueKey('openDialog'),
            label: 'Frage öffnen',
            rank: ActionRank.secondary,
            onPressed: () => showPaperDialog<void>(context,
                builder: (context) => const DialogDemo())),
      ],
    ]);
  }
}

/// What a sheet holds in the demos.
class SheetContentDemo extends StatelessWidget {
  const SheetContentDemo({super.key});

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const WrittenText('Wie soll es weitergehen?',
              size: WrittenSize.title),
          const SizedBox(height: 8),
          const Text('Ein Blatt liegt über dem Bildschirm.'),
          const SizedBox(height: 12),
          Center(
              child: KritzelButton(
                  label: 'Weiter',
                  icon: KIcons.forward,
                  onPressed: () => Navigator.of(context).maybePop())),
        ],
      );
}

const demoFilterGroups = [
  FilterGroupSpec(id: 'kind', label: 'Art', choices: [
    ChoiceSpec(id: 'animal', label: 'Tier', count: 12, selected: true),
    ChoiceSpec(id: 'person', label: 'Mensch', count: 4),
    ChoiceSpec(id: 'thing', label: 'Ding', count: 7),
  ]),
  FilterGroupSpec(id: 'role', label: 'Rolle', choices: [
    ChoiceSpec(id: 'actor', label: 'Spielt mit', count: 9),
    ChoiceSpec(id: 'fixed', label: 'Steht fest', count: 5),
  ]),
];

const demoGroupings = [
  ChoiceSpec(id: 'picture', label: 'Bild', selected: true),
  ChoiceSpec(id: 'kind', label: 'Art'),
];

/// The filter bar with the marks of the filters in use under it.
class FilterBarDemo extends StatefulWidget {
  const FilterBarDemo({super.key, this.door = true});

  final bool door;

  @override
  State<FilterBarDemo> createState() => _FilterBarDemoState();
}

class _FilterBarDemoState extends State<FilterBarDemo> {
  String _text = '';
  Set<String> _targets = {'name', 'tags'};
  List<String> _marks = ['Tier', 'Spielt mit'];
  SortChoice _sort = (key: 'new', descending: true);

  static const _keys = [
    ChoiceSpec(id: 'new', label: 'Neueste'),
    ChoiceSpec(id: 'name', label: 'Name'),
    ChoiceSpec(id: 'used', label: 'Oft benutzt'),
  ];

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilterBar(
            text: _text,
            onText: (t) => setState(() => _text = t),
            targets: [
              ChoiceSpec(
                  id: 'name',
                  label: 'Name',
                  selected: _targets.contains('name')),
              ChoiceSpec(
                  id: 'tags',
                  label: 'Schlagwörter',
                  selected: _targets.contains('tags')),
              ChoiceSpec(
                  id: 'text',
                  label: 'Text der Geschichte',
                  selected: _targets.contains('text')),
            ],
            onTargets: (t) => setState(() => _targets = t),
            filtersInUse: _marks.length,
            onFilters: () => showFilterSheet(context,
                groups: demoFilterGroups,
                groupings: demoGroupings,
                onChanged: (_, __) {},
                onGrouping: (_) {},
                onClear: () => setState(() => _marks = [])),
            sortLabel: _keys.firstWhere((k) => k.id == _sort.key).label,
            onSort: () async {
              final choice = await showSortDialog(context,
                  keys: _keys, chosen: _sort.key, descending: _sort.descending);
              if (choice != null && mounted) setState(() => _sort = choice);
            },
            door: widget.door
                ? const DrawnIcon(KIcons.add,
                    size: 40, semanticLabel: 'Neue Figur')
                : null,
          ),
          FilterMarks(
            marks: [
              for (final mark in _marks)
                FilterMark(
                    label: mark,
                    onRemove: () =>
                        setState(() => _marks = [..._marks]..remove(mark))),
            ],
            onClear: () => setState(() => _marks = []),
          ),
        ],
      );
}

/// The filter sheet's content as it lies in its sheet.
class FilterSheetDemo extends StatelessWidget {
  const FilterSheetDemo({super.key});

  @override
  Widget build(BuildContext context) =>
      KritzelThemeScope.of(context).shapes.surface(
          SurfaceKind.sheet,
          FilterSheet(
              groups: demoFilterGroups,
              groupings: demoGroupings,
              onChanged: (_, __) {},
              onGrouping: (_) {},
              onClear: _nothing,
              onDone: _nothing));
}

/// The pick bar and count badges.
class PickBarDemo extends StatelessWidget {
  const PickBarDemo({super.key});

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PickBar(
            count: 3,
            onAll: _nothing,
            onNone: _nothing,
            onDone: _nothing,
            actions: [
              ActionSpec(
                  label: 'Löschen', icon: KIcons.delete, onPressed: _nothing),
            ],
          ),
          const SizedBox(height: 8),
          Row(mainAxisSize: MainAxisSize.min, children: const [
            CountBadge(1),
            SizedBox(width: 8),
            CountBadge(12),
            SizedBox(width: 8),
            CountBadge(140),
          ]),
        ],
      );
}

/// What lies over a picture (plan design-scan): the marks in both overlay colours on a light
/// and a dark ground, a note under a heading, and the sticker piece of the later "Cover the
/// name" step.
class OverlayDemo extends StatelessWidget {
  const OverlayDemo({super.key});

  @override
  Widget build(BuildContext context) {
    Widget ground(Color colour) => Container(
          color: colour,
          padding: const EdgeInsets.all(12),
          child: Row(mainAxisSize: MainAxisSize.min, children: const [
            OverlayMark.path(OverlayMark.ring, size: 44),
            SizedBox(width: 12),
            OverlayMark.icon(KIcons.up, second: true),
            SizedBox(width: 12),
            OverlayMark.icon(KIcons.figureCut),
            SizedBox(width: 12),
            OverlayMark.icon(KIcons.ai, second: true),
          ]),
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ground(const Color(0xFFFFFFFF)),
        ground(const Color(0xFF7A7F8C)),
        ground(const Color(0xFF16161C)),
        const SizedBox(height: 12),
        const PaperNote('Zieh die Punkte auf die Ecken des Papiers.'),
        const SizedBox(height: 12),
        const SizedBox(
          width: 160,
          height: 56,
          child: StickerPiece(),
        ),
      ],
    );
  }
}

/// Waiting (plan design-stories-editor): the mark that is drawn again slowly, and a button
/// and an icon action while their work runs.
class WaitingDemo extends StatelessWidget {
  const WaitingDemo({super.key});

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 16,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const WaitingMark(),
          const WaitingMark(icon: KIcons.brush, size: 56),
          KritzelButton(label: 'Speichern', busy: true, onPressed: () {}),
          IconAction(
              icon: KIcons.save,
              label: 'Speichern',
              busy: true,
              onPressed: () {}),
        ],
      );
}

/// Every state of a step.
class StepsDemo extends StatelessWidget {
  const StepsDemo({super.key, this.states = StepStatus.values});

  final List<StepStatus> states;

  static const _labels = {
    StepStatus.waiting: ('Figuren ausschneiden', null),
    StepStatus.running: ('Bild ansehen', 'die KI schaut'),
    StepStatus.done: ('Papier gefunden', null),
    StepStatus.alreadyThere: ('Kulisse', null),
    StepStatus.partly: ('Figuren benennen', '3 von 5'),
    StepStatus.failed: ('Geschichte schreiben', 'keine Verbindung'),
    StepStatus.open: ('Stimme aufnehmen', null),
  };

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final state in states)
            StepRow(
              label: _labels[state]!.$1,
              detail: _labels[state]!.$2,
              state: state,
              onOpen: state == StepStatus.done ? _nothing : null,
              action: state == StepStatus.failed
                  ? const ActionSpec(
                      label: 'Nochmal',
                      icon: KIcons.refresh,
                      rank: ActionRank.secondary,
                      onPressed: _nothing)
                  : null,
            ),
        ],
      );
}

/// A figure's page with its three zones.
class ItemPageDemo extends StatelessWidget {
  const ItemPageDemo({super.key});

  @override
  Widget build(BuildContext context) => ItemPage(
        picture: const Center(
            child: AspectRatio(
                aspectRatio: 4 / 3, child: MadeUpScene(dark: false))),
        about: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Mimi, die Katze',
                style: Theme.of(context).textTheme.titleLarge),
            const Text('Tier · spielt mit · spricht'),
          ],
        ),
        belongsTo: [
          RelationRow(
            label: 'Entstanden aus',
            onAll: _nothing,
            items: [
              for (final dark in [false, true, false])
                ClipRect(child: MadeUpScene(dark: dark)),
            ],
          ),
        ],
        primary: const ActionSpec(
            label: 'Geschichte damit',
            icon: KIcons.storyCreate,
            onPressed: _nothing),
        actions: const [
          ActionSpec(
              label: 'Umbenennen',
              icon: KIcons.rename,
              rank: ActionRank.secondary,
              onPressed: _nothing),
        ],
        more: const [
          ActionSpec(
              label: 'Keine Figur',
              icon: KIcons.figureNotAFigure,
              onPressed: _nothing),
          ActionSpec(
              label: 'Löschen', icon: KIcons.delete, onPressed: _nothing),
        ],
      );
}

/// A sample form of Material's own controls in the preset's theme (the Material bridge).
class FormDemo extends StatefulWidget {
  const FormDemo({super.key});

  @override
  State<FormDemo> createState() => _FormDemoState();
}

class _FormDemoState extends State<FormDemo> {
  bool _on = true;
  double _value = 0.6;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TextField(
              decoration: InputDecoration(
                  labelText: 'Name der Figur', hintText: 'Mimi')),
          SwitchListTile(
              title: const Text('Töne'),
              subtitle: const Text('Leise, beim Tippen und Zeichnen'),
              value: _on,
              onChanged: (v) => setState(() => _on = v)),
          Slider(value: _value, onChanged: (v) => setState(() => _value = v)),
          Wrap(spacing: 8, children: [
            FilterChip(
                label: const Text('Tier'), selected: true, onSelected: (_) {}),
            FilterChip(
                label: const Text('Mensch'),
                selected: false,
                onSelected: (_) {}),
            FilledButton(onPressed: () {}, child: const Text('Speichern')),
            OutlinedButton(onPressed: () {}, child: const Text('Abbrechen')),
          ]),
        ],
      );
}

/// The icons: tier 1 first; [ids] picks others.
class IconsDemo extends StatelessWidget {
  const IconsDemo(
      {super.key, this.ids = KIcons.tier1, this.size = 40, this.logo = true});

  final List<IconId> ids;
  final double size;
  final bool logo;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 6,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (logo) DrawnLogo(size: size * 2),
          for (final id in ids)
            Tooltip(message: id.id, child: DrawnIcon(id, size: size)),
        ],
      );
}

/// A caption plate and a speech bubble at [fill] over a made-up picture.
class CaptionDemo extends StatelessWidget {
  const CaptionDemo({
    super.key,
    required this.tone,
    required this.fill,
    required this.darkPicture,
    this.fontSize = 17,
    this.tailTip = const Offset(30, 74),
  });

  final CaptionTone tone;

  /// Null: "Soft" for the tone's plate.
  final double? fill;
  final bool darkPicture;
  final double fontSize;
  final Offset tailTip;

  @override
  Widget build(BuildContext context) {
    final look = KritzelThemeScope.of(context);
    final opacity = fill ?? CaptionFill.soft(CaptionColours.of(look, tone));
    final style = captionTextStyleOf(context,
        tone: tone, fontSize: fontSize, outlined: opacity == 0);
    return ClipRect(
      child: MadeUpScene(
        dark: darkPicture,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SpeechBubbleFrame(
                tone: tone,
                fill: opacity,
                tailTip: tailTip,
                seed: 4,
                child: Text('Piep, schau mal!', style: style),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: CaptionPlate(
                  tone: tone,
                  fill: opacity,
                  seed: 3,
                  child: Text('Mimi: Die Wolke da oben!',
                      textAlign: TextAlign.center, style: style),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cut-outs with the theme's edge. [image] is a made-up figure.
class CutOutDemo extends StatelessWidget {
  const CutOutDemo({super.key, required this.image});

  final ImageProvider image;

  @override
  Widget build(BuildContext context) {
    final k = componentScaleOf(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        CutOutFrame(image: image, cacheKey: 'made-up-figure', height: 120 * k),
        SizedBox(width: 20 * k),
        CutOutFrame(image: image, cacheKey: 'made-up-figure', height: 72 * k),
      ],
    );
  }
}

/// The theme's screen change (plan motion-and-sound): a small navigator of its own inside the
/// look, so the change is the chosen preset's; the gallery is silent.
class ScreenChangeDemo extends StatelessWidget {
  const ScreenChangeDemo({super.key});

  static Widget _page(BuildContext context, {required bool second}) =>
      PaperGround(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              WrittenText(second ? 'Bibliothek' : 'Start'),
              const SizedBox(height: 12),
              KritzelButton(
                  key: ValueKey(second ? 'demoChangeBack' : 'demoChangeOpen'),
                  label: second ? 'Zurück' : 'Öffnen',
                  icon: second ? KIcons.back : KIcons.library,
                  onPressed: () => second
                      ? Navigator.of(context).pop()
                      : Navigator.of(context).push(themedRoute<void>(
                          (context) => _page(context, second: true)))),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 420,
        child: ClipRect(
          child: Navigator(
            onGenerateRoute: (_) =>
                themedRoute<void>((context) => _page(context, second: false)),
          ),
        ),
      );
}

/// The gallery's component pages, in the design system's order.
List<ComponentDemo> componentDemos(ImageProvider? figure) => [
      ComponentDemo(
          'heading', 'ScreenHeading, WrittenText', (_) => const HeadingDemo()),
      ComponentDemo(
          'icons', 'DrawnIcon (tier 1), DrawnLogo', (_) => const IconsDemo()),
      ComponentDemo('icons-common', 'DrawnIcon (every id)',
          (_) => const IconsDemo(ids: KIcons.all, size: 34, logo: false)),
      ComponentDemo('button', 'KritzelButton', (_) => const ButtonDemo()),
      ComponentDemo('button-long', 'KritzelButton (a long label)',
          (_) => const ButtonDemo(long: true)),
      ComponentDemo('tile', 'DrawnTile', (_) => const TileDemo()),
      ComponentDemo('tabs', 'DrawnTabs', (_) => const TabsDemo()),
      ComponentDemo(
          'tabs-rail',
          'DrawnTabs (side rail)',
          (_) => const SizedBox(
              height: 380, child: TabsDemo(axis: Axis.vertical))),
      ComponentDemo('surfaces', 'PaperSheet, PaperDialog, card, note',
          (_) => const SurfacesDemo()),
      ComponentDemo('dialog', 'PaperDialog', (_) => const DialogDemo()),
      if (figure != null)
        ComponentDemo(
            'cut-out', 'CutOutFrame', (_) => CutOutDemo(image: figure)),
      ComponentDemo('filter-bar', 'FilterBar, FilterMark, SortButton',
          (_) => const FilterBarDemo()),
      ComponentDemo(
          'filter-sheet', 'FilterSheet', (_) => const FilterSheetDemo()),
      ComponentDemo(
          'pick-bar', 'PickBar, CountBadge', (_) => const PickBarDemo()),
      ComponentDemo('item-page', 'ItemPage, RelationRow',
          (_) => const SizedBox(height: 520, child: ItemPageDemo())),
      ComponentDemo('overlay', 'OverlayMark, PaperNote, StickerPiece',
          (_) => const OverlayDemo()),
      ComponentDemo(
          'waiting', 'WaitingMark, busy actions', (_) => const WaitingDemo()),
      ComponentDemo('steps', 'StepRow', (_) => const StepsDemo()),
      ComponentDemo('screen-change', 'Screen change (themedRoute)',
          (_) => const ScreenChangeDemo()),
      ComponentDemo('form', 'Material controls in the preset\'s theme',
          (_) => const FormDemo()),
    ];
