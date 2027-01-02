// SPDX-License-Identifier: AGPL-3.0-or-later
// C: as the 2D engines' mix: each light takes a share of the night away (1 - the product of what
// is left, so never more than all of it) and turns the picture toward "as drawn" in the lights'
// colour; a small warm bloom around each light is a step of its own over the picture.
vec3 bloom = vec3(0.0);

float brightest(vec3 c) {
  return max(c.r, max(c.g, c.b));
}

// The light's share of the place; adds its colour to [tone] and its bloom to [bloom].
float shareOf(vec4 p, vec4 c, vec2 uv, inout vec3 tone) {
  float s = brightest(c.rgb);
  if (s <= 0.0 || p.z <= 0.0 || p.w <= 0.0) return 0.0;
  vec3 hue = c.rgb / s;
  vec2 d = (uv - p.xy) * uSize / uSize.y;
  float r2 = dot(d / p.zw, d / p.zw);
  if (r2 >= 1.0) return 0.0;
  float share;
  if (c.a < 0.5) {
    float q = 1.0 - r2;
    share = min(s * 1.2, 1.0) * q * q / (1.0 + max(2.0, uDark.x) * r2);
    bloom += hue * hue * (0.22 * s * q * q * q * q / (1.0 + 24.0 * r2));
  } else {
    share = s * (1.0 - smoothstep(c.a, 1.0, sqrt(r2)));
  }
  tone += hue * hue * share;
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
  return max(own, mix(sqrt(tone / brightest(tone)), own, left));
}

vec3 overPicture(vec3 rgb) {
  return 1.0 - (1.0 - rgb) * (1.0 - min(bloom, 1.0));
}
