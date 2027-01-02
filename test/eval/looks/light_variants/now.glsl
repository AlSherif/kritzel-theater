// SPDX-License-Identifier: AGPL-3.0-or-later
// Now: the lights added up on the encoded (sRGB) values, clamped by the picture.
vec3 withPracticals(vec3 own, vec2 uv) {
  return own + practical(uP0, uC0, uv) + practical(uP1, uC1, uv) + practical(uP2, uC2, uv)
      + practical(uP3, uC3, uv) + practical(uP4, uC4, uv) + practical(uP5, uC5, uv);
}
