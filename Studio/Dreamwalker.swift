import Foundation
import simd

struct Landmark: Codable {
  var region: Int
  var foot, up: V
}
struct AtriumSession: Codable {
  var version = 23, generator = 1
  var atlas: GravityAtlas
  var person = SpatialPlayer(spawn: 0)
  var orb: SpatialPlayer?
  var carrying = false
  var markers = [Landmark]()
  var discoveries = Set<Int>()
  var settingsIndex = 1, depth = 3
  var adaptive = true
  var belt = true
  var energy: Double = 0
  var clock: Float = 0, waterTime: Float = 0
  init(_ settings: AtlasSettings = AtlasSettings()) {
    atlas = GravityAtlas(settings)
    spawn(0)
  }
  mutating func spawn(_ id: Int) {
    guard atlas.frames.indices.contains(id) else { return }
    let f = atlas.frames[id]
    let start = id < 6 ? V(0, 0, 6) : V.zero
    person.walker.safe = Pose(
      floor: f.point(start), up: f.y, facing: -f.z, court: id, pitch: id < 6 ? 0.22 : 0)
    person.walker.recover()
    person.walker.visited.insert(id)
  }
  mutating func mark() {
    let w = person.walker
    if markers.count == 64 { markers.removeFirst() }
    markers.append(Landmark(region: w.pose.court, foot: w.pose.floor, up: w.pose.up))
  }
  mutating func drop() {
    var o = person
    o.walker.height += max(0.6, o.walker.eye - 0.22)
    o.walker.velocity += o.walker.pose.facing * 2.4
    o.walker.vertical = 0
    orb = o
    carrying = false
  }
  mutating func interact() -> String {
    if carrying {
      drop()
      return "Orb released"
    }
    let i = person.region
    if let o = orb, o.region == i, length(o.walker.position - person.walker.position) < 2.5 {
      orb = nil
      carrying = true
      return "Carrying orb · E to release"
    }
    if i == 8 && length(person.walker.position - V(-1.95, 0, -1.6)) < 3 || i == 3 {
      atlas.graph.regions[i].lit.toggle()
      return atlas.graph.regions[i].lit ? "Light on" : "Light off"
    }
    belt.toggle()
    return belt ? "Escalators running" : "Escalators stopped"
  }
  mutating func step(_ input: Controls) {
    let before = person.walker.crossings
    let travel = person.gain
    person.advance(input, atlas, belt: belt)
    if before != person.walker.crossings { discoveries.insert(person.lastPortal) }
    energy += (person.gain - travel) * Double(atlas.settings.gravity)
    if orb != nil { orb!.advance(Controls(), atlas, belt: belt, ball: true) }
    waterTime = (waterTime + Walker.dt).truncatingRemainder(dividingBy: 600)
    if belt { clock = (clock + Walker.dt).truncatingRemainder(dividingBy: 600) }
  }
  static func restore(_ data: Data) throws -> Self {
    let a = try JSONDecoder().decode(Self.self, from: data)
    let invalid = CocoaError(.fileReadCorruptFile)
    guard a.version == 23, a.generator == 1, a.atlas.settings.valid,
      (0...3).contains(a.settingsIndex), (1...5).contains(a.depth), a.markers.count <= 64
    else { throw invalid }
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    var canonical = GravityAtlas(a.atlas.settings)
    guard a.atlas.graph.regions.count == GravityAtlas.names.count else { throw invalid }
    for i in [3, 8] { canonical.graph.regions[i].lit = a.atlas.graph.regions[i].lit }
    guard try encoder.encode(canonical) == encoder.encode(a.atlas) else { throw invalid }
    for p in [a.person, a.orb].compactMap({ $0 }) {
      for pose in [p.walker.pose, p.walker.safe] {
        guard GravityAtlas.names.indices.contains(pose.court),
          (-1..<canonical.routes.count).contains(pose.link),
          abs(length(pose.up) - 1) < 0.001, abs(length(pose.facing) - 1) < 0.001,
          abs(dot(pose.up, pose.facing)) < 0.001,
          length(pose.floor) < 500, abs(pose.s) < 200, abs(pose.lateral) < 10
        else { throw invalid }
      }
      guard length(p.walker.velocity) < 100, abs(p.walker.height) < 100,
        abs(p.walker.vertical) < 100
      else { throw invalid }
    }
    return a
  }
}

extension SpatialPlayer {
  private mutating func attach(_ a: Rigid, _ b: Rigid) {
    let t = b * a.inverse
    walker.pose.facing = normalize(t.vector(walker.pose.facing))
    walker.pose.up = b.y
    walker.velocity = t.vector(walker.velocity)
    angularVelocity = t.vector(angularVelocity)
    walker.pose.floor = b.offset + b.x * walker.pose.lateral
  }
  mutating func advance(_ input: Controls, _ atlas: GravityAtlas, belt: Bool, ball: Bool = false) {
    let dt = Walker.dt
    let initial = walker.position
    let sample = atlas.gravity(walker.pose)
    let radius: Float = ball ? 0.17 : 0.33
    if ball {
      walker.vertical -= sample.magnitude * dt
      walker.height += walker.vertical * dt
      if walker.height <= 0 {
        walker.height = 0
        walker.vertical = walker.vertical < -1 ? -walker.vertical * 0.36 : 0
        walker.velocity *= 0.98
      }
    } else {
      walker.integrate(input, gravity: sample.magnitude)
    }
    let a = walker.position
    let v = walker.velocity
    let b = a + v * dt
    var jumped = false
    if walker.pose.link < 0 {
      for e in atlas.graph.portals where e.source == region {
        if region == 7 && dot(walker.pose.up, zenith) < 0.9 { continue }
        guard e.hit(a, b, radius: radius, body: ball ? 0.34 : walker.eye + 0.18) != nil else {
          continue
        }
        // Rigid affine transport of the full endpoint includes the remaining sweep.
        walker.pose.floor += v * dt
        transport(e)
        walker.pose.s = 0
        walker.pose.lateral = 0
        if region == 7 {
          walker.pose.s = -walker.pose.floor.z
          walker.pose.lateral = min(2.7, walker.pose.floor.x)
          let f = Ribbon.frame(walker.pose.s)
          attach(Rigid(), f)
        }
        jumped = true
        break
      }
    }
    if !jumped {
      if walker.pose.link >= 0 || region == 7 {
        let loop = region == 7
        let r = loop ? nil : atlas.routes[walker.pose.link]
        let speed = dot(v, -sample.frame.z) + (belt && walker.grounded ? sample.belt : 0)
        var s = walker.pose.s + speed * dt
        let width: Float = (r?.width ?? 5.4) / 2
        var limit = width - radius
        if loop && abs(s) < 1.45 { limit = 2.8 }
        let lateral = walker.pose.lateral + dot(v, sample.frame.x) * dt
        walker.pose.lateral = min(limit, max(-limit, lateral))
        if lateral != walker.pose.lateral {
          walker.velocity -= sample.frame.x * dot(v, sample.frame.x)
        }
        if let r {
          let f = r.sample(s).frame
          gain += Double(max(0, min(s, r.run) - max(0, walker.pose.s)) * r.rise / max(1, r.run))
          attach(sample.frame, f)
          if s < 0 || s > r.length {
            walker.pose.floor -= f.z * (s < 0 ? s : s - r.length)
            walker.pose.court = s < 0 ? r.a : r.b
            walker.pose.link = -1
            s = 0
          }
        } else {
          let period = 2 * Ribbon.lap
          if s > Ribbon.lap { s -= period }
          if s < -Ribbon.lap { s += period }
          attach(sample.frame, Ribbon.frame(s))
        }
        walker.pose.s = s
      } else {
        let f = atlas.frames[region]
        let floor = atlas.graph.regions[region].floor
        var q = f.inverse.point(walker.pose.floor + v * dt)
        let old = f.inverse.point(walker.pose.floor)
        var lo = V(-floor.halfWidth + radius, 0, floor.back + radius)
        var hi = V(floor.halfWidth - radius, 0, floor.front - radius)
        for e in atlas.graph.portals where e.source == region {
          let hit = e.from.inverse.point(b)
          if abs(hit.x) > e.halfWidth - radius || hit.y + walker.eye > e.height { continue }
          let dir = f.inverse.vector(e.from.z)
          for axis in [0, 2] {
            if dir[axis] > 0.9 { hi[axis] += radius }
            if dir[axis] < -0.9 { lo[axis] -= radius }
          }
        }
        for (i, r) in atlas.routes.enumerated() where r.a == region || r.b == region {
          let start = region == r.a
          let frame = start ? r.start : r.end
          let d = frame.inverse.point(b)
          if abs(d.x) > r.width / 2 - radius { continue }
          let dir = f.inverse.vector(start ? -frame.z : frame.z)
          for k in [0, 2] {
            if dir[k] > 0.9 { hi[k] = floor.halfWidth }
            if dir[k] < -0.9 { lo[k] = -floor.halfWidth }
          }
          let extra = start ? -d.z : d.z
          if extra > 0 {
            walker.pose.link = i
            walker.pose.lateral = d.x
            walker.pose.s = start ? extra : r.length - extra
            let now = r.sample(walker.pose.s).frame
            walker.pose.floor = now.offset + now.x * d.x
            if start { gain += Double(extra * r.rise / max(1, r.run)) }
            break
          }
        }
        if walker.pose.link < 0 {
          for k in [0, 2] {
            let next = min(hi[k], max(lo[k], q[k]))
            if q[k] != next {
              let axis = k == 0 ? f.x : f.z
              walker.velocity -= axis * dot(axis, v)
            }
            q[k] = next
          }
          for obstacle in atlas.obstacles(region) {
            let d = V(q.x - obstacle.x, 0, q.z - obstacle.z)
            let distance = length(d)
            if distance < obstacle.y + radius && distance > 0.00001 {
              let n = d / distance
              q += n * (obstacle.y + radius - distance)
              let direction = f.vector(n)
              walker.velocity -= direction * min(0, dot(v, direction))
            }
          }
          for box in atlas.solids(region) {
            let d = V(q.x - box.x, 0, q.z - box.y)
            let rx = box.z + radius
            let rz = box.w + radius
            if abs(d.x) < rx && abs(d.z) < rz {
              let x = rx - abs(d.x) < rz - abs(d.z)
              let n = x ? f.x : f.z
              if x { q.x = box.x + copysign(rx, d.x) } else { q.z = box.y + copysign(rz, d.z) }
              walker.velocity -= n * dot(n, walker.velocity)
            }
          }
          q.y = floor.level(q.z)
          gain += Double(max(0, q.y - old.y))
          walker.pose.floor = f.point(q)
        }
      }
    }
    travel += Double(jumped ? length(b - initial) : length(walker.position - initial))
    walker.visited.insert(region)
    if walker.grounded { walker.safe = walker.pose }
  }
}
extension GravityAtlas {
  // Low furniture and storefront supports. XY is the plan centre,
  // ZW the plan half extents in a district's gravity frame.
  func solids(_ id: Int) -> [SIMD4<Float>] {
    var result = [SIMD4<Float>]()
    if id == 6 {
      for s: Float in [-1, 1] {
        for j in -2...2 {
          result.append(SIMD4(6 * s, Float(j) * 6, 0.5, 0.5))
          result.append(SIMD4(12 * s, Float(j) * 6, 4, 1))
        }
      }
    } else if id < 6 {
      for s: Float in [-1, 1] {
        result.append(SIMD4(s * 8, 3.7, 1.45, 0.6))
        for t: Float in [-1, 1] { result.append(SIMD4(s * 10.8, t * 10.8, 0.6, 0.6)) }
      }
      if id == 3 { result.append(SIMD4(8, -2.6, 0.65, 2.05)) }
      if id == 2 { result.append(SIMD4(8, -1.8, 0.69, 3.9)) }
    }
    return result
  }
  // Packed local X, footprint radius, local Z.
  func obstacles(_ id: Int) -> [V] {
    if id == 8 { return [V(-1.95, 0.5, -1.6)] }
    guard id < 6 else { return [] }
    var o = [V(-5, 2.1, 1), V(5, 0.8, -5), V(-6, 0.8, 6), V(5, 0.8, 6)]
    if settings.vegetation < 0.3 { o.removeLast(3) }
    return o
  }
}
