// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import 'sample_icons.dart';

/// One look of the gallery: a preset in its medium (the grown-ups' in either graphite).
class GalleryLook {
  const GalleryLook(this.id, this.title, this.preset, this.medium);

  final String id, title;
  final LookPreset preset;
  final MediumDefinition medium;

  bool get shaded => medium.id == preset.shadedMedium;

  /// The style of an icon of this look (the icon form's own palette), or of written text.
  DrawStyle style(int seed, {bool icon = false}) => DrawStyle.of(preset, medium,
      seed: seed,
      palette: icon ? sampleIconPalettes[preset.id.id] : null,
      looseLine: preset.id == PresetId.kids ? sampleLooseLine : null);

  DrawablePath icon(String name) =>
      readIconPath((sampleIcons[preset.id.id] ?? sampleIcons['kids']!)[name]!,
              logo: name == 'logo')
          .drawable;
}

/// The looks of [catalog]: one per bundled preset, the grown-ups' twice (line only, shaded).
List<GalleryLook> galleryLooks(LookCatalog catalog) => [
      for (final preset in catalog.presets)
        if (sampleIcons.containsKey(preset.id.id))
          for (final mediumId in [
            preset.medium,
            if (preset.shadedMedium case final shaded?) shaded,
          ])
            if (catalog.medium(mediumId) case final medium?)
              GalleryLook(
                  preset.shadedMedium == null
                      ? preset.id.id
                      : '${preset.id.id}-${mediumId == preset.medium ? 'line' : 'shaded'}',
                  '${preset.nameFor('de')} · ${medium.nameFor('en')}',
                  preset,
                  medium),
    ];

extension on MediumDefinition {
  String nameFor(String language) => names[language] ?? names.values.first;
}

/// The look's ground: its colour with the paper's tooth, painted directly.
class Ground extends StatelessWidget {
  const Ground({super.key, required this.look, required this.child});

  final GalleryLook look;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
      painter: _GroundPainter(Color(look.preset.ground), look.preset.dark,
          PictureCacheScope.of(context).resources?.tooth),
      child: child);
}

class _GroundPainter extends CustomPainter {
  _GroundPainter(this.colour, this.dark, this.tooth);

  final Color colour;
  final bool dark;
  final PaperTooth? tooth;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = colour);
    tooth?.paintGround(canvas, Offset.zero & size, dark: dark);
  }

  @override
  bool shouldRepaint(_GroundPainter old) =>
      old.colour != colour || old.dark != dark || old.tooth != tooth;
}

/// A home-like board (the look check's home screen, rebuilt on [DrawnBox]): the logo beside the
/// app's name in two written lines, three paper strips with an icon and a written label, and
/// two icons at the foot. Everything draws in as [drawIn]; the bench measures it.
class HomeBoard extends StatelessWidget {
  const HomeBoard({super.key, required this.look, required this.drawIn});

  final GalleryLook look;
  final DrawIn drawIn;

  static const _rows = [
    ('Geschichte erstellen', 'create'),
    ('Geschichte abspielen', 'play'),
    ('Bibliothek', 'library'),
  ];

  @override
  Widget build(BuildContext context) {
    final p = look.preset;
    final caps = p.id == PresetId.teens;
    String word(String text) => caps ? text.toUpperCase() : text;
    return Ground(
      look: look,
      child: SafeArea(
        child: LayoutBuilder(builder: (context, box) {
          final u =
              (math.min(box.maxWidth, box.maxHeight) / 390).clamp(0.85, 1.7);
          final wide = box.maxWidth > box.maxHeight;
          Widget text(String t, double size, int seed, {int shift = 0}) =>
              DrawnBox(
                drawable: DrawableText(word(t),
                    penFont: p.penFont,
                    size: size,
                    minFitScale: 0.45,
                    colourBy: p.id == PresetId.kids || p.id == PresetId.little
                        ? ColourBy.letter
                        : ColourBy.all),
                style: DrawStyle.of(p, look.medium, seed: seed, palette: [
                  ...p.palette.skip(shift % p.palette.length),
                  ...p.palette.take(shift % p.palette.length),
                ]),
                drawIn: drawIn,
              );
          Widget icon(String name, double size, int seed) => SizedBox(
                width: size,
                height: size,
                child: DrawnBox(
                    drawable: look.icon(name),
                    style: look.style(seed, icon: true),
                    drawIn: drawIn,
                    showPenTip: name == 'logo' && drawIn == DrawIn.first),
              );
          final head = Row(children: [
            icon('logo', 108 * u, 1),
            SizedBox(width: 6 * u),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  text('Kritzel-', (caps ? 36 : 44) * u, 2),
                  text('Theater', (caps ? 36 : 44) * u, 3, shift: 2),
                ],
              ),
            ),
          ]);
          final rows = Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (i, row) in _rows.indexed)
                Padding(
                  padding: EdgeInsets.only(bottom: 14 * u),
                  child: SizedBox(
                    height: 84 * u,
                    child: Stack(fit: StackFit.expand, children: [
                      if (!p.dark)
                        DrawnBox(
                            drawable: DrawablePaper(
                                cut:
                                    i == 1 ? PaperCut.scissors : PaperCut.torn),
                            style: look.style(10 + i),
                            drawIn: DrawIn.finished),
                      Padding(
                        padding: EdgeInsets.symmetric(
                            horizontal: 18 * u, vertical: 12 * u),
                        child: Row(children: [
                          icon(row.$2, 56 * u, 20 + i),
                          SizedBox(width: 8 * u),
                          Expanded(
                              child: text(row.$1, 27 * u, 30 + i, shift: i)),
                        ]),
                      ),
                    ]),
                  ),
                ),
            ],
          );
          final foot = Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [icon('scan', 52 * u, 40), icon('settings', 52 * u, 41)],
          );
          final pad = EdgeInsets.fromLTRB(20 * u, 18 * u, 20 * u, 14 * u);
          if (wide) {
            return Padding(
              padding: pad,
              child: Row(children: [
                Expanded(
                  flex: 10,
                  child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [head, foot]),
                ),
                SizedBox(width: 16 * u),
                Expanded(
                    flex: 11,
                    child: Center(child: SingleChildScrollView(child: rows))),
              ]),
            );
          }
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: Padding(
                padding: pad,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(mainAxisSize: MainAxisSize.min, children: [
                      head,
                      SizedBox(height: 16 * u),
                      rows,
                    ]),
                    foot,
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
