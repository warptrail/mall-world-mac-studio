import AVFoundation
import simd

// Short, deterministic environmental textures. The audio engine mixes
// precomputed buffers without consulting world state on its render thread.
final class Ambience {
  private let engine = AVAudioEngine()
  private let nodes = (0..<5).map { _ in AVAudioPlayerNode() }
  private let format = AVAudioFormat(standardFormatWithSampleRate: 24000, channels: 1)!
  private var buffers = [AVAudioPCMBuffer]()
  private var lastStep = 0
  private var started = false
  init() {
    for (id, node) in nodes.enumerated() {
      engine.attach(node)
      engine.connect(node, to: engine.mainMixerNode, format: format)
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
  func update(_ p: Walker, active: Bool) {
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
    let enclosed = p.pose.court == 0 && p.position.x < -4 && abs(p.position.z) > 2
    nodes[0].volume = enclosed ? 0.056 : 0.125
    nodes[1].volume = enclosed ? 0.11 : 0.025
    func source(_ i: Int, _ point: V, _ power: Float) {
      let offset = point - p.position
      let dist = length(offset)
      nodes[i].pan = dot(offset, p.right) / max(dist, 1)
      nodes[i].volume = power / (1 + 0.06 * dist * dist)
    }
    source(2, V(0, -15, -7), p.motor ? 0.28 : 0)
    // Water wash from beneath the atrium. Include the path through the other shop.
    let basin = V(0, -18, 0)
    let paired = V(-18, basin.y, 16 - basin.z)
    let through =
      p.position.z > 5 && enclosed && distance(p.position, paired) < distance(p.position, basin)
    source(3, through ? paired : basin, 0.09)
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
