// SPDX-License-Identifier: AGPL-3.0-or-later
//
// The stage's light grade (plan lighting-spike, Decisions 5–7; docs/evaluations/lighting.md):
// an image filter over the scenery and the figures (ImageFilter.shader, Impeller only) that
// - darkens the night by brightness: lighter colours darken more than darker ones (uCurve 0 is
//   the effects spike's flat multiply, 1 keeps black and takes white the whole way);
// - hatches the darkness with crayon strokes for the crayon look (uHatch);
// - keeps pools of light bright around up to three light sources (a lamp, the moon, a fire);
// - darkens the stage around a speaker or a focus (a soft ellipse; radius 0 = the whole stage);
// - dims the whole stage for bad weather (uStage);
// - grades it for the scene's weather and light (uAir, uTint: saturation, contrast, a tint;
//   plan lighting-spike revision 3).
// The glows themselves are drawn over it, undimmed. Without shader filters the stage falls back
// to the flat multiply (StageGrade).

#version 460 core

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;       // the filter input's size in pixels (set by the engine)
uniform vec4 uNight;      // rgb: the night colour; a: the night's darkness 0..1
uniform float uCurve;     // 0..1: how much the darkness follows the brightness
uniform float uHatch;     // 0..1: crayon hatching of the darkness
uniform float uUnit;      // pixels per stage unit (keeps the strokes' size)
uniform float uStage;     // brightness factor of the whole stage (weather), 1 = unchanged
uniform vec4 uShade;      // centre x, y (0..1) and radii x, y (0..1) of the lit ellipse
uniform vec2 uShadeAmt;   // darkness outside the ellipse 0..1, softness of its edge
uniform vec4 uPool0;      // light pools: x, y (0..1), radius (share of the height), strength
uniform vec4 uPool1;
uniform vec4 uPool2;
uniform vec4 uAir;        // the scene's weather and light: saturation, contrast, -, - (1 = unchanged)
uniform vec4 uTint;       // rgb: the weather's tint; a: how much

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

float pool(vec4 p, vec2 uv) {
  if (p.w <= 0.0 || p.z <= 0.0) return 0.0;
  vec2 d = (uv - p.xy) * uSize / uSize.y;
  float r = length(d) / p.z;
  return p.w * (1.0 - smoothstep(0.35, 1.0, r));
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 uv = frag / uSize;
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  vec4 c = texture(uTexture, uv);
  // Brightness of the un-premultiplied colour.
  vec3 rgb = c.a > 0.0 ? c.rgb / c.a : vec3(0.0);
  const vec3 lum = vec3(0.2126, 0.7152, 0.0722);
  // The scene's air: saturation, contrast ("colour depth"), a tint that keeps the brightness.
  float l0 = dot(rgb, lum);
  rgb = mix(vec3(l0), rgb, uAir.x);
  rgb = (rgb - 0.5) * uAir.y + 0.5;
  rgb = mix(rgb, uTint.rgb * dot(rgb, lum) / max(dot(uTint.rgb, lum), 0.01), uTint.a);
  rgb = clamp(rgb, 0.0, 1.0);
  float l = dot(rgb, lum);

  // The night: darkness by brightness, less inside the light pools.
  float k = uNight.a * ((1.0 - uCurve) + uCurve * l);
  if (uHatch > 0.0) {
    vec2 p = frag / max(uUnit, 0.0001);
    float along = (p.x + p.y) / 10.0 + 1.2 * noise(p / 90.0);
    float stroke = smoothstep(0.2, 0.8, abs(fract(along) - 0.5) * 2.0);
    float pressure = 0.6 + 0.4 * noise(vec2(along * 1.7, (p.x - p.y) / 40.0));
    float grain = noise(p / 1.6) * 0.14;
    k *= mix(1.0, 0.7 + 0.3 * stroke * pressure + grain, uHatch);
  }
  float lit = clamp(pool(uPool0, uv) + pool(uPool1, uv) + pool(uPool2, uv), 0.0, 1.0);
  k *= 1.0 - lit;
  vec3 factor = mix(vec3(1.0), uNight.rgb, clamp(k, 0.0, 1.0));

  // The speaker's or the focus's light: darker outside a soft ellipse.
  if (uShadeAmt.x > 0.0) {
    float outside = 1.0;
    if (uShade.z > 0.0 && uShade.w > 0.0) {
      vec2 e = (uv - uShade.xy) / uShade.zw;
      outside = smoothstep(1.0, 1.0 + max(uShadeAmt.y, 0.01), length(e));
    }
    factor *= 1.0 - uShadeAmt.x * outside;
  }
  factor *= uStage;
  fragColor = vec4(rgb * c.a * factor, c.a);
}
