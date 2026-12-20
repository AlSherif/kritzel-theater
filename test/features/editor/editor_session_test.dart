// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/editor/domain/editor_session.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

import '../stories/script/sample_script.dart';

void main() {
  final path = LinePath('meadow', [0]);

  String textOf(EditorSession s) => lineAt(s.script, path)!.text;

  test('edits, undo and redo; unsaved follows the saved script', () {
    final session = EditorSession(sampleScript());
    final original = textOf(session);
    expect(session.unsaved, isFalse);
    expect(session.canUndo, isFalse);
    session.apply(setLineText(session.script, path, 'One'));
    session.apply(setLineText(session.script, path, 'Two'));
    expect(textOf(session), 'Two');
    expect(session.unsaved, isTrue);
    session.undo();
    expect(textOf(session), 'One');
    expect(session.canRedo, isTrue);
    session.undo();
    expect(textOf(session), original);
    expect(session.unsaved, isFalse);
    session.undo(); // nothing more
    expect(textOf(session), original);
    session.redo();
    session.redo();
    session.redo(); // nothing more
    expect(textOf(session), 'Two');
    session.markSaved();
    expect(session.unsaved, isFalse);
    session.undo();
    expect(session.unsaved, isTrue);
    session.redo();
    expect(session.unsaved, isFalse);
  });

  test('a refused edit changes nothing', () {
    final session = EditorSession(sampleScript());
    final result = session.apply(setLineText(session.script, path, '  '));
    expect(result, isA<EditRefused>());
    expect(session.canUndo, isFalse);
    expect(session.unsaved, isFalse);
  });

  test('a new edit after an undo drops the redo, and the saved script with it',
      () {
    final session = EditorSession(sampleScript());
    session.apply(setLineText(session.script, path, 'One'));
    session.markSaved();
    session.undo();
    session.apply(setLineText(session.script, path, 'Other'));
    expect(session.canRedo, isFalse);
    expect(textOf(session), 'Other');
    // The saved script ('One') can't be reached any more.
    session.undo();
    expect(session.unsaved, isTrue);
  });

  test('history keeps the last maxHistory edits', () {
    final session = EditorSession(sampleScript());
    for (var i = 0; i < EditorSession.maxHistory + 5; i++) {
      session.apply(setLineText(session.script, path, 'Line $i'));
    }
    var undos = 0;
    while (session.canUndo) {
      session.undo();
      undos++;
    }
    expect(undos, EditorSession.maxHistory);
    expect(textOf(session), 'Line 4');
    // The loaded (saved) script fell out of the history: always unsaved now.
    expect(session.unsaved, isTrue);
  });

  test('remembers the recordings made in the session', () {
    final session = EditorSession(sampleScript());
    session
      ..made(const ClipRef('a'))
      ..made(const ClipRef('b'))
      ..made(const ClipRef('a'));
    expect(session.madeRecordings, {const ClipRef('a'), const ClipRef('b')});
  });
}
