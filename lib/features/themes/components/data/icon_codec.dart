// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import '../domain/icon_library.dart';

// The readers of the icon files (`assets/themes/icons/<name>.json`) and `logos.json` (plan
// theme-components, T3). They accept and keep what they don't know and skip only what is
// broken, naming it (ADR-0026).

const iconsFormat = 'kritzel-theater.themes.icons';
const logosFormat = 'kritzel-theater.themes.logos';

/// The newest version of both formats this reader was written for.
const iconsVersion = 1;

final _hex = RegExp(r'^#(?:[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$');

int? _colour(Object? v) {
  if (v is! String || !_hex.hasMatch(v)) return null;
  final digits = v.substring(1);
  return int.parse(digits.length == 6 ? 'FF$digits' : digits, radix: 16);
}

Map<String, Object?>? _file(
    String name, String text, String format, List<String> problems) {
  final Object? json;
  try {
    json = jsonDecode(text);
  } on FormatException catch (e) {
    problems.add('$name: not JSON (${e.message})');
    return null;
  }
  if (json is! Map<String, Object?>) {
    problems.add('$name: not an object');
    return null;
  }
  if (json['format'] != format) {
    problems.add('$name: not a "$format" file');
    return null;
  }
  final version = json['version'];
  if (version is! int || version < 1) {
    problems.add('$name: no version');
    return null;
  }
  if (version > iconsVersion) {
    problems.add('$name: version $version is newer than $iconsVersion; '
        'read as far as it is understood');
  }
  return json;
}

const _formKeys = {
  'format', 'version', 'description', 'form', 'palette', 'looseLine',
  'icons', //
};

/// Reads one icon file. A broken file gives no form; a drawing that is no text is skipped.
({IconForm? form, List<String> problems}) decodeIconForm(
    String name, String text) {
  final problems = <String>[];
  final json = _file(name, text, iconsFormat, problems);
  if (json == null) return (form: null, problems: problems);
  final form = json['form'];
  if (form is! String || form.isEmpty) {
    problems.add('$name: no "form"');
    return (form: null, problems: problems);
  }
  final palette = <int>[];
  if (json['palette'] case final List<Object?> list) {
    for (final v in list) {
      final c = _colour(v);
      if (c == null) {
        problems.add('$name: "$v" is not a colour; left out');
      } else {
        palette.add(c);
      }
    }
  } else if (json['palette'] != null) {
    problems.add('$name: "palette" is not a list');
  }
  final icons = <String, String>{};
  if (json['icons'] case final Map<String, Object?> map) {
    map.forEach((id, path) {
      if (path is String && path.trim().isNotEmpty && id.isNotEmpty) {
        icons[id] = path;
      } else {
        problems.add('$name ($id): the drawing is no text; skipped');
      }
    });
  } else {
    problems.add('$name: no "icons"');
  }
  final loose = json['looseLine'];
  if (loose != null && _colour(loose) == null) {
    problems.add('$name: "looseLine" is not a colour');
  }
  return (
    form: IconForm(
      form: form,
      palette: palette,
      looseLine: _colour(loose),
      icons: icons,
      extras: {
        for (final e in json.entries)
          if (!_formKeys.contains(e.key)) e.key: e.value,
      },
    ),
    problems: problems,
  );
}

/// Reads `logos.json`. A logo without a form or a drawing is skipped.
({Map<String, LogoDefinition> logos, List<String> problems}) decodeLogos(
    String name, String text) {
  final problems = <String>[];
  final json = _file(name, text, logosFormat, problems);
  final logos = <String, LogoDefinition>{};
  if (json == null) return (logos: logos, problems: problems);
  if (json['logos'] case final Map<String, Object?> map) {
    map.forEach((id, v) {
      if (v case {'form': final String form, 'path': final String path}
          when form.isNotEmpty && path.trim().isNotEmpty) {
        logos[id] = LogoDefinition(form: form, path: path);
      } else {
        problems.add('$name ($id): needs "form" and "path"; skipped');
      }
    });
  } else {
    problems.add('$name: no "logos"');
  }
  return (logos: logos, problems: problems);
}

/// The library of the icon files' texts ([forms] by file name) and the logos' text.
IconLibrary iconLibraryOf(Map<String, String> forms, {String? logos}) {
  final problems = <String>[];
  final read = <IconForm>[];
  forms.forEach((name, text) {
    final decoded = decodeIconForm(name, text);
    problems.addAll(decoded.problems);
    if (decoded.form != null) read.add(decoded.form!);
  });
  var logoMap = const <String, LogoDefinition>{};
  if (logos != null) {
    final decoded = decodeLogos('logos.json', logos);
    problems.addAll(decoded.problems);
    logoMap = decoded.logos;
  }
  return IconLibrary(forms: read, logos: logoMap, problems: problems);
}
