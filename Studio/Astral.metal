#include <metal_stdlib>
using namespace metal;
struct Vertex {
  float3 position, normal;
  float4 color;
};
struct Camera {
  float4 eye, right, up, forward, light, motion;
};
struct Out {
  float4 clip [[position]];
  float3 point, normal;
  float4 color;
  float instance [[flat]];
};
vertex Out project(uint instance [[instance_id]], uint i [[vertex_id]],
                   device const Vertex *mesh [[buffer(0)]],
                   constant Camera &c [[buffer(1)]]) {
  Vertex v = mesh[i];
  // The moving treads circulate inside a fixed step envelope.
  if (v.color.w >= 3) {
    float travel = 7.4 / 14;
    v.position.z -= c.motion.x * travel;
    v.position.y += c.motion.x * .17;
    v.color.w = v.color.w == 4 ? 1 : 0;
  }
  float3 display = v.position;
  if (instance > 0)
    display.xz = float2(-18, 16) - display.xz;
  float3 p = display - c.eye.xyz;
  float z = dot(p, c.forward.xyz);
  return {float4(dot(p, c.right.xyz) * c.right.w, dot(p, c.up.xyz) * c.up.w,
                 (z - .05) * 1.0002273, z),
          v.position, v.normal, v.color, float(instance)};
}
fragment float4 surface(Out in [[stage_in]], constant Camera &c [[buffer(1)]]) {
  float3 p = in.point, n = in.normal, eye = c.eye.xyz;
  // Draw the paired shop through the same aperture used by physics.
  if (c.motion.y > 0) {
    float3 display = p;
    if (in.instance > 0)
      display.xz = float2(-18, 16) - p.xz;
    bool through = false;
    if (display.z > 8 && eye.z <= 8) {
      float3 hit = mix(eye, display, (8 - eye.z) / (display.z - eye.z));
      through =
          abs(hit.x - c.motion.y * -1) < 1.36 && hit.y >= -16 && hit.y <= -12.8;
    }
    if (through != (in.instance > 0))
      discard_fragment();
    if (in.instance > 0)
      eye.xz = float2(-18, 16) - eye.xz;
  }
  float3 d = normalize(p - eye);
  float3 base = in.color.rgb;
  if (in.color.w < 0) {
    float3 grid = abs(fract(p + .5) - .5) + abs(n);
    float line = min(grid.x, min(grid.y, grid.z));
    base *= mix(.74, 1., smoothstep(.003, .016, line));
  }
  if (in.color.w < 0) {
    float grain = fract(
        sin(dot(floor(p * 100), float3(12.9898, 78.23, 37.719))) * 43758.5453);
    base *= .96 + .075 * grain;
  }
  float diffuse = saturate(dot(n, normalize(float3(7, 14, 5))));
  float3 rgb = base * (.69 + .39 * diffuse) * float3(1.09, .96, 1.02);
  rgb += float3(.19, .063, .11) * saturate(1. - length(p) / 24.);
  if (in.color.w < 0) {
    float3 ray = reflect(d, n);
    float along = max(0., dot(-p, ray));
    float radius = length(p + along * ray);
    rgb += float3(1, .45, .16) * (.4 * exp(-radius * .6) +
                                  .32 * (1. - smoothstep(1.25, 1.55, radius)));
    rgb = mix(rgb, float3(.32, .28, .5), .32 * pow(1. - abs(dot(d, n)), 3.));
  }
  float3 lightDelta = p - float3(0, -14.67, 0);
  lightDelta.xz = abs(lightDelta.xz) - 3.46;
  rgb +=
      float3(.035, .24, .23) / (1. + dot(lightDelta, lightDelta)) * c.light.y;
  if (in.color.w == 1)
    rgb = base * 1.28 * c.light.y;
  float dist = length(p - eye);
  rgb = mix(rgb, float3(.28, .23, .44), 1 - exp(-.0004 * dist * dist));
  if (in.color.w == 2)
    rgb = mix(float3(1, .46, .24), float3(1.25, 1.03, .76),
              smoothstep(-.65, .95, p.y));
  float t = -dot(eye, d);
  float r = length(eye + d * t);
  if (t > 0 && dist > t - 1.5)
    rgb += c.light.z * float3(1, .27, .08) *
           (.42 * exp(-max(0., r - 1.37) * 1.75) + .19 * exp(-r * .39));
  return float4(rgb * c.light.x, 1);
}
