import MetalKit
import SwiftUI

typealias V = SIMD3<Float>
typealias Row = SIMD4<Float>
struct Camera {
  var eye, right, up, forward, light: Row
  init(_ p: Project, _ e: RouteEdge, aspect: Float) {
    var pos = V(11, 8, 11)
    var f = normalize(V(-16, -12, -16))
    var u = V(0, 1, 0)
    if !p.intro {
      let sample = samplePath(e, p.distance)
      u = sample.up
      pos = sample.foot + u * 1.56
      f = sample.forward * (p.reverse ? -1 : 1)
    }
    let r = normalize(cross(f, u))
    u = cross(r, f)
    let side = r * cos(p.yaw) + f * sin(p.yaw)
    let heading = f * cos(p.yaw) - r * sin(p.yaw)
    let tilt = p.pitch + (p.intro ? 0 : 0.12)
    let direction = heading * cos(tilt) + u * sin(tilt)
    let scale: Float = 1 / tan((aspect < 1 ? 88 : 73) * Float.pi / 360)
    eye = Row(pos, 1)
    right = Row(side, scale / aspect)
    up = Row(cross(side, direction), scale)
    forward = Row(direction, 0)
    light = Row(p.exposure, p.lamps, p.halo, 0)
  }
}
struct MetalViewport: NSViewRepresentable {
  let studio: Studio
  func makeNSView(context: Context) -> Canvas { Canvas(studio) }
  func updateNSView(_ view: Canvas, context: Context) {}
}
final class Canvas: MTKView, MTKViewDelegate {
  let studio: Studio
  let queue: MTLCommandQueue
  let pipeline: MTLRenderPipelineState
  let depth: MTLDepthStencilState
  var mesh: MTLBuffer?
  var count = 0
  var last = CACurrentMediaTime(), start = CACurrentMediaTime(), frames = 0
  let slots = DispatchSemaphore(value: 3)
  var capture = CommandLine.arguments.contains("--capture")
  init(_ studio: Studio) {
    self.studio = studio
    let gpu = MTLCreateSystemDefaultDevice()!
    queue = gpu.makeCommandQueue()!
    let desc = MTLRenderPipelineDescriptor()
    let lib = gpu.makeDefaultLibrary()!
    desc.vertexFunction = lib.makeFunction(name: "project")
    desc.fragmentFunction = lib.makeFunction(name: "surface")
    desc.colorAttachments[0].pixelFormat = .bgra8Unorm
    desc.depthAttachmentPixelFormat = .depth32Float
    pipeline = try! gpu.makeRenderPipelineState(descriptor: desc)
    let z = MTLDepthStencilDescriptor()
    z.depthCompareFunction = .less
    z.isDepthWriteEnabled = true
    depth = gpu.makeDepthStencilState(descriptor: z)!
    super.init(frame: .zero, device: gpu)
    depthStencilPixelFormat = .depth32Float
    clearColor = MTLClearColorMake(0.055, 0.043, 0.106, 1)
    framebufferOnly = !capture
    preferredFramesPerSecond = 60
    delegate = self
    DispatchQueue.global(qos: .userInitiated).async {
      var world = generate(2107)
      defer { free(world.vertices) }
      let n = Int(world.size)
      let links = Int(world.count)
      let buffer = gpu.makeBuffer(
        bytes: world.vertices, length: n * MemoryLayout<Vertex>.stride, options: .storageModeShared)
      let edges = withUnsafeBytes(of: &world.edges) {
        Array($0.bindMemory(to: RouteEdge.self).prefix(links))
      }
      DispatchQueue.main.async {
        studio.routes = Array(edges.prefix(6))
        self.mesh = buffer
        self.count = n
      }
    }
  }
  required init(coder: NSCoder) { fatalError() }
  override func mouseDragged(with event: NSEvent) {
    studio.project.yaw -= Float(event.deltaX) * 0.005
    studio.project.pitch = min(1.35, max(-1.35, studio.project.pitch - Float(event.deltaY) * 0.005))
  }
  func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}
  func draw(in view: MTKView) {
    guard let mesh, let edge = studio.edge, drawableSize.height > 0,
      slots.wait(timeout: .now()) == .success
    else { return }
    guard let pass = currentRenderPassDescriptor, let drawable = currentDrawable,
      let cmd = queue.makeCommandBuffer(),
      let encoder = cmd.makeRenderCommandEncoder(descriptor: pass)
    else {
      slots.signal()
      return
    }
    let now = CACurrentMediaTime()
    studio.advance(min(Float(now - last), 0.05))
    last = now
    var camera = Camera(
      studio.project, studio.edge ?? edge, aspect: Float(drawableSize.width / drawableSize.height))
    encoder.setRenderPipelineState(pipeline)
    encoder.setDepthStencilState(depth)
    encoder.setVertexBuffer(mesh, offset: 0, index: 0)
    encoder.setVertexBytes(&camera, length: MemoryLayout<Camera>.stride, index: 1)
    encoder.setFragmentBytes(&camera, length: MemoryLayout<Camera>.stride, index: 1)
    encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: count)
    encoder.endEncoding()
    frames += 1
    if now - start >= 1 {
      let fps = Double(frames) / (now - start)
      studio.stats = String(
        format: "%@   ·   %d × %d   ·   %.1f fps   ·   %.2f ms", device!.name,
        Int(drawableSize.width), Int(drawableSize.height), fps, 1000 / fps)
      start = now
      frames = 0
    }
    if capture && now - start > 0.5 && studio.stats.contains("fps") {
      capture = false
      let texture = drawable.texture
      let w = texture.width
      let h = texture.height
      let stride = (w * 4 + 255) & ~255
      let pixels = device!.makeBuffer(length: h * stride, options: .storageModeShared)!
      let blit = cmd.makeBlitCommandEncoder()!
      blit.copy(
        from: texture, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(),
        sourceSize: MTLSize(width: w, height: h, depth: 1), to: pixels, destinationOffset: 0,
        destinationBytesPerRow: stride, destinationBytesPerImage: stride * h)
      blit.endEncoding()
      let stats = studio.stats
      cmd.addCompletedHandler { _ in
        let ctx = CGContext(
          data: pixels.contents(), width: w, height: h, bitsPerComponent: 8, bytesPerRow: stride,
          space: CGColorSpaceCreateDeviceRGB(),
          bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue
            | CGImageAlphaInfo.premultipliedFirst.rawValue)!
        let png = NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(
          using: .png, properties: [:])
        let folder = Bundle.main.bundleURL.deletingLastPathComponent()
        try? png?.write(to: folder.appendingPathComponent("Iris.png"))
        try? stats.write(
          to: folder.appendingPathComponent("Iris.txt"), atomically: true, encoding: .utf8)
      }
    }
    cmd.addCompletedHandler { [slots] _ in slots.signal() }
    cmd.present(drawable)
    cmd.commit()
  }
}
