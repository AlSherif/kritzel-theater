// SPDX-License-Identifier: AGPL-3.0-or-later

import 'icon_id.dart';

/// One icon form (design system section 9): drawings by icon id in the icon path format, with
/// the form's own colours. The form `common` has no colours of its own: its drawings take the
/// colours of the preset's form.
final class IconForm {
  const IconForm({
    required this.form,
    this.palette = const [],
    this.looseLine,
    required this.icons,
    this.extras = const {},
  });

  /// The form's name, as a preset's `iconForm` names it (`blobs`, `pencil`, `streetArt`,
  /// `sketch`, `common`).
  final String form;

  /// The colours a drawing's parts pick from, ARGB; index 0 is the line colour.
  final List<int> palette;

  /// The colour of loose lines, where the medium takes outlines from the fill (the kids' blue).
  final int? looseLine;

  /// The drawings by icon id.
  final Map<String, String> icons;

  /// Keys this version doesn't know, kept as they were read (ADR-0026).
  final Map<String, Object?> extras;
}

/// One logo: a drawing and the icon form whose colours it is painted with.
final class LogoDefinition {
  const LogoDefinition({required this.form, required this.path});

  final String form, path;
}

/// A drawing found for an id: its path data and the colours to paint it with (empty: the
/// preset's own).
final class IconDrawing {
  const IconDrawing(this.path,
      {required this.palette, this.looseLine, required this.common});

  final String path;
  final List<int> palette;
  final int? looseLine;

  /// The drawing is the common form's, not the preset's own.
  final bool common;
}

/// The icon forms and logos read from `assets/themes/icons/` and `assets/themes/logos.json`.
final class IconLibrary {
  IconLibrary({
    required Iterable<IconForm> forms,
    this.logos = const {},
    this.problems = const [],
  }) : _forms = {for (final f in forms) f.form: f};

  /// A library without any drawing: every icon shows its plain glyph.
  static final empty = IconLibrary(forms: const []);

  /// The name of the form every preset falls back to.
  static const commonForm = 'common';

  final Map<String, IconForm> _forms;
  final Map<String, LogoDefinition> logos;

  /// What the reader skipped (for tests and the developer gallery; nothing is logged).
  final List<String> problems;

  Iterable<IconForm> get forms => _forms.values;
  IconForm? form(String name) => _forms[name];

  /// The drawing of [id] for a preset whose icon form is [form]: the form's own, else the
  /// common one in the form's colours, else null (the caller shows a plain glyph).
  IconDrawing? find(IconId id, String form) {
    final own = _forms[form];
    if (own?.icons[id.id] case final path?) {
      return IconDrawing(path,
          palette: own!.palette, looseLine: own.looseLine, common: false);
    }
    if (_forms[commonForm]?.icons[id.id] case final path?) {
      return IconDrawing(path,
          palette: own?.palette ?? const [],
          looseLine: own?.looseLine,
          common: true);
    }
    return null;
  }

  /// The logo [id] with its form's colours, or null.
  IconDrawing? logo(String id) {
    final logo = logos[id];
    if (logo == null) return null;
    final form = _forms[logo.form];
    return IconDrawing(logo.path,
        palette: form?.palette ?? const [],
        looseLine: form?.looseLine,
        common: false);
  }

  /// Whether any form draws [id].
  bool draws(IconId id) => _forms.values.any((f) => f.icons.containsKey(id.id));

  /// Every id some form draws.
  Set<String> get drawnIds => {for (final f in _forms.values) ...f.icons.keys};
}
