// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import 'bench_page.dart';
import 'board.dart';
import 'component_pages.dart';
import 'sample_icons.dart';

/// The gallery's list: a page per medium, the writing page, the home-like board and the bench.
class GalleryHome extends StatelessWidget {
  const GalleryHome({
    super.key,
    required this.catalog,
    this.icons,
    required this.lessMotion,
    required this.onLessMotion,
  });

  final LookCatalog catalog;

  /// The icon forms and logos (null: the component pages are not offered).
  final IconLibrary? icons;
  final bool lessMotion;
  final ValueChanged<bool> onLessMotion;

  @override
  Widget build(BuildContext context) {
    final looks = galleryLooks(catalog);
    final host = PictureCacheScope.of(context);
    void open(Widget page) => Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
    return Scaffold(
      appBar: AppBar(title: const Text('Look gallery')),
      body: ListView(
        children: [
          if (icons != null) ...[
            ListTile(
              key: const ValueKey('components'),
              title: const Text('Components'),
              subtitle: const Text(
                  'A page per component, with preset, text scale and pace'),
              onTap: () =>
                  open(ComponentsHome(catalog: catalog, icons: icons!)),
            ),
            const Divider(),
          ],
          for (final look in looks)
            ListTile(
              key: ValueKey('medium-${look.id}'),
              title: Text(look.title),
              subtitle: Text('Medium page · ${look.medium.id}'),
              onTap: () => open(MediumPage(look: look)),
            ),
          const Divider(),
          for (final look in looks)
            ListTile(
              key: ValueKey('board-${look.id}'),
              title: Text('Home-like board · ${look.title}'),
              onTap: () => open(BoardPage(look: look)),
            ),
          const Divider(),
          ListTile(
            key: const ValueKey('writing'),
            title: const Text('Writing'),
            subtitle: const Text('Headings in every pen font, with the pace'),
            onTap: () => open(WritingPage(looks: looks)),
          ),
          ListTile(
            key: const ValueKey('bench'),
            title: const Text('Frame-time bench'),
            subtitle: const Text(
                'The home-like board in every preset, first and later visits'),
            onTap: () => open(BenchPage(catalog: catalog)),
          ),
          SwitchListTile(
            key: const ValueKey('less-motion'),
            title: const Text('Less motion'),
            subtitle: Text(host.slowDevice
                ? 'This device was found too slow: everything is finished'
                : 'Everything is simply there'),
            value: lessMotion,
            onChanged: onLessMotion,
          ),
          ListTile(
            title: const Text('Picture cache'),
            subtitle: Text(
                '${host.cache.length} pictures, ${(host.cache.bytes / 1048576).toStringAsFixed(1)} of '
                '${(host.cache.budgetBytes / 1048576).toStringAsFixed(0)} MB'
                '${catalog.problems.isEmpty ? '' : ' · ${catalog.problems.length} definition problems'}'),
          ),
        ],
      ),
    );
  }
}

/// The pace switch of a page: finished, a first visit, a later visit; "again" draws once more.
class _PaceBar extends StatelessWidget {
  const _PaceBar(
      {required this.drawIn, required this.onChanged, required this.onAgain});

  final DrawIn drawIn;
  final ValueChanged<DrawIn> onChanged;
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(children: [
          Expanded(
            child: SegmentedButton<DrawIn>(
              segments: const [
                ButtonSegment(value: DrawIn.finished, label: Text('Finished')),
                ButtonSegment(value: DrawIn.first, label: Text('First visit')),
                ButtonSegment(value: DrawIn.later, label: Text('Later')),
              ],
              selected: {drawIn},
              onSelectionChanged: (s) => onChanged(s.single),
            ),
          ),
          IconButton(
              key: const ValueKey('again'),
              tooltip: 'Draw again',
              onPressed: onAgain,
              icon: const Icon(Icons.replay)),
        ]),
      );
}

/// One medium: a line, a fill, the sample icons and the logo, paper pieces and a written word.
class MediumPage extends StatefulWidget {
  const MediumPage({super.key, required this.look});

  final GalleryLook look;

  @override
  State<MediumPage> createState() => _MediumPageState();
}

class _MediumPageState extends State<MediumPage> {
  DrawIn _drawIn = DrawIn.finished;
  int _round = 0;

  @override
  Widget build(BuildContext context) {
    final look = widget.look;
    final p = look.preset;
    Widget box(double w, double h, Drawable d, DrawStyle style) => SizedBox(
        width: w,
        height: h,
        child: DrawnBox(drawable: d, style: style, drawIn: _drawIn));
    return Scaffold(
      appBar: AppBar(title: Text(look.title)),
      body: Column(children: [
        _PaceBar(
            drawIn: _drawIn,
            onChanged: (v) => setState(() {
                  _drawIn = v;
                  _round++;
                }),
            onAgain: () => setState(() => _round++)),
        Expanded(
          child: Ground(
            look: look,
            child: ListView(
              key: ValueKey(_round),
              padding: const EdgeInsets.all(16),
              children: [
                Wrap(spacing: 14, runSpacing: 14, children: [
                  box(
                      150,
                      56,
                      const DrawablePath([
                        PathPart('M4 30 C20 4 34 44 50 22 S84 10 96 26',
                            line: 0, weight: 1.5),
                      ], boxWidth: 100, boxHeight: 48, stretch: true),
                      look.style(1, icon: true)),
                  for (final (i, shape) in const [
                    'f1 @r 5 6 38 36 9',
                    'f3 @c 24 24 19',
                    'f2s0 M24 4 L29 18 L44 19 L32 28 L36 43 L24 34 L12 43 L16 28 L4 19 L19 18 Z',
                  ].indexed)
                    box(72, 72, readIconPath(shape).drawable,
                        look.style(2 + i, icon: true)),
                ]),
                const SizedBox(height: 16),
                Wrap(spacing: 12, runSpacing: 12, children: [
                  for (final (i, name) in sampleIconNames.indexed)
                    box(64, 64, look.icon(name),
                        look.style(10 + i, icon: true)),
                ]),
                const SizedBox(height: 16),
                Row(children: [
                  box(132, 132, look.icon('logo'), look.style(20, icon: true)),
                  const SizedBox(width: 12),
                  box(72, 72, look.icon('logo'), look.style(21, icon: true)),
                ]),
                const SizedBox(height: 16),
                DrawnBox(
                    drawable: DrawableText(
                        p.id == PresetId.teens
                            ? 'GRÜẞE, ÄPFEL, ÖL'
                            : 'Grüße, Äpfel, Öl: „ẞ“',
                        penFont: p.penFont,
                        size: 40),
                    style: look.style(30),
                    drawIn: _drawIn),
                const SizedBox(height: 16),
                for (final (i, paper) in const [
                  DrawablePaper(),
                  DrawablePaper(
                      tornSides: {PaperSide.top, PaperSide.bottom},
                      colour: 0xFFF7E7C4),
                  DrawablePaper(cut: PaperCut.scissors, colour: 0xFFDDEBF5),
                  DrawablePaper(cut: PaperCut.tab, colour: 0xFFF3D9DE),
                ].indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child:
                        box(i == 3 ? 180 : 280, 64, paper, look.style(40 + i)),
                  ),
              ],
            ),
          ),
        ),
      ]),
    );
  }
}

/// The writing page: headings of several lengths in every look's pen font, with the pace switch
/// and the pen.
class WritingPage extends StatefulWidget {
  const WritingPage({super.key, required this.looks});

  final List<GalleryLook> looks;

  @override
  State<WritingPage> createState() => _WritingPageState();
}

class _WritingPageState extends State<WritingPage> {
  DrawIn _drawIn = DrawIn.first;
  int _round = 0;
  int _look = 0;

  static const _texts = [
    'Geschichte erstellen',
    'Die allerschönsten Geschichten von Äpfeln, Öl und Übermut',
    'Grüße! „Heiß“, sagt die Kuh. STRAẞE',
    'Los',
  ];

  @override
  Widget build(BuildContext context) {
    final look = widget.looks[_look];
    return Scaffold(
      appBar: AppBar(title: const Text('Writing'), actions: [
        DropdownButton<int>(
          value: _look,
          onChanged: (v) => setState(() {
            _look = v ?? 0;
            _round++;
          }),
          items: [
            for (final (i, l) in widget.looks.indexed)
              DropdownMenuItem(value: i, child: Text(l.id)),
          ],
        ),
      ]),
      body: Column(children: [
        _PaceBar(
            drawIn: _drawIn,
            onChanged: (v) => setState(() {
                  _drawIn = v;
                  _round++;
                }),
            onAgain: () => setState(() => _round++)),
        Expanded(
          child: Ground(
            look: look,
            child: ListView(
              key: ValueKey(_round),
              padding: const EdgeInsets.all(16),
              children: [
                for (final (i, text) in _texts.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: Semantics(
                      header: true,
                      label: text,
                      child: DrawnBox(
                          drawable: DrawableText(
                              look.preset.id == PresetId.teens
                                  ? text.toUpperCase()
                                  : text,
                              penFont: look.preset.penFont,
                              size: i == 3 ? 64 : 38),
                          style: look.style(50 + i),
                          drawIn: _drawIn,
                          showPenTip: i == 0),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ]),
    );
  }
}

/// The home-like board of one look, drawn in on a first visit; a tap draws it again at the
/// later pace.
class BoardPage extends StatefulWidget {
  const BoardPage({super.key, required this.look});

  final GalleryLook look;

  @override
  State<BoardPage> createState() => _BoardPageState();
}

class _BoardPageState extends State<BoardPage> {
  int _visit = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _visit++),
          child: HomeBoard(
              key: ValueKey(_visit),
              look: widget.look,
              drawIn: _visit == 0 ? DrawIn.first : DrawIn.later),
        ),
      );
}
