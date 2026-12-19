// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/audio.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/stage/domain/role_voices.dart';
import 'package:kritzel_theater/features/theater/stage/domain/timeline_runner.dart';

import '../../stories/script/sample_script.dart';
import 'theater_fakes.dart';

/// The theater hands its lines to `audio` without script types: a role's script voice becomes
/// the audio voice shape, within bounds that agree.
void main() {
  test("audio's voice limits agree with the script's", () {
    expect(VoiceLimits.minPitch, ScriptLimits.minVoice);
    expect(VoiceLimits.maxPitch, ScriptLimits.maxVoice);
    expect(VoiceLimits.minSpeed, ScriptLimits.minVoice);
    expect(VoiceLimits.maxSpeed, ScriptLimits.maxVoice);
  });

  test('a script voice becomes the same voice shape', () {
    expect(voiceShapeOf(null), VoiceShape.standard);
    expect(voiceShapeOf(Voice.standard), VoiceShape.standard);
    expect(voiceShapeOf(const Voice(pitch: 0.8, speed: 1.3)),
        const VoiceShape(pitch: 0.8, speed: 1.3));
    for (final voice in defaultRoleVoices) {
      final shape = voiceShapeOf(voice);
      expect((shape.pitch, shape.speed), (voice.pitch, voice.speed));
    }
  });

  test(
      'the runner speaks the narrator plainly and each role by its id and shape',
      () async {
    final log = CallLog();
    final voice = FakeVoice(log);
    final script = validateScript(oneScene(timeline: const [
      SayStep(Narrator(), 'Once'),
      SayStep(RoleSpeaker(fox), 'Hi'),
      SayStep(RoleSpeaker(hedgehog), 'Ho'),
    ])) as ValidScript;
    await TimelineRunner(stage: FakeStage(log), voice: voice, language: 'en-US')
        .play(script);

    final shapes = {
      for (final MapEntry(:key, :value)
          in roleVoices(script.script.cast).entries)
        key: voiceShapeOf(value)
    };
    expect(voice.prepared.single.map((line) => line.speaker), [
      const NarratorSpeaker(),
      RoleLineSpeaker('fox', shapes[fox]!),
      RoleLineSpeaker('hedgehog', shapes[hedgehog]!),
    ]);
    expect(shapes[hedgehog], isNot(VoiceShape.standard));
    expect(voice.lines.map((line) => (line.pitch, line.speed, line.narrator)), [
      (1.0, 1.0, true),
      (shapes[fox]!.pitch, shapes[fox]!.speed, false),
      (shapes[hedgehog]!.pitch, shapes[hedgehog]!.speed, false),
    ]);
  });
}
