// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'actor_free.dart';
import 'drawing.dart';
import 'drawing_library.dart';
import 'figure.dart';
import 'figure_orientation.dart';
import 'ids.dart';
import 'scenery_layout.dart';
import 'stage_layout.dart';
import 'tags.dart';

/// A backdrop the family made and kept (ADR-0013): a recipe ([base] plus [items], kept for
/// editing) and a flattened image ([flat]) that the stage plays.
final class SavedBackdrop {
  /// Normalizes [name] like a figure name ([normalizeName]) and [tags] ([normalizeTags]).
  /// Throws an [ArgumentError] for more
  /// than [LayoutLimits.maxItems] items or two items with one id.
  SavedBackdrop({
    required this.id,
    String? name,
    required this.base,
    required List<LayoutItem> items,
    this.flat,
    required this.createdAt,
    required this.updatedAt,
    Iterable<String> tags = const [],
  })  : name = normalizeName(name),
        items = List.unmodifiable(items),
        tags = normalizeTags(tags) {
    if (items.length > LayoutLimits.maxItems) {
      throw ArgumentError(
          'A backdrop has at most ${LayoutLimits.maxItems} items, got ${items.length}');
    }
    if ({for (final item in items) item.id}.length != items.length) {
      throw ArgumentError('Two items of a backdrop share an id');
    }
  }

  final BackdropId id;
  final String? name;
  final BackdropBase base;

  /// Placed figures (any figure, ADR-0011), painted in list order (back to front).
  final List<LayoutItem> items;

  /// The flattened image (a [BackdropImage] drawing); null until it is rendered.
  final DrawingId? flat;

  final DateTime createdAt;

  /// When the recipe last changed; a flat image belongs to the recipe of this time.
  final DateTime updatedAt;

  /// The family's tags for organising, sorted case-insensitively (see `tags.dart`); not part
  /// of the recipe (changing them keeps [updatedAt] and [flat]).
  final List<String> tags;

  /// This backdrop with the given fields changed (the recipe stays). A [name] of `''` clears
  /// the name; null keeps it.
  SavedBackdrop withChanges({String? name, Iterable<String>? tags}) =>
      SavedBackdrop(
        id: id,
        name: name ?? this.name,
        base: base,
        items: items,
        flat: flat,
        createdAt: createdAt,
        updatedAt: updatedAt,
        tags: tags ?? this.tags,
      );
}

/// What a saved backdrop is painted on.
sealed class BackdropBase {
  const BackdropBase();
}

/// A paper canvas with a fill (a composed backdrop).
final class PaperBase extends BackdropBase {
  const PaperBase(this.fill);

  final LayoutFill fill;

  @override
  bool operator ==(Object other) => other is PaperBase && other.fill == fill;

  @override
  int get hashCode => fill.hashCode;
}

/// A scanned [drawing] with some of its figures painted out: [choices] holds the family's
/// choice per figure; a figure without an entry takes [defaultChoice].
final class DrawingBase extends BackdropBase {
  DrawingBase(this.drawing,
      [Map<FigureId, BaseFigureChoice> choices = const {}])
      : choices = Map.unmodifiable(choices);

  final DrawingId drawing;
  final Map<FigureId, BaseFigureChoice> choices;

  /// The choice for [figure] (a figure of [drawing]).
  BaseFigureChoice choiceFor(Figure figure) =>
      choices[figure.id] ?? defaultChoice(figure);

  /// The figures of [figures] (those of [drawing]) that are painted out.
  List<Figure> removed(Iterable<Figure> figures) => [
        for (final figure in figures)
          if (figure.drawing == drawing &&
              choiceFor(figure) == BaseFigureChoice.remove)
            figure,
      ];
}

/// Whether a figure of a drawing base stays in the backdrop or is painted out. Stored as text,
/// so a later value (`live`: painted out and played as a layer, ADR-0013) can be added.
enum BaseFigureChoice { keep, remove }

/// The default for a drawing base's figure: suggested actors and props are removed, scenery is
/// kept (as in the actor-free backdrop).
BaseFigureChoice defaultChoice(Figure figure) =>
    figure.role.isActor ? BaseFigureChoice.remove : BaseFigureChoice.keep;

/// Width of a flattened backdrop image, in pixels (16:9; the theater decodes drawings at
/// ≤ 2048 px, ADR-0007).
const flatWidthPx = 2048;

/// Height of a flattened backdrop image, in pixels.
const flatHeightPx = 1152;

/// The base of a flattened image.
sealed class FlatBase {
  const FlatBase();
}

/// A fill over the whole canvas (solid or vertical gradient).
final class FillFlatBase extends FlatBase {
  const FillFlatBase(this.fill);

  final LayoutFill fill;
}

/// An image ([jpeg]), contained and centred on [paperArgb], like the theater's image backdrop.
final class ImageFlatBase extends FlatBase {
  const ImageFlatBase(this.jpeg, {this.paperArgb = paperArgbColour});

  final Uint8List jpeg;
  final int paperArgb;
}

/// The paper colour behind a contained image (the script's `Fill.paper`).
const paperArgbColour = 0xFFFFF8E7;

/// One sprite to flatten: [x] its centre and [y] its foot line (0..1 of the canvas), [scale]
/// × the base figure height ([StageFrame.figureHeightShare] of the canvas height), shown with
/// [pose] (mirrored, then rotated counter-clockwise about its centre).
typedef FlatItem = ({
  Uint8List spritePng,
  double x,
  double y,
  double scale,
  DisplayPose pose,
});

/// Paints a flattened backdrop image (implemented with OpenCV in `data/`, off the UI isolate).
abstract interface class BackdropRenderer {
  /// A [flatWidthPx] × [flatHeightPx] JPEG (quality 90): [base], then [items] back to front,
  /// alpha-blended. Takes exactly what to flatten, so a later step can leave live layers out
  /// (ADR-0013).
  Future<Uint8List> render(FlatBase base, List<FlatItem> items);
}

/// Flattened images of saved backdrops: renders a missing one and stores it (ADR-0013).
final class BackdropFlats {
  BackdropFlats(this._library, this._remover, this._renderer);

  final DrawingLibrary _library;
  final ActorRemover _remover;
  final BackdropRenderer _renderer;
  final _pending = <BackdropId, Future<Drawing?>>{};

  /// The flat image of [id], rendered now if there is none; null if the backdrop is gone or its
  /// base drawing's image is missing.
  Future<Drawing?> flatImage(BackdropId id) {
    // Concurrent requests share one run (a block body, see ActorFreeBackdrops.forDrawing).
    return _pending[id] ??= _make(id).whenComplete(() {
      _pending.remove(id);
    });
  }

  Future<Drawing?> _make(BackdropId id) async {
    // The recipe may change while rendering runs (an edit saves): then the result is dropped
    // and rendered again from the new recipe.
    for (var attempt = 0; attempt < 3; attempt++) {
      final backdrop = await _library.backdrop(id);
      if (backdrop == null) return null;
      if (backdrop.flat case final flat?) {
        final drawing = await _library.drawing(flat);
        if (drawing != null) return drawing;
      }
      final base = switch (backdrop.base) {
        PaperBase(:final fill) => FillFlatBase(fill),
        final DrawingBase base => switch (await paintedBase(base)) {
            final jpeg? => ImageFlatBase(jpeg),
            null => null,
          },
      };
      if (base == null) return null;
      final jpeg = await _renderer.render(base, await _flatItems(backdrop));
      final stored =
          await _library.storeFlatImage(id, jpeg, recipeOf: backdrop.updatedAt);
      if (stored != null) return stored;
    }
    return null;
  }

  /// The image of [base]'s drawing with the figures chosen `remove` painted out (the drawing
  /// as it is if none is removed); null if the drawing or its image is gone. Figures without a
  /// mask file stay.
  Future<Uint8List?> paintedBase(DrawingBase base) async {
    final jpeg = await _library.drawingBytes(base.drawing);
    if (jpeg == null) return null;
    final cutouts = <ActorCutout>[];
    for (final figure
        in base.removed(await _library.figures(drawing: base.drawing))) {
      final mask = await _library.maskBytes(figure.id);
      if (mask != null) cutouts.add((box: figure.box, maskPng: mask));
    }
    if (cutouts.isEmpty) return jpeg;
    return _remover.removeActors(jpeg, cutouts);
  }

  /// Every item of [backdrop] whose figure and sprite exist, back to front.
  Future<List<FlatItem>> _flatItems(SavedBackdrop backdrop) async {
    final items = <FlatItem>[];
    for (final item in backdrop.items) {
      final figure = await _library.figure(item.figure);
      if (figure == null) continue;
      final sprite = await _library.spriteBytes(figure.id);
      if (sprite == null) continue;
      items.add((
        spritePng: sprite,
        x: item.x,
        y: item.y,
        scale: item.scale,
        pose: displayPose(figure.orientation, item.facing),
      ));
    }
    return items;
  }
}
