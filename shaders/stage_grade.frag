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
//   plan lighting-spike revision 3);
// - and, for the looks spike (plan looks-spike, items 1–5), the season's and the mood look's
//   hue-selective saturation (uSel), a split tone (uSplitLo, uSplitHi), a grade of the sky
//   region (uSky, uSkyShape: sunrise and sunset colour the top of the stage) and a vignette
//   (uVig), all in the same pass.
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
uniform vec4 uSel;        // saturation of warm, green and cool hues (1 = unchanged), -
uniform vec4 uSplitLo;    // rgb: the shadows' tone; a: the split tone's amount
uniform vec4 uSplitHi;    // rgb: the highlights' tone; a: -
uniform vec4 uSky;        // rgb: the sky region's colour; a: how much
uniform vec4 uSkyShape;   // the region's height (share of the stage), its soft share, how much brightness it keeps, -
uniform vec4 uVig;        // a vignette: amount, then rgb of its colour
uniform vec2 uFlip;       // 1: the coordinates (x) and the input (y) come in upside down (filter_orientation.dart)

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
  // Which way up the coordinates and the input come in is measured on the device
  // (filter_probe.frag), not assumed for OpenGL ES: the fixed flip dart:ui's docs ask for turned
  // the stage upside down there with Flutter 3.50's Impeller (plan editor-scene-looks; guarded by
  // integration_test/sample_stories_test.dart). uv is the position on the stage (0 at the top);
  // the input is sampled at the same place.
  if (uFlip.x > 0.5) uv.y = 1.0 - uv.y;
  vec2 at = vec2(uv.x, uFlip.y > 0.5 ? 1.0 - uv.y : uv.y);
  vec4 c = texture(uTexture, at);
  // Brightness of the un-premultiplied colour.
  vec3 rgb = c.a > 0.0 ? c.rgb / c.a : vec3(0.0);
  const vec3 lum = vec3(0.2126, 0.7152, 0.0722);
  // The scene's air: saturation, contrast ("colour depth"), a tint that keeps the brightness.
  float l0 = dot(rgb, lum);
  rgb = mix(vec3(l0), rgb, uAir.x);
  rgb = (rgb - 0.5) * uAir.y + 0.5;
  rgb = mix(rgb, uTint.rgb * dot(rgb, lum) / max(dot(uTint.rgb, lum), 0.01), uTint.a);
  rgb = clamp(rgb, 0.0, 1.0);
  // The season's and the mood's colours: saturation by hue band (warm reds to yellows, greens,
  // cool blues to purples), weighted by how colourful the pixel is.
  if (uSel.x != 1.0 || uSel.y != 1.0 || uSel.z != 1.0) {
    float hi = max(rgb.r, max(rgb.g, rgb.b));
    float lo = min(rgb.r, min(rgb.g, rgb.b));
    float d = hi - lo;
    if (d > 0.02) {
      float h;
      if (hi == rgb.r) {
        h = mod((rgb.g - rgb.b) / d, 6.0);
      } else if (hi == rgb.g) {
        h = (rgb.b - rgb.r) / d + 2.0;
      } else {
        h = (rgb.r - rgb.g) / d + 4.0;
      }
      h *= 60.0;
      float warm = max(1.0 - smoothstep(55.0, 85.0, h), smoothstep(320.0, 345.0, h));
      float green = smoothstep(55.0, 85.0, h) * (1.0 - smoothstep(160.0, 190.0, h));
      float cool = 1.0 - warm - green;
      float f = warm * uSel.x + green * uSel.y + max(cool, 0.0) * uSel.z;
      float lp = dot(rgb, lum);
      rgb = clamp(mix(vec3(lp), rgb, f), 0.0, 1.0);
    }
  }
  if (uSplitLo.a > 0.0) {
    float ls = dot(rgb, lum);
    rgb += ((uSplitLo.rgb - 0.5) * (1.0 - ls) + (uSplitHi.rgb - 0.5) * ls) * uSplitLo.a;
    rgb = clamp(rgb, 0.0, 1.0);
  }
  if (uSky.a > 0.0) {
    float start = uSkyShape.x * (1.0 - uSkyShape.y);
    float w = uSky.a * (1.0 - smoothstep(start, max(uSkyShape.x, start + 0.001), uv.y));
    float lk = dot(rgb, lum);
    vec3 target = uSky.rgb * mix(1.0, lk / max(dot(uSky.rgb, lum), 0.01), uSkyShape.z);
    rgb = clamp(mix(rgb, target, w), 0.0, 1.0);
  }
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
  vec3 outRgb = rgb * factor;
  if (uVig.x > 0.0) {
    vec2 e = (uv - 0.5) * vec2(1.0, 0.82);
    float v = uVig.x * smoothstep(0.32, 0.78, length(e));
    outRgb = mix(outRgb, uVig.yzw * (0.35 + 0.65 * dot(outRgb, lum)), v);
  }
  fragColor = vec4(outRgb * c.a, c.a);
}
