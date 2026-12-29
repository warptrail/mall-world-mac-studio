import Foundation
import simd

extension ArcadeMesh {
  func jewel(_ i: Int, _ c: Cathedral) -> Int { accents[(i + c.settings.accentIndex) % 6] }

  func arcade(_ c: Cathedral, _ id: Int, _ low: Bool) {
    let face = c.faces[id]
    let base = face.frame
    let a = c.apothem
    let config = c.settings
    let light = jewel(id, c)
    let h = a * tan(.pi / Float(2 * c.sides))
    frame = base
    // The five cut corners are shop fronts. The original five edges
    // carry a spoke each, in the colour of its actual destination.
    for (i, j) in face.neighbors.enumerated() {
      let dir = normalize(base.inverse.vector(c.faces[j].frame.offset - base.offset) * V(1, 0, 1))
      let step = Rigid(origin: dir * a, up: zenith, forward: -dir)
      for (k, f) in [base * step, face.doors[i]].enumerated() {
        frame = f
        let l = V(-h, 0, 0)
        let r = V(h, 0, 0)
        let p = V(0, 0, -a)
        quad(p, l, r, r, marble)
        quad(l, r, r - zenith, l - zenith, teal)
        beam(l - zenith * 0.46, r - zenith * 0.46, 0.19, light)
        if k == 1 {
          facade(i, id, c, h, low)
          continue
        }
        let dest = jewel(j, c)
        for s: Float in [-1, 1] {
          let start = V(2.45 * s, 0, 0)
          beam(start + zenith, start + zenith + east * s * (h - 2.45), 0.105, bronze)
          beam(start, start + zenith, 0.14, bronze)
          if !low {
            beam(V(s * 0.32, 0.013, 0), V(s * 0.14, 0.013, 3.6 - a), 0.032, bronze)
            beam(V(s * 2.29, 0.025, 0), V(s * 2.29, 0.025, -2), 0.055, dest)
          }
        }
        if !low {
          ring(V(0, 0.022, 4.35 - a), east, south, 0.38, 0.09, dest, 2 * .pi, 12)
          let sign = V(-2.84, 1.56, 0)
          box(sign, V(2.68, 0.74, 0.23), ink)
          marquee(Cathedral.names[j].uppercased(), sign - south * 0.125, dest)
          box(V(-2.84, 0.68, 0), V(0.17, 1.36, 0.24), bronze)
        }
      }
    }
    frame = base
    let o = zenith * 0.014
    ring(o, east, south, 3.68, 0.065, bronze)
    if !low {
      let g = Compass(scale: 3.52, depth: Int(config.sacredGeometryDensity * 3))
      for (thin, u, v, w) in g.penrose {
        quad(u + o, v + o, w + o, w + o, thin ? 0x2385263 : 0x2266964)
        beam(u + o * 2, v + o * 2, 0.024, bronze)
      }
      for r: Float in [1, 1.62, 3.53, 3.9] {
        ring(o * 2, east, south, r, 0.035, r == 1 ? light : bronze, 2 * .pi, 60)
      }
      for i in 0..<config.symmetry {
        let d = Compass.radial(Float(i) * 2 * .pi / Float(config.symmetry) + config.azimuth)
        let x = cross(d, zenith)
        let t = o * 3
        quad(t, t + d * 0.8 + x * 0.15, t + d * 1.54, t + d * 0.8 - x * 0.15, bronze)
      }
    }
    for p in face.props {
      let foot = V(p.x, 0, p.z)
      if p.y > 2 {
        if !low {
          fountain(foot, light)
        } else {
          box(foot + zenith * 0.3, V(3.4, 0.6, 3.4), marble)
        }
        let top = foot + zenith * 7
        ring(top, east, south, 0.94, 0.2, bronze)
        sphere(top, 0.52, light)
        let jets = 3 + Int(config.phase * 4)
        for i in 0..<jets {
          let delta = Compass.radial(Float(i) * 2 * .pi / Float(jets)) * 0.86
          beam(top + delta, foot + delta + zenith * 0.5, 0.13, 0x445c6c3)
        }
      } else if p.y > 1 {
        palm(foot, 4.3)
        if !low {
          for t in Compass(scale: 1.75, depth: config.recursiveDepth - 1).fractal(
            east, -east, zenith * 1.6)
          {
            let origin = foot + zenith * 1.4
            quad(origin + t[0], origin + t[1], origin + t[2], origin + t[2], 0x51ac74)
          }
        }
      } else if !low {
        frame = Rigid(origin: base.point(foot), up: base.y, forward: base.vector(-foot))
        if p.x > 0 && p.z > 0 {
          box(zenith * 0.98, V(1.18, 1.96, 0.82), 0x742143)
          box(V(0, 1.17, -0.42), V(1, 1.25, 0.04), 0x143c4aa)
          for i in 0..<5 {
            box(V(0.34, 0.78 + 0.16 * Float(i), -0.46), V(0.18, 0.1, 0.07), lamp)
          }
          box(V(0, 0.29, -0.43), V(0.83, 0.23, 0.04), ink)
        } else if p.z < 0 {
          box(zenith * 0.46, V(0.76, 0.92, 0.76), teal)
          box(zenith * 0.94, V(0.78, 0.05, 0.78), bronze)
          box(zenith * 0.97, V(0.54, 0.03, 0.54), ink)
        } else {
          box(zenith * 0.47, V(1.48, 0.22, 0.7), 0x823754)
          box(V(0, 0.82, 0.31), V(1.48, 0.64, 0.13), 0x752844)
          for x: Float in [-0.55, 0.55] { box(V(x, 0.21, 0), V(0.1, 0.42, 0.6), bronze) }
        }
        frame = base
      }
    }
  }

  func facade(_ j: Int, _ id: Int, _ c: Cathedral, _ h: Float, _ low: Bool) {
    let light = j == 1 ? 0x1fa67af : j == 2 ? 0x14beee2 : jewel(id, c)
    let height = min(16, 2 * h * Compass.phi)
    let front = V(0, 0, -0.16)
    box(V(0, height / 2, 2.7), V(2 * h, height, 5.4), j % 2 == 0 ? 0x252414f : teal)
    // The sides are visible over the balustrade from other districts.
    for x in [-h, h] {
      for y in [0.23, 4.31, height - 0.19] {
        box(V(x, y, 2.67), V(0.19, 0.17, 5.48), bronze)
      }
      for z: Float in [1.4, 2.7, 4] {
        box(V(x, height * 0.51, z), V(0.11, height * 0.93, 0.63), 0x7345663)
        box(V(x, height * 0.51, z), V(0.18, height * 0.9, 0.068), bronze)
      }
    }
    box(V(0, 2.13, -0.04), V(h * 2 - 0.4, 4.26, 0.1), 0x7314555)
    if j < 3 {
      box(V(0, 2.15, -0.107), V(3.7, 4.3, 0.02), ink)
      for x: Float in [-1.91, 1.91] {
        box(V(x, 2.15, -0.14), V(0.14, 4.3, 0.15), bronze)
        box(V(x, 2.15, -0.23), V(0.032, 4.3, 0.045), light)
      }
      // Portal motif repeats on each floor in Orchid.
      ring(front + zenith * 2, east, zenith, 1.12, 0.052, light, 2 * .pi, [5, 4, 7][j])
      if j == 1 { beam(V(0, 0.92, -0.16), V(0, 3.08, -0.16), 0.06, light) }
    }
    box(V(0, 4.76, -0.33), V(2 * h, 1, 0.8), ink)
    for y: Float in [4.26, 5.26, height] {
      box(V(0, y, -0.4), V(h * 2, 0.13, 1.02), bronze)
      box(V(0, y - 0.1, -0.88), V(h * 2, 0.055, 0.055), light)
    }
    if !low { marquee(["ORCHID", "ECHO", "SEVEN", "RECORDS", "FERN"][j], V(0, 4.79, -0.75), lamp) }
    for x in [-h, h] {
      box(V(x, height / 2, 0), V(0.54, height, 0.54), marble)
      box(V(x, height / 2, -0.28), V(0.13, height, 0.07), bronze)
      for y: Float in [0.48, 4.24, height - 0.4] { box(V(x, y, 0), V(0.88, 0.34, 0.88), bronze) }
    }
    // Deep window reveals and a stepped crown above the fanlight.
    for sign: Float in [-1, 1] {
      for k in 0...2 {
        let x = sign * (2.16 + Float(k) * (h - 2.52) * 0.5)
        box(V(x, 2.09, -0.17), V(0.07, 4.18, 0.18), bronze)
      }
      for y: Float in [0.32, 3.46, 3.68] {
        box(V(sign * (h + 2) / 2, y, -0.17), V(h - 2, 0.076, 0.16), bronze)
      }
      if !low {
        let a = V(sign * (h - 0.82), 3.12, -0.37)
        beam(a, a + south * 0.35, 0.24, bronze)
        sphere(a, 0.2, lamp)
      }
    }
    let crown = min(h + 5.8, height - 1.4)
    for y in [crown, height - 0.94] {
      box(V(0, y, -0.18), V(2 * h, 0.22, 0.66), marble)
      box(V(0, y - 0.15, -0.47), V(2 * h, 0.094, 0.13), bronze)
    }
    if height - crown > 1.8 {
      for i in -4...4 {
        let x = Float(i) * h / 5
        let y = (height + crown - 0.9) / 2
        let span = height - crown - 1.32
        box(V(x, y, -0.08), V(h / 6, span, 0.22), 0x7466168)
        box(V(x, y, -0.21), V(0.06, span * 0.86, 0.07), i % 2 == 0 ? light : bronze)
      }
    }
    let center = V(0, 5.42, -0.12)
    ring(center, east, zenith, h - 0.34, 0.27, marble, .pi, low ? 8 : 24)
    ring(center, east, zenith, h - 0.63, 0.084, light, .pi, low ? 8 : 24)
    if !low {
      let n = c.settings.symmetry
      for i in 0..<n {
        let angle = Float.pi / Float(n)
        let t = Float(i) * angle
        let p = center + (east * cos(t) + zenith * sin(t)) * (h - 0.76)
        let q = center + (east * cos(t + angle) + zenith * sin(t + angle)) * (h - 0.76)
        quad(center, p, q, q, i % 2 == 0 ? 0x759b4b4 : 0x787426f)
        beam(center, p, 0.082, bronze)
        let petal =
          center - south * 0.055 + (east * cos(t + angle / 2) + zenith * sin(t + angle / 2))
          * (h - 0.75) * 0.69
        ring(petal, east, zenith, (h - 0.75) * sin(angle / 2) * 0.59, 0.052, bronze, 2 * .pi, 8)
        sphere(petal, 0.084, lamp, 3)
      }
      ring(center, east, zenith, h * 0.39, 0.095, bronze, .pi, 16)
      for x: Float in [-2.38, 2.38] where abs(x) < h {
        box(V(x, 2.14, -0.13), V(0.067, 4.28, 0.12), bronze)
      }
      if c.settings.architecturalDensity > 0.55 {
        box(V(0, height - 0.3, -1.6), V(2 * h, 0.28, 3.2), teal)
        for i in -1...1 {
          ring(
            V(Float(i) * h * 0.62, height - 0.46, -1.6), east, south, 0.92, 0.11, bronze, 2 * .pi, 4
          )
          box(V(Float(i) * h * 0.62, height - 0.49, -1.6), V(0.7, 0.045, 0.7), lamp)
        }
      }
    }
  }
  func causeway(_ r: VaultRoute, _ c: Cathedral) {
    let steps = max(8, Int(r.run * 1.8))
    let segments = 12 + Int(16 * c.settings.geometricComplexity)
    let lateral = r.start.x * r.half
    let glow = r.motor ? 0x179eee4 : 0x1ffd490
    var a = r.start
    for i in 1...(steps * 2 + segments) {
      let arc = i > steps && i <= steps + segments
      let d =
        i <= steps
        ? r.run * Float(i) / Float(steps)
        : arc
          ? r.run + (r.angle * r.radius) * Float(i - steps) / Float(segments)
          : r.length - r.run * Float(2 * steps + segments - i) / Float(steps)
      let b = r.frame(d)
      let dh = r.rise / Float(steps)
      let p = a.offset + a.y * (i <= steps ? dh : 0)
      let q = b.offset + b.y * (i > steps + segments ? dh : 0)
      let x = lateral
      if !arc {
        let v = i <= steps ? p : q
        quad(v - x, v + x, v + x - a.y * dh, v - x - a.y * dh, teal)
      }
      if arc {
        if i % 4 == 0 { beam(p - x, p + x, 0.08, bronze) }
      } else {
        quad(p - x, p + x, q + x, q - x, r.motor ? 0x34334b : marble)
      }
      let u = a.offset
      let v = b.offset
      if r.motor {
        let h = a.y * (arc ? 0.024 : dh + 0.024)
        let w = (v - u) * 0.084
        quad(u - x + h, u + x + h, u + x + h + w, u - x + h + w, 0x567cfc7, v - u)
      }
      for side: Float in [-1, 1] {
        let l = u + x * side
        let m = v + x * side
        let la = l + a.y
        let mb = m + b.y
        if !arc { quad(l, m, mb, la, 0x7385464) }
        beam(la, mb, 0.117, bronze)
        beam(l + a.y * 0.28, m + b.y * 0.28, 0.065, glow)
        if i % 4 == 1 { beam(l, la, 0.09, bronze) }
        if arc || i % 2 == 1 { beam(l - a.y * 0.24, m - b.y * 0.24, 0.4, teal) }
      }
      a = b
    }
  }
  func orrery(_ c: Cathedral) {
    let s = c.settings
    frame = Rigid(.zero, rotation: simd_quatf(angle: s.azimuth, axis: zenith))
    sphere(.zero, 3.45, 0x1ffae62, 20)
    for i in 0..<5 {
      let t = (s.latitude / 180 + Float(i) * 0.2) * Float.pi
      ring(
        .zero, east, V(0, cos(t), sin(t)), 5.5 + Float(i) * 0.93, i % 2 == 0 ? 0.19 : 0.094,
        i == 1 ? lamp : bronze, 2 * .pi, 96)
    }
    for (a, b) in Compass(scale: 9).tesseract(s.phase * 2 * .pi) { beam(a, b, 0.054, bronze) }
    frame = Rigid()
    for (i, face) in c.faces.enumerated() {
      let p = -face.frame.y * 10
      sphere(p, 0.61, jewel(i, c), 6)
      beam(p, p * 1.31, 0.14, bronze)
    }
  }
}

extension ArcadeMesh {
  func orchid(_ c: Cathedral, _ level: Int) {
    let light = jewel(level, c)
    for inverted in [false, true] {
      frame = inverted ? Pilgrim.inversion : Rigid()
      for i in 0..<26 {
        let a: Float = i == 0 ? 14 : 6.5 - Float(i) * 0.5
        let b: Float = i == 25 ? -14 : 6 - Float(i) * 0.5
        let y = Pilgrim.level(b)
        box(V(0, y - 0.16, (a + b) / 2), V(24, 0.32, a - b), marble)
        for x: Float in [-2.2, 2.2] {
          box(V(x, y + 0.012, (a + b) / 2), V(0.08, 0.03, a - b), light)
        }
      }
      for x: Float in [-2.24, 2.24] {
        beam(V(x, 1, 6), V(x, 4, -6), 0.11, bronze)
        for j in -3...3 {
          let z = Float(j) * 2
          let v = V(x, Pilgrim.level(z), z)
          beam(v, v + zenith, 0.085, bronze)
        }
      }
    }
    for s: Float in [-1, 1] {
      let y: Float = s > 0 ? 0 : 3
      frame = .door(V(0, y, s * 14), s * south)
      box(V(0, 4, 0.3), V(24, 14, 0.55), teal)
      box(V(0, 2.16, 0), V(3.8, 4.32, 0.08), ink)
      for x: Float in [-1.92, 1.92] { box(V(x, 2.15, -0.12), V(0.12, 4.3, 0.2), bronze) }
      marquee(
        s > 0 ? "RETURN" : level == c.settings.recursiveDepth - 1 ? "INFINITY" : "ORCHID",
        V(0, 4.9, -0.1), lamp)
      for i in 0...level {
        ring(V(0, 2, -0.09), east, zenith, 1.55 * pow(0.66, Float(i)), 0.067, light, 2 * .pi, 5)
      }
      frame = .door(V(s * 12, 0, 0), east * s)
      box(V(0, 5, 0.4), V(28, 12, 0.8), ink)
      for j in -3...3 {
        let x = Float(j) * 4
        if j == 0 && s > 0 {
          box(V(0, 3.62, -0.06), V(3.7, 4.3, 0.12), teal)
          ring(V(0, 3.7, -0.14), east, zenith, 1.28, 0.09, light, 2 * .pi, 4)
          marquee("INVERT", V(0, 6.4, -0.17), lamp)
          continue
        }
        box(V(x, 3.6, -0.06), V(3.8, 6.8, 0.11), 0x7733d60)
        box(V(x + 1.91, 4, -0.2), V(0.21, 8, 0.41), bronze)
        box(V(x, 7, -0.2), V(4, 0.08, 0.1), light)
        marquee(j % 2 == 0 ? "ORCHID" : "SALE", V(x, 6.4, -0.17), lamp)
      }
    }
    frame = Rigid()

    for x in [-8, 0, 8] {
      for z in [-9, 9] {
        let p = V(Float(x), 11.08 - Pilgrim.level(Float(x)), Float(z))
        ring(p, east, south, 3, 0.22, bronze)
        ring(p, east, south, 2.7, 0.11, light)
        for i in 0..<10 {
          let a = Compass.radial(Float(i) * 0.2 * .pi) * 2.62
          let b = Compass.radial(Float(i + 1) * 0.2 * .pi) * 2.62
          quad(p, p + a, p + b, p + b, i % 2 == 0 ? 0x1599786 : 0x19d5874)
        }
      }
    }
  }

  // Positions stored in the Klein disk. The vertex shader recenters
  // geodesic chords on the observer every frame.
  func seven(_ c: Cathedral, wire: Bool) {
    let r = Heptagon.radius
    func project(_ v: V) -> V { V(v.x, 0, v.y) * (r / v.z) }
    for m in Heptagon.neighborhood(2 + Int(c.settings.spatialDistortion * 1.8)) {
      let center = project(m[2])
      let scale = 1 / m[2].z
      let corners = (0..<7).map { project(m * Heptagon.corner($0)) }
      for i in 0..<7 {
        let p = corners[i]
        let q = corners[(i + 1) % 7]
        let top = zenith * 5
        if !wire {
          quad(center, p, q, q, 0x2d4bda7)
          quad(p + top, q + top, q + top * 1.23, p + top * 1.23, teal)
        }
        beam(p, p + top, max(0.006, 0.37 * scale), bronze)
        beam(p + top, q + top, max(0.006, 0.18 * scale), lamp)
        beam(p + zenith * 0.02, q + zenith * 0.02, 0.05 * scale, 0x156edce)
        beam(center + zenith * 0.03, p + zenith * 0.03, 0.036 * scale, bronze)
      }
    }
  }
}

extension ArcadeMesh {
  // A second shell just outside the generating polyhedron catches views
  // through the voids. Each edge carries a recessed gallery of lit bays.
  func vaultLining(_ c: Cathedral) {
    let a = 1.16 * c.radius * tan(c.routes[0].angle / 2)
    let h = a * tan(.pi / Float(c.sides))
    let bays = max(4, Int(2 * h / 5))
    let width = 2 * h / Float(bays)
    for r in c.routes {
      for (i, axis) in [(r.a, -r.start.z), (r.b, r.end.z)] {
        let f = c.faces[i].frame
        frame = Rigid(origin: f.offset * 1.16 + axis * a, up: f.y, forward: -axis)
        let l = V(-h, 0, 0)
        let right = V(h, 0, 0)
        quad(V(0, 0, -a), l, right, right, 0x28253f)
        beam(l, right, 0.65, bronze)
        for scale: Float in [0.67, 0.82, 0.94] {
          let p = V(0, 0.24, a * (scale - 1))
          beam(
            p - east * h * scale, p + east * h * scale, 0.19, scale == 0.82 ? jewel(i, c) : bronze)
        }
        for k in 0..<bays {
          let x = (Float(k) + 0.5) * width - h
          let p = V(0.8 * x, 0.08, -a * 0.2)
          let u = east * width * 0.35
          let v = south * a * 0.12
          quad(p - u - v, p + u - v, p + u + v, p - u + v, k % 2 == 0 ? 0x7386671 : 0x7724660)
          beam(p - v, p + v, 0.13, bronze)
          beam(p - u, p + u, 0.11, bronze)
          beam(p - u + v, p + u + v, 0.12, lamp)
        }
        beam(l, V(0, 0.12, -a), 0.3, marble)
      }
    }
    frame = Rigid()
  }
}

extension ArcadeMesh {
  func glass(_ r: VaultRoute, _ c: Cathedral) {
    let n = 12 + Int(16 * c.settings.geometricComplexity)
    let x = r.start.x * r.half
    var a = r.frame(r.run)
    for i in 1...n {
      let b = r.frame(r.run + r.angle * r.radius * Float(i) / Float(n))
      quad(a.offset - x, a.offset + x, b.offset + x, b.offset - x, 0x94ba6b7)
      for s: Float in [-1, 1] {
        let u = a.offset + x * s
        let v = b.offset + x * s
        quad(u, v, v + b.y, u + a.y, 0x95bc7c3)
      }
      a = b
    }
  }
}
