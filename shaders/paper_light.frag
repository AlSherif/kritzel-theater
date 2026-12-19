// SPDX-License-Identifier: AGPL-3.0-or-later
//
// Crayon-hatched darkness for the night and lamp light prototypes (plan effects-spike,
// Decision 3; docs/evaluations/effects.md): a multiply factor (white = unchanged) that darkens
// toward uTint with diagonal crayon strokes and paper grain, so the night looks coloured in by
// hand rather than dimmed. The stage draws it with BlendMode.multiply; a lamp's light pool is cut
// out by the caller. The pattern is static (no time uniform): no flicker.

#version 460 core

#include <flutter/runtime_effect.glsl>

uniform float uUnit;      // device pixels per stage unit (keeps the strokes' size on any screen)
uniform vec4 uTint;       // rgb: the darkness colour; a: its strength 0..1
uniform float uLevel;     // 0..1: fade in and out

out vec4 fragColor;

float hash(vec2 p) {
  return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void main() {
  vec2 p = FlutterFragCoord().xy / max(uUnit, 0.0001);
  // Strokes about 9 units apart, each with its own pressure; the stroke direction drifts.
  float cellNoise = hash(floor(p / 36.0));
  float along = (p.x + p.y * (0.85 + 0.3 * cellNoise)) / 9.0;
  float stroke = smoothstep(0.25, 0.75, abs(fract(along) - 0.5) * 2.0);
  float pressure = 0.7 + 0.3 * hash(vec2(floor(along), floor(p.y / 60.0)));
  float grain = hash(floor(p / 1.5)) * 0.18;
  float dark = uTint.a * uLevel * (0.72 + 0.28 * stroke * pressure + grain - 0.09);
  fragColor = vec4(mix(vec3(1.0), uTint.rgb, clamp(dark, 0.0, 1.0)), 1.0);
}
