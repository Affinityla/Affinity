#version 460 core
// Ritratto vivo (pacchetto Studio 5 Motion): deforma l'illustrazione in 2D per far
// respirare il personaggio, sbattere le palpebre, muovere la bocca e i capelli.
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform vec4 eyes;
uniform vec2 mouth;
uniform vec2 focus;
uniform vec2 energy;
uniform vec2 look;
uniform float t;
uniform float blink;
uniform float talk;
uniform float emotion;
uniform float hair;
uniform float glow;
uniform vec3 tint;
uniform sampler2D tex;

out vec4 fragColor;

float g(vec2 p, vec2 c, vec2 r) {
  vec2 d = (p - c) / r;
  return exp(-dot(d, d) * 2.0);
}

void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
  vec2 p = uv;
  float edge = smoothstep(0.0, 0.09, p.x) * smoothstep(0.0, 0.09, 1.0 - p.x) * smoothstep(0.0, 0.075, p.y) * smoothstep(0.0, 0.07, 1.0 - p.y);
  float head = g(p, focus, vec2(0.31, 0.38));
  float body = g(p, vec2(0.52, 0.67), vec2(0.63, 0.48));
  vec2 d = vec2(sin(t * 1.12) * 0.0025 * body, cos(t * 1.12) * 0.005 * body);
  d += head * (look * 0.007 + vec2(sin(t * 0.67) * 0.003, emotion * 0.005));
  float side = 1.0 - g(p, focus, vec2(0.23, 0.36));
  float hairZone = side * g(p, vec2(0.50, 0.37), vec2(0.72, 0.65));
  d += hair * hairZone * vec2(sin(t * 1.43 + p.y * 8.0) * 0.008, cos(t * 1.18 + p.x * 7.0) * 0.003);
  p -= d * edge;
  vec2 e1 = eyes.xy;
  vec2 e2 = eyes.zw;
  // palpebre: schiaccia in verticale la zona degli occhi
  float b1 = g(p, e1, vec2(0.063, 0.036));
  float b2 = g(p, e2, vec2(0.063, 0.036));
  p.y += (p.y - e1.y) * blink * b1 * 2.35 + (p.y - e2.y) * blink * b2 * 2.35;
  // bocca: si apre in verticale quando parla, gli angoli salgono quando è contento
  float m = g(p, mouth, vec2(0.10, 0.065));
  p.y -= (p.y - mouth.y) * talk * m * 0.47;
  p.y -= talk * m * 0.004;
  float corner = g(p, mouth + vec2(0.042, 0.0), vec2(0.045, 0.045)) + g(p, mouth - vec2(0.042, 0.0), vec2(0.045, 0.045));
  p.y += emotion * corner * 0.006;
  vec4 c = texture(tex, clamp(p, 0.0, 1.0));
  float light = g(uv, energy, vec2(0.19, 0.21)) * glow;
  c.rgb += tint * light * 0.09 * c.a;
  fragColor = c;
}
