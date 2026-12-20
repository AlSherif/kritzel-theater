// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:kritzel_theater/features/audio/dictation/domain/dictation.dart';

/// A [Dictation] the test drives: fixed availability per language, and each `listen` hands the
/// test a controller to send text, errors and the end.
class FakeDictation implements Dictation {
  FakeDictation(this.available);

  /// What can listen, for every language unless [byLanguage] says otherwise.
  DictationAvailability available;
  final Map<String, DictationAvailability> byLanguage = {};

  /// Every `listen` call: language and whether on the device only.
  final List<(String, bool)> listens = [];
  var stops = 0;

  StreamController<DictationText>? current;

  @override
  Future<DictationAvailability> availability(String language) async =>
      byLanguage[language] ?? available;

  @override
  Stream<DictationText> listen(String language, {bool onDeviceOnly = true}) {
    listens.add((language, onDeviceOnly));
    final controller = StreamController<DictationText>();
    current = controller;
    return controller.stream;
  }

  @override
  Future<void> stop() async {
    stops++;
    final controller = current;
    if (controller != null && !controller.isClosed) {
      await controller.close();
    }
  }

  void hear(String text, {bool isFinal = false}) =>
      current!.add(DictationText(text, isFinal: isFinal));

  Future<void> end() => current!.close();
}
