// SPDX-License-Identifier: AGPL-3.0-or-later
//
// Checks that a shader image filter works on this device and measures which way up its
// coordinates and input come in (plan editor-scene-looks). Mode 0 copies the input by the filter's own coordinates; mode 1
// paints by the coordinates alone, red above the middle and blue below. The stage draws a red
// top over a blue bottom through each once (effects/presentation/filter_orientation.dart); the
// stage's filters (stage_grade.frag, stage_transition.frag) then turn what came in upside down
// (their uFlip). dart:ui's docs ask for a fixed flip on OpenGL ES, but with Flutter 3.50's
// Impeller both came in upright there (Android emulator), so the flip is measured, not assumed.

#version 460 core

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;  // the filter input's size in pixels (set by the engine)
uniform float uMode; // 0: copy the input; 1: paint by the coordinates
uniform float uCheck; // 1: set by the probe; read as 0 where the uniforms don't arrive

uniform sampler2D uTexture;

out vec4 fragColor;

void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
  if (uCheck < 0.5) {
    // The uniforms didn't arrive (the stage's filters would draw black): green.
    fragColor = vec4(0.0, 1.0, 0.0, 1.0);
  } else if (uMode > 0.5) {
    fragColor = uv.y < 0.5 ? vec4(1.0, 0.0, 0.0, 1.0) : vec4(0.0, 0.0, 1.0, 1.0);
  } else {
    fragColor = texture(uTexture, uv);
  }
}
