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

// Smooth value noise (no visible cell edges).
float noise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
             mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void main() {
  vec2 p = FlutterFragCoord().xy / max(uUnit, 0.0001);
  // Diagonal strokes about 10 units apart whose line drifts gently, like a hand hatching.
  float along = (p.x + p.y) / 10.0 + 1.2 * noise(p / 90.0);
  float stroke = smoothstep(0.2, 0.8, abs(fract(along) - 0.5) * 2.0);
  // Pressure varies along and between strokes; a fine paper grain on top.
  float pressure = 0.6 + 0.4 * noise(vec2(along * 1.7, (p.x - p.y) / 40.0));
  float grain = noise(p / 1.6) * 0.14;
  float dark = uTint.a * uLevel * (0.82 + 0.3 * stroke * pressure + grain - 0.12);
  fragColor = vec4(mix(vec3(1.0), uTint.rgb, clamp(dark, 0.0, 1.0)), 1.0);
}
