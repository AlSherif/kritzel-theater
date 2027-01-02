// SPDX-License-Identifier: AGPL-3.0-or-later
// B: as A, and the lights of a lamp, a candle or a fire fall off as in the 3D engines: a hot core
// and a long soft tail, (1 - r^2)^2 / (1 + 6 r^2), 0 with no slope at the radius. Pitch black
// (uDark.x) has such a falloff already and keeps it.
float brightest(vec3 c) {
  return max(c.r, max(c.g, c.b));
}

vec3 linearLight(vec4 p, vec4 c, vec2 uv, float grey) {
  bool dark = uDark.x > 0.0;
  vec3 lit = dark ? practical(p, c, uv) : c.rgb;
  float s = brightest(lit);
  if (s <= 0.0 || p.z <= 0.0 || p.w <= 0.0) return vec3(0.0);
  vec3 hue = lit / s;
  float full = s * (2.0 * grey + s);
  if (dark) return hue * hue * full;
  vec2 d = (uv - p.xy) * uSize / uSize.y;
  float r2 = dot(d / p.zw, d / p.zw);
  if (r2 >= 1.0) return vec3(0.0);
  float fade;
  if (c.a < 0.5) {
    float q = 1.0 - r2;
    fade = 1.8 * q * q / (1.0 + 6.0 * r2);
  } else {
    fade = 1.0 - smoothstep(c.a, 1.0, sqrt(r2));
    fade *= fade;
  }
  return hue * hue * (full * fade);
}

vec3 withPracticals(vec3 own, vec2 uv) {
  float grey = dot(own, vec3(0.2126, 0.7152, 0.0722));
  vec3 base = own * own;
  vec3 light = base + linearLight(uP0, uC0, uv, grey) + linearLight(uP1, uC1, uv, grey)
      + linearLight(uP2, uC2, uv, grey) + linearLight(uP3, uC3, uv, grey)
      + linearLight(uP4, uC4, uv, grey) + linearLight(uP5, uC5, uv, grey);
  float peak = brightest(light);
  float start = max(0.8, brightest(base));
  if (peak > start) light *= (start + 0.2 * (1.0 - exp((start - peak) / 0.2))) / peak;
  return sqrt(max(light, base));
}
