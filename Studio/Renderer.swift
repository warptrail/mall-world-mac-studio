import MetalKit
import SwiftUI

typealias Row = SIMD4<Float>
struct Camera {
  var eye, right, up, forward, light, motion: Row
  init(_ p: Project, _ e: RouteEdge, aspect: Float, player: Walker?, tread: Float) {
    var pos = V(11, 8, 11)
    var f = normalize(V(-16, -12, -16))
    var u = V(0, 1, 0)
    if !p.intro {
      let sample = samplePath(e, p.distance)
      u = sample.up
      pos = sample.foot + u * 1.56
      f = sample.forward * (p.reverse ? -1 : 1)
    }
    motion = Row(tread, 0, 0, 0)
    if let player {
      pos = player.camera
      f = player.look
      u = player.pose.up
      if pos.z > 1.9 && pos.z <= 8 && pos.x < -3 && pos.y < -12 && pos.y > -16 {
        motion.y = pos.x < -9 ? 12 : 6
      }
      let r = normalize(cross(f, u))
      let scale: Float = 1 / tan(Float.pi * 0.21)
      eye = Row(pos, 1)
      right = Row(r, scale / aspect)
      up = Row(cross(r, f), scale)
      forward = Row(f, 0)
      light = Row(p.exposure, p.lamps, p.halo, 0)
      return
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
        studio.links = edges
        studio.routes = Array(edges.prefix(6))
        self.mesh = buffer
        self.count = n
      }
    }
  }
  required init(coder: NSCoder) { fatalError() }
  lazy var ambience = Ambience()
  var keys = Set<UInt16>()
  var locked = false
  var jump = false
  var accumulator: Float = 0, tread: Float = 0
  var previous = Walker()
  var pending = SIMD2<Float>.zero
  var token: NSObjectProtocol?
  override var acceptsFirstResponder: Bool { true }
  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    if let token { NotificationCenter.default.removeObserver(token) }
    releaseCursor()
    guard let window else { return }
    window.acceptsMouseMovedEvents = true
    token = NotificationCenter.default.addObserver(
      forName: NSWindow.didResignKeyNotification, object: window, queue: .main
    ) { [weak self] _ in self?.releaseCursor() }
  }
  override func mouseDown(with event: NSEvent) {
    guard studio.play else { return }
    window?.makeFirstResponder(self)
    if !locked && CGAssociateMouseAndMouseCursorPosition(0) == .success {
      NSCursor.hide()
      locked = true
      studio.captured = true
      studio.notice = ""
    }
  }
  func releaseCursor() {
    keys.removeAll()
    pending = .zero
    jump = false
    if locked {
      ambience.update(studio.player, active: false)
      locked = false
      CGAssociateMouseAndMouseCursorPosition(1)
      NSCursor.unhide()
      studio.captured = false
    }
  }
  override func resignFirstResponder() -> Bool {
    releaseCursor()
    return true
  }
  override func mouseMoved(with event: NSEvent) {
    if locked { pending += SIMD2(Float(event.deltaX), Float(event.deltaY)) * 0.003 }
  }
  override func keyDown(with e: NSEvent) {
    guard locked else {
      super.keyDown(with: e)
      return
    }
    guard !e.isARepeat else { return }
    keys.insert(e.keyCode)
    switch e.keyCode {
    case 53: releaseCursor()
    case 49: jump = true
    case 3: if studio.player.flying { studio.player.recover() } else { studio.player.flying = true }
    case 15: studio.player.recover()
    case 14:
      if studio.player.pose.link == 0 || length(studio.player.position - V(0, -16, -4)) < 4 {
        studio.player.motor.toggle()
        studio.notice = studio.player.motor ? "Escalator running" : "Escalator stopped"
      } else {
        studio.notice = "Approach the Iris escalator to switch its motor"
      }
    case 50: studio.debug.toggle()
    case 46: studio.player.sound.toggle()
    case 11: studio.player.effects.toggle()
    default: break
    }
  }
  override func keyUp(with e: NSEvent) { keys.remove(e.keyCode) }
  func simulate(_ elapsed: Float) -> Walker {
    guard locked else {
      previous = studio.player
      return studio.player
    }
    func held(_ key: UInt16) -> Float { keys.contains(key) ? 1 : 0 }
    let flags = NSEvent.modifierFlags
    let amount = pending * (studio.player.effects ? 1 - exp(-elapsed * 42) : 1)
    pending -= amount
    studio.player.rotate(amount.x, amount.y)
    accumulator += elapsed
    while accumulator >= Walker.dt {
      previous = studio.player
      let c = Controls(
        forward: held(13) - held(1), strafe: held(2) - held(0),
        jump: jump || (studio.player.flying && keys.contains(49)), sprint: flags.contains(.shift),
        duck: flags.contains(.control))
      studio.player.step(c, studio.links)
      jump = false
      accumulator -= Walker.dt
    }
    var p = studio.player
    if previous.crossings == p.crossings && length(previous.position - p.position) < 0.15 {
      p.pose.floor += (previous.camera - p.camera) * (1 - accumulator / Walker.dt)
    }
    return p
  }
  override func mouseDragged(with event: NSEvent) {
    if studio.play {
      mouseMoved(with: event)
      return
    }
    studio.project.yaw -= Float(event.deltaX) * 0.005
    studio.project.pitch = min(1.35, max(-1.35, studio.project.pitch - Float(event.deltaY) * 0.005))
  }
  func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}
  func draw(in view: MTKView) {
    if let window, bounds.width > 0, bounds.height > 0 {
      var scale = window.backingScaleFactor
      if studio.compact { scale = min(scale, 1920 / bounds.width, 1080 / bounds.height) }
      let desired = CGSize(width: round(bounds.width * scale), height: round(bounds.height * scale))
      if drawableSize != desired { drawableSize = desired }
    }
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
    let dt = min(Float(now - last), 0.1)
    if !studio.play { studio.advance(dt) }
    let player = studio.play ? simulate(dt) : nil
    if studio.play && locked { ambience.update(studio.player, active: studio.player.sound) }
    if studio.player.motor {
      tread = (tread + dt * 1.15 * 14 / 7.4).truncatingRemainder(dividingBy: 1)
    }
    last = now
    var camera = Camera(
      studio.project, studio.edge ?? edge, aspect: Float(drawableSize.width / drawableSize.height),
      player: player, tread: tread)
    encoder.setRenderPipelineState(pipeline)
    encoder.setDepthStencilState(depth)
    encoder.setVertexBuffer(mesh, offset: 0, index: 0)
    encoder.setVertexBytes(&camera, length: MemoryLayout<Camera>.stride, index: 1)
    encoder.setFragmentBytes(&camera, length: MemoryLayout<Camera>.stride, index: 1)
    encoder.drawPrimitives(
      type: .triangle, vertexStart: 0, vertexCount: count,
      instanceCount: camera.motion.y > 0 ? 2 : 1)
    encoder.endEncoding()
    frames += 1
    if now - start >= 1 {
      let fps = Double(frames) / (now - start)
      studio.stats = String(
        format: "%@   ·   %d × %d   ·   %.1f fps   ·   %.2f ms", device!.name,
        Int(drawableSize.width), Int(drawableSize.height), fps, 1000 / fps)
      let p = studio.player
      let region =
        p.flying
        ? "Flight"
        : p.pose.link < 0
          ? (p.position.x < -4 && p.pose.court == 0 ? "West Arcade" : courts[p.pose.court])
          : "Link " + String(p.pose.link + 1)
      if studio.region != region { studio.region = region }
      let state = p.flying ? "free" : p.grounded ? "ground" : "air"
      func vec(_ v: V) -> String { String(format: "%.2f %.2f %.2f", v.x, v.y, v.z) }
      studio.details =
        "2107 · " + region + " · " + state + " · " + String(count / 3)
        + " tris · 1 draw · 6 courts · depth " + (camera.motion.y > 0 ? "1" : "0") + "\nxyz "
        + vec(p.position) + "    gravity " + vec(-p.pose.up) + "    portals " + String(p.crossings)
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
