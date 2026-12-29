#include "World.h"
#include <algorithm>
#include <cmath>
#include <vector>
using V = simd_float3;
using namespace simd;
constexpr float pi = M_PI, run = 11.4f, bend = 4.6f, arc = bend * pi / 2;
constexpr V axes[] = {{0, -1, 0}, {0, 1, 0}, {1, 0, 0},
                      {-1, 0, 0}, {0, 0, 1}, {0, 0, -1}};
constexpr int ink = 0x322744, jade = 0x185761, gold = 0xcf955f, rose = 0xc37980,
              stone = 0xeedbcc, tile = 0xe2d5cc, bulb = 0x1ffdf98;
constexpr int glow[] = {0x168ede2, 0x1ffae75, 0x1ff86b2,
                        0x1b79aff, 0x1ffda86, 0x175bcff};
// Relativity world.js, with the unsigned LCG from src/model.js.
struct Generator {
  unsigned state;
  double random() {
    state = 1664525u * state + 1013904223u;
    return state / 4294967296.;
  }
  template <class T> void shuffle(T &a) {
    for (int i = int(a.size()) - 1; i > 0; i--)
      std::swap(a[i], a[int(random() * (i + 1))]);
  }
  std::vector<int> order{0};
  bool cycle() {
    int last = order.back();
    if (order.size() == 6)
      return !dot(axes[last], axes[0]);
    std::vector<int> choices{1, 2, 3, 4, 5};
    shuffle(choices);
    for (int i : choices)
      if (!dot(axes[last], axes[i]) &&
          std::find(order.begin(), order.end(), i) == order.end()) {
        order.push_back(i);
        if (cycle())
          return true;
        order.pop_back();
      }
    return false;
  }
};
Frame samplePath(RouteEdge e, float s) {
  V a = axes[e.a], b = axes[e.b];
  float rise = e.steps * .17f, t = std::clamp((s - run) / bend, 0.f, pi / 2);
  V u = -a * cosf(t) - b * sinf(t), f = b * cosf(t) - a * sinf(t);
  V p = s <= run ? a * (16 - rise * std::max(0.f, (s - 4) / (run - 4))) + b * s
        : s <= run + arc ? a * (run - rise) + b * run - u * bend
                         : b * 16 + a * float(e.length - s);
  return {p, u, f};
}
struct Mesh {
  std::vector<Vertex> v;
  void quad(int c, V a, V b, V d, V e) {
    V n = normalize(cross(b - a, d - a));
    simd_float4 rgb = {float((c >> 16) & 255) / 255,
                       float((c >> 8) & 255) / 255, float(c & 255) / 255,
                       c == tile ? -1.f : float(c >> 24)};
    for (V p : {a, b, d, a, d, e})
      v.push_back({p, n, rgb});
  }
  void box(Frame t, int c, float x, float y, float z, float w, float h,
           float l) {
    V r = cross(t.forward, t.up), o = t.foot + r * x + t.up * y - t.forward * z;
    V axis[] = {r * (w / 2), t.up * (h / 2), -t.forward * (l / 2)};
    for (int i = 0; i < 3; i++)
      for (float s : {-1.f, 1.f}) {
        V p = o + axis[i] * s, u = axis[(i + 1) % 3] * s, b = axis[(i + 2) % 3];
        quad(c, p - u - b, p + u - b, p + u + b, p - u + b);
      }
  }
  void line(int c, V a, V b, V up, float size) {
    V f = normalize(b - a);
    box({(a + b) * .5f, normalize(up - f * dot(f, up)), f}, c, 0, 0, 0, size,
        size, length(b - a) + size * .3f);
  }
  void ring(int c, V p, V u, V b, float radius, float width, int count = 80,
            float angle = 2 * pi) {
    V last = p + radius * u;
    for (int i = 1; i <= count; i++) {
      float t = i * angle / count;
      V next = p + radius * (cosf(t) * u + sinf(t) * b);
      line(c, last, next, cross(u, b), width);
      last = next;
    }
  }
  void ball(int c, V p, float radius, int n) {
    auto at = [&](int i, int j) {
      float a = pi * i / n - pi / 2, b = pi * j / n;
      return p + radius * V{cosf(a) * cosf(b), sinf(a), cosf(a) * sinf(b)};
    };
    for (int i = 0; i < n; i++)
      for (int j = 0; j < 2 * n; j++)
        quad(c, at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1));
  }
  // scene.js court platforms, walls and recessed galleries
  void court(int i, bool connected[]) {
    V a = axes[i], f = axes[i < 2 ? 2 : 0], r = cross(f, -a);
    Frame t = {a * 16, -a, f};
    box(t, ink, 0, -.42, 0, 8.05, .66, 8.05);
    box(t, tile, 0, -.05, 0, 8, .1, 8);
    for (float rad : {1.65f, 1.83f, 3.46f})
      ring(rad < 1.7 ? glow[i] : gold, t.foot - a * .018f, r, f, rad, .044);
    for (float x : {-3.46f, 3.46f})
      for (float z : {-3.46f, 3.46f}) {
        box(t, ink, x, .49, z, .72, .98, .72);
        box(t, gold, x, 1, z, .8, .08, .8);
        ball(glow[i], t.foot + r * x - f * z - a * 1.33f, .27, 8);
      }
    for (int j = 0; j < 6; j++)
      if (!dot(a, axes[j]) && !connected[j] && !(i == 0 && j == 3)) {
        Frame wall = {t.foot, -a, axes[j]};
        box(wall, jade, 0, 1.8, -3.98, 6, 3.6, .24);
        box(wall, ink, 0, 2.9, -3.84, 4, .67, .04);
        for (int n = -5; n <= 5; n++)
          box(wall, n % 2 ? gold : glow[i], n * .45, 1.2, -3.79, .055, 2, .06);
      }
    t.foot = a * 22;
    box(t, jade, 0, -.46, 0, 41, .74, 41);
    for (int j = -4; j <= 4; j++) {
      box(t, gold, 4 * j, -.06, 0, .09, .035, 40);
      box(t, gold, 0, -.06, 4 * j, 40, .035, .09);
    }
    for (float s : {-1.f, 1.f}) {
      float z = s * 16;
      box(t, ink, 0, 3.15, z + s * .76, 39, 6.3, .26);
      box(t, rose, 0, 6.3, z, 39, .65, 2.8);
      box(t, gold, 0, 5.9, z - s * 1.4, 39, .14, .2);
      box(t, glow[i], 0, 6.32, z - s * 1.42, 39, .065, .09);
      for (int j = -4; j <= 4; j++) {
        float x = j * 4.25;
        V center = t.foot + r * x - a * 3.33f - f * z;
        ring(stone, center, r, -a, 1.94, .34, 20, pi);
        ring(glow[i], center, r, -a, 1.7, .065, 20, pi);
        box(t, ink, x, 1.68, z, 3.73, 3.36, .18);
        for (int q = -1; q <= 1; q++)
          box(t, q ? gold : bulb, x + q * .8, 1.5, z - s * .16, .06, 2.7, .06);
        box(t, stone, x - 2.125, 1.8, z, .46, 3.6, .46);
        for (float y : {.3f, 3.34f})
          box(t, gold, x - 2.125, y, z, .68, .31, .68);
        box(t, jade, x, 6.9, z, 4.12, .7, .25);
        box(t, gold, x, 7.32, z, 4.25, .105, .26);
      }
    }
  }
  // Five-row enamel marquee lettering, laid out in the local wall frame.
  void sign(Frame t, const char *word, int c, float x, float y, float z,
            float unit) {
    const int glyphs[] = {
        0x2bed, 0x6bae, 0x3923, 0x6b6e, 0x79a7, 0x79a4, 0x396b, 0x5bed, 0x7497,
        0x126a, 0x5bad, 0x4927, 0x5fed, 0x5f6d, 0x7b6f, 0x6ba4, 0x7b7b, 0x6bad,
        0x388e, 0x7492, 0x5b6f, 0x5b6a, 0x5bfd, 0x5aad, 0x5a92, 0x72a7};
    float start = x - (strlen(word) * 4.f - 2) * unit * .5f;
    for (int k = 0; word[k]; k++)
      for (int i = 0; i < 15; i++)
        if (glyphs[word[k] - 'A'] & (1 << (14 - i)))
          box(t, c, start + (4 * k + i % 3) * unit, y + (2 - i / 3) * unit, z,
              unit * .95, unit * .95, .012);
  }
  void gallery() {
    Frame t = {{0, -16, 0}, {0, 1, 0}, {0, 0, -1}};
    box(t, tile, -9.5, -.13, 0, 11, .26, 5);
    box(t, ink, -14.9, 1.7, 0, .2, 3.5, 5);
    for (float y : {.04f, 1.04f}) {
      box(t, gold, -12.7, y, -2.44, 4.6, .07, .07);
      box(t, gold, -5.8, y, -2.44, 3.6, .07, .07);
    }
    for (int i = 0; i < 12; i++)
      if (abs(5 - i) > 1)
        box(t, gold, -4 - i, .51, -2.44, .045, 1, .045);
    // The record shop faces the two linked bookshops.
    box(t, tile, -9, -.13, -5, 5, .26, 5);
    box(t, ink, -9, 3.45, -5, 5, .24, 5);
    box(t, jade, -9, 1.7, -7.45, 5, 3.5, .14);
    for (float s : {-1.f, 1.f}) {
      box(t, ink, -9 + s * 2.45, 1.7, -5, .15, 3.45, 5);
      box(t, rose, -9 + s * 1.94, 1.4, -2.55, 1.1, 2.8, .12);
      box(t, glow[4], -9 + s * 1.37, 1.37, -2.44, .055, 2.75, .045);
      for (int j = 0; j < 4; j++) {
        float z = -3.45 - j;
        box(t, gold, -9 + s * 2.28, 1.45, z, .16, 2.35, .97);
        ring(glow[j], {-9 + s * 2.15f, -14.22f, z}, {0, 1, 0}, {0, 0, 1}, .38,
             .07, 24);
      }
    }
    box(t, ink, -9, 3, -2.5, 5, .65, .26);
    box(t, bulb, -9, 3.26, -5, 2.8, .08, .12);
    for (float rad : {.22f, .46f, .68f, 1.f})
      ring(glow[4], {-9, -14.34, -7.32}, {1, 0, 0}, {0, 1, 0}, rad, .045, 48);
    sign(t, "VINYL", glow[4], -9, 3, -2.345, .075);
    for (float x : {-6.f, -12.f}) {
      int neon = x == -6 ? glow[0] : glow[2];
      box(t, tile, x, -.13, 5.25, 5.1, .26, 5.5);
      box(t, ink, x, 3.61, 5.25, 5.1, .18, 5.5);
      for (float s : {-1.f, 1.f}) {
        box(t, jade, x + s * 2.5, 1.75, 5.25, .17, 3.5, 5.5);
        for (float z : {2.55f, 6.96f}) {
          box(t, ink, x + s * 1.96, 1.75, z, 1.18, 3.5, .16);
          box(t, gold, x + s * 1.38, 1.55, z - .11, .09, 3.1, .08);
          for (int j = 0; j < 5; j++)
            box(t, neon, x + s * 1.96, .6 + j * .43, z - .09, .84, .035, .04);
        }
        box(t, neon, x + s * 1.36, 1.6, 7.96, .07, 3.2, .08);
        for (int j = 0; j < 3; j++) {
          box(t, rose, x + s * 2.39, .7 + j * .76, 4.8, .14, .05, 3.5);
          for (int k = 0; k < 10; k++)
            box(t, (k + j) % 3 ? gold : neon, x + s * 2.35, .94 + j * .76,
                3.3 + k * .31, .11, .4, .16);
        }
      }
      box(t, ink, x, 3.12, 2.55, 5.1, .8, .26);
      box(t, neon, x, 2.75, 2.39, 4.98, .04, .04);
      sign({t.foot, t.up, -t.forward}, x == -6 ? "IRIS" : "ECHO", neon, -x, 3.1,
           -2.39, .08);
      ring(neon, {x + 1.5f, -12.85, 2.39}, {1, 0, 0}, {0, 1, 0}, .26, .052, 28);
      for (float z : {3.4f, 5.4f, 7.4f})
        box(t, bulb, x, 3.47, z, 2.6, .05, .12);
      box(t, neon, x, .016, 7.96, 2.7, .02, .08);
      box(t, neon, x, 3.2, 7.96, 2.7, .08, .08);
    }
    box(t, ink, -9, 1.7, 2.55, 1.1, 3.5, .18);
  }
  void flight(RouteEdge e) {
    float w = e.width, rise = .17f * e.steps, step = (run - 4) / e.steps;
    int light = glow[e.b];
    Frame start = samplePath(e, 0);
    for (int k = 0; k < e.steps; k++) {
      float y = (k + 1) * .17, z = -4 - (k + .5) * step;
      box(start, e.a == 0 && e.b == 5 ? 0x3eedbcc : stone, 0, y - .25, z, w, .5,
          step + .002);
      box(start, e.a == 0 && e.b == 5 ? 0x475bcff : (k % 3 ? gold : light), 0,
          y - .045, z + step / 2 + .006, w, .05, .018);
    }
    for (int k = 0; k < 30; k++) {
      Frame t = samplePath(e, run + arc * (k + .5) / 30);
      box(t, ink, 0, -.17, 0, w, .34, arc / 30 + .026);
      box(t, k % 5 ? gold : light, 0, .004, 0, w, .008, .035);
    }
    Frame end = {axes[e.b] * 16, -axes[e.b], axes[e.a]};
    float len = run - rise - 4, mid = -4 - len / 2;
    box(end, tile, 0, -.2, mid, w + 2.4, .4, len + .025);
    for (float s : {-1.f, 1.f}) {
      V last{};
      for (int k = 0; k <= e.steps + 30; k++) {
        Frame t = samplePath(e, k <= e.steps ? 4 + k * step
                                             : run + arc * (k - e.steps) / 30);
        V base = t.foot + cross(t.forward, t.up) * s * (w / 2 - .065f),
          top = base + t.up * .98f;
        if (k % 2 == 0 || k == e.steps + 30)
          line(gold, base - t.up * .12f, top, t.forward, .064);
        if (k)
          line(light, last, top, t.up, .08);
        last = top;
      }
      float x = s * (w / 2 + .94);
      box(end, jade, x, 1.67, mid, .24, 3.34, len);
      for (int k = 0; k < 2; k++) {
        float z = -4 - len * (k + .5) / 2;
        box(end, ink, x - s * .14, 2.86, z, .04, .46, len / 2 - .18);
        for (int n = -2; n <= 2; n++)
          box(end, n % 2 ? ink : gold, x - s * .18, 1.31, z + n * len / 9, .12,
              2.48, .055);
        for (int n = -1; n <= 1; n++)
          box(end, k ? rose : stone, x - s * .15, 1.35, z + n * len / 6, .04,
              2.1, len / 7);
        box(end, light, x - s * .27, .23, z, .08, .09, len / 2);
      }
      for (float z : {-4.22f, -4 - len + .25f}) {
        float px = s * (w / 2 + .36);
        box(end, stone, px, 1.76, z, .32, 3.52, .32);
        for (float y : {.21f, 3.32f})
          box(end, gold, px, y, z, .48, .19, .48);
      }
      box(end, gold, s * (w / 2 + .28), 3.6, mid, .21, .22, len);
      box(start, gold, s * (w / 2 - .05), rise + 1.46, -run + .22, .14, 3.92,
          .14);
    }
    for (int k = 0; k < 4; k++)
      box(end, k % 2 ? light : bulb, 0, 3.46, -4 - len * (k + .5) / 4, w + .6,
          .06, .12);
    const char *names[] = {"IRIS",   "SOLSTICE", "OPAL",
                           "VESPER", "ORION",    "LYRA"};
    sign(start, names[e.b], light, 0, rise + 3.42, -run + .36, .078);
    box(start, ink, 0, rise + 3.42, -run + .22, w + .24, .69, .24);
  }
};
World generate(unsigned seed) {
  Generator g{seed};
  g.cycle();
  World world{};
  bool linked[6][6] = {};
  auto join = [&](int a, int b) {
    int steps = 11 + int(g.random() * 6);
    world.edges[world.count++] = {a, b, steps, 3.25 + g.random() * .6,
                                  22.8 + M_PI * 2.3 - steps * .17};
    linked[a][b] = linked[b][a] = true;
  };
  for (int i = 0; i < 6; i++)
    join(g.order[i], g.order[(i + 1) % 6]);
  std::vector<std::pair<int, int>> extra;
  for (int a = 0; a < 6; a++)
    for (int b = a + 1; b < 6; b++)
      if (!dot(axes[a], axes[b]) && !linked[a][b])
        extra.emplace_back(a, b);
  g.shuffle(extra);
  int n = 2 + int(g.random() * 4);
  for (int i = 0; i < n; i++) {
    auto [a, b] = extra[i];
    if (g.random() < .5)
      join(a, b);
    else
      join(b, a);
  }
  Mesh m;
  for (int i = 0; i < 6; i++)
    m.court(i, linked[i]);
  for (int i = 0; i < world.count; i++)
    m.flight(world.edges[i]);
  m.gallery();
  m.ball(0x2ff9b60, V{}, 1.37, 36);
  for (int i = 0; i < 4; i++) {
    float y = i * .21f;
    V u = {cosf(y), sinf(y) * sinf(1.15), -sinf(y) * cosf(1.15)},
      v = {0, cosf(1.15), sinf(1.15)};
    m.ring(i % 2 ? bulb : 0x19bffff, V{}, u, v, 2.4 + i * .4, i ? .05 : .126,
           100);
  }
  world.size = static_cast<int>(m.v.size());
  world.vertices = (Vertex *)malloc(world.size * sizeof(Vertex));
  memcpy(world.vertices, m.v.data(), world.size * sizeof(Vertex));
  return world;
}
