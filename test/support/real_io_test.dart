// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'real_io.dart';

/// Shows a spinner until a real file write and read are done, then the text read.
class _RealIo extends StatefulWidget {
  const _RealIo(this.file);

  final File file;

  @override
  State<_RealIo> createState() => _RealIoState();
}

class _RealIoState extends State<_RealIo> {
  late final Future<String> _text = () async {
    for (var i = 0; i < 20; i++) {
      await widget.file.writeAsString('round $i');
    }
    return widget.file.readAsString();
  }();

  @override
  Widget build(BuildContext context) => FutureBuilder(
      future: _text,
      builder: (context, snapshot) => snapshot.hasData
          ? Text(snapshot.data!)
          : const CircularProgressIndicator());
}

void main() {
  late Directory root;
  setUp(() => root = Directory.systemTemp.createTempSync('real_io_test'));
  tearDown(() => root.deleteSync(recursive: true));

  Widget app(Widget child) => MaterialApp(home: Scaffold(body: child));

  testWidgets('settleRealIo waits until real I/O behind a spinner is done',
      (tester) async {
    await tester.pumpWidget(app(_RealIo(File('${root.path}/a.txt'))));
    expect(spinners, findsOneWidget);
    await settleRealIo(tester);
    expect(spinners, findsNothing);
    expect(find.text('round 19'), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('settleRealIo fails after its timeout, naming what still spins',
      (tester) async {
    await tester.pumpWidget(
        app(const CircularProgressIndicator(key: ValueKey('neverDone'))));
    await expectLater(
        settleRealIo(tester, timeout: const Duration(milliseconds: 200)),
        throwsA(isA<TestFailure>().having((e) => e.message, 'message',
            allOf(contains('still busy'), contains('neverDone')))));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('settleRealIo waits for the keys it is given', (tester) async {
    await tester.pumpWidget(app(const Text('painting', key: ValueKey('busy'))));
    await expectLater(
        settleRealIo(tester,
            busy: find.byKey(const ValueKey('busy')),
            timeout: const Duration(milliseconds: 200)),
        throwsA(isA<TestFailure>()
            .having((e) => e.message, 'message', contains("[<'busy'>]"))));
  });

  testWidgets('pumpUntilRealIo waits for its condition or fails naming it',
      (tester) async {
    await tester.pumpWidget(app(_RealIo(File('${root.path}/b.txt'))));
    await pumpUntilRealIo(
        tester, () => find.text('round 19').evaluate().isNotEmpty,
        what: 'the text');
    expect(find.text('round 19'), findsOneWidget);
    await expectLater(
        pumpUntilRealIo(tester, () => false,
            what: 'a thing that never comes',
            timeout: const Duration(milliseconds: 200)),
        throwsA(isA<TestFailure>().having((e) => e.message, 'message',
            contains('a thing that never comes'))));
  });
}
