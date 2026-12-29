import Foundation
import simd

@main struct ArtChecks {
  static func main() {
    let plan = Cathedral()
    var count = 0
    func check(_ draw: (ArcadeMesh) -> Void) {
      let m = ArcadeMesh()
      draw(m)
      precondition(!m.vertices.isEmpty && m.vertices.count % 3 == 0)
      for v in m.vertices {
        precondition(length(v.normal) > 0 && length(v.normal) < 5 && length(v.position) < 130)
      }
      count += m.vertices.count / 3
    }
    for i in plan.faces.indices { check { $0.arcade(plan, i, false) } }
    for r in plan.routes { check { $0.causeway(r, plan) } }
    check { $0.orrery(plan) }
    check { $0.vaultLining(plan) }
    check { $0.glass(plan.routes[0], plan) }
    check { $0.orchid(plan, 2) }
    check { $0.seven(plan, wire: false) }
    print(count, "triangles checked")
  }
}
