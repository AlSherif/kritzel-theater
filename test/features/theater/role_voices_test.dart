// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';
import 'package:kritzel_theater/features/theater/domain/role_voices.dart';

CastMember member(String id, [Voice voice = Voice.standard]) => CastMember(
    id: RoleId(id), name: id, figure: FigureRef('f-$id'), voice: voice);

void main() {
  test('six standard roles get six distinct voices in cast order', () {
    final cast = [for (final id in 'abcdef'.split('')) member(id)];
    final voices = roleVoices(cast);
    expect([for (final m in cast) voices[m.id]], defaultRoleVoices);
    expect({for (final v in voices.values) (v.pitch, v.speed)}, hasLength(6));
    for (final voice in voices.values) {
      expect(voice.speed, inInclusiveRange(0.9, 1.1));
    }
  });

  test('the same cast always sounds the same', () {
    final cast = [member('fox'), member('owl'), member('bee')];
    final first = roleVoices(cast);
    final second = roleVoices([...cast]);
    for (final m in cast) {
      expect(second[m.id]!.pitch, first[m.id]!.pitch);
      expect(second[m.id]!.speed, first[m.id]!.speed);
    }
  });

  test('a script voice of its own wins and takes no default', () {
    const own = Voice(pitch: 1.6, speed: 0.7);
    final voices =
        roleVoices([member('fox'), member('owl', own), member('bee')]);
    expect(voices[const RoleId('owl')], own);
    expect(voices[const RoleId('fox')], defaultRoleVoices[0]);
    expect(voices[const RoleId('bee')], defaultRoleVoices[1]);
  });

  test('defaults stay within the script\'s voice bounds', () {
    for (final voice in defaultRoleVoices) {
      expect(voice.pitch,
          inInclusiveRange(ScriptLimits.minVoice, ScriptLimits.maxVoice));
      expect(voice.speed,
          inInclusiveRange(ScriptLimits.minVoice, ScriptLimits.maxVoice));
    }
  });
}
