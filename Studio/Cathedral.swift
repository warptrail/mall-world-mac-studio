import Foundation
import simd

enum Circuit: String, CaseIterable, Codable {
  case quarter = "90°"
  case third = "120°"
  case half = "180°"
  case mirror = "Reflection"
  case shrink = "Scale"
  case gravity = "Turn gravity"
}
struct CathedralSettings: Codable, Equatable {
  var solid = Solid.dodecahedron
  var worldSeed = 2107, symmetry = 10, recursiveDepth = 3
  var gravityComplexity: Float = 1, geometricComplexity: Float = 1
  var spatialDistortion: Float = 0.6, scaleDistortion: Float = 0.18
  var sacredGeometryDensity: Float = 1, architecturalDensity: Float = 1, surrealism: Float = 1
  var circuit = Circuit.quarter
  // UTC days since 2000-01-01. A mean synodic clock, not an ephemeris.
  var day = 9859
  var latitude: Float = 33, longitude: Float = -112
  var phase: Float {
    let cycles = (Double(day) - 5.76) / 29.53059
    return Float(cycles - floor(cycles))
  }
  var azimuth: Float { (longitude / 180 + 2 * phase) * Float.pi }
  var accentIndex: Int { Int(UInt(bitPattern: worldSeed) % 6) + Int(phase * 6) }
  var valid: Bool {
    (3...16).contains(symmetry) && (1...5).contains(recursiveDepth)
      && (0...0.35).contains(scaleDistortion) && (-100000...100000).contains(day)
      && abs(latitude) <= 90 && abs(longitude) <= 180
      && [
        gravityComplexity, geometricComplexity, spatialDistortion, sacredGeometryDensity,
        architecturalDensity, surrealism,
      ].allSatisfy { (0...1).contains($0) }
  }
}

// The shared edge is rounded by a circular fillet in its normal plane.
// Each stair ends on a parallel offset plane before the fillet begins.
struct VaultRoute {
  let a, b: Int
  let start, end: Rigid
  let run, rise, angle, radius: Float
  let motor: Bool
  let half: Float = 2.45
  var length: Float { 2 * run + radius * angle }
  func frame(_ s: Float) -> Rigid {
    if s <= run {
      var f = start
      f.offset += (f.y * (rise / run) - f.z) * max(0, s)
      return f
    }
    if s >= length - run {
      var f = end
      f.offset += (f.y * (rise / run) + f.z) * max(0, length - s)
      return f
    }
    let q = simd_quatf(angle: (s - run) / radius, axis: start.x)
    let y = q.act(start.y)
    let center = start.offset - start.z * run + start.y * (rise + radius)
    return Rigid(center - y * radius, x: start.x, y: y, z: q.act(start.z))
  }
}

struct Promenade {
  let frame: Rigid
  let neighbors: [Int]
  var doors: [Rigid]  // +Z points into each shop
  var props: [V]  // x,radius,z in district coordinates
}
struct Cathedral {
  static let names = [
    "Aster", "Bell", "Coral", "Dawn", "Eden", "Flora", "Gilt", "Halo", "Iris", "Jade", "Luna",
    "Mist", "Nova", "Opal", "Pearl", "Rain", "Silk", "Terra", "Vale", "West",
  ]
  let settings: CathedralSettings
  let apothem: Float
  let radius: Float = 50
  var faces = [Promenade]()
  var routes = [VaultRoute]()
  var sides: Int { faces[0].neighbors.count }
  var store: Int { faces.count }
  var disk: Int { store + settings.recursiveDepth }
  func name(_ i: Int) -> String {
    i == disk
      ? "Sevenfold Arcade" : i >= store ? "Orchid · Floor \(i-store+1)" : Self.names[i] + " Court"
  }
  init(_ config: CathedralSettings = CathedralSettings()) {
    settings = config
    let axes = config.solid.normals
    let nearest = axes.dropFirst().map { dot(axes[0], $0) }.max()!
    let angle = acos(nearest)
    apothem = min(15, 0.57 * radius * tan(angle / 2))
    let stretch = tan(angle / 2)
    let fillet = (4 + 5 * config.gravityComplexity)
    let rise = min(3.2, (radius * stretch - apothem) * 0.18) * config.surrealism
    let run = (radius - fillet - rise) * stretch - apothem
    for n in axes {
      var ids = axes.indices.filter { abs(dot(n, axes[$0]) - nearest) < 0.0001 }
      let f = Rigid(origin: n * radius, up: -n, forward: axes[ids[0]])
      func bearing(_ j: Int) -> Float {
        let v = f.inverse.vector(axes[j])
        return atan2(v.x, -v.z)
      }
      ids.sort { bearing($0) < bearing($1) }
      var doors = [Rigid]()
      for k in ids.indices {
        let pair = axes[ids[k]] + axes[ids[(k + 1) % ids.count]]
        let d = normalize(pair - dot(pair, n) * n)
        doors.append(.door(f.offset + d * apothem, d, f.y))
      }
      var props = [V]()
      for j in doors.indices {
        let d = f.inverse.vector(doors[j].z)
        let p = d * (apothem * 0.61)
        if j >= 3 { props.append(V(p.x, j == 3 ? 2.42 : 1.26, p.z)) }
        if config.architecturalDensity > 0.35 {
          let b = d * (apothem - 1.8) + f.inverse.vector(doors[j].x) * 3.25
          props.append(V(b.x, 0.84, b.z))
        }
      }
      faces.append(Promenade(frame: f, neighbors: ids, doors: doors, props: props))
    }
    for (i, f) in faces.enumerated() {
      for j in f.neighbors where j > i {
        let g = faces[j].frame
        let d = normalize(axes[j] - axes[i] * nearest)
        let back = normalize(axes[i] - axes[j] * nearest)
        let start = Rigid(origin: f.frame.offset + d * apothem, up: f.frame.y, forward: d)
        let end = Rigid(origin: g.offset + back * apothem, up: g.y, forward: -back)
        routes.append(
          VaultRoute(
            a: i, b: j, start: start, end: end, run: run, rise: rise, angle: angle, radius: fillet,
            motor: i == 0 || (i + j + config.accentIndex) % 3 == 0))
      }
    }
  }
  // Keep the current cell on ties, otherwise the lowest stable ID wins.
  func select(_ p: V, current: Int? = nil) -> Int {
    let d = faces.map { dot(-$0.frame.y, p) }
    let limit = d.max()! - 0.0001
    if let current, d.indices.contains(current), d[current] >= limit { return current }
    return d.firstIndex(where: { $0 >= limit })!
  }
  var valid: Bool {
    guard settings.valid, routes.count * 2 == sides * faces.count else { return false }
    var seen: Set<Int> = [0]
    for _ in faces.indices {
      for r in routes where seen.contains(r.a) || seen.contains(r.b) {
        seen.insert(r.a)
        seen.insert(r.b)
      }
    }
    return seen.count == faces.count
      && faces.allSatisfy { $0.frame.valid && $0.neighbors.count == sides }
      && routes.allSatisfy { r in
        r.run > 1 && r.start.valid && r.end.valid
          && distance(r.frame(r.length - r.run - 0.001).offset, r.frame(r.length - r.run).offset)
            < 0.002
      }
  }
}

extension Cathedral {
  // The drain of one basin feeds the next court's nozzle. Impacts
  // dissipate all velocity. Wrap time after one complete circuit.
  func droplet(_ time: Float) -> V? {
    let phase = time.truncatingRemainder(dividingBy: Float(faces.count))
    let i = Int(phase)
    guard i >= 0, let basin = faces[i].props.first(where: { $0.y > 2 }) else { return nil }
    let t = phase - Float(i)
    return faces[i].frame.point(V(basin.x, 7 - 6.5 * t * t, basin.z + 0.86))
  }
}
