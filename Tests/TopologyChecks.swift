import Foundation
import simd

@main struct TopologyChecks {
  static func main() throws {
    var s = Staircase()
    let g = s.world
    let bytes = try g.encoded()
    let round = try SpatialWorld.decode(bytes).encoded()
    assert(round == bytes)
    let r = Rigid(V(2, -5, 4), rotation: simd_quatf(angle: 0.72, axis: normalize(V(1, 2, 3))))
    let p = V(-2, 0, 9)
    let e = g.portals[0]
    let t = e.transform
    assert(length(r.inverse.point(r.point(p)) - p) < 0.00001)
    assert(length((r * t).point(p) - r.point(t.point(p))) < 0.00001)
    assert(length(r.matrix * SIMD4(p, 1) - SIMD4(r.point(p), 1)) < 0.00001)
    assert(length(t.rotation.act(p) - t.vector(p)) < 0.00001)
    assert(t.point(V(0, 3, -14)) == V(3, 0, 0))
    assert(t.vector(V(0, 0, -1)) == V(-1, 0, 0))
    var cycle = Rigid()
    for edge in g.portals where edge.id % 2 == 0 { cycle = edge.transform * cycle }
    assert(cycle.offset == V(0, -12, 0) && cycle.vector(p) == p)
    var paths = [SpatialWorld.Instance]()
    g.unfold(0, depth: 100, budget: 17, into: &paths)
    assert(paths.count == 17 && paths.filter { $0.region == 0 }.count == 5)
    assert(s.interact() && s.lit && !s.world.regions[1].lit)
    var driver = CircuitDriver()
    var worst: Float = 0
    for lap in 1...100 {
      for _ in 0..<(CircuitDriver.period * 4) { driver.advance(&s) }
      let w = s.player.walker
      worst = max(worst, length(w.position), length(w.pose.facing - V(0, 0, -1)))
      assert(s.circuits == lap && s.player.region == 0 && w.crossings == lap * 4 && s.lit)
      assert(
        s.player.gain == Double(lap * 12) && s.player.composed.offset == V(0, Float(-12 * lap), 0))
      assert(worst < 0.001, "drift \(worst)")
    }
    let loaded = try Staircase.restored(JSONEncoder().encode(s))
    assert(loaded.lit && loaded.circuits == 100)
    print(
      "100 circuits, \(s.player.travel) m traveled, +\(s.player.gain) m, max pose error \(worst), fox and graph round trip passed"
    )
    var reverse = Staircase()
    for _ in 0..<4 {
      for i in 0..<695 { reverse.step(Controls(strafe: i < 680 ? 3 / 3.45 : 0)) }
      reverse.player.walker.rotate(-Float.pi / 2, 0)
    }
    assert(
      reverse.circuits == 1 && reverse.player.region == 0
        && length(reverse.player.walker.position) < 0.001)
    for speed: Float in [0.1, 3.45, 6.4] {
      var a = Staircase()
      a.player.walker.pose.floor = V(0, 3, -13.9998)
      a.player.walker.velocity = V(0, 0, -speed)
      a.player.angularVelocity = V(1, 0, 0)
      a.step(Controls(forward: 1, jump: true, sprint: speed > 4))
      assert(
        a.player.region == 1 && a.player.walker.vertical > 5
          && a.player.walker.velocity.x <= -speed + 0.001)
      assert(a.player.angularVelocity == V(0, 0, -1))
      for _ in 0..<300 { a.step(Controls(forward: -1)) }
      assert(a.player.region == 0 && a.player.walker.crossings == 2)
      a.player.walker.recover()
      assert(a.player.walker.grounded)
    }
    var still = Staircase()
    still.player.walker.pose.floor = V(0, 3, -14)
    for _ in 0..<120 { still.step(Controls()) }
    assert(still.player.walker.crossings == 0)
    still.step(Controls(forward: 0.01))
    assert(still.player.region == 1)
    for _ in 0..<120 { still.step(Controls()) }
    assert(still.player.walker.crossings == 1)
    still.step(Controls(forward: -0.02))
    assert(still.player.region == 0)
    var angled = Staircase()
    angled.player.walker.pose.floor = V(1, 3, -13.99)
    angled.player.walker.rotate(2.97, 0.24)
    angled.player.walker.velocity = V(1, 0, -4)
    let look = angled.player.walker.look
    var expected = angled.player.walker
    expected.integrate(Controls(forward: -1))
    angled.step(Controls(forward: -1))
    assert(
      angled.player.region == 1 && length(angled.player.walker.look - t.vector(look)) < 0.00001)
    assert(length(angled.player.walker.velocity - t.vector(expected.velocity)) < 0.00001)
    let target = t.point(expected.position + expected.velocity * Walker.dt)
    assert(length(angled.player.walker.position - target) < 0.00001)
    assert(e.hit(V(2.9, 3, -13), V(2.9, 3, -15), radius: 0.32, body: 1.8) == nil)
    var broken = g
    broken.portals.removeLast()
    assert((try? broken.validate()) == nil)
    print(
      "Stationary seam, slow reversal, backward oblique sweep, aperture clearance and malformed graph passed"
    )
    print(
      "Rigid transforms, nonidentity holonomy, path budget, reverse loop, jump, sprint, reversal and recovery passed"
    )
  }
}
