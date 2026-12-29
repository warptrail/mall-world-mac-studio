import MetalKit

private struct Gate {
  var origin = Row.zero, normal = Row.zero, side = Row.zero, up = Row.zero
}

final class SpatialPass {
  let pipeline, sky: MTLRenderPipelineState
  private var gates = Array(repeating: Gate(), count: 8)
  var paths = [SpatialWorld.Instance]()
  var meshes = [MTLBuffer]()
  var visible = 0, draws = 0, deepest = 0
  init(_ gpu: MTLDevice, _ lib: MTLLibrary) {
    func make(_ v: String, _ f: String) -> MTLRenderPipelineState {
      let d = MTLRenderPipelineDescriptor()
      d.vertexFunction = lib.makeFunction(name: v)
      d.fragmentFunction = lib.makeFunction(name: f)
      d.colorAttachments[0].pixelFormat = .bgra8Unorm
      d.depthAttachmentPixelFormat = .depth32Float
      return try! gpu.makeRenderPipelineState(descriptor: d)
    }
    pipeline = make("galleryVertex", "gallerySurface")
    sky = make("skyVertex", "skyColor")
    paths.reserveCapacity(17)
  }
  static func generate(_ gpu: MTLDevice) -> [MTLBuffer] {
    (0..<4).map { i in
      let m = staircaseMesh(Int32(i))
      defer { free(m.vertices) }
      return gpu.makeBuffer(
        bytes: m.vertices, length: Int(m.size) * MemoryLayout<Vertex>.stride,
        options: .storageModeShared)!
    }
  }
  func encode(_ encoder: MTLRenderCommandEncoder, _ studio: Studio, _ base: Camera, _ size: CGSize)
  {
    let scene = studio.stairs
    let world = scene.world
    let stride = MemoryLayout<Camera>.stride
    var c = base
    c.motion = Row(Float(size.width), Float(size.height), 0, 0)
    encoder.setRenderPipelineState(sky)
    encoder.setFragmentBytes(&c, length: stride, index: 1)
    encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    encoder.setRenderPipelineState(pipeline)
    world.unfold(scene.player.region, depth: min(8, studio.recursion), budget: 17, into: &paths)
    visible = 0
    draws = 1
    deepest = 0
    for (index, path) in paths.enumerated() {
      let m = path.view
      func axis(_ a: Row) -> Row { Row(m.vector(a.xyz), a.w) }
      c.eye = Row(m.point(base.eye.xyz), 1)
      c.forward = axis(base.forward)
      c.right = axis(base.right)
      c.up = axis(base.up)
      // Conservative local bounding sphere. A culled bay can have visible children.
      let delta = V(0, 3, -5.5) - c.eye.xyz
      let z = dot(delta, c.forward.xyz)
      func outside(_ a: Row) -> Bool {
        abs(dot(delta, a.xyz)) * a.w - z > 13 * sqrt(1 + a.w * a.w)
      }
      if z < -13 || outside(c.right) || outside(c.up) { continue }
      var j = index
      while paths[j].parent >= 0 {
        let child = paths[j]
        j = child.parent
        let edge = world.portals[child.via]
        let frame = m * paths[j].view.inverse * edge.from
        gates[child.depth - 1] = Gate(
          origin: Row(frame.offset, edge.openSides ? 1 : 0), normal: Row(frame.z, 0),
          side: Row(frame.x, edge.halfWidth), up: Row(frame.y, edge.height))
      }
      c.motion = Row(
        world.regions[path.region].lit ? 1 : 0, studio.flags.contains(6) && index > 0 ? 1 : 0,
        path.region == 0 ? 1 : 0, Float(path.depth))
      let mesh = meshes[path.region]
      encoder.setVertexBytes(&c, length: stride, index: 1)
      encoder.setFragmentBytes(&c, length: stride, index: 1)
      gates.withUnsafeBytes {
        encoder.setFragmentBytes($0.baseAddress!, length: $0.count, index: 2)
      }
      encoder.setVertexBuffer(mesh, offset: 0, index: 0)
      encoder.drawPrimitives(
        type: .triangle, vertexStart: 0, vertexCount: mesh.length / MemoryLayout<Vertex>.stride)
      visible += 1
      draws += 1
      deepest = max(deepest, path.depth)
      if index == 0 { debugLines(encoder, studio) }
    }
  }
  private func debugLines(_ encoder: MTLRenderCommandEncoder, _ s: Studio) {
    let flags = s.flags
    guard !flags.isEmpty else { return }
    var lines = [Vertex]()
    let red = Row(1, 0.2, 0, 8)
    let green = Row(0, 1, 0.45, 8)
    let blue = Row(0.1, 0.6, 1, 8)
    func line(_ a: V, _ b: V, _ c: Row) {
      for p in [a, b] { lines.append(Vertex(position: p, normal: V(0, 1, 0), color: c)) }
    }
    let scene = s.stairs
    if flags.contains(2) {
      for e in scene.world.portals where e.source == scene.player.region {
        let p = e.from.offset
        let w = e.from.x * e.halfWidth
        let h = e.from.y * e.height
        line(p - w, p + w, green)
        line(p - w, p - w + h, green)
        line(p + w, p + w + h, green)
        line(p - w + h, p + w + h, green)
        line(p + h / 2, p + h / 2 + e.from.z, red)
      }
    }
    let player = scene.player.walker
    let o = player.position + player.pose.facing * 1.8 + V(0, 0.8, 0)
    if flags.contains(4) {
      line(o, o + V(1, 0, 0), red)
      line(o, o + V(0, 1, 0), green)
      line(o, o + V(0, 0, 1), blue)
    }
    if flags.contains(5) {
      let b = o + scene.world.regions[scene.player.region].gravity / 30
      line(o + V(0, 1, 0), b, red)
      for x: Float in [-0.16, 0.16] { line(b, b + V(x, 0.25, 0), red) }
    }
    if flags.contains(7) {
      let f = scene.world.regions[scene.player.region].floor
      for x: Float in [-2.68, 0, 2.68] {
        let a = V(x, 0.04, f.start)
        let b = V(x, f.rise + 0.04, f.start - f.run)
        line(V(x, 0.04, f.front), a, green)
        line(a, b, green)
        line(b, V(x, b.y, f.back), green)
      }
    }
    if !lines.isEmpty {
      lines.withUnsafeBytes { encoder.setVertexBytes($0.baseAddress!, length: $0.count, index: 0) }
      encoder.drawPrimitives(type: .line, vertexStart: 0, vertexCount: lines.count)
      draws += 1
    }
  }
}
extension SIMD4 where Scalar == Float {
  fileprivate var xyz: V { V(x, y, z) }
}
