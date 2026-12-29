import Foundation
import simd

// These are constructions in a unit chart. Only a validated plan can turn
// them into collision surfaces. The xz plane is the drawing plane.
enum Solid: String, CaseIterable, Codable {
  case tetrahedron, cube, octahedron, dodecahedron, icosahedron
  var normals: [V] {
    let signs: [Float] = [-1, 1]
    var corners = [V]()
    for x in signs { for y in signs { for z in signs { corners.append(V(x, y, z)) } } }
    switch self {
    case .tetrahedron: return corners.filter { $0.x * $0.y * $0.z > 0 }.map(normalize)
    case .cube: return [east, -east, zenith, -zenith, south, -south]
    case .octahedron: return corners.map(normalize)
    case .dodecahedron, .icosahedron:
      let phi = Compass.phi
      var result = self == .icosahedron ? corners : []
      for x in signs {
        for y in signs {
          let a = self == .icosahedron ? x / phi : x
          let b = y * phi
          result += [V(0, a, b), V(a, b, 0), V(b, 0, a)]
        }
      }
      return result.map(normalize)
    }
  }
}

// Uniform solids from a spherical Coxeter triangle. Ringed mirrors
// have equal distance to the seed. For snubs retain even reflections
// and require equal distances under all three pair rotations.
enum Archimedean: CaseIterable {
  case truncatedTetrahedron, cuboctahedron, truncatedCube, truncatedOctahedron
  case rhombicuboctahedron, truncatedCuboctahedron, snubCube
  case icosidodecahedron, truncatedDodecahedron, truncatedIcosahedron
  case rhombicosidodecahedron, truncatedIcosidodecahedron, snubDodecahedron
  var vertices: [V] {
    let (p, mask) = [
      (3, 3), (4, 2), (4, 3), (4, 6), (4, 5), (4, 7), (4, 0),
      (5, 2), (5, 3), (5, 6), (5, 5), (5, 7), (5, 0),
    ][Self.allCases.firstIndex(of: self)!]
    let c = cos(Float.pi / Float(p))
    let z = sqrt(0.75 - c * c)
    let mirrors = [east, V(-c, -0.5, z), zenith]
    let inverse = simd_float3x3(columns: (mirrors[0], mirrors[1], mirrors[2])).transpose.inverse
    var distances = V(mask & 1 == 0 ? 0 : 1, mask & 2 == 0 ? 0 : 1, mask & 4 == 0 ? 0 : 1)
    if mask == 0 {
      // Pair displacement squared / 4 = di² + dj² - 2 ni·nj di dj.
      var low: Float = 0
      var high: Float = 1
      for _ in 0..<24 {
        let t = (low + high) / 2
        let x = sqrt(1 - (1 - c * c) * t * t) - c * t
        let y = sqrt(1 - 0.75 * t * t) - 0.5 * t
        distances = V(x, t, y)
        if x * x + y * y > 1 { low = t } else { high = t }
      }
    }
    var cloud = [normalize(inverse * distances)]
    var even = [true]
    var i = 0
    while i < cloud.count && cloud.count <= 120 {
      for n in mirrors {
        let v = cloud[i] - 2 * dot(cloud[i], n) * n
        if !cloud.contains(where: { distance_squared($0, v) < 1e-8 }) {
          cloud.append(v)
          even.append(!even[i])
        }
      }
      i += 1
    }
    return cloud.indices.compactMap { mask != 0 || even[$0] ? cloud[$0] : nil }
  }
}

struct Compass {
  static let phi: Float = (1 + sqrt(5)) / 2
  var frame = Rigid()
  var scale: Float = 1
  var symmetry = 5
  var subdivisions = 32
  var depth = 3
  func point(_ p: V) -> V { frame.point(p * scale) }
  static func radial(_ angle: Float) -> V { V(cos(angle), 0, sin(angle)) }
  func polygon(_ phase: Float = 0) -> [V] {
    let n = max(3, symmetry)
    return (0..<n).map { point(Self.radial(phase + 2 * .pi * Float($0) / Float(n))) }
  }
  var goldenRectangle: [V] {
    [V(-Self.phi, 0, -1), V(Self.phi, 0, -1), V(Self.phi, 0, 1), V(-Self.phi, 0, 1)].map(point)
  }
  func spiral(growth: Float = log(phi) * 2 / .pi, turns: Float = 2) -> [V] {
    let count = max(1, subdivisions)
    return (0...count).map {
      let t = (Float($0) / Float(count) - 1) * turns * 2 * .pi
      return point(Self.radial(t) * exp(t * growth))
    }
  }
  var fibonacci: [V] {
    let n = max(1, subdivisions)
    return (0..<n).map {
      let y = 1 - (Float($0) + 0.5) * 2 / Float(n)
      return point(zenith * y + Self.radial(Float($0) * 2 * .pi / Self.phi) * sqrt(1 - y * y))
    }
  }
  // Circle centers on the triangular lattice, radius = scale.
  var flower: [V] {
    let n = min(12, max(0, depth))
    var a = [V]()
    for i in -n...n {
      for j in -n...n where abs(i + j) <= n {
        a.append(point(east * Float(i) + Self.radial(.pi / 3) * Float(j)))
      }
    }
    return a
  }
  func vesica(separation: Float = 1) -> [V] {
    guard separation > 0 && separation <= 2 else { return [] }
    let p = south * sqrt(1 - separation * separation / 4)
    return [point(p), point(-p)]
  }
  var metatron: [(V, V)] {
    var nodes = [point(.zero)]
    for i in 0..<6 {
      let d = Self.radial(Float(i) * .pi / 3)
      nodes += [point(d), point(d * 2)]
    }
    return nodes.indices.flatMap { i in (0..<i).map { (nodes[i], nodes[$0]) } }
  }
  var starTetrahedra: [[V]] {
    let v = Solid.tetrahedron.normals
    return [v.map(point), v.map { point(-$0) }]
  }
  enum Surface { case mobius, kleinImmersion, torus }
  func surface(_ kind: Surface, _ u: Float, _ v: Float, tube: Float = 0.35) -> V {
    let d = Self.radial(u)
    switch kind {
    case .mobius: return point(d + tube * v * (cos(u / 2) * d + sin(u / 2) * zenith))
    case .torus: return point(d + tube * (d * cos(v) + zenith * sin(v)))
    case .kleinImmersion:
      let a = cos(u / 2) * sin(v) - sin(u / 2) * sin(2 * v)
      let b = sin(u / 2) * sin(v) + cos(u / 2) * sin(2 * v)
      return point(d + tube * (d * a + zenith * b))
    }
  }
  // 4D perspective projection, with XW rotation.
  func tesseract(_ t: Float) -> [(V, V)] {
    var points = [V]()
    var edges = [(V, V)]()
    for i in 0..<16 {
      func sign(_ k: Int) -> Float { i & k == 0 ? -1 : 1 }
      let x = sign(1) * cos(t) - sign(8) * sin(t)
      let w = sign(1) * sin(t) + sign(8) * cos(t)
      let p = point(V(x, sign(2), sign(4)) / (3 - w))
      for k in [1, 2, 4, 8] where i & k != 0 { edges.append((p, points[i ^ k])) }
      points.append(p)
    }
    return edges
  }
  func fractal(_ a: V, _ b: V, _ c: V) -> [[V]] {
    var parts = [[point(a), point(b), point(c)]]
    for _ in 0..<min(8, max(0, depth)) {
      parts = parts.flatMap { p in
        (0..<3).map { i -> [V] in
          let v = p[i]
          return [v, (v + p[(i + 1) % 3]) / 2, (v + p[(i + 2) % 3]) / 2]
        }
      }
    }
    return parts
  }
  // Robinson triangle substitution, alternating handedness at the sun.
  var penrose: [(thin: Bool, a: V, b: V, c: V)] {
    typealias Tile = (Bool, V, V, V)
    var tiles = [Tile]()
    for i in 0..<10 {
      let t = Float(i) * .pi / 5
      let d: Float = i % 2 == 0 ? .pi / 10 : -.pi / 10
      tiles.append((true, point(.zero), point(Self.radial(t + d)), point(Self.radial(t - d))))
    }
    for _ in 0..<min(8, max(0, depth)) {
      var next = [Tile]()
      for (thin, a, b, c) in tiles {
        if thin {
          let p = a + (b - a) / Self.phi
          next += [(true, c, p, b), (false, p, c, a)]
        } else {
          let q = b + (a - b) / Self.phi
          let r = b + (c - b) / Self.phi
          next += [(false, r, c, a), (false, q, r, b), (true, r, q, a)]
        }
      }
      tiles = next
    }
    return tiles
  }
}
