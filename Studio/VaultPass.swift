import MetalKit

enum Layer: String, CaseIterable, Hashable {
  case architecture = "Architecture"
  case solid = "Polyhedral edges"
  case graph = "District graph"
  case gravity = "Gravity"
  case portal = "Portal transforms"
  case axes = "Symmetry axes"
  case phi = "Golden sections"
  case compass = "Construction lines"
  case recursion = "Recursive instances"
  case local = "Local frames"
  case path = "Holonomy"
  case collision = "Collision surfaces"
}
extension ArcadeMesh {
  func triad(_ f: Rigid, _ size: Float, _ parity: Float = 1) {
    let p = f.offset
    beam(p, p + f.x * size * parity, 0.092, 0x8ff4363)
    beam(p, p + f.y * size, 0.092, 0x857ff91)
    beam(p, p + f.z * size, 0.092, 0x84caaff)
  }
  func skeleton(_ c: Cathedral, _ layers: Set<Layer>) {
    let n = Float(c.sides)
    let edge = c.radius * tan(c.routes[0].angle / 2)
    for (i, face) in c.faces.enumerated() {
      let f = face.frame
      let p = f.offset
      if layers.contains(.gravity) {
        beam(p + f.y * 9, p, 0.16, 0x8ff5842)
        for s: Float in [-1, 1] { beam(p, p + f.y * 2 + f.x * s, 0.15, 0x8ff5842) }
      }
      if layers.contains(.axes) { beam(.zero, p, 0.092, 0x8ef9cfd) }
      if layers.contains(.local) { triad(f, 4) }
      if layers.contains(.phi) {
        ring(p + f.y * 0.12, f.x, f.z, c.apothem / Compass.phi, 0.064, 0x8ffe560)
      }
      if layers.contains(.compass) {
        for door in face.doors { beam(p + f.y * 0.13, door.offset + f.y * 0.13, 0.065, 0x8ffffff) }
      }
      if layers.contains(.portal) {
        let dest = (i + max(1, c.faces.count / 2 + c.settings.accentIndex % 3 - 1)) % c.faces.count
        let a = face.doors[1]
        let b = c.faces[dest].doors[1]
        beam(a.offset, b.offset, 0.12, 0x8ff429e)
        triad(a, 2)
        triad(Rigid(b.offset, x: b.x, y: b.y, z: -b.z), 2)
      }
      if layers.contains(.recursion) {
        frame = face.doors[0]
        for j in 0..<c.settings.recursiveDepth {
          let k = pow(1 - c.settings.scaleDistortion, Float(j))
          ring(V(0, 2, -0.5 - Float(j) * 0.28), east, zenith, k * 2, 0.076, 0x8ffcf79, 2 * .pi, 5)
        }
        frame = Rigid()
      }
      if layers.contains(.collision) {
        for v in face.props {
          ring(f.point(V(v.x, 0.18, v.z)), f.x, f.z, v.y, 0.045, 0x848ff94, 2 * .pi, 10)
        }
        let half = c.apothem * tan(.pi / (2 * n))
        for d in face.doors { beam(d.offset - d.x * half, d.offset + d.x * half, 0.11, 0x848ff94) }
      }
    }
    for r in c.routes {
      let a = c.faces[r.a].frame.offset
      let b = c.faces[r.b].frame.offset
      if layers.contains(.solid) {
        let p = a - r.start.z * edge
        let v = r.start.x * edge * tan(.pi / n)
        beam(p - v, p + v, 0.22, 0x8f9c671)
      }
      if layers.contains(.graph) { beam(a, b, 0.18, 0x839e8ff) }
      if layers.contains(.collision) {
        for side: Float in [-1, 1] {
          var last = r.start
          for i in 1...18 {
            let f = r.frame(r.length * Float(i) / 18)
            let d = V(side * r.half, 0.11, 0)
            beam(last.point(d), f.point(d), 0.08, 0x848ff94)
            last = f
          }
          for end in [r.start, r.end] {
            beam(
              end.offset + end.x * side * r.half,
              end.offset + end.x * side * c.apothem * tan(.pi / (2 * n)), 0.1, 0x848ff94)
          }
        }
      }
    }
  }
}

final class VaultPass {
  struct Key: Equatable {
    let settings: CathedralSettings, layers: Set<Layer>
  }
  struct Part {
    let id: Int, near: MTLBuffer, far: MTLBuffer?
  }
  var built: Key?, busy = false
  var batches = [Part]()
  func ready(_ s: Studio, _ device: MTLDevice) -> Bool {
    let c = s.cathedral
    let key = Key(settings: c.settings, layers: s.layers)
    if built == key { return true }
    guard !busy && c.valid else { return false }
    busy = true
    DispatchQueue.global(qos: .userInitiated).async {
      func make(_ draw: (ArcadeMesh) -> Void) -> MTLBuffer? {
        let mesh = ArcadeMesh()
        draw(mesh)
        if mesh.vertices.isEmpty { return nil }
        return mesh.vertices.withUnsafeBytes {
          device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared)
        }
      }
      var parts = [Part]()
      func add(_ id: Int, _ far: MTLBuffer? = nil, _ draw: (ArcadeMesh) -> Void) {
        if let buffer = make(draw) { parts.append(Part(id: id, near: buffer, far: far)) }
      }
      if key.layers.contains(.architecture) {
        for i in c.faces.indices {
          add(i, make { $0.arcade(c, i, true) }) { $0.arcade(c, i, false) }
        }
        add(-3) { $0.vaultLining(c) }
        add(-1) { m in
          for r in c.routes { m.causeway(r, c) }
          m.orrery(c)
        }
      }
      for i in c.store..<c.disk { add(i) { $0.orchid(c, i - c.store) } }
      add(c.disk) { $0.seven(c, wire: !key.layers.contains(.architecture)) }
      add(-2) { $0.skeleton(c, key.layers) }
      if key.layers.contains(.architecture) {
        add(-4) { m in for r in c.routes { m.glass(r, c) } }
      }
      DispatchQueue.main.async {
        self.built = key
        self.batches = parts
        self.busy = false
      }
    }
    return false
  }
  func encode(
    _ e: MTLRenderCommandEncoder, _ s: Studio, _ base: Camera, _ size: CGSize,
    _ sky: MTLRenderPipelineState, _ pass: AtlasPass
  ) {
    let c = s.cathedral
    let p = s.pilgrim
    let overview = s.mode == 2
    let domain = overview || p.id < c.store ? -1 : p.id
    var lens = base
    if domain >= c.store && domain < c.disk {
      let f = p.room.inverse
      lens.eye = Row(f.point(base.eye.xyz), 1)
      lens.right = Row(f.vector(base.right.xyz), base.right.w)
      lens.up = Row(f.vector(base.up.xyz), base.up.w)
      lens.forward = Row(f.vector(base.forward.xyz), 0)
    }
    if s.mode == 0 && p.transport.parity < 0 { lens.right.w *= -1 }
    let stride = MemoryLayout<Camera>.stride
    lens.motion = Row(Float(size.width), Float(size.height), 0, 0)
    e.setRenderPipelineState(sky)
    e.setFragmentBytes(&lens, length: stride, index: 1)
    e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    e.setRenderPipelineState(pass.pipeline)
    var gate = Gate()
    e.setFragmentBytes(&gate, length: MemoryLayout<Gate>.stride, index: 2)
    pass.triangles = 1
    pass.draws = 1
    func draw(_ mesh: MTLBuffer, _ id: Int, _ count: Int? = nil) {
      let n = count ?? mesh.length / MemoryLayout<Vertex>.stride
      lens.light = Row(p.clock, p.water, 0, 1)
      lens.motion = Row(0, 0, Float(id + 32), domain == c.disk ? 25 : 24)
      var local =
        c.faces.indices.contains(id) ? c.faces[id].frame.inverse.matrix : matrix_identity_float4x4
      e.setVertexBytes(&lens, length: stride, index: 1)
      e.setFragmentBytes(&lens, length: stride, index: 1)
      e.setFragmentBytes(&local, length: 64, index: 3)
      e.setVertexBuffer(mesh, offset: 0, index: 0)
      e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: n)
      pass.triangles += n / 3
      pass.draws += 1
    }
    for b in batches where domain < 0 ? b.id < c.store : b.id == domain {
      if overview && b.id == -3 { continue }
      if b.id == -4 { e.setRenderPipelineState(pass.glass) }
      if c.faces.indices.contains(b.id) {
        let f = c.faces[b.id].frame
        if overview && dot(-f.y, lens.eye.xyz) > 24 { continue }
        let far = distance(f.offset, lens.eye.xyz) > 42
        draw(far ? b.far ?? b.near : b.near, b.id)
      } else {
        if domain >= c.store && !s.layers.contains(.architecture) { e.setTriangleFillMode(.lines) }
        draw(b.near, b.id)
        e.setTriangleFillMode(.fill)
      }
    }
    e.setRenderPipelineState(pass.pipeline)
    let mesh = pass.moving
    mesh.vertices.removeAll(keepingCapacity: true)
    mesh.frame = Rigid()
    if domain < 0 && s.layers.contains(.architecture) {
      for i in 0..<(c.faces.count * 5) {
        if let drop = c.droplet(p.water + Float(i) * 0.2) {
          mesh.sphere(drop, 0.11, i == 0 ? 0x1ffc964 : 0x19bfdff, 2)
        }
      }
    }
    if domain >= c.store && domain < c.disk && s.layers.contains(.architecture) {
      let deck = Pilgrim.platform(p.clock)
      for f in [Rigid(), Pilgrim.inversion] {
        mesh.frame = f
        mesh.box(deck - zenith * 0.15, V(2.9, 0.30, 2.4), mesh.bronze)
        mesh.box(deck - zenith * 0.016, V(2.71, 0.04, 2.22), mesh.teal)
        mesh.ring(deck + zenith * 0.028, east, south, 0.77, 0.05, 0x157ffcf, 2 * .pi, 5)
      }
      mesh.frame = Rigid()
    }
    if s.layers.contains(.path) && domain != c.disk {
      var axes = p.transport.basis
      axes.offset = p.w.position + p.w.pose.up * 0.72 + p.w.pose.facing * 3
      if domain >= c.store { axes = p.room.inverse * axes }
      mesh.triad(axes, overview ? 9 : 1, p.transport.parity)
    }
    if !mesh.vertices.isEmpty {
      let dynamic = pass.dynamic[pass.slot]
      pass.slot = (pass.slot + 1) % pass.dynamic.count
      mesh.vertices.withUnsafeBytes { raw in
        guard raw.count <= dynamic.length else { return }
        memcpy(dynamic.contents(), raw.baseAddress!, raw.count)
        draw(dynamic, -2, mesh.vertices.count)
      }
    }
  }
}
