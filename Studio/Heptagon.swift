import Foundation
import simd

// Hyperboloid H², signature (++−). World X,Z become the first two
// coordinates. Build just the rings around the current chamber.
enum Heptagon {
  typealias P = SIMD2<Float>
  static let radius: Float = 18
  static let apothem = acosh(cos(Float.pi / 3) / sin(Float.pi / 7))
  static let origin = V(0, 0, 1)
  static func direction(_ i: Int) -> P {
    let a = Float(i) * 2 * .pi / 7
    return P(sin(a), -cos(a))
  }
  static func product(_ a: V, _ b: V) -> Float { dot(a.xy, b.xy) - a.z * b.z }
  static func distance(_ a: V, _ b: V) -> Float { radius * acosh(max(1, -product(a, b))) }
  static func boost(_ p: V) -> simd_float3x3 {
    let u = p.xy / (1 + p.z)
    return simd_float3x3(V(P(1, 0) + p.x * u, p.x), V(P(0, 1) + p.y * u, p.y), p)
  }
  static func across(_ i: Int) -> simd_float3x3 {
    // Half turn at the side midpoint. An involution, so return
    // through the same numbered side in the adjacent chart.
    let q = V(direction(i) * sinh(2 * apothem), cosh(2 * apothem))
    return boost(q) * simd_float3x3(diagonal: V(-1, -1, 1))
  }
  static func corner(_ i: Int) -> V {
    let k = normalize(direction(i) + direction(i + 1)) * (tanh(apothem) / cos(.pi / 7))
    return V(k, 1) / sqrt(1 - length_squared(k))
  }
  static func neighborhood(_ depth: Int) -> [simd_float3x3] {
    var cells = [matrix_identity_float3x3]
    var start = 0
    for _ in 0..<min(max(depth, 0), 3) {
      let end = cells.count
      for i in start..<end {
        for j in 0..<7 {
          let m = cells[i] * across(j)
          if !cells.contains(where: { simd_distance_squared($0[2], m[2]) < 0.0001 }) {
            cells.append(m)
          }
        }
      }
      start = end
    }
    return cells
  }
}
extension SIMD3 where Scalar == Float { var xy: SIMD2<Float> { SIMD2(x,y) } }
