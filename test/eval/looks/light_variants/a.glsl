// SPDX-License-Identifier: AGPL-3.0-or-later
// A: the lights keep their shape and brightness, but add up in linear light (gamma 2: a square in,
// a square root out), with a shoulder that keeps the colour.
float brightest(vec3 c) {
  return max(c.r, max(c.g, c.b));
}

// What the light [p], [c] adds in linear light: as bright as it makes the ambient's [grey] today,
// in its own colour (today the ambient's blue mixes in and turns a warm lamp pink).
vec3 linearLight(vec4 p, vec4 c, vec2 uv, float grey) {
  vec3 lit = practical(p, c, uv);
  float s = brightest(lit);
  if (s <= 0.0) return vec3(0.0);
  vec3 hue = lit / s;
  return hue * hue * (s * (2.0 * grey + s));
}

vec3 withPracticals(vec3 own, vec2 uv) {
  float grey = dot(own, vec3(0.2126, 0.7152, 0.0722));
  vec3 base = own * own;
  vec3 light = base + linearLight(uP0, uC0, uv, grey) + linearLight(uP1, uC1, uv, grey)
      + linearLight(uP2, uC2, uv, grey) + linearLight(uP3, uC3, uv, grey)
      + linearLight(uP4, uC4, uv, grey) + linearLight(uP5, uC5, uv, grey);
  // The shoulder: from 0.8 toward 1 (the drawing as drawn), by the brightest channel.
  float peak = brightest(light);
  float start = max(0.8, brightest(base));
  if (peak > start) light *= (start + 0.2 * (1.0 - exp((start - peak) / 0.2))) / peak;
  return sqrt(max(light, base));
}
