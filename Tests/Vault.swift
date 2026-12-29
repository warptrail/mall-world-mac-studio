import Foundation
import simd

@main struct VaultChecks {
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
    var disk = Pilgrim(c)
    disk.w.pose = Pose(floor: .zero, court: c.disk)
    for _ in 0..<24000 { disk.step(Controls(forward: 1, sprint: true), c) }
    precondition(disk.tiles > 50 && disk.transport.basis.valid && length(disk.diskPoint.xy) < 1)
    print(
      "Off-center bidirectional traversal, belt, resume, six circuit policies and hyperbolic walk passed"
    )
  }
}
