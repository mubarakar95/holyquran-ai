#version 460 core
#include <flutter/runtime_effect.glsl>

// The page: four colours melting into each other, folded like silk.

precision highp float;

uniform vec2 uSize;
uniform float uTime;
uniform float uScroll;
// Fully there above x, gone below y. Both 0 for the whole page.
uniform vec2 uFade;
uniform float uSilk;
uniform vec3 uA;
uniform vec3 uB;
uniform vec3 uC;
uniform vec3 uD;

out vec4 fragColor;

void main() {
  vec2 p = FlutterFragCoord().xy;
  float tall = uSize.y / uSize.x;
  vec2 q = p / uSize.x;
  q.y += uScroll;
  float t = uTime * 0.11;

  q += 0.20 * vec2(sin(q.y * 2.1 + t * 1.7), sin(q.x * 2.6 - t * 1.3));
  q += 0.08 * vec2(sin(q.y * 4.6 - t * 2.1), sin(q.x * 3.9 + t * 1.6));

  vec2 a = q - vec2(0.05 + 0.14 * sin(t), 0.02);
  vec2 b = q - vec2(1.00, tall * 0.30 + 0.12 * cos(t * 1.2));
  vec2 c = q - vec2(0.04 + 0.12 * cos(t * 0.8), tall * 0.64);
  vec2 d = q - vec2(0.92, tall * 0.98 + 0.10 * sin(t * 1.4));
  float wa = exp(-dot(a, a) * 1.9) + 1e-5;
  float wb = exp(-dot(b, b) * 1.9) + 1e-5;
  float wc = exp(-dot(c, c) * 1.9) + 1e-5;
  float wd = exp(-dot(d, d) * 1.9) + 1e-5;
  vec3 col = (uA * wa + uB * wb + uC * wc + uD * wd) / (wa + wb + wc + wd);

  // Light along the folds.
  float fold = q.x * 1.3 + q.y * 0.8 + 0.30 * sin(q.y * 1.7 + t) + 0.12 * sin(q.x * 5.0 - t * 1.5);
  float ridge = 0.5 + 0.5 * sin(fold * 6.0);
  col += uSilk * (ridge * ridge * ridge - 0.25);

  // Grain, so that the gradient never bands.
  col += (fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) * 0.014;

  float seen = uFade.y > 0.0 ? 1.0 - smoothstep(uFade.x, uFade.y, p.y) : 1.0;
  fragColor = vec4(clamp(col, 0.0, 1.0) * seen, seen);
}
