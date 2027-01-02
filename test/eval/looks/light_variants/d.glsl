// SPDX-License-Identifier: AGPL-3.0-or-later
// D: C's mixing and colour with B's brightness. A light of a lamp, a candle or a fire takes a share
// of the night away: a wide soft body that lights the figures and a small hot core, 0 with no
// slope at its end and nowhere flat. The shares never exceed the whole, so nothing is cut off. By
// day, where nothing can get brighter, the light tints the place a little.
const float REACH = 1.12;   // the light ends this much beyond the practical's radius
const float GAIN = 2.2;     // how early the share in the middle nears 1 (1 at strength 1)
const float BODY = 0.82;    // the body's part of it, the rest is the core's
const float CORE = 14.0;    // how fast the core falls off
const float DAY_TINT = 0.45;
const float BLOOM = 0.35;   // a small warm bloom over the picture, at the very light

vec3 bloom = vec3(0.0);

// The light's share of the place; adds its colour, weighted, to [tone].
float shareOf(vec4 p, vec4 c, vec2 uv, inout vec3 tone) {
  float s = max(c.r, max(c.g, c.b));
  if (s <= 0.0 || p.z <= 0.0 || p.w <= 0.0) return 0.0;
  vec3 hue = c.rgb / s;
  float share, near = 1.0;
  if (uDark.x > 0.0) {
    vec3 lit = practical(p, c, uv);
    share = max(lit.r, max(lit.g, lit.b));
  } else {
    vec2 d = (uv - p.xy) * uSize / (uSize.y * p.zw);
    float r2 = dot(d, d);
    if (c.a < 0.5) {
      r2 /= REACH * REACH;
      if (r2 >= 1.0) return 0.0;
      float q = 1.0 - r2;
      near = 1.0 / (1.0 + CORE * r2);
      q *= q;
      share = s * (1.0 + GAIN) / (1.0 + GAIN * s) * q * (BODY + (1.0 - BODY) * near);
      bloom += hue * hue * (BLOOM * s * q * near * near);
    } else {
      near = 0.0;
      if (r2 >= 1.0) return 0.0;
      share = s * (1.0 - smoothstep(c.a, 1.0, sqrt(r2)));
    }
  }
  // Its own colour at the source, deeper further out: against the blue night it stays golden.
  tone += hue * hue * mix(hue, vec3(1.0), 0.45 + 0.55 * near) * share;
  return share;
}

vec3 withPracticals(vec3 own, vec2 uv) {
  vec3 tone = vec3(0.0);
  float left = 1.0;
  left *= 1.0 - shareOf(uP0, uC0, uv, tone);
  left *= 1.0 - shareOf(uP1, uC1, uv, tone);
  left *= 1.0 - shareOf(uP2, uC2, uv, tone);
  left *= 1.0 - shareOf(uP3, uC3, uv, tone);
  left *= 1.0 - shareOf(uP4, uC4, uv, tone);
  left *= 1.0 - shareOf(uP5, uC5, uv, tone);
  if (left >= 1.0) return own;
  // The lights' common colour at full brightness, by a soft maximum of its channels (the eighth
  // root of their eighth powers), so no edge shows where red meets blue.
  tone /= max(tone.r, max(tone.g, tone.b));
  vec3 e = tone * tone;
  e *= e;
  e *= e;
  vec3 lit = sqrt(tone / sqrt(sqrt(sqrt(e.r + e.g + e.b))));
  float share = 1.0 - left;
  return max(mix(own, lit, share), own * mix(vec3(1.0), lit, DAY_TINT * share * share));
}

vec3 overPicture(vec3 rgb) {
  return 1.0 - (1.0 - rgb) * (1.0 - min(bloom, 1.0));
}
