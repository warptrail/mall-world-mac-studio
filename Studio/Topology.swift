import Foundation
import simd

// Column vectors. The basis maps local axes to parent axes. Storing cardinal
// bases directly keeps quarter turns exact, including after thousands of hops.
struct Rigid: Codable {
  var x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1), offset = V.zero
  init(_ p: V = .zero, x: V = V(1, 0, 0), y: V = V(0, 1, 0), z: V = V(0, 0, 1)) {
    offset = p
    self.x = x
    self.y = y
    self.z = z
  }
  init(_ p: V, rotation q: simd_quatf) {
    let m = simd_float3x3(q.normalized)
    self.init(p, x: m[0], y: m[1], z: m[2])
  }
  var basis: simd_float3x3 { simd_float3x3(x, y, z) }
  var rotation: simd_quatf { simd_quatf(basis) }
  var matrix: simd_float4x4 {
    simd_float4x4(SIMD4(x, 0), SIMD4(y, 0), SIMD4(z, 0), SIMD4(offset, 1))
  }
  func vector(_ v: V) -> V { basis * v }
  func point(_ v: V) -> V { vector(v) + offset }
  var inverse: Self {
    let b = basis.transpose
    return Self(b * (-offset), x: b[0], y: b[1], z: b[2])
  }
  static func * (a: Self, b: Self) -> Self {
    Self(a.point(b.offset), x: a.vector(b.x), y: a.vector(b.y), z: a.vector(b.z))
  }
  var valid: Bool {
    abs(length(x) - 1) < 0.00001 && abs(length(y) - 1) < 0.00001
      && length(cross(x, y) - z) < 0.00001 && abs(dot(x, y)) < 0.00001
  }
}

struct SpatialPortal: Codable {
  let id, reverse, source, destination: Int
  let from, to: Rigid  // bottom centre, +Z outwards on each side
  let halfWidth, height: Float
  var openSides: Bool
  var transform: Rigid { to * Rigid(x: V(-1, 0, 0), z: V(0, 0, -1)) * from.inverse }
  func hit(_ a: V, _ b: V, radius: Float, body: Float) -> Float? {
    let p = from.inverse.point(a)
    let q = from.inverse.point(b)
    guard p.z <= 0, q.z > 0 else { return nil }
    let t = -p.z / (q.z - p.z)
    let h = p + (q - p) * t
    return abs(h.x) + radius <= halfWidth && h.y >= -0.001 && h.y + body <= height ? t : nil
  }
}
struct RampFloor: Codable {
  var halfWidth, front, back, start, run, rise: Float
  func level(_ z: Float) -> Float { rise * min(1, max(0, (start - z) / run)) }
}
struct SpatialRegion: Codable {
  let name: String
  let seed: Int
  let floor: RampFloor
  var gravity = V(0, -15, 0)
  var fixture: V?
  var lit = false
}
struct SpatialWorld: Codable {
  var regions = [SpatialRegion]()
  var portals = [SpatialPortal]()
  @discardableResult mutating func add(_ region: SpatialRegion) -> Int {
    regions.append(region)
    return regions.count - 1
  }
  mutating func connect(
    _ a: Int, _ exit: Rigid, _ b: Int, _ entrance: Rigid,
    width: Float, height: Float, openSides: Bool = false
  ) {
    let i = portals.count
    portals.append(
      SpatialPortal(
        id: i, reverse: i + 1, source: a, destination: b, from: exit, to: entrance,
        halfWidth: width / 2, height: height, openSides: openSides))
    portals.append(
      SpatialPortal(
        id: i + 1, reverse: i, source: b, destination: a, from: entrance, to: exit,
        halfWidth: width / 2, height: height, openSides: openSides))
  }
  func validate() throws {
    guard !regions.isEmpty,
      regions.allSatisfy({
        $0.floor.run > 0 && $0.floor.halfWidth > 0 && $0.floor.front > $0.floor.back
      })
    else { throw CocoaError(.fileReadCorruptFile) }
    for (i, e) in portals.enumerated() {
      guard e.id == i, portals.indices.contains(e.reverse), portals[e.reverse].reverse == i,
        regions.indices.contains(e.source), regions.indices.contains(e.destination),
        portals[e.reverse].source == e.destination, e.from.valid, e.to.valid,
        e.halfWidth > 0, e.height > 0,
        length(e.transform.vector(regions[e.source].gravity) - regions[e.destination].gravity)
          < 0.0001
      else { throw CocoaError(.fileReadCorruptFile) }
      let pair = portals[e.reverse].transform * e.transform
      guard length(pair.offset) < 0.0001, abs(pair.rotation.real) > 0.99999 else {
        throw CocoaError(.fileReadCorruptFile)
      }
    }
  }
  func encoded() throws -> Data {
    try validate()
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    return try encoder.encode(self)
  }
  static func decode(_ data: Data) throws -> Self {
    let graph = try JSONDecoder().decode(Self.self, from: data)
    try graph.validate()
    return graph
  }
  // A path has its own camera, even if another path visits the same node.
  struct Instance {
    var region: Int, via: Int = -1, parent: Int = -1, depth: Int = 0
    var view = Rigid()
  }
  func unfold(_ root: Int, depth: Int, budget: Int, into paths: inout [Instance]) {
    paths.removeAll(keepingCapacity: true)
    paths.append(Instance(region: root))
    var i = 0
    while i < paths.count && paths.count < budget {
      let p = paths[i]
      if p.depth >= depth { break }
      for e in portals where e.source == p.region && e.reverse != p.via {
        paths.append(
          Instance(
            region: e.destination, via: e.id, parent: i, depth: p.depth + 1,
            view: e.transform * p.view))
        if paths.count == budget { break }
      }
      i += 1
    }
  }
}

// In this controller Pose.court is the authoritative region index. Pose.floor,
// facing and the safe checkpoint are all expressed in that region's frame.
struct SpatialPlayer: Codable {
  var walker = Walker()
  var angularVelocity = V.zero
  var lastPortal = -1
  var travel = 0.0, gain = 0.0
  var composed = Rigid()
  var region: Int { walker.pose.court }
  init(spawn: Int) {
    walker.pose = Pose(floor: .zero, court: spawn)
    walker.safe = walker.pose
  }
  mutating func transport(_ e: SpatialPortal) {
    let t = e.transform
    walker.pose.floor = t.point(walker.pose.floor)
    walker.pose.facing = t.vector(walker.pose.facing)
    walker.pose.up = t.vector(walker.pose.up)
    walker.velocity = t.vector(walker.velocity)
    angularVelocity = t.vector(angularVelocity)
    walker.pose.court = e.destination
    walker.crossings += 1
    lastPortal = e.id
    composed = t * composed
  }
  mutating func step(_ input: Controls, _ graph: SpatialWorld) {
    let old = walker.position
    let gravity = graph.regions[region].gravity
    walker.integrate(input, gravity: length(gravity))
    let f = graph.regions[region].floor
    let a = walker.position
    var b = a + walker.velocity * Walker.dt
    let radius: Float = walker.flying ? 0 : 0.32
    let body: Float = walker.flying ? 0 : walker.eye + 0.18
    // Erode solid edges by the body radius. An open edge is shared flat
    // support on both sides; keep its jamb clearance until the body clears.
    var lo = V(-f.halfWidth + radius, 0, f.back + radius)
    var hi = V(f.halfWidth - radius, 0, f.front - radius)
    // Slide along a jamb while straddling it instead of being pushed
    // sideways onto the eroded edge of the floor.
    if !walker.flying {
      for e in graph.portals where e.source == region {
        let aLocal = e.from.inverse.point(a)
        let limit = e.halfWidth - radius
        if aLocal.z > -radius && abs(aLocal.x) <= limit + 0.0001 {
          let lateral = e.from.inverse.point(b).x
          if abs(lateral) > limit {
            b += e.from.x * (copysign(limit, lateral) - lateral)
            walker.velocity -= e.from.x * dot(e.from.x, walker.velocity)
          }
        }
      }
    }
    var crossing: (SpatialPortal, Float)?
    for e in graph.portals where e.source == region {
      let q = e.from.inverse.point(b)
      if abs(q.x) <= e.halfWidth - radius && q.y >= -0.001 && q.y + body <= e.height {
        if e.from.z.x == -1 { lo.x = -f.halfWidth }
        if e.from.z.x == 1 { hi.x = f.halfWidth }
        if e.from.z.z == 1 { hi.z = f.front }
        if e.from.z.z == -1 { lo.z = f.back }
      }
      if let t = e.hit(a, b, radius: radius, body: body), t < (crossing?.1 ?? 2) {
        crossing = (e, t)
      }
    }
    if !walker.flying {
      for axis in [0, 2] where b[axis] < lo[axis] || b[axis] > hi[axis] {
        if let (e, _) = crossing, abs(e.from.z[axis]) > 0.5 { continue }
        b[axis] = min(hi[axis], max(lo[axis], b[axis]))
        walker.velocity[axis] = 0
      }
      if let fixture = graph.regions[region].fixture {
        let d = V(b.x - fixture.x, 0, b.z - fixture.z)
        if length(d) < 0.82 {
          let n = length(d) > 0 ? normalize(d) : V(1, 0, 0)
          b += n * (0.82 - length(d))
          walker.velocity -= n * min(0, dot(n, walker.velocity))
        }
      }
      let level = f.level(b.z)
      walker.height = walker.grounded ? 0 : max(0, b.y - level)
      if walker.height == 0 { walker.vertical = 0 }
      b.y = level + walker.height
    }
    travel += Double(length(b - old))
    if !walker.flying { gain += Double(max(0, f.level(b.z) - f.level(old.z))) }
    walker.pose.floor = b - walker.pose.up * walker.height
    if let (e, t) = crossing {
      let tail = (b - a) * (1 - t)
      walker.pose.floor -= tail
      transport(e)
      walker.pose.floor += e.transform.vector(tail)
    }
    if walker.grounded { walker.safe = walker.pose }
  }
}
