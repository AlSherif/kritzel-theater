// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/core/widgets/parent_gate.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../support/look_app.dart';
import '../../../../support/parent_gate.dart';

// The flow before sharing (plan image-check, T5): the wait, the warning for a child, the parent
// gate, the grown-ups' page, "Share anyway" for an export, the block for an upload; with a fake
// checker, at phone and tablet sizes, portrait and landscape, in English and German.

/// A 1 × 1 PNG, so the grown-ups' page has a real picture to show.
final _png = Uint8List.fromList(const [
  0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0x00, 0x00, 0x00, 0x0d, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1f, 0x15, 0xc4, 0x89, 0x00, 0x00, 0x00,
  0x0d, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9c, 0x63, 0xf8, 0xcf, 0xc0, 0xf0,
  0x1f, 0x00, 0x05, 0x00, 0x01, 0xff, 0x89, 0x99, 0x3d, 0x1d, 0x00, 0x00,
  0x00, 0x00, 0x49, 0x45, 0x4e, 0x44, 0xae, 0x42, 0x60, 0x82,
]);

final _pictures = [
  PictureToCheck('figures/fox.png', _png),
  PictureToCheck('figures/owl.png', _png),
  PictureToCheck('plates/meadow.png', _png),
];

/// Findings by picture index; [gate] holds the answer until it completes.
final class _Checker implements PictureChecker {
  _Checker(this.findings, {this.isAvailable = true, this.gate});

  final Map<int, PictureFinding> findings;
  final bool isAvailable;
  final Completer<void>? gate;
  var cancelled = false;

  @override
  Future<bool> available() async => isAvailable;

  @override
  Future<List<PictureFinding>> check(List<Uint8List> pictures,
      {bool Function()? cancelled, void Function(int done)? onProgress}) async {
    await gate?.future;
    if (cancelled?.call() ?? false) {
      this.cancelled = true;
      throw StateError('cancelled');
    }
    return [
      for (var i = 0; i < pictures.length; i++)
        findings[i] ?? PictureFinding.clear,
    ];
  }
}

const _sizes = [
  (Size(390, 844), 'phone portrait'),
  (Size(844, 390), 'phone landscape'),
  (Size(820, 1180), 'tablet portrait'),
  (Size(1366, 1024), 'tablet landscape'),
];

ShareCheckResult? _result;

Future<AppLocalizations> _start(WidgetTester tester, PictureChecker checker,
    {required ShareWay way,
    Size size = const Size(390, 844),
    Locale locale = const Locale('en')}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _result = null;
  await tester.pumpWidget(ProviderScope(
    overrides: [
      ...lookOverrides(),
      pictureCheckersProvider.overrideWithValue([checker]),
    ],
    child: withLook(MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Consumer(
          builder: (context, ref, _) => Center(
            child: FilledButton(
              key: const ValueKey('share'),
              onPressed: () async => _result = await sharePicturesAfterCheck(
                  context, ref,
                  pictures: _pictures, way: way),
              child: const Text('Share'),
            ),
          ),
        ),
      ),
    )),
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('share')));
  await tester.pumpAndSettle();
  return lookupAppLocalizations(locale);
}

Future<void> _tap(WidgetTester tester, String key) async {
  final button = find.byKey(ValueKey(key));
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

/// Every action on screen with a key starting `imageCheck` is at least 48 px in both directions.
void _expectBigTargets(WidgetTester tester) {
  final buttons = find.byWidgetPredicate((w) =>
      w.key is ValueKey<String> &&
      (w.key! as ValueKey<String>).value.startsWith('imageCheck') &&
      w is! Scaffold &&
      w is! Image);
  for (final element in buttons.evaluate()) {
    final box = element.renderObject;
    if (box is! RenderBox || !box.hasSize) continue;
    final key = (element.widget.key! as ValueKey<String>).value;
    if (key.startsWith('imageCheckPicture-') ||
        key == 'imageCheckPage' ||
        key == 'imageCheckUploadBlocked' ||
        key == 'imageCheckWarning' ||
        key == 'imageCheckWait' ||
        key == 'imageCheckNotCheckedNote') {
      continue;
    }
    expect(box.size.height, greaterThanOrEqualTo(48), reason: key);
    expect(box.size.width, greaterThanOrEqualTo(48), reason: key);
  }
}

void main() {
  for (final (size, label) in _sizes) {
    for (final locale in const [Locale('en'), Locale('de')]) {
      final name = '$label, ${locale.languageCode}';

      testWidgets('nothing noticed: clear, no dialog ($name)', (tester) async {
        await _start(tester, _Checker({}),
            way: ShareWay.export, size: size, locale: locale);
        expect(find.byType(Dialog), findsNothing);
        expect(_result!.after, ShareAfterCheck.clear);
        expect(_result!.gateNote, isNull);
        expect(tester.takeException(), isNull);
      });

      testWidgets(
          'export, flagged: warning without pictures, gate, page with only '
          'the flagged ones, share anyway ($name)', (tester) async {
        final l10n = await _start(tester,
            _Checker({0: PictureFinding.flagged, 2: PictureFinding.flagged}),
            way: ShareWay.export, size: size, locale: locale);
        expect(find.byKey(const ValueKey('imageCheckWarning')), findsOneWidget);
        expect(find.text(l10n.imageCheckWarningText), findsOneWidget);
        expect(find.byType(Image), findsNothing);
        _expectBigTargets(tester);

        await _tap(tester, 'imageCheckGrownUpLooks');
        expect(find.byType(ParentGateDialog), findsOneWidget);
        expect(find.text(l10n.imageCheckGateAction), findsOneWidget);
        await passParentGate(tester);

        expect(find.byKey(const ValueKey('imageCheckPage')), findsOneWidget);
        expect(find.text(l10n.imageCheckPageText), findsOneWidget);
        expect(find.byKey(const ValueKey('imageCheckPicture-figures/fox.png')),
            findsOneWidget);
        expect(
            find.byKey(const ValueKey('imageCheckPicture-plates/meadow.png')),
            findsOneWidget);
        expect(find.byKey(const ValueKey('imageCheckPicture-figures/owl.png')),
            findsNothing);
        expect(find.byKey(const ValueKey('imageCheckUploadBlocked')),
            findsNothing);
        _expectBigTargets(tester);
        expect(tester.takeException(), isNull);

        await _tap(tester, 'imageCheckShareAnyway');
        expect(_result!.after, ShareAfterCheck.allowedByParent);
        expect(_result!.mayShare, isTrue);
      });
    }
  }

  testWidgets('export, flagged: "Don\'t share" on the warning stops',
      (tester) async {
    await _start(tester, _Checker({1: PictureFinding.flagged}),
        way: ShareWay.export);
    await _tap(tester, 'imageCheckDontShare');
    expect(_result!.after, ShareAfterCheck.stopped);
    expect(_result!.mayShare, isFalse);
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('export, flagged: leaving the gate stops', (tester) async {
    await _start(tester, _Checker({1: PictureFinding.flagged}),
        way: ShareWay.export);
    await _tap(tester, 'imageCheckGrownUpLooks');
    await _tap(tester, 'parentGateCancel');
    expect(_result!.after, ShareAfterCheck.stopped);
    expect(find.byKey(const ValueKey('imageCheckPage')), findsNothing);
  });

  testWidgets('export, flagged: "Don\'t share" on the page stops',
      (tester) async {
    await _start(tester, _Checker({1: PictureFinding.flagged}),
        way: ShareWay.export);
    await _tap(tester, 'imageCheckGrownUpLooks');
    await passParentGate(tester);
    await _tap(tester, 'imageCheckPageDontShare');
    expect(_result!.after, ShareAfterCheck.stopped);
  });

  for (final (size, label) in _sizes) {
    testWidgets('upload, flagged: blocked, no "Share anyway" anywhere ($label)',
        (tester) async {
      final l10n = await _start(tester, _Checker({0: PictureFinding.flagged}),
          way: ShareWay.upload, size: size);
      expect(find.byKey(const ValueKey('imageCheckShareAnyway')), findsNothing);
      expect(find.byType(Image), findsNothing);
      await _tap(tester, 'imageCheckGrownUpLooks');
      await passParentGate(tester);
      expect(find.byKey(const ValueKey('imageCheckPicture-figures/fox.png')),
          findsOneWidget);
      expect(find.text(l10n.imageCheckUploadBlocked), findsOneWidget);
      expect(find.byKey(const ValueKey('imageCheckShareAnyway')), findsNothing);
      expect(find.text(l10n.imageCheckShareAnyway), findsNothing);
      _expectBigTargets(tester);
      await _tap(tester, 'imageCheckClose');
      expect(_result!.after, ShareAfterCheck.stopped);
    });
  }

  testWidgets('not checked: an export goes on with the note for the gate',
      (tester) async {
    final l10n = await _start(tester, _Checker({}, isAvailable: false),
        way: ShareWay.export);
    expect(find.byType(Dialog), findsNothing);
    expect(_result!.after, ShareAfterCheck.clear);
    expect(_result!.gateNote, l10n.imageCheckNotChecked);
  });

  testWidgets('not checked: an upload is blocked with a note', (tester) async {
    final l10n = await _start(tester, _Checker({1: PictureFinding.notChecked}),
        way: ShareWay.upload);
    expect(
        find.byKey(const ValueKey('imageCheckNotCheckedNote')), findsOneWidget);
    expect(find.textContaining(l10n.imageCheckUploadBlocked), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    _expectBigTargets(tester);
    await _tap(tester, 'imageCheckClose');
    expect(_result!.after, ShareAfterCheck.stopped);
  });

  testWidgets('a quick check shows no wait; a slow one does, and "Stop" stops',
      (tester) async {
    final gate = Completer<void>();
    final checker = _Checker({}, gate: gate);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    _result = null;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...lookOverrides(),
        pictureCheckersProvider.overrideWithValue([checker]),
      ],
      child: withLook(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Consumer(
            builder: (context, ref, _) => FilledButton(
              key: const ValueKey('share'),
              onPressed: () async => _result = await sharePicturesAfterCheck(
                  context, ref,
                  pictures: _pictures, way: ShareWay.export),
              child: const Text('Share'),
            ),
          ),
        ),
      )),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('share')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const ValueKey('imageCheckWait')), findsNothing);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('imageCheckWait')), findsOneWidget);
    _expectBigTargets(tester);

    await tester.tap(find.byKey(const ValueKey('imageCheckStop')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(_result!.after, ShareAfterCheck.stopped);
    expect(find.byKey(const ValueKey('imageCheckWait')), findsNothing);
    expect(find.byKey(const ValueKey('share')), findsOneWidget);

    gate.complete();
    await tester.pumpAndSettle();
    expect(checker.cancelled, isTrue);
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('a slow check that ends closes its wait by itself',
      (tester) async {
    final gate = Completer<void>();
    await _startSlow(tester, _Checker({}, gate: gate));
    expect(find.byKey(const ValueKey('imageCheckWait')), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('imageCheckWait')), findsNothing);
    expect(_result!.after, ShareAfterCheck.clear);
  });

  for (final way in ShareWay.values) {
    testWidgets('the longest German texts fit the smallest phone (${way.name})',
        (tester) async {
      await _start(tester, _Checker({0: PictureFinding.flagged}),
          way: way, size: const Size(320, 568), locale: const Locale('de'));
      expect(tester.takeException(), isNull);
      _expectBigTargets(tester);
      await _tap(tester, 'imageCheckGrownUpLooks');
      await passParentGate(tester);
      expect(tester.takeException(), isNull);
      _expectBigTargets(tester);
    });
  }

  testWidgets('the German not-checked note fits the smallest phone',
      (tester) async {
    await _start(tester, _Checker({}, isAvailable: false),
        way: ShareWay.upload,
        size: const Size(320, 568),
        locale: const Locale('de'));
    expect(
        find.byKey(const ValueKey('imageCheckNotCheckedNote')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _startSlow(WidgetTester tester, PictureChecker checker) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _result = null;
  await tester.pumpWidget(ProviderScope(
    overrides: [
      ...lookOverrides(),
      pictureCheckersProvider.overrideWithValue([checker]),
    ],
    child: withLook(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Consumer(
          builder: (context, ref, _) => FilledButton(
            key: const ValueKey('share'),
            onPressed: () async => _result = await sharePicturesAfterCheck(
                context, ref,
                pictures: _pictures, way: ShareWay.export),
            child: const Text('Share'),
          ),
        ),
      ),
    )),
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('share')));
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
}
