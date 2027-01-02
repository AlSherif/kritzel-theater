// SPDX-License-Identifier: AGPL-3.0-or-later
//
// The stage's light (plan light-rig, ADR-0036 "The stage's light is one rig"; the lights round,
// 2026-12-25): an image filter over the scenery and the figures (ImageFilter.shader, Impeller
// only) that lights the picture with the scene's one light rig, so light multiplies the drawing
// instead of being painted over it:
//   colour = drawing × light × level, light = mix(sky, ground, y) + key × side falloff, of whose
//   dark each practical takes its share (withPracticals), clamped, the top of a bad-weather sky a
//   little darker (uBand); over it the lamps' hot cores as a screen term;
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
uniform vec4 uC0;         // practicals: rgb (hue squared) × strength; a: where the falloff starts (0..1)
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

float brightest(vec3 c) {
  return max(c.r, max(c.g, c.b));
}

// How much of a practical reaches the squared distance [r2] (0 at it, 1 at its radius): a spot (its
// falloff starting at [inner], 0.5 or more) and a patch (0.8 and more) fade from there.
float edge(float inner, float r2) {
  // In the dark a point practical (a patch's too) fades like a real lamp: (1 - r^2)^2 /
  // (1 + falloff r^2), 0 at its radius (plan light-sources-and-shapes, darkFade in
  // light_rig.dart); spots keep their edge.
  if (uDark.x > 0.0 && (inner < 0.5 || inner >= 0.8)) {
    return (1.0 - r2) * (1.0 - r2) / (1.0 + uDark.x * r2);
  }
  return 1.0 - smoothstep(inner, 1.0, sqrt(r2));
}

// A light takes a share of the dark away (ADR-0036 "Amendment: a light takes its share", owner,
// 2027-01-02): a lamp, a candle or a fire (a point practical, its falloff starting before 0.5) is
// a wide soft body that lights the figures and a small hot core, 0 with no slope at its radius
// and nowhere flat; a spot, a patch and everything in the dark keep the edge of edge(). The
// shares never exceed the whole, so lights that overlap never bleach the drawing. Each light's
// colour counts by its share squared: near a red lamp the place is red, and where red meets blue
// no edge shows. By day, where nothing can get brighter, a light only tints its place a little.
// light_share.dart holds the same numbers for the fallback and the rules; a test compares them.
const float SHARE_GAIN = 4.0;   // how early the share in the middle nears 1 (1 at strength 1)
const float SHARE_BODY = 0.86;  // the body's part of it, the rest is the core's
const float SHARE_CORE = 14.0;  // how fast the core falls off
const float SHARE_DEPTH = 0.55; // how much deeper its colour is where its share is small
const float SHARE_BLOOM = 0.4; // the hot core over the drawing, in the middle
const float DAY_TINT = 0.45;

// The share of the light at [p] in [c] (its hue squared, times its strength); adds its colour to
// [tone] and its core's fourth power to [bloom].
float shareOf(vec4 p, vec4 c, vec2 uv, inout vec3 tone, inout vec3 bloom) {
  float s = brightest(c.rgb);
  if (s <= 0.0 || p.z <= 0.0 || p.w <= 0.0) return 0.0;
  vec2 d = (uv - p.xy) * uSize / (uSize.y * p.zw);
  float r2 = dot(d, d);
  if (r2 >= 1.0) return 0.0;
  float share;
  if (uDark.x > 0.0 || c.a >= 0.5) {
    share = s * edge(c.a, r2);
  } else {
    float q = (1.0 - r2) * (1.0 - r2);
    float core = 1.0 / (1.0 + SHARE_CORE * r2);
    share = s * (1.0 + SHARE_GAIN) / (1.0 + SHARE_GAIN * s) * q * mix(core, 1.0, SHARE_BODY);
    vec3 hot = c.rgb * (SHARE_BLOOM * q * core * core);
    hot *= hot;
    bloom += hot * hot;
  }
  tone += c.rgb * (share * share / s);
  return share;
}

// The light [own] (the ambient and the key) with the practicals' shares in their colours.
vec3 withPracticals(vec3 own, vec2 uv, out vec3 bloom) {
  vec3 tone = vec3(0.0);
  bloom = vec3(0.0);
  float left = 1.0 - shareOf(uP0, uC0, uv, tone, bloom);
  left *= 1.0 - shareOf(uP1, uC1, uv, tone, bloom);
  left *= 1.0 - shareOf(uP2, uC2, uv, tone, bloom);
  left *= 1.0 - shareOf(uP3, uC3, uv, tone, bloom);
  left *= 1.0 - shareOf(uP4, uC4, uv, tone, bloom);
  left *= 1.0 - shareOf(uP5, uC5, uv, tone, bloom);
  if (left >= 1.0) return own;
  // The lights' common hue at full brightness: by a soft maximum of its channels (the fourth root
  // of their fourth powers), so no edge shows where the brightest channel changes.
  tone /= max(brightest(tone), 1e-6);
  vec3 e = tone * tone;
  vec3 lit = sqrt(tone / sqrt(sqrt(dot(e, e))));
  // The cores meet by a soft maximum too, so lamps at one place wash out no more than one does;
  // by day, where the drawing is bright already, there is none.
  float dark = clamp((0.9 - dot(own, vec3(0.2126, 0.7152, 0.0722))) * 2.0, 0.0, 1.0);
  bloom = sqrt(sqrt(bloom)) * dark;
  float share = 1.0 - left;
  // Its own colour where it shines fully, deeper further out (golden against the blue night; in
  // the dark there is no blue to stand against).
  if (uDark.x <= 0.0) lit *= mix(lit, vec3(1.0), 1.0 - SHARE_DEPTH * left);
  return max(mix(own, lit, share), own * mix(vec3(1.0), lit, DAY_TINT * share * share));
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
  vec3 bloom;
  light = withPracticals(light, uv, bloom);
  light *= uSkyAmb.a;
  if (uBand.x > 0.0) light *= 1.0 - uBand.x * (1.0 - smoothstep(0.02, 0.22, pic.y));
  rgb = clamp(rgb * light, 0.0, 1.0);
  rgb = 1.0 - (1.0 - rgb) * (1.0 - bloom);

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
