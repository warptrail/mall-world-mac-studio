import MetalKit
import SwiftUI

extension Studio {
  func configureVault() {
    let args = CommandLine.arguments
    if args.contains("--observer") { viewMode(2) }
    if args.contains("--wire") { layers = [.solid, .graph, .gravity, .local] }
    if args.contains("--seven") { pilgrim.w.pose = Pose(floor: .zero, court: cathedral.disk) }
    if args.contains("--orchid") {
      pilgrim.w.pose = Pose(floor: V(0, 0, 11), court: cathedral.store, pitch: 0.22)
    }
    if args.contains("--garden") {
      pilgrim.w.pose.facing = cathedral.faces[0].doors[3].z
      pilgrim.w.pose.pitch = 0.16
    }
    if args.contains("--sun") {
      pilgrim.w.pose.pitch = 1.31
    }
    if args.contains("--rose") {
      pilgrim.w.pose.facing = cathedral.faces[0].doors[0].z
      pilgrim.w.pose.pitch = 0.12
    }
    pilgrim.w.safe = pilgrim.w.pose
  }
  func go(_ id: Int) {
    pilgrim.spawn(id, cathedral)
    viewMode(0)
    landing = id
    objectWillChange.send()
  }
  func changeVault(_ v: CathedralSettings) {
    guard v.valid else { return }
    let plan = Cathedral(v)
    guard plan.valid else { return }
    objectWillChange.send()
    let old = cathedral.settings
    cathedral = plan
    if old.solid != v.solid || old.recursiveDepth != v.recursiveDepth {
      pilgrim = Pilgrim(plan)
      viewMode(0)
    } else {
      pilgrim.settings = v
      if pilgrim.w.pose.link >= 0
        && (old.gravityComplexity != v.gravityComplexity || old.surrealism != v.surrealism)
      {
        go(pilgrim.id)
      }
    }
  }
}
struct VaultBar: View {
  @ObservedObject var s: Studio
  @State var show = false
  func setting<T>(_ key: WritableKeyPath<CathedralSettings, T>) -> Binding<T> {
    Binding(
      get: { s.cathedral.settings[keyPath: key] },
      set: {
        var v = s.cathedral.settings
        v[keyPath: key] = $0
        s.changeVault(v)
      })
  }
  func slider(
    _ title: String, _ key: WritableKeyPath<CathedralSettings, Float>,
    _ range: ClosedRange<Float> = 0...1
  ) -> some View {
    HStack {
      Text(title)
      Spacer()
      Text(s.cathedral.settings[keyPath: key], format: .number.precision(.fractionLength(2)))
        .monospacedDigit().foregroundStyle(.secondary)
      Slider(value: setting(key), in: range, step: range.upperBound > 1 ? 1 : 0.05).frame(
        width: 116)
    }
  }
  var panel: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 9) {
        Text("Geometry inspector").font(.system(.title2, design: .serif))
        HStack {
          Button("Rendered") { s.layers = [.architecture] }
          Button("Wireframe") { s.layers = [.solid, .graph, .local] }
          Button("Combined") { s.layers = [.architecture, .gravity, .graph, .path] }
        }
        LazyVGrid(columns: [
          GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading),
        ]) {
          ForEach(Layer.allCases, id: \.self) { layer in
            Toggle(
              layer.rawValue,
              isOn: Binding(
                get: { s.layers.contains(layer) },
                set: { enabled in
                  if enabled { s.layers.insert(layer) } else { s.layers.remove(layer) }
                }))
          }
        }
        Divider()
        Picker("Solid", selection: setting(\.solid)) {
          ForEach(Solid.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
        }
        Picker("Last floor circuit", selection: setting(\.circuit)) {
          ForEach(Circuit.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }
        Text("Changing solid or recursion restarts your walk.").font(.caption).foregroundStyle(
          .secondary)
        HStack {
          Text("World seed")
          TextField("Seed", value: setting(\.worldSeed), format: .number.grouping(.never))
        }
        Stepper(
          "Symmetry   \(s.cathedral.settings.symmetry)", value: setting(\.symmetry), in: 3...16)
        Stepper(
          "Recursive depth   \(s.cathedral.settings.recursiveDepth)",
          value: setting(\.recursiveDepth), in: 1...5)
        slider("Gravity complexity", \.gravityComplexity)
        slider("Geometric complexity", \.geometricComplexity)
        slider("Spatial distortion", \.spatialDistortion)
        slider("Scale distortion", \.scaleDistortion, 0...0.35)
        slider("Sacred geometry density", \.sacredGeometryDensity)
        slider("Architectural density", \.architecturalDensity)
        slider("Surrealism", \.surrealism)
        Divider()
        Text("Orrery · mean lunar cycle").bold()
        DatePicker(
          "Date (UTC)",
          selection: Binding(
            get: {
              Date(timeIntervalSince1970: 946_684_800 + Double(s.cathedral.settings.day) * 86400)
            },
            set: { date in
              setting(\.day).wrappedValue = Int(
                floor((date.timeIntervalSince1970 - 946_684_800) / 86400))
            }), displayedComponents: .date
        ).environment(\.timeZone, TimeZone(secondsFromGMT: 0)!)
        slider("Latitude", \.latitude, -90...90)
        slider("Longitude", \.longitude, -180...180)
      }.padding(18)
    }.frame(width: 390, height: 560)
  }
  var body: some View {
    HStack {
      Text("Cathedral of Gravity").font(.system(.title3, design: .serif))
      Spacer()
      if s.captured {
        Text(s.cathedral.name(s.pilgrim.id) + "    ·    Esc to release").foregroundStyle(.secondary)
      } else {
        Picker("Mode", selection: Binding(get: { s.mode }, set: { s.viewMode($0) })) {
          ForEach(0..<3, id: \.self) { i in Text(AtlasBar.modes[i]).tag(i) }
        }.labelsHidden().pickerStyle(.segmented).frame(maxWidth: 290)
        Menu("Travel") {
          ForEach(s.cathedral.faces.indices, id: \.self) { i in
            Button(s.cathedral.name(i)) { s.go(i) }
          }
          Divider()
          Button("Grand Relativity Atrium") {
            s.sacred = false
            s.viewMode(0)
            s.debug = false
          }
        }.fixedSize()
        Button("Geometry") { show.toggle() }.popover(isPresented: $show) { panel }
        Button("Info") { s.debug.toggle() }
      }
    }.padding(.horizontal, 16).frame(height: 52)
  }
}

extension Canvas {
  func vaultSimulation(_ elapsed: Float) -> Walker {
    if record || (benchmark && tour) {
      for _ in 0..<(record ? 5 : 2) where driver.tick < CircuitDriver.period * 4 {
        studio.pilgrim.tourTick(driver.tick, studio.cathedral)
        driver.tick += 1
      }
      var camera = studio.pilgrim.w
      let t = Float(driver.tick) * Walker.dt
      let gaze = pow(sin(min(1, max(0, (t - 6) / 6)) * Float.pi), 2)
      let second = pow(sin(min(1, max(0, (t - 20) / 6)) * Float.pi), 2)
      camera.rotate(0.64 * sin(t * 0.52), 0.29 * sin(t * 0.76) - 0.96 * gaze - 0.94 * second)
      return camera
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
          studio.pilgrim.rotate(amount.x, amount.y)
        }
        func held(_ code: UInt16) -> Float { keys.contains(code) ? 1 : 0 }
        accumulator += elapsed
        let flags = NSEvent.modifierFlags
        while accumulator >= Walker.dt {
          let input = Controls(
            forward: held(13) - held(1), strafe: held(2) - held(0),
            jump: jump || studio.mode == 1 && held(49) > 0, sprint: flags.contains(.shift),
            duck: flags.contains(.control))
          if studio.mode == 1 {
            studio.editor.step(input, [])
          } else {
            studio.pilgrim.step(input, studio.cathedral)
          }
          jump = false
          accumulator -= Walker.dt
        }
      }
    }
    if studio.mode == 2 {
      var w = Walker()
      w.eye = 0
      w.pose.facing = V(-sin(studio.orbit.x), 0, -cos(studio.orbit.x))
      w.pose.pitch = -studio.orbit.y
      w.pose.floor = -w.look * 105
      return w
    }
    return active
  }
  func vaultHUD(_ now: Double) {
    if now - lastHUD < 0.2 { return }
    lastHUD = now
    let p = studio.pilgrim
    let t = p.transport
    if studio.landing != p.id {
      studio.landing = p.id
      studio.notice = ""
    }
    guard studio.debug else { return }
    let nearest =
      studio.mode == 1 && p.id < studio.cathedral.store
      ? studio.cathedral.select(studio.editor.position, current: p.id) : p.id
    let up =
      studio.mode == 1 && nearest < studio.cathedral.store
      ? studio.cathedral.faces[nearest].frame.y : p.w.pose.up
    let g = up * -t.acceleration
    studio.details = """
      \(studio.cathedral.name(nearest))   ·   \(p.w.visited.filter{$0<studio.cathedral.store}.count) / \(studio.cathedral.store) districts   ·   \(Int(p.travel)) m
      \(String(format:"gravity  %.2f  %.2f  %.2f    scale %.3f",g.x,g.y,g.z,t.scale))
      \(t.laps) circuits   ·   \(t.parity>0 ? "right":"left") handed   ·   \(p.tiles) heptagon crossings
      \(atlasPass.triangles) triangles   ·   \(atlasPass.draws) draws   ·   \(String(format:"%.2f",atlasPass.gpuMS)) ms GPU
      """
  }
}
