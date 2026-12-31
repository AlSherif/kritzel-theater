// SPDX-License-Identifier: AGPL-3.0-or-later

// The developer screen's "Image check" (plan image-check, T5): it checks the library's sprites
// and plates with the app's checkers and says what it found; its two buttons open the export's
// warning and the upload's block with the first picture as a stand-in. Phone and tablet,
// portrait and landscape.

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/developer/image_check_row.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:material_ui/material_ui.dart';

import '../support/look_app.dart';
import '../support/parent_gate.dart';
import '../support/finding.dart';

final _png = Uint8List.fromList(const [
  0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0x00, 0x00, 0x00, 0x0d, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1f, 0x15, 0xc4, 0x89, 0x00, 0x00, 0x00,
  0x0d, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9c, 0x63, 0xf8, 0xcf, 0xc0, 0xf0,
  0x1f, 0x00, 0x05, 0x00, 0x01, 0xff, 0x89, 0x99, 0x3d, 0x1d, 0x00, 0x00,
  0x00, 0x00, 0x49, 0x45, 0x4e, 0x44, 0xae, 0x42, 0x60, 0x82,
]);

/// A library with [count] figures (sprites with a first byte of their index), plates included
/// only when asked for.
class _Catalog implements FigureCatalog {
  _Catalog(this.count);

  final int count;
  bool? askedForPlates;

  @override
  Future<List<Figure>> figures(
      {DrawingId? drawing, bool withPlates = false}) async {
    askedForPlates = withPlates;
    return [
      for (var i = 0; i < count; i++)
        Figure(
          id: FigureId('f$i'),
          drawing: DrawingId('d'),
          defaultRole: DefaultRole.values.first,
          box: PixelBox(x: 0, y: 0, width: 10, height: 10),
          createdAt: DateTime.utc(2026),
        ),
    ];
  }

  @override
  Future<Uint8List?> spriteBytes(FigureId id) async => _png;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Flags the second picture, can't check the third.
final class _Checker implements PictureChecker {
  @override
  Future<bool> available() async => true;

  @override
  Future<List<PictureFinding>> check(List<Uint8List> pictures,
          {bool Function()? cancelled,
          void Function(int done)? onProgress}) async =>
      [
        for (var i = 0; i < pictures.length; i++)
          switch (i) {
            1 => PictureFinding.flagged,
            2 => PictureFinding.notChecked,
            _ => PictureFinding.clear,
          },
      ];
}

Future<(AppLocalizations, _Catalog)> _start(WidgetTester tester,
    {int count = 5, Size size = const Size(390, 844)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final catalog = _Catalog(count);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      ...lookOverrides(),
      figureCatalogProvider.overrideWithValue(catalog),
      pictureCheckersProvider.overrideWithValue([_Checker()]),
    ],
    child: withLook(MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(
          body: SingleChildScrollView(
              padding: EdgeInsets.all(16), child: ImageCheckRow())),
    )),
  ));
  await tester.pumpAndSettle();
  return (lookupAppLocalizations(const Locale('en')), catalog);
}

Future<void> _tap(WidgetTester tester, String key) async {
  final button = find.byKey(ValueKey(key));
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

String _resultText(WidgetTester tester) => tester
    .widget<Text>(find.byKey(const ValueKey('developerImageCheckResult')))
    .data!;

void main() {
  for (final (size, label) in const [
    (Size(390, 844), 'phone portrait'),
    (Size(844, 390), 'phone landscape'),
    (Size(820, 1180), 'tablet portrait'),
    (Size(1366, 1024), 'tablet landscape'),
  ]) {
    testWidgets('checks the library\'s sprites and plates ($label)',
        (tester) async {
      final (l10n, catalog) = await _start(tester, size: size);
      expect(
          tester
              .getSize(find.byKey(const ValueKey('developerImageCheckRun')))
              .height,
          greaterThanOrEqualTo(48));
      await _tap(tester, 'developerImageCheckRun');
      expect(catalog.askedForPlates, isTrue);
      expect(_resultText(tester),
          startsWith('5 pictures, 1 flagged, 1 not checked, in '));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('an empty library says so', (tester) async {
    final (l10n, _) = await _start(tester, count: 0);
    await _tap(tester, 'developerImageCheckRun');
    expect(_resultText(tester), l10n.developerImageCheckEmpty);
  });

  testWidgets('the export warning with the first picture as a stand-in',
      (tester) async {
    final (l10n, _) = await _start(tester);
    await _tap(tester, 'developerImageCheckExport');
    expect(saying(l10n.imageCheckWarningText), findsOneWidget);
    await _tap(tester, 'imageCheckGrownUpLooks');
    await passParentGate(tester);
    expect(find.byKey(const ValueKey('imageCheckPicture-f0')), findsOneWidget);
    expect(find.byKey(const ValueKey('imageCheckShareAnyway')), findsOneWidget);
    await _tap(tester, 'imageCheckPageDontShare');
    expect(find.byKey(const ValueKey('imageCheckPage')), findsNothing);
  });

  testWidgets('the upload block with the first picture as a stand-in',
      (tester) async {
    final (l10n, _) = await _start(tester);
    await _tap(tester, 'developerImageCheckUpload');
    await _tap(tester, 'imageCheckGrownUpLooks');
    await passParentGate(tester);
    expect(saying(l10n.imageCheckUploadBlocked), findsOneWidget);
    expect(find.byKey(const ValueKey('imageCheckShareAnyway')), findsNothing);
    await _tap(tester, 'imageCheckClose');
  });
}
