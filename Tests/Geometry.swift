import simd

@main struct GeometryChecks {
  static func main() {
    for (s, n) in zip(Archimedean.allCases, [12, 12, 24, 24, 24, 48, 24, 30, 60, 60, 60, 120, 60]) {
      let v = s.vertices
      let edges = v.dropFirst().map { distance(v[0], $0) }
      print(s, v.count, edges.filter { abs($0 - edges.min()!) < 0.0001 }.count)
      precondition(v.count == n && v.allSatisfy { abs(length($0) - 1) < 0.0001 })
      precondition(edges.filter { abs($0 - edges.min()!) < 0.0001 }.count >= 3)
    }
    for (i, count) in [1, 8, 29, 85].enumerated() {
      precondition(Heptagon.neighborhood(i).count == count)
    }
    for i in 0..<7 {
      let m = Heptagon.across(i)
      precondition(distance(m * Heptagon.corner(i), Heptagon.corner(i - 1)) < 0.0001)
      precondition(distance(m * m[2], Heptagon.origin) < 0.0001)
    }
    let g = Compass(depth: 2)
    precondition(g.polygon().count == 5 && g.flower.count == 19 && g.metatron.count == 78)
    precondition(
      g.tesseract(0.7).count == 32 && g.penrose.count == 50
        && g.fractal(east, south, .zero).count == 9)
    precondition(abs(distance(g.vesica()[0], g.vesica()[1]) - sqrt(3)) < 0.0001)
    precondition(distance(g.surface(.mobius, 0, 1), g.surface(.mobius, 2 * .pi, -1)) < 0.0001)
    precondition(
      distance(g.surface(.kleinImmersion, 0, 1), g.surface(.kleinImmersion, 2 * .pi, -1)) < 0.0001)
    precondition(g.fibonacci.allSatisfy { abs(length($0) - 1) < 0.0001 })
  }
}
