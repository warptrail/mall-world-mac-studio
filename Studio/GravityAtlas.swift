import Foundation
import simd

let east = V(1, 0, 0)
let zenith = V(0, 1, 0)
let south = V(0, 0, 1)

extension Rigid {
  init(origin: V, up: V, forward: V) {
    let y = normalize(up)
    let x = normalize(cross(forward, y))
    self.init(origin, x: x, y: y, z: cross(x, y))
  }
  static func door(_ center: V, _ normal: V, _ up: V = zenith) -> Rigid {
    Rigid(origin: center, up: up, forward: -normal)
  }
}
struct GravitySample {
  var frame: Rigid
  var magnitude: Float
  var source: Int
  var weight: Float
  var belt: Float = 0
  var acceleration: V { -frame.y * magnitude }
}
struct GravityVolume: Codable {
  var center: V, radius: Float, magnitude: Float, priority: Int
  func contains(_ p: V) -> Bool { length_squared(p - center) <= radius * radius }
}
struct AtlasSettings: Codable, Equatable {
  var seed = 2107
  var radius: Float = 34, surrealism: Float = 1, vegetation: Float = 1, density: Float = 1
  var gravity: Float = 15
  var valid: Bool {
    (30...46).contains(radius) && (0...1).contains(surrealism) && (0...2).contains(vegetation)
      && (0.5...1.5).contains(density) && (2...24).contains(gravity)
  }
}
enum Passage: String, Codable { case conventional, bend, portal, gravityPortal }

struct Concourse: Codable {
  let a, b: Int
  let start, end: Rigid
  let radius: Float
  let motor: Bool
  let rise: Float
  let width: Float
  var kind: Passage { radius == 0 ? .conventional : .bend }
  var bend: Float { a >= 12 ? 3.5 : 9 }
  var run: Float { radius - bend - (a >= 12 ? 3 : 12) }
  var arc: Float { bend * Float.pi / 2 }
  var length: Float {
    radius == 0 ? simd_length(end.offset - start.offset) : run + arc + run - rise
  }
  // Longitudinal distance and free lateral coordinate form a 2D surface chart.
  func sample(_ s: Float) -> GravitySample {
    let t = max(0, min(length, s))
    var frame = start
    var angle: Float = 0
    if radius == 0 {
      frame.offset -= frame.z * t
    } else if t <= run {
      frame.offset += start.y * (rise * t / run) - start.z * t
    } else {
      angle = min(Float.pi / 2, (t - run) / bend)
      let q = simd_quatf(angle: angle, axis: start.x)
      let up = q.act(start.y)
      let center = start.offset - start.z * run + start.y * (bend + rise)
      frame = Rigid(
        center - up * bend + start.y * max(0, t - run - arc), x: start.x, y: up, z: q.act(start.z))
      if t == length { frame = end }
    }
    return GravitySample(
      frame: frame, magnitude: 15, source: a, weight: angle * 2 / Float.pi, belt: motor ? 1.8 : 0)
  }
}

struct Ribbon {
  static let radius: Float = 13
  static let lap: Float = 2 * .pi * radius
  static func frame(_ s: Float) -> Rigid {
    let t = s / radius
    let radial = V(cos(t), 0, -sin(t))
    let tangent = V(-sin(t), 0, -cos(t))
    let roll = simd_quatf(angle: t / 2, axis: tangent)
    return Rigid((radial - east) * radius, x: roll.act(radial), y: roll.act(zenith), z: -tangent)
  }
}

struct GravityAtlas: Codable {
  static let names =
    [
      "Palm Court", "Meridian Gallery", "Inverted Galleria", "Twilight Arcade", "Celestial Terrace",
      "Forgotten Concourse", "Orchid Department Store", "Möbius Promenade",
    ] + Staircase.names + ["Axis I", "Axis II", "Axis III", "Axis IV"]
  let settings: AtlasSettings
  var graph = SpatialWorld()
  var frames = [Rigid]()
  var routes = [Concourse]()
  var volumes = [GravityVolume]()
  static let stairStart = 8
  static func domain(_ id: Int) -> Int { id < 6 || id >= 12 ? 0 : id }
  init(_ settings: AtlasSettings = AtlasSettings()) {
    self.settings = settings
    let r = settings.radius
    let flat = settings.surrealism < 0.25
    let axes = [-zenith, east, zenith, -east, -south, south]
    let forwards = [east, zenith, -east, -zenith, zenith, -zenith]
    let flatGrid = [V.zero, east, east + south, south, -east, -east + south]
    let seed = UInt(truncatingIfNeeded: settings.seed)
    let swap = seed % 2 == 0
    var pairs = [(0, 1), (1, 2), (2, 3), (3, 0)]
    if flat {
      pairs += [(0, 4), (4, 5), (5, 3)]
    } else {
      pairs += swap ? [(1, 4), (4, 3), (0, 5), (5, 2)] : [(0, 4), (4, 2), (1, 5), (5, 3)]
      if settings.surrealism > 0.65 { pairs += [(Int(seed / 2 % 4), 4), (Int(seed / 7 % 4), 5)] }
    }
    for i in Self.names.indices {
      if i >= 12 {
        let sides = [-zenith, -south, zenith, south]
        let center: V = flat ? V(0, 42, 0) : V.zero
        let f = Rigid(
          origin: center + sides[i - 12] * 12, up: -sides[i - 12], forward: sides[(i - 11) % 4])
        frames.append(f)
        let floor = RampFloor(halfWidth: 3, front: 3, back: -3, start: 0, run: 1, rise: 0)
        graph.add(
          SpatialRegion(
            name: Self.names[i], seed: settings.seed, floor: floor, gravity: -f.y * settings.gravity
          ))
        continue
      }
      let f =
        i >= 6
        ? Rigid()
        : flat
          ? Rigid(origin: flatGrid[i] * (r + 6), up: zenith, forward: east)
          : Rigid(origin: axes[i] * r, up: -axes[i], forward: forwards[i])
      frames.append(f)
      let floor =
        i >= 8
        ? Staircase.build().regions[i - 8].floor
        : RampFloor(
          halfWidth: i == 6 ? 18 : 12, front: i == 6 ? 18 : 12, back: i == 6 ? -18 : -12, start: 0,
          run: 1, rise: 0)
      graph.add(
        SpatialRegion(
          name: Self.names[i], seed: settings.seed &+ i, floor: floor,
          gravity: -f.y * settings.gravity, fixture: i == 8 ? V(-1.95, 0, -1.6) : nil))
    }
    for (a, b) in pairs {
      if routes.contains(where: { ($0.a == a && $0.b == b) || ($0.b == a && $0.a == b) }) {
        continue
      }
      let u = frames[a]
      let v = frames[b]
      let dir = flat ? normalize(v.offset - u.offset) : -v.y
      let exit = flat ? dir : u.y
      let motor = (a == 0 && b == 1) || (a == 1 && b == 2) || (a == 4 && b == 2)
      let rise: Float = flat ? 0 : motor ? 3 : Float(2 + ((seed &+ UInt(a)) % 3))
      routes.append(
        Concourse(
          a: a, b: b, start: Rigid(origin: u.offset + dir * 12, up: u.y, forward: dir),
          end: Rigid(origin: v.offset - exit * 12, up: v.y, forward: exit), radius: flat ? 0 : r,
          motor: motor, rise: rise, width: Float(5 + (seed &+ UInt(b)) % 3)))
    }
    for i in 12..<16 {
      let j = i == 15 ? 12 : i + 1
      let u = frames[i]
      let v = frames[j]
      let start = Rigid(origin: u.offset - u.z * 3, up: u.y, forward: -u.z)
      let end = Rigid(origin: v.offset + v.z * 3, up: v.y, forward: -v.z)
      routes.append(
        Concourse(
          a: i, b: j, start: start, end: end, radius: 12, motor: false, rise: 1.65, width: 4.4))
    }
    func entry(_ id: Int, _ x: Float = -7) -> Rigid {
      frames[id] * Rigid.door(V(x, 0, -12), -south)
    }
    graph.connect(0, entry(0), 6, .door(V(0, 0, 18), south), width: 4, height: 4.5)
    graph.connect(6, .door(V(0, 0, -18), -south), 2, entry(2), width: 4, height: 4.5)
    graph.connect(1, entry(1), 3, entry(3), width: 4, height: 4.5)
    graph.connect(4, entry(4), 7, .door(V(2.7, 0, 0), east), width: 3.6, height: 4.5)
    graph.connect(5, entry(5), 8, .door(V(0, 0, 3), south), width: 3.9, height: 4.5)
    graph.connect(
      3, entry(3, 7), 3, frames[3] * Rigid.door(V(7, 0, 12), south), width: 3.8, height: 4.5)
    graph.connect(
      0, entry(0, 7), 12, frames[12] * Rigid.door(V(-3, 0, 0), -east), width: 3.6, height: 4.5)
    for e in Staircase.build().portals where e.id % 2 == 0 {
      graph.connect(
        e.source + 8, e.from, e.destination + 8, e.to, width: 6, height: 6, openSides: true)
    }
  }
  func kind(_ e: SpatialPortal) -> Passage {
    dot(frames[e.source].y, frames[e.destination].y) < 0.999 ? .gravityPortal : .portal
  }
  func gravity(_ pose: Pose) -> GravitySample {
    var g = GravitySample(
      frame: frames[pose.court], magnitude: settings.gravity, source: pose.court, weight: 0)
    if pose.link >= 0 {
      g = routes[pose.link].sample(pose.s)
      g.magnitude = settings.gravity
    }
    if pose.court == 7 {
      g.frame = Ribbon.frame(pose.s)
      g.weight = pose.s / Ribbon.lap
    }
    var priority = Int.min
    for (i, v) in volumes.enumerated() where v.priority > priority && v.contains(pose.floor) {
      priority = v.priority
      g.magnitude = v.magnitude
      g.source = 100 + i
    }
    return g
  }
  func validate() throws {
    try graph.validate()
    guard settings.valid, frames.count == Self.names.count, frames.allSatisfy({ $0.valid }) else {
      throw CocoaError(.fileReadCorruptFile)
    }
    var seen: Set<Int> = [0]
    for _ in frames.indices {
      for r in routes {
        if seen.contains(r.a) || seen.contains(r.b) {
          seen.insert(r.a)
          seen.insert(r.b)
        }
      }
      for e in graph.portals where seen.contains(e.source) { seen.insert(e.destination) }
    }
    guard seen.count == frames.count else { throw CocoaError(.fileReadCorruptFile) }
  }
}

// A four-pool cascade. The submerged intake in one chart is glued to
// the overhead nozzle in the next. Each basin dissipates incoming speed.
struct Cascade {
  static func head(_ i: Int, _ atlas: GravityAtlas) -> Rigid {
    atlas.frames[i] * Rigid(V(-5.95, 5.65, 1))
  }
  static func drain(_ i: Int, _ atlas: GravityAtlas) -> Rigid {
    atlas.frames[i] * Rigid(V(-5.95, 0.5, 1))
  }
  static func transfer(_ i: Int, _ atlas: GravityAtlas) -> Rigid {
    head((i + 1) % 4, atlas) * drain(i, atlas).inverse
  }
  static func particle(_ time: Float, _ atlas: GravityAtlas) -> V {
    let u = time.truncatingRemainder(dividingBy: 4)
    let i = Int(u)
    let t = u - Float(i)
    let nozzle = transfer((i + 3) % 4, atlas) * drain((i + 3) % 4, atlas)
    return nozzle.point(V(0, -5.15 * t * t, 0))
  }
}
