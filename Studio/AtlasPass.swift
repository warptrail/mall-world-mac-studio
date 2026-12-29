import MetalKit

struct AtriumPath {
  var domain: Int
  var view = Rigid()
  var previous = -1, depth = 0
  var clips = [Gate]()
  var exits = [Gate]()
  var bounds = Row(-1, -1, 1, 1)
  // Positive-depth aperture projections are convex. Intersect their
  // conservative NDC bounds before paying for another copy of a district.
  static func window(_ f: Rigid, _ e: SpatialPortal, _ camera: Camera, _ parent: Row) -> Row? {
    var a = Row(1, 1, -1, -1)
    for x in [-e.halfWidth, e.halfWidth] {
      for y in [Float(0), e.height] {
        let d = f.point(V(x, y, 0)) - camera.eye.xyz
        let z = dot(d, camera.forward.xyz)
        if z < 0.03 { return parent }
        let u = dot(d, camera.right.xyz) * camera.right.w / z
        let v = dot(d, camera.up.xyz) * camera.up.w / z
        a = Row(min(a.x, u), min(a.y, v), max(a.z, u), max(a.w, v))
      }
    }
    a = Row(max(a.x, parent.x), max(a.y, parent.y), min(a.z, parent.z), min(a.w, parent.w))
    return a.x < a.z && a.y < a.w ? a : nil
  }
  // Ancestor gates live in the root chart until binding a camera.
  static func paths(
    _ atlas: GravityAtlas, _ root: Int, _ camera: Camera, _ limit: Int, _ budget: Int
  ) -> [AtriumPath] {
    var queue = [AtriumPath(domain: GravityAtlas.domain(root))]
    queue.reserveCapacity(budget)
    var i = 0
    while i < queue.count && queue.count < budget {
      let parent = queue[i]
      if parent.depth >= limit { break }
      for e in atlas.graph.portals
      where GravityAtlas.domain(e.source) == parent.domain && e.reverse != parent.previous {
        let f = parent.view.inverse * e.from
        let delta = f.offset - camera.eye.xyz
        let z = dot(delta, camera.forward.xyz)
        if !e.openSides {
          if dot(delta, f.z) < -0.0001 || z < -5 { continue }
          func outside(_ a: Row) -> Bool {
            abs(dot(delta, a.xyz)) * a.w - z > 5.5 * sqrt(1 + a.w * a.w)
          }
          if outside(camera.right) || outside(camera.up) { continue }
        }
        var child = AtriumPath(
          domain: GravityAtlas.domain(e.destination), view: e.transform * parent.view,
          previous: e.id, depth: parent.depth + 1, clips: parent.clips)
        child.bounds = parent.bounds
        if !e.openSides {
          guard let aperture = window(f, e, camera, parent.bounds) else { continue }
          child.bounds = aperture
          let gate = Gate(
            origin: Row(f.offset, 0), normal: Row(f.z, 0), side: Row(f.x, e.halfWidth),
            up: Row(f.y, e.height))
          child.clips.append(gate)
          queue[i].exits.append(gate)
        }
        queue.append(child)
        if queue.count == budget { break }
      }
      i += 1
    }
    return queue
  }
}

final class AtlasPass {
  struct Batch {
    let id: Int, mesh: MTLBuffer, far: MTLBuffer?
  }
  let pipeline: MTLRenderPipelineState
  let device: MTLDevice
  var batches = [Batch]()
  var built: AtlasSettings?, requested: AtlasSettings?
  var draws = 0, triangles = 0, instances = 0
  var gpuMS = 0.0, cpuMS = 0.0, simMS = 0.0
  var gates = Array(repeating: Gate(), count: 20)
  var dynamic = [MTLBuffer]()
  var slot = 0
  init(_ gpu: MTLDevice, _ lib: MTLLibrary) {
    device = gpu
    let d = MTLRenderPipelineDescriptor()
    d.vertexFunction = lib.makeFunction(name: "atlasVertex")
    d.fragmentFunction = lib.makeFunction(name: "atlasSurface")
    d.colorAttachments[0].pixelFormat = .bgra8Unorm
    d.depthAttachmentPixelFormat = .depth32Float
    pipeline = try! gpu.makeRenderPipelineState(descriptor: d)
    dynamic = (0..<3).map { _ in gpu.makeBuffer(length: 1024 * 1024, options: .storageModeShared)! }
  }
  func prepare(_ atlas: GravityAtlas) {
    if requested == atlas.settings { return }
    requested = atlas.settings
    let gpu = device
    DispatchQueue.global(qos: .userInitiated).async {
      func buffer(_ m: ArcadeMesh) -> MTLBuffer {
        m.vertices.withUnsafeBytes {
          gpu.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared)!
        }
      }
      var result = [Batch]()
      for id in 0..<16 {
        let m = ArcadeMesh()
        var far: MTLBuffer?
        if id < 6 {
          m.district(atlas, id, false)
          let low = ArcadeMesh()
          low.district(atlas, id, true)
          far = buffer(low)
        } else {
          if id == 6 { m.store() }
          if id == 7 { m.ribbon() }
          if id >= 12 { m.axis(atlas, id) }
          if (8..<12).contains(id) {
            let mesh = staircaseMesh(Int32(id == 8 ? 8 : id - 8))
            defer { free(mesh.vertices) }
            for var v in UnsafeBufferPointer(start: mesh.vertices, count: Int(mesh.size)) {
              if !v.normal.x.isFinite || !v.normal.y.isFinite || !v.normal.z.isFinite {
                v.normal = zenith
              }
              switch v.color.w {
              case 5: v.color.w = 3
              case 6: v.color.w = 7
              case 7: v.color.w = 6
              default: break
              }
              m.vertices.append(v)
            }
          }
          for e in atlas.graph.portals where e.source == id && !e.openSides {
            m.doorway(e, m.accents[id % 6])
          }
        }
        result.append(Batch(id: id, mesh: buffer(m), far: far))
      }
      let links = ArcadeMesh()
      for r in atlas.routes { links.flight(r, links.accents[r.a % 6]) }
      result.append(Batch(id: 16, mesh: buffer(links), far: nil))
      DispatchQueue.main.async {
        if self.requested == atlas.settings {
          self.batches = result
          self.built = atlas.settings
        }
      }
    }
  }
  func encode(
    _ encoder: MTLRenderCommandEncoder, _ studio: Studio, _ base: Camera, _ size: CGSize,
    _ sky: MTLRenderPipelineState
  ) {
    let s = studio.dream
    let a = s.atlas
    prepare(a)
    guard built == a.settings else { return }
    var c = base
    c.motion = Row(Float(size.width), Float(size.height), 0, 0)
    let stride = MemoryLayout<Camera>.stride
    encoder.setRenderPipelineState(sky)
    encoder.setFragmentBytes(&c, length: stride, index: 1)
    encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    encoder.setRenderPipelineState(pipeline)
    draws = 1
    triangles = 1
    instances = 0
    let overview = studio.mode == 2
    let root = overview ? 0 : s.person.region
    let paths = AtriumPath.paths(
      a, root, base, overview ? 0 : s.depth, [6, 12, 16, 22][s.settingsIndex])
    let moving = ArcadeMesh()
    var ranges = [(Int, Int, Int)]()
    func object(_ id: Int, _ p: V, _ radius: Float, _ color: Int) {
      let start = moving.vertices.count
      moving.sphere(p, radius, color, 4)
      ranges.append((GravityAtlas.domain(id), start, moving.vertices.count - start))
    }
    if let ball = s.orb {
      let w = ball.walker
      object(ball.region, w.position + w.pose.up * 0.17, 0.17, 0x3cad8ec)
    }
    for marker in s.markers {
      object(marker.region, marker.foot + marker.up * 0.14, 0.14, 0x1ff40ab)
    }
    if studio.mode != 0 {
      object(s.person.region, s.person.walker.position + s.person.walker.pose.up, 0.45, 0x1ffff33)
    }
    let start = moving.vertices.count
    for j in 0..<56 {
      let t = s.waterTime * 1.2 + Float(j) / 14
      moving.sphere(Cascade.particle(t, a), 0.10, 0x18ceaff, 2)
    }
    if studio.mode != 0 {
      for i in 0..<6 {
        let f = a.frames[i]
        moving.beam(f.offset + f.y * 7, f.offset, 0.12, 0x8ff5955)
        if studio.flags.contains(2) {
          for k: Float in [-12, 12] {
            moving.beam(f.point(V(k, 0.12, -12)), f.point(V(k, 0.12, 12)), 0.11, 0x843ffee)
            moving.beam(f.point(V(-12, 0.12, k)), f.point(V(12, 0.12, k)), 0.11, 0x843ffee)
          }
        }
      }
      if overview {
        for r in a.routes {
          moving.beam(a.frames[r.a].offset, a.frames[r.b].offset, 0.12, 0x845fff0)
        }
        for e in a.graph.portals where e.source < 6 && e.destination < 6 {
          moving.beam(e.from.offset, e.to.offset, 0.17, 0x8ff42bf)
        }
      }
    }
    ranges.append((0, start, moving.vertices.count - start))
    let dyn = dynamic[slot]
    slot = (slot + 1) % 3
    moving.vertices.withUnsafeBytes { raw in
      if raw.count <= dyn.length { memcpy(dyn.contents(), raw.baseAddress!, raw.count) }
    }
    func draw(
      _ buffer: MTLBuffer, _ id: Int, _ first: Int = 0, _ count: Int? = nil, _ shift: V = .zero
    ) {
      var lens = c
      lens.eye -= Row(shift, 0)
      lens.motion.z = Float(id)
      lens.light = Row(
        s.clock, s.waterTime, id < 16 && a.graph.regions[id].lit ? 1 : 0, Float(s.settingsIndex))
      var local = id < 16 ? a.frames[id].inverse.matrix : matrix_identity_float4x4
      encoder.setVertexBytes(&lens, length: stride, index: 1)
      encoder.setFragmentBytes(&lens, length: stride, index: 1)
      encoder.setFragmentBytes(&local, length: 64, index: 3)
      encoder.setVertexBuffer(buffer, offset: 0, index: 0)
      let n = count ?? buffer.length / MemoryLayout<Vertex>.stride
      encoder.drawPrimitives(type: .triangle, vertexStart: first, vertexCount: n)
      triangles += n / 3
      draws += 1
    }
    for path in paths {
      let t = path.view
      func axis(_ r: Row) -> Row { Row(t.vector(r.xyz), r.w) }
      c.eye = Row(t.point(base.eye.xyz), 1)
      c.right = axis(base.right)
      c.up = axis(base.up)
      c.forward = axis(base.forward)
      let all = path.clips + path.exits
      for (i, g) in all.enumerated() {
        gates[i] = Gate(
          origin: Row(t.point(g.origin.xyz), 0), normal: axis(g.normal), side: axis(g.side),
          up: axis(g.up))
      }
      c.motion = Row(Float(path.clips.count), Float(all.count), 0, 0)
      gates.withUnsafeBytes {
        encoder.setFragmentBytes($0.baseAddress!, length: $0.count, index: 2)
      }
      instances += 1
      for b in batches
      where b.id == 16 ? path.domain == 0 : GravityAtlas.domain(b.id) == path.domain {
        if overview && studio.isolate >= 0 && b.id != studio.isolate { continue }
        if b.id < 6 {
          let f = a.frames[b.id]
          if overview && studio.isolate < 0 && dot(-f.y, c.eye.xyz) > 12 { continue }
          let d = length(f.offset - c.eye.xyz)
          let lod = path.depth > 0 || d > [28, 46, 64, 110][s.settingsIndex]
          draw(
            lod ? (b.far ?? b.mesh) : b.mesh, b.id, 0, nil, overview ? -f.y * studio.explode : .zero
          )
        } else {
          draw(b.mesh, b.id)
        }
      }
      for (domain, offset, n) in ranges
      where domain == path.domain && n > 0
        && (offset + n) * MemoryLayout<Vertex>.stride <= dyn.length
      {
        draw(dyn, 16, offset, n)
      }
    }
  }
}
