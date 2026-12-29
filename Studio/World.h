#ifndef MALL_WORLD_H
#define MALL_WORLD_H
#include <simd/simd.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef struct {
  simd_float3 foot, up, forward;
} Frame;
typedef struct {
  simd_float3 position, normal;
  simd_float4 color;
} Vertex;
typedef struct {
  int a, b, steps;
  double width, length;
} RouteEdge;
typedef struct {
  RouteEdge edges[12];
  int count;
  Vertex *vertices;
  int size;
} World;
World staircaseMesh(int region);
World generate(unsigned seed);
Frame samplePath(RouteEdge e, float distance);
#ifdef __cplusplus
}
#endif
#endif
