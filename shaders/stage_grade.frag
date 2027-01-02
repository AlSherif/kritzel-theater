// SPDX-License-Identifier: AGPL-3.0-or-later
//
// The stage's light (plan light-rig, ADR-0036 "The stage's light is one rig"; the lights round,
// 2026-12-25): an image filter over the scenery and the figures (ImageFilter.shader, Impeller
// only) that lights the picture with the scene's one light rig, so light multiplies the drawing
// instead of being painted over it:
//   colour = drawing × (mix(sky, ground, y) + key × side falloff + Σ practicals) × level,
//   practicals that overlap softly limited (withPracticals), clamped, the top of a bad-weather
//   sky a little darker (uBand);
// then the rig's and the mood's saturation and contrast, the mood's tint, the season's and the
// mood look's hue-selective saturation (uSel) and split tone (uSplitLo, uSplitHi); the fog veil
// (uFog); the edge glow from the key's side as a screen term (uGlow); the speaker's or a focus's
// shade (a soft ellipse; radius 0 = the whole stage) and the vignette (uVig).
// The picture's rectangle (uRect, the stage opening) is where "0..1 of the picture" is measured.
// No crayon hatching: light and darkness are smooth in every effect style. The glows themselves
// are drawn over it, unlit. Without shader filters the stage falls back to a flat multiply
// (StageGrade).

#version 460 core

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;       // the filter input's size in pixels (set by the engine)
uniform vec4 uRect;       // the picture: left, top, right, bottom (0..1 of the stage)
uniform vec4 uSkyAmb;     // rgb: the ambient at the top of the picture; a: the light's level
uniform vec4 uGroundAmb;  // rgb: the ambient at its bottom; a: -
uniform vec4 uKey;        // rgb: the key's colour × its strength; a: cos of its arc
uniform vec4 uGlow;       // rgb: the edge glow's colour × its strength; a: its reach (share of the width)
uniform vec4 uGlowAt;     // where the glow comes from: x, y (0..1 of the picture), its vertical spread, -
uniform vec4 uP0;         // practicals: x, y (0..1 of the stage), rx, ry (shares of the stage height)
uniform vec4 uP1;
uniform vec4 uP2;
uniform vec4 uP3;
uniform vec4 uP4;
uniform vec4 uP5;
uniform vec4 uC0;         // practicals: rgb × strength; a: where the falloff starts (0..1)
uniform vec4 uC1;
uniform vec4 uC2;
uniform vec4 uC3;
uniform vec4 uC4;
uniform vec4 uC5;
uniform vec4 uAir;        // saturation, contrast (1 = unchanged), -, -
uniform vec4 uTint;       // rgb: the mood's and season's tint; a: how much
uniform vec4 uBand;       // the sky band's darkness at the top, the fog's amount at the top and at the bottom, -
uniform vec4 uFog;        // rgb: the fog's colour; a: -
uniform vec4 uShade;      // centre x, y (0..1) and radii x, y (0..1) of the lit ellipse
uniform vec2 uShadeAmt;   // darkness outside the ellipse 0..1, softness of its edge
uniform vec4 uSel;        // saturation of warm, green and cool hues (1 = unchanged), -
uniform vec4 uSplitLo;    // rgb: the shadows' tone; a: the split tone's amount
uniform vec4 uSplitHi;    // rgb: the highlights' tone; a: -
uniform vec4 uVig;        // a vignette: amount, then rgb of its colour
uniform vec4 uDark;       // x: the point practicals' falloff in the dark (0: their edge as it is; pitch black 4), y-w: -
uniform vec2 uFlip;       // 1: the coordinates (x) and the input (y) come in upside down (filter_orientation.dart)

uniform sampler2D uTexture;

out vec4 fragColor;

vec3 practical(vec4 p, vec4 c, vec2 uv) {
  if (c.r + c.g + c.b <= 0.0 || p.z <= 0.0 || p.w <= 0.0) return vec3(0.0);
  vec2 d = (uv - p.xy) * uSize / uSize.y;
  float r = length(vec2(d.x / p.z, d.y / p.w));
  // In the dark a point practical (its falloff starting before 0.5, or a patch's from 0.8)
  // fades like a real lamp: (1 - r^2)^2 / (1 + falloff r^2), 0 at its radius
  // (plan light-sources-and-shapes, darkFade in light_rig.dart); spots keep their edge.
  if (uDark.x > 0.0 && (c.a < 0.5 || c.a >= 0.8)) {
    float q = max(1.0 - r * r, 0.0);
    return c.rgb * (q * q / (1.0 + uDark.x * r * r));
  }
  return c.rgb * (1.0 - smoothstep(c.a, 1.0, r));
}

// The soft limit of lights that overlap (owner, 2027-01-02; ADR-0036 "Amendment: the soft light
// limit"): added up, a lamp, a glow and a fire close together bleached the drawing to white. Up
// to LIMIT_START (1: the drawing as drawn) and up to what the strongest practical gives a place
// alone nothing changes, so a scene with no or one light there is as without the limit; what the
// others add beyond that rolls off softly within LIMIT_ROOM. The brightest channel is limited and
// the others scale with it, so the light keeps its colour, but never below what the strongest
// gives alone: one more light makes no place darker. It is the light that is limited, not the lit
// picture, so the drawing's lines keep their contrast.
// test/features/theater/effects/soft_light_limit_test.dart reads both numbers from here.
const float LIMIT_START = 1.0;
const float LIMIT_ROOM = 0.15;

float brightest(vec3 c) {
  return max(c.r, max(c.g, c.b));
}

// [p] to the eighth power: the eighth root of such a sum is a soft maximum, without the crease a
// plain one draws where two lights are equally strong.
vec3 eighth(vec3 p) {
  p *= p;
  p *= p;
  return p * p;
}

// The light [own] (the ambient and the key) with the practicals added, softly limited.
vec3 withPracticals(vec3 own, vec2 uv) {
  vec3 sum = vec3(0.0), powers = vec3(0.0), p;
  p = practical(uP0, uC0, uv); sum += p; powers += eighth(p);
  p = practical(uP1, uC1, uv); sum += p; powers += eighth(p);
  p = practical(uP2, uC2, uv); sum += p; powers += eighth(p);
  p = practical(uP3, uC3, uv); sum += p; powers += eighth(p);
  p = practical(uP4, uC4, uv); sum += p; powers += eighth(p);
  p = practical(uP5, uC5, uv); sum += p; powers += eighth(p);
  vec3 light = own + sum;
  vec3 alone = min(own + sqrt(sqrt(sqrt(powers))), light);
  float peak = brightest(light);
  float start = max(LIMIT_START, brightest(alone));
  if (peak <= start) return light;
  float soft = start + LIMIT_ROOM * (1.0 - exp((start - peak) / LIMIT_ROOM));
  return max(light * (soft / peak), alone);
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 uv = frag / uSize;
  // Which way up the coordinates and the input come in is measured on the device
  // (filter_probe.frag), not assumed for OpenGL ES (plan editor-scene-looks; guarded by
  // integration_test/sample_stories_test.dart). uv is the position on the stage (0 at the top);
  // the input is sampled at the same place.
  if (uFlip.x > 0.5) uv.y = 1.0 - uv.y;
  vec2 at = vec2(uv.x, uFlip.y > 0.5 ? 1.0 - uv.y : uv.y);
  vec4 c = texture(uTexture, at);
  vec3 rgb = c.a > 0.0 ? c.rgb / c.a : vec3(0.0);
  const vec3 lum = vec3(0.2126, 0.7152, 0.0722);

  // Where in the picture (0..1; outside it the nearest edge's light).
  vec2 pic = clamp((uv - uRect.xy) / max(uRect.zw - uRect.xy, vec2(0.001)), 0.0, 1.0);
  float t = pic.y * pic.y * (3.0 - 2.0 * pic.y);

  // The light: the ambient pair, the key by its side, the practicals.
  vec3 light = mix(uSkyAmb.rgb, uGroundAmb.rgb, t);
  if (uKey.r + uKey.g + uKey.b > 0.0) {
    float u = uKey.a >= 0.0 ? pic.x : 1.0 - pic.x;
    float falloff = 1.0 - abs(uKey.a) * 0.55 * (u * u * (3.0 - 2.0 * u));
    light += uKey.rgb * falloff;
  }
  light = withPracticals(light, uv);
  light *= uSkyAmb.a;
  if (uBand.x > 0.0) light *= 1.0 - uBand.x * (1.0 - smoothstep(0.02, 0.22, pic.y));
  rgb = clamp(rgb * light, 0.0, 1.0);

  // The weather's and the mood's air: saturation, contrast, a tint that keeps the brightness.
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

  // The fog veil, thicker at the top.
  if (uBand.y > 0.0 || uBand.z > 0.0) {
    float f = clamp(mix(uBand.y, uBand.z, pic.y), 0.0, 1.0);
    rgb = mix(rgb, uFog.rgb, f);
  }
  // The edge glow: the air near the key, a screen term.
  if (uGlow.r + uGlow.g + uGlow.b > 0.0) {
    vec2 g = vec2((pic.x - uGlowAt.x) / max(uGlow.a, 0.01),
        (pic.y - uGlowAt.y) / max(uGlowAt.z, 0.01));
    float m = 1.0 - smoothstep(0.0, 1.0, length(g));
    rgb = 1.0 - (1.0 - rgb) * (1.0 - clamp(uGlow.rgb * m, 0.0, 1.0));
  }

  // The speaker's or the focus's light: darker outside a soft ellipse.
  float keep = 1.0;
  if (uShadeAmt.x > 0.0) {
    float outside = 1.0;
    if (uShade.z > 0.0 && uShade.w > 0.0) {
      vec2 e = (uv - uShade.xy) / uShade.zw;
      outside = smoothstep(1.0, 1.0 + max(uShadeAmt.y, 0.01), length(e));
    }
    keep = 1.0 - uShadeAmt.x * outside;
  }
  vec3 outRgb = rgb * keep;
  if (uVig.x > 0.0) {
    vec2 e = (uv - 0.5) * vec2(1.0, 0.82);
    float v = uVig.x * smoothstep(0.32, 0.78, length(e));
    outRgb = mix(outRgb, uVig.yzw * (0.35 + 0.65 * dot(outRgb, lum)), v);
  }
  fragColor = vec4(outRgb * c.a, c.a);
}
