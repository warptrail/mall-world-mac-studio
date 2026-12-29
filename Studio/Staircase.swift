import Foundation
import simd

struct Staircase: Codable {
  static let names = [
    "A · North Landing", "B · East Landing", "C · South Landing", "D · West Landing",
  ]
  static func build() -> SpatialWorld {
    var world = SpatialWorld()
    for (i, name) in names.enumerated() {
      world.add(
        SpatialRegion(
          name: name, seed: 1991 + i,
          floor: RampFloor(halfWidth: 3, front: 3, back: -14, start: -3, run: 8, rise: 3),
          fixture: i == 0 ? V(-1.95, 0, -1.6) : nil))
    }
    let exit = Rigid(V(0, 3, -14), x: V(-1, 0, 0), z: V(0, 0, -1))
    let entrance = Rigid(V(3, 0, 0), x: V(0, 0, -1), z: V(1, 0, 0))
    for i in 0..<4 {
      world.connect(i, exit, (i + 1) % 4, entrance, width: 6, height: 6, openSides: true)
    }
    return world
  }
  var world = build()
  var player = SpatialPlayer(spawn: 0)
  var progress = 0, circuits = 0
  var version = 3
  var lit: Bool { world.regions[0].lit }
  mutating func interact() -> Bool {
    guard let p = world.regions[player.region].fixture, length(player.walker.position - p) < 3
    else { return false }
    world.regions[player.region].lit.toggle()
    return true
  }
  mutating func step(_ c: Controls) {
    let before = player.walker.crossings
    player.step(c, world)
    if before != player.walker.crossings {
      progress += player.lastPortal.isMultiple(of: 2) ? 1 : -1
      if abs(progress) == 4 {
        circuits += 1
        progress = 0
      }
    }
  }
  static func restored(_ data: Data) throws -> Self {
    let s = try JSONDecoder().decode(Self.self, from: data)
    try s.world.validate()
    var base = build()
    base.regions[0].lit = s.lit
    let w = s.player.walker
    guard s.version == 3, try base.encoded() == s.world.encoded(),
      (0..<4).contains(w.pose.court), (0..<4).contains(w.safe.court),
      (-1..<8).contains(s.player.lastPortal), (-3...3).contains(s.progress),
      length(w.position) < 10000, length(w.velocity) < 100, abs(length(w.pose.facing) - 1) < 0.001,
      w.pose.up == V(0, 1, 0), abs(w.pose.facing.y) < 0.001
    else { throw CocoaError(.fileReadCorruptFile) }
    return s
  }
}

// Drives ordinary controller ticks. 15 ticks to reach 3 m/s, coast,
// brake to a stop, then look right. No pose corrections at the corners.
struct CircuitDriver {
  var tick = 0
  static let period = 815
  mutating func advance(_ scene: inout Staircase) {
    let phase = tick % Self.period
    if phase < 695 {
      scene.step(Controls(forward: phase < 680 ? 3 / 3.45 : 0))
    } else {
      let walker = scene.player.walker
      let t = Float(phase - 694) / 120
      let target = -Float.pi / 2 * (1 - t * t * (3 - 2 * t))
      scene.player.walker.rotate(target - atan2(walker.pose.facing.x, -walker.pose.facing.z), 0)
      scene.step(Controls())
    }
    tick += 1
  }
}
