import Foundation
import simd

// A proper transported basis and a separate parity bit encode O(3).
// Local units change together. Constant mass, velocity and acceleration in
// body units keep a return trip energy neutral. World speed is bounded.
struct Transport: Codable {
  var basis = Rigid()
  var parity: Float = 1
  var scale: Float = 1
  var laps = 0
  var mass: Float { 1 }
  var radius: Float { 0.33 * scale }
  var acceleration: Float { 15 * scale }
  mutating func apply(_ transform: Rigid, factor: Float, reflect: Bool, to w: inout Walker) {
    let old = scale
    scale = min(1.5, max(0.55, old * factor))
    let k = scale / old
    func map(_ v: V) -> V { transform.vector(v) }
    if reflect { parity = -parity }
    let up = normalize(map(w.pose.up))
    w.pose.up = up
    w.pose.facing = normalize(cross(up, cross(map(w.pose.facing), up)))
    w.velocity = map(w.velocity) * k
    w.vertical *= k
    w.height *= k
    w.eye *= k
    w.impact *= k
    let y = normalize(map(basis.y))
    let x = normalize(cross(y, map(basis.z)))
    basis = Rigid(x: x, y: y, z: cross(x, y))
  }
}

struct Pilgrim: Codable {
  var version = 24
  var settings: CathedralSettings
  var w = Walker()
  var transport = Transport()
  var travel: Double = 0
  var clock: Float = 0, water: Float = 0
  var motor = true
  var home = 0
  var diskPoint = Heptagon.origin
  var tiles = 0
  var room = Rigid()
  var id: Int { w.pose.court }
  init(_ c: Cathedral) {
    settings = c.settings
    spawn(0, c)
  }
  mutating func spawn(_ index: Int, _ c: Cathedral) {
    let f = c.faces[index].frame
    w.safe = Pose(floor: f.point(V(0, 0, 5)), up: f.y, facing: -f.z, court: index, pitch: 0.31)
    w.recover()
    w.eye = 1.56
    w.visited.insert(index)
    transport = Transport()
    room = Rigid()
    home = index
  }
  mutating func rotate(_ x: Float, _ y: Float) { w.rotate(x * transport.parity, y) }
  mutating func step(_ input: Controls, _ c: Cathedral) {
    let dt = Walker.dt
    let before = w.pose.floor
    let previous = clock
    if motor { clock = (clock + dt).truncatingRemainder(dividingBy: 600) }
    if id >= c.store && id < c.disk && w.grounded {
      let old = Self.platform(previous)
      if Self.onPlatform(room.inverse.point(w.pose.floor), old) {
        w.pose.floor += room.vector(Self.platform(clock) - old)
      }
    }
    water = (water + dt).truncatingRemainder(dividingBy: 600)
    let k = transport.scale
    var control = input
    control.strafe *= transport.parity
    w.velocity /= k
    w.height /= k
    w.vertical /= k
    w.eye /= k
    w.impact /= k
    w.integrate(control, gravity: transport.acceleration / k)
    w.velocity *= k
    w.height *= k
    w.vertical *= k
    w.eye *= k
    w.impact *= k
    let hops = w.crossings
    if id == c.disk {
      hyperbolicStep()
    } else if id >= c.store {
      shopStep(c)
    } else if w.pose.link >= 0 {
      ride(c.routes[w.pose.link])
    } else {
      promenade(c)
    }
    if id == c.disk || hops != w.crossings {
      travel += Double(length(w.velocity) * dt)
    } else {
      travel += Double(distance(before, w.pose.floor))
    }
    w.visited.insert(id)
    if w.grounded || hops != w.crossings || id == c.disk { w.safe = w.pose }
  }
  private mutating func attach(_ a: Rigid, _ b: Rigid) {
    transport.apply(b * a.inverse, factor: 1, reflect: false, to: &w)
    w.pose.floor = b.offset + b.x * w.pose.lateral
  }
  private mutating func ride(_ r: VaultRoute) {
    let from = r.frame(w.pose.s)
    let belt: Float = motor && r.motor && w.grounded ? 1.8 : 0
    let s = w.pose.s + Walker.dt * (belt - dot(from.z, w.velocity))
    let x = w.pose.lateral + Walker.dt * dot(from.x, w.velocity)
    let limit = r.half - transport.radius
    w.pose.lateral = min(limit, max(-limit, x))
    if x != w.pose.lateral { w.velocity -= from.x * dot(w.velocity, from.x) }
    let f = r.frame(s)
    attach(from, f)
    w.pose.s = s
    if s < 0 || s > r.length {
      w.pose.floor -= f.z * (s < 0 ? s : s - r.length)
      w.pose.court = s < 0 ? r.a : r.b
      w.pose.link = -1
      w.pose.s = 0
    }
  }
  private mutating func stop(_ n: V) {
    w.velocity -= n * max(0, dot(w.velocity, n))
  }
  private mutating func promenade(_ c: Cathedral) {
    let face = c.faces[id]
    let f = face.frame
    var p = w.pose.floor + Walker.dt * w.velocity
    let radius = transport.radius
    var local = f.inverse.point(p)
    local.y = 0
    for prop in face.props {
      let d = local - V(prop.x, 0, prop.z)
      if length(d) < prop.y + radius {
        let n = length(d) > 0.00001 ? normalize(d) : east
        local += n * (prop.y + radius - length(d))
        stop(-f.vector(n))
      }
    }
    p = f.point(local)
    for (i, r) in c.routes.enumerated() where r.a == id || r.b == id {
      let start = r.a == id
      let edge = start ? r.start : r.end
      let n = start ? -edge.z : edge.z
      let d = dot(n, p - edge.offset)
      let x = dot(edge.x, p - edge.offset)
      if abs(x) <= r.half - radius {
        if d > 0 {
          w.pose.link = i
          w.pose.s = start ? d : r.length - d
          w.pose.lateral = x
          attach(edge, r.frame(w.pose.s))
          return
        }
      } else if d > -radius {
        p -= n * (d + radius)
        stop(n)
      }
    }
    for (j, door) in face.doors.enumerated() {
      let q = door.inverse.point(p)
      if j < 3 && abs(q.x) + radius <= 1.85 && w.height + w.eye + 0.18 < 4.3 {
        if q.z > 0 {
          home = id
          if j == 0 {
            room = Rigid()
            enter(door, .door(V(0, 0, 14), south), q, c.store)
          } else if j == 1 {
            let dest =
              (id + max(1, c.faces.count / 2 + settings.accentIndex % 3 - 1)) % c.faces.count
            enter(door, c.faces[dest].doors[1], q, dest, mirror: true)
          } else {
            diskPoint = Heptagon.origin
            enter(door, .door(.zero, south), q, c.disk)
            w.pose.floor = .zero
          }
          return
        }
      } else if q.z > -radius {
        p -= door.z * (q.z + radius)
        stop(door.z)
      }
    }
    w.pose.floor = p
  }
  mutating func enter(
    _ from: Rigid, _ to: Rigid, _ q: V, _ target: Int,
    factor: Float = 1, mirror: Bool = false, yaw: Float = 0
  ) {
    let turn = Rigid(.zero, rotation: simd_quatf(angle: yaw, axis: zenith))
    let flip = Rigid(x: mirror ? east : -east, z: -south)
    let old = transport.scale
    transport.apply(to * turn * flip * from.inverse, factor: factor, reflect: mirror, to: &w)
    var landing = flip.vector(V(q.x, 0, q.z)) * (transport.scale / old)
    landing.x = max(-1.8 + transport.radius, min(1.8 - transport.radius, landing.x))
    w.pose.floor = to.point(landing)
    w.pose.court = target
    w.pose.link = -1
    w.crossings &+= 1
    w.safe = w.pose
  }
  // The shuttle follows the rise between landings. Use the same height envelope for
  // a rider and the rendered shuttle in either orientation of Orchid.
  static func platform(_ time: Float) -> V {
    let z = 9 * sin(time * .pi / 6)
    return V(-6, level(z) + 0.34, z)
  }
  static func onPlatform(_ p: V, _ deck: V) -> Bool {
    abs(p.x - deck.x) <= 1.45 && abs(p.z - deck.z) <= 1.2
  }
  static let inversion = Rigid(zenith * 12, x: south, y: -zenith, z: east)
  static func level(_ z: Float) -> Float { min(3, max(0, (6 - z) * 0.25)) }
  private mutating func shopStep(_ c: Cathedral) {
    var p = room.inverse.point(w.pose.floor + Walker.dt * w.velocity)
    let r = transport.radius
    // A second sales floor runs crosswise, with gravity pointing up.
    if abs(p.z) + r <= 1.85 && p.x > 0 && w.height + w.eye + 0.18 < 4.3 {
      if p.x > 12 {
        let side = Rigid.door(V(12, 1.5, 0), east)
        let old = room
        room = room * Self.inversion
        enter(old * side, room * side, side.inverse.point(p), id)
        var landing = room.inverse.point(w.pose.floor)
        landing.y = Self.level(landing.z)
        w.pose.floor = room.point(landing)
        return
      }
    } else if abs(p.x) > 12 - r {
      p.x = copysign(12 - r, p.x)
      stop(room.x * copysign(1, p.x))
    }
    // The ornamental rail on each side is solid along the middle flight.
    if abs(p.z) < 6 + r && abs(abs(p.x) - 2.24) < r + 0.055 && w.height < 1 {
      let sign = copysign(Float(1), p.x)
      let x = abs(p.x) - 2.24
      if abs(x) - 0.055 > abs(p.z) - 6 {
        p.x = sign * (2.24 + copysign(r + 0.055, x))
        stop(room.x * -copysign(sign, x) * sign)
      } else {
        p.z = copysign(6 + r, p.z)
        stop(room.z * -copysign(1, p.z))
      }
    }
    let forward = p.z < 0
    let exit = room * Rigid.door(forward ? V(0, 3, -14) : V(0, 0, 14), forward ? -south : south)
    let q = exit.inverse.point(room.point(p))
    let factor = 1 - settings.scaleDistortion
    if abs(p.x) + r <= 1.85 && w.height + w.eye + 0.18 < 4.3 {
      if q.z > 0 {
        if !forward {
          if id == c.store {
            enter(exit, c.faces[home].doors[0], q, home, factor: 1 / transport.scale)
          } else {
            let previous = max(0.55, pow(factor, Float(id - c.store - 1)))
            enter(
              exit, room * .door(V(0, 3, -14), -south), q, id - 1,
              factor: previous / transport.scale)
          }
        } else if id < c.disk - 1 {
          enter(exit, room * .door(V(0, 0, 14), south), q, id + 1, factor: factor)
        } else {
          transport.laps &+= 1
          let policy = settings.circuit
          let angle: Float
          switch policy {
          case .quarter: angle = .pi / 2
          case .third: angle = 2 * .pi / 3
          case .half: angle = .pi
          default: angle = 0
          }
          if policy == .gravity {
            room = Rigid(
              .zero, rotation: simd_quatf(angle: Float(transport.laps % 4) * .pi / 2, axis: east))
          }
          enter(
            exit, room * .door(V(0, 0, 10), south), q, id,
            factor: policy == .shrink ? factor : 1, mirror: policy == .mirror, yaw: angle)
        }
        return
      }
    } else if abs(p.z) > 14 - r {
      p.z = copysign(14 - r, p.z)
      stop(room.z * copysign(1, p.z))
    }
    let deck = Self.platform(clock)
    p.y = Self.onPlatform(p, deck) ? deck.y : Self.level(p.z)
    w.pose.floor = room.point(p)
  }

  // Use a moving orthonormal tangent frame. Exponentiate the step, then
  // rebase both position and transported axes into the new chamber.
  private mutating func hyperbolicStep() {
    let speed = length(w.velocity)
    guard speed > 0.00001 else { return }
    let t = speed * Walker.dt / Heptagon.radius
    let dir = SIMD2(w.velocity.x, w.velocity.z) / speed
    var m = Heptagon.boost(diskPoint) * Heptagon.boost(V(dir * sinh(t), cosh(t)))
    for i in 0..<7 where dot(m[2].xy, Heptagon.direction(i)) > tanh(Heptagon.apothem) * m[2].z {
      m = Heptagon.across(i) * m
      tiles &+= 1
      break
    }
    diskPoint = V(m[2].xy, sqrt(1 + length_squared(m[2].xy)))
    let relative = Heptagon.boost(V(-diskPoint.xy, diskPoint.z)) * m
    let x = normalize(V(relative[0].x, 0, relative[0].y))
    transport.apply(Rigid(x: x, y: zenith, z: cross(x, zenith)), factor: 1, reflect: false, to: &w)
    w.pose.floor = V(diskPoint.x, 0, diskPoint.y) * (Heptagon.radius / diskPoint.z)
  }
}

extension Pilgrim {
  static func restore(_ data: Data) throws -> Self {
    let p = try JSONDecoder().decode(Self.self, from: data)
    let invalid = CocoaError(.fileReadCorruptFile)
    guard p.version == 24, p.settings.valid, (0...1e12).contains(p.travel) else { throw invalid }
    let c = Cathedral(p.settings)
    let t = p.transport
    guard c.valid, c.faces.indices.contains(p.home), p.room.valid, length(p.room.offset) < 12.01,
      t.basis.valid, abs(t.parity) == 1, (0.55...1.5).contains(t.scale),
      (0..<Int.max).contains(t.laps), (0..<Int.max).contains(p.tiles),
      length(p.diskPoint.xy) < 1, abs(Heptagon.product(p.diskPoint, p.diskPoint) + 1) < 0.001,
      p.diskPoint.z >= 1,
      abs(p.w.vertical) < 100, length(p.w.velocity) < 100, (0...20).contains(p.w.height),
      (0.4...3).contains(p.w.eye), !p.w.flying, p.w.crossings >= 0, p.w.crossings < Int.max,
      p.w.phase.isFinite, abs(p.w.phase) < 1e10, abs(p.w.impact) < 1,
      (0...600).contains(p.clock), (0...600).contains(p.water)
    else { throw invalid }
    for q in [p.w.pose, p.w.safe] {
      guard (0...c.disk).contains(q.court), (-1..<c.routes.count).contains(q.link),
        length(q.floor) < 140, abs(length(q.up) - 1) < 0.001, abs(length(q.facing) - 1) < 0.001,
        abs(dot(q.up, q.facing)) < 0.001, abs(q.pitch) <= 1.46
      else { throw invalid }
      if q.link >= 0 {
        let r = c.routes[q.link]
        guard q.court == r.a || q.court == r.b, (0...r.length).contains(q.s),
          abs(q.lateral) <= r.half,
          distance(q.up, r.frame(q.s).y) < 0.001
        else { throw invalid }
      }
    }
    return p
  }
}

extension Pilgrim {
  // Two rides using the same unassisted controls as a visitor. Steer
  // toward the next spoke while crossing the centre of Bell Court.
  mutating func tourTick(_ tick: Int, _ c: Cathedral) {
    if (1772..<1892).contains(tick) {
      let t = (Float(tick - 1772) + 0.5) / 120
      rotate(-Float.pi / 5 * (6 * t * (1 - t)) / 120, 0)
    }
    step(Controls(forward: 1, sprint: (2290..<2940).contains(tick)), c)
  }
}
