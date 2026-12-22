#version 460 core
#include <flutter/runtime_effect.glsl>

// A pane of coloured glass with a light behind it. Something dark stands in
// front of the light, so that it shows as a corona.

precision highp float;

uniform vec2 uSize;
uniform float uTime;
uniform vec2 uTouch;
uniform float uPress;
// Middle and half size of what is dark. No width, no light.
uniform vec4 uHeart;
uniform float uSpread;
uniform float uRadius;
uniform float uAlpha;
uniform vec3 uEdge;
uniform vec3 uShift;
uniform vec3 uMid;
uniform vec3 uGlow;
uniform vec3 uCore;

out vec4 fragColor;

float box(vec2 p, vec2 b, float r) {
  vec2 q = abs(p) - b + r;
  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

vec3 screen(vec3 under, vec3 light) { return 1.0 - (1.0 - under) * (1.0 - light); }

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec2 uv = p / uSize;
  float t = uTime * 0.5;

  float way = uv.x * 0.45 + uv.y * 0.75 + 0.14 * sin(uv.y * 3.4 + t * 0.9) + 0.12 * sin(uv.x * 4.2 - t * 0.7);
  vec3 col = mix(uShift, uEdge, smoothstep(0.05, 0.85, way));
  // Daylight on the near corner.
  vec2 corner = (p - vec2(uSize.x * 0.1, 0.0)) / max(uSpread, 1.0);
  col = screen(col, vec3(0.42) * exp(-dot(corner, corner) * 2.4));

  if (uHeart.z > 0.0) {
    // The light leans to a finger.
    vec2 middle = uHeart.xy + clamp(uTouch - uHeart.xy, -uSpread * 0.6, uSpread * 0.6) * 0.30 * uPress;
    vec2 q = (p - middle) / uSpread;
    vec2 k = q + 0.017 * vec2(sin(q.y * 8.0 + t * 1.3) + 0.6 * sin(q.x * 11.0 - t),
                              sin(q.x * 7.0 - t * 1.1) + 0.6 * sin(q.y * 9.0 + t * 0.9));
    vec2 b = uHeart.zw / uSpread;
    float d = box(k, b, min(b.x, b.y) * 0.9) - 0.012 * sin(t * 1.3) - 0.05 * uPress;
    float out_ = max(d, 0.0);

    col = mix(col, uMid, 0.62 * exp(-out_ * 7.5));
    col = mix(col, uMid, 0.96 * smoothstep(0.21, 0.04, d));

    // The corona, brighter on the side the light has come round to.
    float turn = atan(q.y / (b.y + 0.16), q.x / (b.x + 0.16));
    float side = 0.5 + 0.5 * cos(turn - t * 0.55 + 2.2);
    float ring = exp(-pow((d - 0.055) / 0.052, 2.0));
    col = screen(col, uGlow * ring * (0.14 + 0.72 * side * side + 0.25 * uPress));
    float rays = 0.5 + 0.5 * sin(turn * 7.0 + 2.0 * sin(turn * 3.0 - t * 0.8) + t * 0.6);
    col = screen(col, uGlow * rays * 0.12 * exp(-pow((d - 0.16) / 0.10, 2.0)));

    col = mix(col, uCore, smoothstep(0.035, -0.085, d));
  }

  // A sheen that crosses now and then.
  float across = uv.x + uv.y * 0.45;
  float at = mix(-0.8, 3.2, fract(uTime * 0.055 + uSize.x * 0.0013));
  col = screen(col, vec3(0.13) * exp(-pow((across - at) / 0.13, 2.0)));

  // The bevel: white where light falls on it, its own colour where it leaves.
  float in_ = max(-box(p - uSize * 0.5, uSize * 0.5, min(uRadius, min(uSize.x, uSize.y) * 0.5)), 0.0);
  float lit = 1.0 - smoothstep(0.0, 1.1, uv.x * 0.5 + uv.y);
  col = screen(col, vec3(0.50) * lit * exp(-in_ / 5.0));
  col = mix(col, screen(uMid, uGlow * 0.45), 0.42 * smoothstep(0.35, 1.0, uv.y * 0.75 + uv.x * 0.25) * exp(-in_ / 9.0));

  col += (fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) * 0.026;
  fragColor = vec4(clamp(col, 0.0, 1.0) * uAlpha, uAlpha);
}
