import MetalKit

extension Canvas {
  func atlasSimulation(_ elapsed: Float) -> Walker {
    if record || (benchmark && tour) {
      let ticks = record ? 5 : 2
      for _ in 0..<ticks where driver.tick < CircuitDriver.period * 4 {
        studio.dream.step(Controls(forward: 1))
        driver.tick += 1
      }
      var w = studio.dream.person.walker
      let t = Float(driver.tick) * Walker.dt
      let glance = pow(sin(min(1, max(0, (t - 8.5) / 7)) * Float.pi), 2)
      w.rotate(0.57 * sin(t * 0.54), -0.24 * sin(t * 0.76) - glance * 0.81)
      return w
    }
    if !locked {
      // Moving machinery and water pause together with the simulation.
      if studio.mode != 2 { return active }
    }
    if locked {
      let amount = pending
      pending = .zero
      if studio.mode == 2 {
        studio.orbit += amount
        studio.orbit.y = min(1.45, max(-1.45, studio.orbit.y))
      } else {
        if studio.mode == 1 {
          studio.editor.rotate(amount.x, amount.y)
        } else {
          studio.dream.person.walker.rotate(amount.x, amount.y)
        }
        func held(_ k: UInt16) -> Float { keys.contains(k) ? 1 : 0 }
        let flags = NSEvent.modifierFlags
        accumulator += elapsed
        while accumulator >= Walker.dt {
          let c = Controls(
            forward: held(13) - held(1), strafe: held(2) - held(0),
            jump: jump || studio.mode == 1 && held(49) > 0, sprint: flags.contains(.shift),
            duck: flags.contains(.control))
          if studio.mode == 1 { studio.editor.step(c, []) } else { studio.dream.step(c) }
          jump = false
          accumulator -= Walker.dt
        }
      }
    }
    if studio.mode == 2 {
      let u = studio.orbit
      var w = Walker()
      w.eye = 0
      w.pose.up = zenith
      w.pose.facing = V(-sin(u.x), 0, -cos(u.x))
      w.pose.pitch = -u.y
      w.pose.floor = -w.look * (studio.dream.atlas.settings.radius * 2.65 + studio.explode)
      return w
    }
    return active
  }
  func atlasHUD(_ now: Double, _ camera: Camera) {
    if now - lastHUD < 0.2 { return }
    lastHUD = now
    let s = studio.dream
    let p = s.person
    let w = p.walker
    if studio.landing != p.region { studio.landing = p.region }
    guard studio.mode != 0 || studio.debug || studio.flags.contains(6) else { return }
    let g = s.atlas.gravity(w.pose)
    func vec(_ v: V) -> String { String(format: "%.2f %.2f %.2f", v.x, v.y, v.z) }
    let near = s.atlas.graph.portals.first { e in
      let d = e.from.inverse.point(w.position)
      return e.source == p.region && abs(d.z) < 1 && abs(d.x) < e.halfWidth
    }
    let loc = s.atlas.frames[p.region].inverse.point(w.position)
    let timing = String(
      format: "physics %.2f  CPU %.2f  GPU %.2f ms  Metal %.1f MiB", atlasPass.simMS,
      atlasPass.cpuMS, atlasPass.gpuMS, Double(device!.currentAllocatedSize) / 1_048_576)
    let travel = String(
      format: "%.1f m walked  +%.1f m  %.1f J/kg lifted", p.travel, p.gain, s.energy)
    studio.details = """
      \(p.region) · \(GravityAtlas.names[p.region])    seed \(s.atlas.settings.seed)    surface \(w.pose.link)   \(w.grounded ? "ground":"air")
      local \(vec(loc))    look \(vec(w.look))    up \(vec(w.pose.up))
      v \(vec(w.velocity+w.pose.up*w.vertical))   g \(vec(g.acceleration))  |g| \(g.magnitude)
      gate \(near.map{String($0.id)} ?? "–")  crossings \(w.crossings)   \(travel)
      \(w.visited.count) visited / 16    \(atlasPass.instances) views   \(atlasPass.draws) draws   \(atlasPass.triangles) triangles
      \(timing)
      """
    if studio.flags.contains(6) {
      let paths = AtriumPath.paths(s.atlas, p.region, camera, s.depth, 12)
      studio.unfolded = paths.map {
        "\(String(repeating:"  ",count:$0.depth))↳ gate \($0.previous)   Δ \(vec($0.view.inverse.offset))"
      }.joined(separator: "\n")
    }
  }
}
