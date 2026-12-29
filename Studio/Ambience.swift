import AVFoundation
import simd

// Short, deterministic environmental textures. The audio engine mixes
// precomputed buffers without consulting world state on its render thread.
final class Ambience {
  private let engine = AVAudioEngine()
  private let reverb = AVAudioUnitReverb()
  private let bus = AVAudioMixerNode()
  private let nodes = (0..<6).map { _ in AVAudioPlayerNode() }
  private let format = AVAudioFormat(standardFormatWithSampleRate: 24000, channels: 1)!
  private var buffers = [AVAudioPCMBuffer]()
  private var lastStep = 0
  private var started = false
  private var broadcast: Float = 12
  init() {
    engine.attach(bus)
    engine.attach(reverb)
    reverb.loadFactoryPreset(.largeHall)
    reverb.wetDryMix = 0
    engine.connect(bus, to: reverb, format: nil)
    engine.connect(reverb, to: engine.mainMixerNode, format: nil)
    for (id, node) in nodes.enumerated() {
      engine.attach(node)
      engine.connect(node, to: bus, format: format)
      node.volume = 0
      let samples = AVAudioFrameCount(id == 4 ? 12000 : 48000)
      let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: samples)!
      buffer.frameLength = samples
      var seed = UInt32(2107 + id)
      var low: Float = 0
      let out = buffer.floatChannelData![0]
      for i in 0..<Int(samples) {
        seed = 1_664_525 &* seed &+ 1_013_904_223
        let noise = Float(seed) / Float(UInt32.max) * 2 - 1
        low += 0.064 * (noise - low)
        let t = Float(i) / 24000
        let a = Float.pi * 2 * t
        switch id {
        case 0: out[i] = low * (0.65 + 0.1 * sin(a * 0.5))
        case 1: out[i] = 0.13 * sin(60 * a) + 0.04 * sin(120 * a)
        case 2: out[i] = (0.19 * sin(82 * a) + low) * (0.65 + 0.26 * cos(a * 2))
        case 3: out[i] = (noise - low) * 0.21 + low
        case 5:
          // Unintelligible, filtered PA syllables, gated by a noisy envelope.
          let syllable = Int(t * 5)
          let envelope = pow(abs(sin(a * 2.5)), 1.5)
          let formant = Float(420 + (syllable * 179) % 510)
          out[i] = envelope * (low * 0.52 + 0.08 * sin(a * formant) + 0.04 * sin(a * 1490))
        default:
          let echo = max(0, t - 0.106)
          out[i] =
            (low + 0.3 * sin(a * 98)) * exp(-t * 37)
            + (t > 0.106 ? 0.26 * low * exp(-echo * 18) : 0)
        }
      }
      buffers.append(buffer)
    }
  }
  func update(_ p: Walker, active: Bool, dream: AtriumSession? = nil, dt: Float = 0) {
    guard active else {
      if started {
        engine.pause()
        started = false
      }
      return
    }
    if !started {
      do { try engine.start() } catch { return }
      for i in 0..<4 where !nodes[i].isPlaying {
        nodes[i].scheduleBuffer(buffers[i], at: nil, options: .loops, completionHandler: nil)
        nodes[i].play()
      }
      started = true
    }
    let enclosed =
      dream == nil
      ? p.pose.court == 0 && p.position.x < -4 && abs(p.position.z) > 2 : p.pose.court == 6
    let mix: Float = dream == nil ? 0 : (enclosed ? 18 : 37)
    if reverb.wetDryMix != mix { reverb.wetDryMix = mix }
    nodes[0].volume = enclosed ? 0.056 : 0.125
    nodes[1].volume = enclosed ? 0.11 : 0.025
    func source(_ i: Int, _ point: V, _ power: Float) {
      let offset = point - p.position
      let dist = length(offset)
      nodes[i].pan = dot(offset, p.right) / max(dist, 1)
      nodes[i].volume = power / (1 + 0.06 * dist * dist)
    }
    if let dream {
      let id = p.pose.court
      let atlas = dream.atlas
      let frame = atlas.frames[id]
      var water = frame.point(V(-5, 1.4, 1))
      if id >= 6,
        let e = atlas.graph.portals.first(where: { $0.source == id && $0.destination < 6 })
      {
        water = e.transform.inverse.point(atlas.frames[e.destination].point(V(-5, 1.4, 1)))
      }
      source(3, water, id <= 6 ? 0.43 : 0.015)
      let machinery = atlas.routes.first(where: { $0.motor && ($0.a == id || $0.b == id) })
      if let r = machinery, dream.belt {
        source(2, r.sample(p.pose.link >= 0 ? p.pose.s : 0).frame.offset, 0.22)
      } else {
        nodes[2].volume = 0
      }
      broadcast -= dt
      if broadcast <= 0 {
        nodes[5].scheduleBuffer(buffers[5])
        nodes[5].play()
        broadcast = 37
      }
      nodes[5].volume = 0.08
      nodes[5].pan = dot(frame.x, p.right) * 0.7
      nodes[4].pan = p.pose.link < 0 ? 0 : 0.08
    } else {
      nodes[5].volume = 0
      source(2, V(0, -15, -7), p.motor ? 0.28 : 0)
      // Water wash from beneath the atrium. Include the path through the other shop.
      let basin = V(0, -18, 0)
      let paired = V(-18, basin.y, 16 - basin.z)
      let through =
        p.position.z > 5 && enclosed && distance(p.position, paired) < distance(p.position, basin)
      source(3, through ? paired : basin, 0.09)
    }
    let step = Int((p.phase / Float.pi).truncatingRemainder(dividingBy: 1024))
    if step != lastStep && p.grounded {
      nodes[4].stop()
      nodes[4].volume = enclosed ? 0.38 : 0.27
      nodes[4].scheduleBuffer(buffers[4])
      nodes[4].play()
    }
    lastStep = step
  }
}
