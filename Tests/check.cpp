#include "../Studio/World.h"
#include <cassert>
#include <cstdio>
int main() {
  auto w = generate(2107);
  for (int i = 0; i < w.count; i++) {
    auto e = w.edges[i];
    printf("%d %d %d %.16g %.16g\n", e.a, e.b, e.steps, e.width, e.length);
    auto p = samplePath(e, 0);
    for (int j = 1; j <= 1000; j++) {
      auto q = samplePath(e, e.length * j / 1000);
      assert(simd_distance(q.foot, p.foot) < .04 &&
             simd_distance(q.up, p.up) < .01);
      p = q;
    }
    if (i < 6)
      assert(simd_distance(p.foot, samplePath(w.edges[(i + 1) % 6], 0).foot) <
             .0001);
  }
  free(w.vertices);
}
