#include <metal_stdlib>
using namespace metal;
struct Vertex {
  float3 position, normal;
  float4 color;
};
struct Camera {
  float4 eye, right, up, forward, light;
};
struct Out {
  float4 clip [[position]];
  float3 point, normal;
  float4 color;
};
vertex Out project(uint i [[vertex_id]],
                   device const Vertex *mesh [[buffer(0)]],
                   constant Camera &c [[buffer(1)]]) {
  Vertex v = mesh[i];
  float3 p = v.position - c.eye.xyz;
  float z = dot(p, c.forward.xyz);
  return {float4(dot(p, c.right.xyz) * c.right.w, dot(p, c.up.xyz) * c.up.w,
                 (z - .05) * 1.0002273, z),
          v.position, v.normal, v.color};
}
fragment float4 surface(Out in [[stage_in]], constant Camera &c [[buffer(1)]]) {
  float3 p = in.point, n = in.normal, d = normalize(p - c.eye.xyz);
  float3 base = in.color.rgb;
  if (in.color.w < 0) {
    float3 grid = abs(fract(p + .5) - .5) + abs(n);
    float line = min(grid.x, min(grid.y, grid.z));
    base *= mix(.74, 1., smoothstep(.003, .016, line));
  }
  float diffuse = saturate(dot(n, normalize(float3(7, 14, 5))));
  float3 rgb = base * (.69 + .39 * diffuse) * float3(1.09, .96, 1.02);
  rgb += float3(.19, .063, .11) * saturate(1. - length(p) / 24.);
  if (in.color.w == 1)
    rgb = base * 1.28 * c.light.y;
  float dist = length(p - c.eye.xyz);
  rgb = mix(rgb, float3(.28, .23, .44), 1 - exp(-.0004 * dist * dist));
  if (in.color.w == 2)
    rgb = mix(float3(1, .46, .24), float3(1.25, 1.03, .76),
              smoothstep(-.65, .95, p.y));
  float t = -dot(c.eye.xyz, d);
  float r = length(c.eye.xyz + d * t);
  if (t > 0 && dist > t - 1.5)
    rgb += c.light.z * float3(1, .27, .08) *
           (.42 * exp(-max(0., r - 1.37) * 1.75) + .19 * exp(-r * .39));
  return float4(rgb * c.light.x, 1);
}
