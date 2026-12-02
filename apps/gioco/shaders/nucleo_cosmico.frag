#version 460 core
#include <flutter/runtime_effect.glsl>
uniform vec2 uSize;
uniform float uTime;
uniform float uPower;
uniform vec3 uColor;
out vec4 fragColor;

// Overlay premoltiplicato, senza texture o dipendenze esterne.
void main() {
  vec2 p = (FlutterFragCoord().xy - uSize * 0.5) / min(uSize.x, uSize.y);
  float r = length(p);
  float a = atan(p.y, p.x + 0.00001);
  float t = uTime;
  float wave = 0.012 * sin(a * 5.0 + t * 1.4) + 0.008 * sin(a * 9.0 - t);
  float ring = exp(-abs(r - 0.39 - wave) * 100.0);
  float halo = exp(-abs(r - 0.39) * 23.0);
  float fil = pow(0.5 + 0.5 * sin(a * 12.0 + sin(r * 35.0 - t) * 1.8 + t), 9.0);
  float belt = smoothstep(0.30, 0.38, r) * (1.0 - smoothstep(0.43, 0.49, r));
  float outer = exp(-abs(r - 0.465 - 0.007 * sin(a * 3.0 - t)) * 150.0);
  float alpha = clamp((ring * 0.55 + halo * 0.17 + fil * belt * 0.52 + outer * 0.18) * (0.50 + uPower * 0.48), 0.0, 0.85);
  vec3 rgb = mix(uColor, vec3(0.94, 0.97, 1.0), clamp(ring * 0.65 + fil * 0.4, 0.0, 1.0));
  fragColor = vec4(rgb * alpha, alpha);
}
