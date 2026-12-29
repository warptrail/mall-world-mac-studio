import Foundation
import simd

@main struct Check {
  static func main() {
    var w = generate(2107)
    defer { free(w.vertices) }
    let edges = withUnsafeBytes(of: &w.edges) {
      Array($0.bindMemory(to: RouteEdge.self).prefix(Int(w.count)))
    }
    var p = Walker()
    func run(_ n: Int, _ c: Controls) { for _ in 0..<n { p.step(c, edges) } }
    let go = Controls(forward: 1)
    run(1, Controls(jump: true))
    assert(p.height > 0)
    run(120, Controls())
    assert(p.grounded)
    run(240, Controls(forward: -1))
    assert(p.position.z < 3.51)
    for (index, e) in edges.enumerated() {
      p = Walker()
      p.teleport(Int(e.a))
      p.pose.facing = normals[Int(e.b)]
      for _ in 0..<1200 {
        p.step(go, edges)
        if p.pose.court == Int(e.b) { break }
      }
      assert(p.pose.court == Int(e.b), "flight \(index)")
      assert(length(p.pose.up + normals[Int(e.b)]) < 0.001)
      run(60, Controls())
      p.recover()
      assert(p.pose.court == Int(e.b))
    }
    p = Walker()
    p.pose.floor = V(-6, -16, 0)
    p.pose.facing = V(0, 0, 1)
    run(360, go)
    assert(p.crossings == 1 && abs(p.position.x + 12) < 0.01 && p.velocity.z < -3)
    // Follow the entire uphill cycle, steering at the centre of each court.
    p = Walker()
    for e in edges.prefix(6) {
      assert(p.pose.court == Int(e.a))
      p.pose.facing = normals[Int(e.b)]
      for _ in 0..<1500 {
        p.step(go, edges)
        if p.pose.court == Int(e.b) && length(p.position - normals[Int(e.b)] * 16) < 0.27 { break }
      }
      run(30, Controls())
      assert(length(p.position - normals[Int(e.b)] * 16) < 0.25)
    }
    assert(p.pose.court == 0 && p.visited.count == 6)
    let restored = try! JSONDecoder().decode(Walker.self, from: JSONEncoder().encode(p))
    assert(restored.position == p.position && restored.visited == p.visited)
    p = Walker()
    run(210, go)
    run(50, Controls())
    let start = p.pose.s
    run(100, Controls())
    assert(p.pose.s > start + 0.85)
    p.motor = false
    let stopped = p.pose.s
    run(60, Controls())
    assert(p.pose.s == stopped)
    run(90, Controls(strafe: 1))
    assert(abs(p.pose.lateral) <= Float(edges[0].width) * 0.5 - 0.339)
    run(45, Controls(duck: true))
    assert(p.eye < 1.1)
    p = Walker()
    p.pose.floor = V(-9, -16, 0)
    run(360, go)
    assert(p.position.z < -7 && p.position.z >= -7.06)
    print("Continuous cycle, JSON, motor, rail, crouch and record shop passed")
    print("Jump, wall, all eight gravity links, recovery and portal passed")
  }
}
