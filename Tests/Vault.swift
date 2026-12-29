import Foundation
import simd

@main struct VaultChecks {
  // One walk, steering with look and forward input only. Cross every
  // edge of a spanning tree twice without spawning or correcting poses.
  static func pilgrimage(_ c: Cathedral) {
    var walk = Pilgrim(c)
    var seen = Set<Int>()
    func move(to destination: Int) {
      for _ in 0..<4800 {
        let pose = walk.w.pose
        var speed: Float = 1
        if pose.link < 0 {
          let here = c.faces[pose.court].frame
          var target = c.faces[destination].frame.offset
          if pose.court != destination {
            let delta = target - here.offset
            target = here.offset + normalize(delta - dot(delta, here.y) * here.y) * (c.apothem + 1)
          }
          let d = target - pose.floor
          if length(d) < 0.08 && pose.court == destination {
            for _ in 0..<40 { walk.step(Controls(), c) }
            return
          }
          speed = min(1, length(d) / 2)
          let turn = atan2(dot(d, walk.w.right), dot(d, pose.facing))
          walk.rotate(turn, 0)
        }
        walk.step(Controls(forward: speed, sprint: true), c)
      }
      fatalError("Stalled walking to \(destination) on \(walk.w.pose)")
    }
    func explore(_ i: Int) {
      seen.insert(i)
      for j in c.faces[i].neighbors where !seen.contains(j) {
        move(to: j)
        explore(j)
        move(to: i)
      }
    }
    move(to: 0)
    explore(0)
    precondition(walk.id == 0 && walk.w.visited.count == 12 && walk.transport.basis.valid)
    print("Walked", walk.travel, "m through all twelve courts and back to Aster")
  }
  static func main() throws {
    for (solid, count) in zip(Solid.allCases, [4, 6, 8, 12, 20]) {
      for strength: Float in [0, 0.5, 1] {
        let c = Cathedral(CathedralSettings(solid: solid, gravityComplexity: strength))
        precondition(c.valid && c.faces.count == count)
        for r in c.routes {
          var f = r.start
          for i in 1...512 {
            let next = r.frame(r.length * Float(i) / 512)
            precondition(
              next.valid && dot(f.y, next.y) > 0.994 && distance(f.offset, next.offset) < 0.35)
            f = next
          }
          if strength == 1 {
            for reverse in [false, true] {
              var p = Pilgrim(c)
              let edge = reverse ? r.end : r.start
              let dir = reverse ? edge.z : -edge.z
              let dest = reverse ? r.a : r.b
              p.w.pose = Pose(
                floor: edge.offset - dir * 0.8 + edge.x * 1.3, up: edge.y, facing: dir,
                court: reverse ? r.b : r.a)
              for _ in 0..<5000 {
                p.step(Controls(forward: 1, sprint: true), c)
                if p.id == dest { break }
              }
              precondition(
                p.id == dest && p.w.pose.link == -1
                  && distance(p.w.pose.up, c.faces[dest].frame.y) < 0.0001)
              precondition(abs(dot(p.w.pose.floor, edge.x) - 1.3) < 0.01)
            }
          }
          let m = r.frame(r.length / 2)
          precondition(
            c.select(m.offset, current: r.a) == r.a && c.select(m.offset, current: r.b) == r.b)
        }
      }
      print(solid, count, "districts, continuous shared edge frames")
    }
    let c = Cathedral()
    var p = Pilgrim(c)
    for _ in 0..<900 { p.step(Controls(forward: 1), c) }
    precondition(p.w.pose.link >= 0)
    let data = try JSONEncoder().encode(p)
    var restored = try Pilgrim.restore(data)
    for _ in 0..<3000 {
      p.step(Controls(), c)
      restored.step(Controls(), c)
    }
    precondition(p.id != 0 && p.w.pose.floor == restored.w.pose.floor)
    p.w.pose.link = 2000
    let bad = try JSONEncoder().encode(p)
    precondition((try? Pilgrim.restore(bad)) == nil)
    for policy in Circuit.allCases {
      let plan = Cathedral(CathedralSettings(recursiveDepth: 2, circuit: policy))
      var visitor = Pilgrim(plan)
      let door = plan.faces[0].doors[0]
      visitor.w.pose = Pose(floor: door.offset - door.z, up: door.y, facing: door.z)
      for _ in 0..<3000 where visitor.transport.laps == 0 {
        visitor.step(Controls(forward: 1, sprint: true), plan)
      }
      precondition(visitor.transport.laps == 1 && visitor.transport.basis.valid)
      precondition((visitor.transport.parity < 0) == (policy == .mirror))
      precondition((visitor.w.pose.up.y < 0.1) == (policy == .gravity))
      if policy == .quarter { precondition(abs(visitor.w.pose.facing.x) > 0.99) }
    }
    pilgrimage(c)
    var tour = Pilgrim(c)
    for i in 0..<(CircuitDriver.period * 4) { tour.tourTick(i, c) }
    precondition(tour.id == 3 && tour.w.visited == [0, 1, 3] && tour.travel > 118)
    precondition(c.droplet(0) == c.droplet(12))
    for (index, door) in c.faces[0].doors.prefix(3).enumerated() {
      var visitor = Pilgrim(c)
      visitor.w.pose = Pose(floor: door.offset - door.z, up: door.y, facing: door.z)
      for _ in 0..<80 { visitor.step(Controls(forward: 1), c) }
      precondition(visitor.w.crossings == 1)
      if index == 1 { precondition(visitor.transport.parity == -1 && visitor.id != 0) }
      if index == 2 { precondition(visitor.id == c.disk) }
      var wall = Pilgrim(c)
      wall.w.pose = Pose(floor: door.offset - door.z + door.x * 1.7, up: door.y, facing: door.z)
      for _ in 0..<90 { wall.step(Controls(forward: 1, sprint: true), c) }
      precondition(wall.w.crossings == 0 && door.inverse.point(wall.w.pose.floor).z < -0.32)
    }
    var upside = Pilgrim(c)
    upside.w.pose = Pose(floor: V(10, 1.5, 0), facing: east, court: c.store)
    for _ in 0..<120 { upside.step(Controls(forward: 1), c) }
    precondition(upside.w.crossings == 1 && upside.w.pose.up == -zenith)
    let recovered = try Pilgrim.restore(JSONEncoder().encode(upside))
    precondition(recovered.w.pose.floor == upside.w.pose.floor)
    for orientation in [Rigid(), Pilgrim.inversion] {
      var rider = Pilgrim(c)
      rider.room = orientation
      rider.w.pose = Pose(
        floor: orientation.point(Pilgrim.platform(0)), up: orientation.y, facing: -orientation.z,
        court: c.store)
      for _ in 0..<360 { rider.step(Controls(), c) }
      precondition(distance(rider.w.pose.floor, orientation.point(Pilgrim.platform(3))) < 0.002)
      let stop = rider.w.pose.floor
      rider.motor = false
      for _ in 0..<120 { rider.step(Controls(), c) }
      precondition(distance(stop, rider.w.pose.floor) < 0.001)
    }
    var rail = Pilgrim(c)
    rail.w.pose = Pose(floor: V(0, 1.5, 0), facing: east, court: c.store)
    for _ in 0..<300 { rail.step(Controls(forward: 1), c) }
    precondition(rail.w.pose.floor.x < 2 && rail.w.pose.floor.x > 1.7)
    var transport = Transport()
    var w = Walker()
    w.velocity = east * 4
    for _ in 0..<10000 {
      transport.apply(Rigid(), factor: 0.75, reflect: false, to: &w)
      transport.apply(Rigid(), factor: 4 / 3, reflect: false, to: &w)
    }
    precondition(length(w.velocity) == 4 && transport.scale == 1)
    print(
      "Two-ride demo, three doors and jambs, shop rail, inversion save and 10,000 scale round trips passed"
    )
    var disk = Pilgrim(c)
    disk.w.pose = Pose(floor: .zero, court: c.disk)
    for _ in 0..<24000 { disk.step(Controls(forward: 1, sprint: true), c) }
    precondition(disk.tiles > 50 && disk.transport.basis.valid && length(disk.diskPoint.xy) < 1)
    print(
      "Off-center bidirectional traversal, belt, resume, six circuit policies and hyperbolic walk passed"
    )
  }
}
