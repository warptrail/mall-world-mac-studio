import Foundation
import simd

typealias V = SIMD3<Float>
let normals: [V] = [V(0, -1, 0), V(0, 1, 0), V(1, 0, 0), V(-1, 0, 0), V(0, 0, 1), V(0, 0, -1)]
struct Controls {
  var forward: Float = 0, strafe: Float = 0
  var jump = false, sprint = false, duck = false
}
struct Pose: Codable {
  var floor = V(0, -16, 1), up = V(0, 1, 0), facing = V(0, 0, -1)
  var court = 0, link = -1
  var s: Float = 0, lateral: Float = 0, pitch: Float = 0
}
struct Walker: Codable {
  var pose = Pose(), safe = Pose()
  var velocity = V.zero
  var height: Float = 0, vertical: Float = 0, eye: Float = 1.56, phase: Float = 0, impact: Float = 0
  var sound = true
  var flying = false, effects = true, motor = true, crossings = 0, visited: Set<Int> = [0]
  var grounded: Bool { height == 0 && !flying }
  var position: V { pose.floor + pose.up * height }
  var camera: V {
    position + pose.up
      * (eye + (effects ? sin(phase) * min(length(velocity), 4) * 0.007 - impact : 0))
  }
  var right: V { cross(pose.facing, pose.up) }
  var look: V { simd_quatf(angle: pose.pitch, axis: right).act(pose.facing) }
  mutating func rotate(_ x: Float, _ y: Float) {
    pose.facing = normalize(simd_quatf(angle: -x, axis: pose.up).act(pose.facing))
    pose.pitch = min(1.45, max(-1.45, pose.pitch - y))
  }
  mutating func recover() {
    pose = safe
    velocity = .zero
    height = 0
    vertical = 0
    flying = false
    impact = 0
  }
  mutating func teleport(_ i: Int) {
    pose = Pose()
    pose.court = i
    pose.floor = normals[i] * 16
    pose.up = -normals[i]
    pose.facing = i < 2 ? V(0, 0, -1) : V(0, 1, 0)
    safe = pose
    recover()
    visited.insert(i)
  }
  static let dt: Float = 1 / 120
  mutating func step(_ input: Controls, _ links: [RouteEdge]) {
    let dt = Self.dt
    integrate(input)
    if flying {
      pose.floor += velocity * dt
      return
    }
    if pose.link < 0 { moveCourt(links) } else { moveFlight(links[pose.link]) }
    if grounded && pose.link < 0 { safe = pose }
  }
  mutating func integrate(_ input: Controls, gravity: Float = 15) {
    let dt = Self.dt
    var wish = (flying ? look : pose.facing) * input.forward + right * input.strafe
    if flying { wish += pose.up * ((input.jump ? 1 : 0) - (input.duck ? 1 : 0)) }
    let speed: Float = input.duck && !flying ? 1.65 : input.sprint ? 6.4 : 3.45
    let delta = wish * (speed / max(1, length(wish))) - velocity
    let accel: Float = flying ? 35 : grounded ? 24 : 5
    velocity += delta * min(1, accel * dt / max(0.0001, length(delta)))
    if flying { return }
    eye += (input.duck ? 1.01 - eye : 1.56 - eye) * dt * 14
    impact *= 0.91
    if input.jump && grounded && !input.duck { vertical = 5.3 }
    vertical -= gravity * dt
    height += vertical * dt
    if height <= 0 {
      if vertical < -2 { impact = min(0.11, -vertical * 0.014) }
      height = 0
      vertical = 0
      phase += length(velocity) * dt * 2.7
    }
  }
  // Court coordinates are unconstrained within the balcony and each open door.
  mutating func moveCourt(_ links: [RouteEdge]) {
    let center = normals[pose.court] * 16
    for i in 0..<3 where abs(pose.up[i]) < 0.5 {
      var q = pose.floor
      q[i] += velocity[i] * Self.dt
      let d = q - center
      if pose.court == 0 && d.x < -3.5 {
        if insideGallery(d.x, d.z) {
          pose.floor = q
          if q.z > 8 {
            // Two shop thresholds are glued by a half turn about their midpoint.
            pose.floor = V(-18 - q.x, q.y, 16 - q.z)
            pose.facing = V(-pose.facing.x, 0, -pose.facing.z)
            velocity = V(-velocity.x, 0, -velocity.z)
            crossings += 1
          }
        } else {
          velocity[i] = 0
        }
        continue
      }
      if simd_reduce_max(abs(d)) <= 3.5
        && !(simd_reduce_add(abs(d)) > 5.6 && simd_reduce_max(abs(d)) > 2.8
          && simd_reduce_add(abs(d)) - simd_reduce_max(abs(d)) > 2.8)
      {
        pose.floor = q
        continue
      }
      var accepted = false
      for (id, e) in links.enumerated() where e.a == pose.court || e.b == pose.court {
        let fromStart = e.a == pose.court
        let axis = normals[Int(fromStart ? e.b : e.a)]
        let along = dot(axis, d)
        let side = cross(fromStart ? axis : -axis, pose.up)
        let x = dot(side, d)
        guard along >= 3.5 && abs(x) <= Float(e.width) * 0.5 - 0.34 else { continue }
        accepted = true
        pose.floor = q
        if along >= 4 {
          pose.link = id
          pose.s = fromStart ? along : Float(e.length) - along
          pose.lateral = x
          return
        }
        break
      }
      if !accepted { velocity[i] = 0 }
    }
  }
  func insideGallery(_ x: Float, _ z: Float) -> Bool {
    if x >= -14.45 && abs(z) <= 2.12 { return true }
    if z < -2 && z > -7.06 && abs(x + 9) < (z > -2.97 ? 1.02 : 1.92) { return true }
    for mid: Float in [-6, -12] {
      let width: Float = z < 2.95 || z > 6.55 ? 1.04 : 2.07
      if z > 2 && abs(x - mid) < width { return true }
    }
    return false
  }
  mutating func moveFlight(_ e: RouteEdge) {
    let old = samplePath(e, pose.s)
    let side = cross(old.forward, old.up)
    let belt: Float = pose.link == 0 && pose.s < 11.4 && grounded && motor ? 1.15 : 0
    pose.s += (dot(velocity, old.forward) + belt) * Self.dt
    let limit = Float(e.width) * 0.5 - 0.34
    pose.lateral += dot(velocity, side) * Self.dt
    if abs(pose.lateral) > limit {
      pose.lateral = min(limit, max(-limit, pose.lateral))
      velocity -= side * dot(side, velocity)
    }
    let frame = samplePath(e, pose.s)
    let q = simd_quatf(from: pose.up, to: frame.up)
    pose.facing = normalize(cross(frame.up, cross(q.act(pose.facing), frame.up)))
    velocity = q.act(velocity)
    velocity -= frame.up * dot(velocity, frame.up)
    pose.up = frame.up
    pose.floor = frame.foot + side * pose.lateral
    if pose.s < 4 || pose.s > Float(e.length) - 4 {
      pose.court = Int(pose.s < 4 ? e.a : e.b)
      pose.link = -1
      visited.insert(pose.court)
    }
  }
}
