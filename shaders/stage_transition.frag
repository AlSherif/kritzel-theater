// SPDX-License-Identifier: AGPL-3.0-or-later
//
// The transitions without curtains (plan lighting-spike, Decision 8; docs/evaluations/lighting.md):
// a cover of one colour over the whole stage, uCover 0 (open) .. 1 (closed), shaped by uMode:
// 0 an even fade; 1 a paper-grain dissolve (the dark breaks up like soaked paper drying);
// 2 an iris (a soft circle with a torn-paper edge, opening from uCentre); 3 a wipe (a soft
// torn edge pulled across toward uCentre, a unit direction: (1, 0) from the left to the right).
// uSoft is the edge's width (share of the stage).
// Drawn as an image filter (ImageFilter.shader) over a layer the size of the stage, so its
// coordinates are the stage's; the cover keeps the layer's alpha.

#version 460 core

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;     // the stage in pixels (set by the engine)
uniform vec4 uColour;   // rgb: the cover's colour
uniform float uCover;   // 0..1
uniform float uMode;    // 0 fade, 1 dissolve, 2 iris, 3 wipe
uniform float uSoft;    // edge width 0..1
uniform vec2 uCentre;   // the iris's centre (0..1); the wipe's direction
uniform vec2 uFlip;     // 1: the coordinates (x) and the input (y) come in upside down (filter_orientation.dart)

uniform sampler2D uTexture;

out vec4 fragColor;

float hash(vec2 p) {
  return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
             mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Paper fibres: a few octaves of value noise, in 0..1.
float paper(vec2 p) {
  return 0.55 * noise(p / 60.0) + 0.3 * noise(p / 17.0) + 0.15 * noise(p / 4.0);
}

void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
  // Which way up the coordinates and the input come in is measured on the device
  // (filter_probe.frag), not assumed for OpenGL ES: the fixed flip dart:ui's docs ask for turned
  // the stage upside down there with Flutter 3.50's Impeller (plan editor-scene-looks; guarded by
  // integration_test/sample_stories_test.dart). uv is the position on the stage (0 at the top);
  // the input is sampled at the same place.
  if (uFlip.x > 0.5) uv.y = 1.0 - uv.y;
  vec2 at = vec2(uv.x, uFlip.y > 0.5 ? 1.0 - uv.y : uv.y);
  // Stage units (1600 wide), so the grain keeps its size on any screen.
  vec2 p = uv * vec2(1600.0, 900.0);
  float s = max(uSoft, 0.005);
  float c = clamp(uCover, 0.0, 1.0);
  float a;
  if (uMode < 0.5) {
    a = c;
  } else if (uMode < 1.5) {
    float n = paper(p);
    a = smoothstep(n - s, n + s, c * (1.0 + 2.0 * s) - s);
  } else if (uMode < 2.5) {
    vec2 d = (uv - uCentre) * vec2(16.0 / 9.0, 1.0);
    // Normalized so that 1 reaches the farthest corner.
    vec2 far = max(uCentre, 1.0 - uCentre) * vec2(16.0 / 9.0, 1.0);
    float r = length(d) / length(far);
    r += (noise(vec2(atan(d.y, d.x) * 6.0, 0.0)) - 0.5) * 0.05;
    float open = (1.0 - c) * (1.0 + s);
    a = smoothstep(open - s, open, r);
  } else {
    // A torn edge: paper fibres in both directions, so the edge frays instead of streaking.
    float w = dot(uv - 0.5, uCentre) + 0.5 + (paper(p * vec2(0.5, 1.0)) - 0.5) * 0.08;
    float front = c * (1.0 + 2.0 * s) - s;
    a = 1.0 - smoothstep(front - s, front + s, w);
  }
  a = clamp(a, 0.0, 1.0) * texture(uTexture, at).a;
  fragColor = vec4(uColour.rgb * a, a);
}
