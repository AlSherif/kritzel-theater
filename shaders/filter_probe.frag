// SPDX-License-Identifier: AGPL-3.0-or-later
//
// Measures which way up a shader image filter's input comes in on this device (plan
// editor-scene-looks): it copies its input by its own coordinates, without any flip. The stage
// draws a red top over a blue bottom through it once (effects/presentation/filter_orientation.dart);
// a blue top means the input comes in upside down, and the stage's filters (stage_grade.frag,
// stage_transition.frag) then flip it (their uFlipY). dart:ui's docs ask for a fixed flip on
// OpenGL ES, but with Flutter 3.50's Impeller the input came in upright there (Android
// emulator), so the flip is measured instead of assumed.

#version 460 core

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;  // the filter input's size in pixels (set by the engine)

uniform sampler2D uTexture;

out vec4 fragColor;

void main() {
  fragColor = texture(uTexture, FlutterFragCoord().xy / uSize);
}
