import MetalKit
import SwiftUI

struct Camera: PortalLens {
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
  let atlasPass: AtlasPass
  let vault = VaultPass()
  var renderScale: CGFloat = 1
  let gallery: SpatialPass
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
    atlasPass = AtlasPass(gpu, lib)
    gallery = SpatialPass(gpu, lib)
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
    if benchmark || record {
      autoResizeDrawable = false
      drawableSize =
        benchmark ? CGSize(width: 1920, height: 1080) : CGSize(width: 1280, height: 720)
    }
    framebufferOnly = !capture && !record
    preferredFramesPerSecond = 60
    delegate = self
    if studio.sacred {
      studio.configureVault()
    } else if studio.grand {
      if CommandLine.arguments.contains("--echo") {
        studio.jumpTo(3)
        let f = studio.dream.atlas.frames[3]
        studio.dream.person.walker.pose.floor = f.point(V(7, 0, -4.8))
        studio.dream.person.walker.pose.pitch = 0
        studio.dream.atlas.graph.regions[3].lit = true
      }
      if let arg = CommandLine.arguments.first(where: { $0.hasPrefix("--district=") }),
        let i = Int(arg.dropFirst(11))
      {
        studio.jumpTo(i)
      }
      if CommandLine.arguments.contains("--observer") { studio.viewMode(2) }
      atlasPass.prepare(studio.dream.atlas)
    }
    DispatchQueue.global(qos: .userInitiated).async {
      let bays = SpatialPass.generate(gpu)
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
        self.gallery.meshes = bays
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
    if studio.sacred {
      switch e.keyCode {
      case 53: releaseCursor()
      case 49: jump = true
      case 122, 50: studio.debug.toggle()
      case 3: studio.viewMode(studio.mode == 1 ? 0 : 1)
      case 31: studio.viewMode(studio.mode == 2 ? 0 : 2)
      case 15: studio.pilgrim.w.recover()
      case 14:
        if studio.pilgrim.id == studio.cathedral.disk {
          studio.go(studio.pilgrim.home)
        } else {
          studio.pilgrim.motor.toggle()
          studio.notice = studio.pilgrim.motor ? "Escalators running" : "Escalators stopped"
        }
      case 46: studio.pilgrim.w.sound.toggle()
      default: break
      }
      return
    }
    if studio.grand {
      switch e.keyCode {
      case 53: releaseCursor()
      case 49: jump = true
      case 122, 50: studio.debug.toggle()
      case 120: studio.diagnostic(2)
      case 99: studio.diagnostic(3)
      case 97: studio.diagnostic(6)
      case 3: studio.viewMode(studio.mode == 1 ? 0 : 1)
      case 31: studio.viewMode(studio.mode == 2 ? 0 : 2)
      case 15: studio.dream.person.walker.recover()
      case 12:
        studio.dream.drop()
        studio.notice = "Orb released"
      case 35:
        studio.dream.mark()
        studio.notice = "Marker placed"
      case 14: studio.notice = studio.dream.interact()
      case 46: studio.dream.person.walker.sound.toggle()
      default: break
      }
      return
    }
    if studio.spatial {
      let functionKeys: [UInt16] = [122, 120, 99, 118, 96, 97, 98, 100, 101]
      if let i = functionKeys.firstIndex(of: e.keyCode) {
        studio.diagnostic(i + 1)
        return
      }
      switch e.keyCode {
      case 53: releaseCursor()
      case 49: jump = true
      case 3: studio.diagnostic(8)
      case 15: studio.stairs.player.walker.recover()
      case 14:
        studio.notice =
          studio.stairs.interact()
          ? (studio.stairs.lit ? "Golden fox illuminated" : "Golden fox dimmed")
          : "Approach the fox on Landing A"
      case 46: studio.stairs.player.walker.sound.toggle()
      case 11: studio.stairs.player.walker.effects.toggle()
      default: break
      }
      return
    }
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
  var driver = CircuitDriver()
  let record = CommandLine.arguments.contains("--record-stairs")
  let benchmark = CommandLine.arguments.contains("--benchmark")
  let tour = CommandLine.arguments.contains("--tour")
  var benchmarkSamples = 0
  var frameID = 0
  var active: Walker {
    studio.grand
      ? (studio.mode == 1
        ? studio.editor : studio.sacred ? studio.pilgrim.w : studio.dream.person.walker)
      : studio.spatial ? studio.stairs.player.walker : studio.player
  }
  func simulate(_ elapsed: Float) -> Walker {
    if studio.sacred { return vaultSimulation(elapsed) }
    if studio.grand { return atlasSimulation(elapsed) }
    if studio.spatial && (record || tour) && driver.tick < CircuitDriver.period * 4 {
      if driver.tick == 0 { _ = studio.stairs.interact() }
      for _ in 0..<(record ? 5 : 2) { driver.advance(&studio.stairs) }
      // Look across the void on flight B, without steering the walking path.
      var camera = active
      let t = min(1, max(0, Float(driver.tick - CircuitDriver.period - 35) / 465))
      let glance = pow(sin(t * Float.pi), 2)
      camera.rotate(1.12 * glance, 0.18 * glance)
      return camera
    }
    guard locked else {
      previous = active
      return active
    }
    func held(_ key: UInt16) -> Float { keys.contains(key) ? 1 : 0 }
    let flags = NSEvent.modifierFlags
    let amount = pending * (active.effects ? 1 - exp(-elapsed * 42) : 1)
    pending -= amount
    if studio.spatial {
      studio.stairs.player.walker.rotate(amount.x, amount.y)
    } else {
      studio.player.rotate(amount.x, amount.y)
    }
    accumulator += elapsed
    while accumulator >= Walker.dt {
      previous = active
      let c = Controls(
        forward: held(13) - held(1), strafe: held(2) - held(0),
        jump: jump || (active.flying && keys.contains(49)), sprint: flags.contains(.shift),
        duck: flags.contains(.control))
      if studio.spatial { studio.stairs.step(c) } else { studio.player.step(c, studio.links) }
      jump = false
      accumulator -= Walker.dt
    }
    var p = active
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
      if studio.grand {
        let cap: CGFloat = [810, 1080, 1440, 2160][studio.dream.settingsIndex]
        scale =
          min(scale, cap / bounds.height, cap * 16 / 9 / bounds.width)
          * (studio.adaptive ? renderScale : 1)
      } else if studio.compact {
        scale = min(scale, 1920 / bounds.width, 1080 / bounds.height)
      }
      let desired =
        benchmark
        ? CGSize(width: 1920, height: 1080)
        : record
          ? CGSize(width: 1280, height: 720)
          : CGSize(width: round(bounds.width * scale), height: round(bounds.height * scale))
      if drawableSize != desired { drawableSize = desired }
    }
    if studio.sacred {
      if !vault.ready(studio, device!) { return }
    } else if studio.grand {
      atlasPass.prepare(studio.dream.atlas)
      if atlasPass.built != studio.dream.atlas.settings { return }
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
    atlasPass.simMS = (CACurrentMediaTime() - now) * 1000
    if studio.play && locked {
      ambience.update(
        active, active: active.sound, dream: studio.grand && !studio.sacred ? studio.dream : nil,
        dt: dt)
    }
    if studio.player.motor {
      tread = (tread + dt * 1.15 * 14 / 7.4).truncatingRemainder(dividingBy: 1)
    }
    last = now
    var camera = Camera(
      studio.project, studio.edge ?? edge, aspect: Float(drawableSize.width / drawableSize.height),
      player: player, tread: tread)
    encoder.setRenderPipelineState(pipeline)
    encoder.setDepthStencilState(depth)
    if studio.grand {
      if studio.sacred {
        vault.encode(encoder, studio, camera, drawableSize, gallery.sky, atlasPass)
      } else {
        atlasPass.encode(encoder, studio, camera, drawableSize, gallery.sky)
      }
      atlasPass.cpuMS = (CACurrentMediaTime() - now) * 1000
      if studio.sacred { vaultHUD(now) } else { atlasHUD(now, camera) }
      cmd.addCompletedHandler { [weak self] buffer in
        let ms = (buffer.gpuEndTime - buffer.gpuStartTime) * 1000
        DispatchQueue.main.async { self?.atlasPass.gpuMS = ms }
      }
    } else if studio.spatial {
      gallery.encode(encoder, studio, camera, drawableSize)
      updateHUD(now)
    } else {
      encoder.setVertexBuffer(mesh, offset: 0, index: 0)
      encoder.setVertexBytes(&camera, length: MemoryLayout<Camera>.stride, index: 1)
      encoder.setFragmentBytes(&camera, length: MemoryLayout<Camera>.stride, index: 1)
      encoder.drawPrimitives(
        type: .triangle, vertexStart: 0, vertexCount: count,
        instanceCount: camera.motion.y > 0 ? 2 : 1)
    }
    encoder.endEncoding()
    frames += 1
    if now - start >= 1 {
      let fps = Double(frames) / (now - start)
      studio.stats = String(
        format: "%@   ·   %d × %d   ·   %.1f fps   ·   %.2f ms", device!.name,
        Int(drawableSize.width), Int(drawableSize.height), fps, 1000 / fps)
      if studio.grand && studio.adaptive && !record && !benchmark {
        if fps < 52 {
          renderScale = max(0.65, renderScale - 0.08)
        } else if fps > 58 && atlasPass.gpuMS < 12 {
          renderScale = min(1, renderScale + 0.04)
        }
      }
      if benchmark {
        if studio.grand {
          print(
            "atlas", atlasPass.draws, "draws", atlasPass.triangles, "triangles cpu",
            atlasPass.cpuMS, "sim", atlasPass.simMS, "gpu", atlasPass.gpuMS, "ms")
        }
        benchmarkSamples += 1
        print(
          studio.stats, "draws", studio.grand ? atlasPass.draws : gallery.draws, "depth",
          studio.grand ? studio.dream.depth : gallery.deepest, "bytes",
          device!.currentAllocatedSize, "apple7", device!.supportsFamily(.apple7), "ray tracing",
          device!.supportsRaytracing)
        if tour && studio.grand {
          let w = studio.sacred ? studio.pilgrim.w : studio.dream.person.walker
          print(
            "district", w.pose.court, "bend", w.pose.link, "up", w.pose.up, "gain",
            studio.sacred ? studio.pilgrim.travel : studio.dream.person.gain)
          if driver.tick == CircuitDriver.period * 4 {
            DispatchQueue.main.async { NSApp.terminate(nil) }
          }
        } else if tour && studio.spatial {
          let s = studio.stairs
          print(
            "region", s.player.region, "crossings", s.player.walker.crossings, "circuits",
            s.circuits, "gain", s.player.gain, "fox", s.lit)
          if driver.tick == CircuitDriver.period * 4 {
            DispatchQueue.main.async { NSApp.terminate(nil) }
          }
        } else if benchmarkSamples == 7 {
          DispatchQueue.main.async { NSApp.terminate(nil) }
        }
      }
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
      if !studio.spatial && !studio.grand {
        studio.details =
          "2107 · " + region + " · " + state + " · " + String(count / 3)
          + " tris · 1 draw · 6 courts · depth " + (camera.motion.y > 0 ? "1" : "0") + "\nxyz "
          + vec(p.position) + "    gravity " + vec(-p.pose.up) + "    portals "
          + String(p.crossings)
      }
      start = now
      frames = 0
    }
    if (record && frameID < CircuitDriver.period * 4 / 5)
      || capture && now - start > 0.5 && studio.stats.contains("fps")
    {
      capture = false
      let movie = record
      let finished = driver.tick == CircuitDriver.period * 4
      let name =
        movie
        ? String(format: "frame-%04d", frameID)
        : studio.sacred ? "Cathedral" : studio.grand ? "Palm" : studio.spatial ? "Stairs" : "Iris"
      frameID += 1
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
          using: movie ? .jpeg : .png, properties: [.compressionFactor: 0.91])
        let folder = Bundle.main.bundleURL.deletingLastPathComponent()
        try? png?.write(to: folder.appendingPathComponent(name + (movie ? ".jpg" : ".png")))
        if movie {
          if finished { DispatchQueue.main.async { NSApp.terminate(nil) } }
          return
        }
        try? stats.write(
          to: folder.appendingPathComponent(name + ".txt"), atomically: true, encoding: .utf8)
      }
    }
    cmd.addCompletedHandler { [slots] _ in slots.signal() }
    cmd.present(drawable)
    cmd.commit()
  }

  var lastHUD = 0.0
  func updateHUD(_ now: Double) {
    guard now - lastHUD > 0.12 else { return }
    lastHUD = now
    let p = studio.stairs.player
    let w = p.walker
    if studio.landing != p.region { studio.landing = p.region }
    if studio.recent != p.lastPortal { studio.recent = p.lastPortal }
    guard studio.flags.contains(1) else { return }
    func vec(_ v: V) -> String { String(format: "%.2f %.2f %.2f", v.x, v.y, v.z) }
    let gravity = studio.stairs.world.regions[p.region].gravity
    let active = studio.stairs.world.portals.first { e in
      let q = e.from.inverse.point(w.position)
      return e.source == p.region && abs(q.z) < 0.5 && abs(q.x) <= e.halfWidth
    }
    let summary = String(
      format: "Travel %.2f m   Ascent %.2f m   Metal %.1f MiB", p.travel, p.gain,
      Double(device!.currentAllocatedSize) / 1_048_576)
    studio.details = """
      \(Staircase.names[p.region])    xyz \(vec(w.position))    look \(vec(w.look))
      v \(vec(w.velocity+w.pose.up*w.vertical))    gravity \(vec(gravity))
      Gate \(active.map { String($0.id) } ?? "–")   crossings \(w.crossings)   circuits \(studio.stairs.circuits)   cycle offset \(vec(p.composed.offset))
      \(summary)
      \(gallery.draws) draws   \(gallery.visible) visible / \(gallery.paths.count) paths   depth \(gallery.deepest) / \(studio.recursion)   \(studio.stats)
      """
  }
}
