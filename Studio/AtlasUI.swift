import SwiftUI
import simd

extension Studio {
  func viewMode(_ n: Int) {
    if n == 1 {
      editor = sacred ? pilgrim.w : dream.person.walker
      editor.flying = true
      editor.velocity = .zero
    }
    mode = n
    notice = ""
  }
  func jumpTo(_ i: Int) {
    guard (0..<16).contains(i) else { return }
    dream.spawn(i)
    viewMode(0)
    notice = GravityAtlas.names[i]
  }
  func console(_ cmd: String) {
    let a = cmd.lowercased().split(separator: " ")
    let value = a.count > 1 ? Int(a[1]) : nil
    switch a.first {
    case "go": if let i = value { jumpTo(i) }
    case "orb": dream.drop()
    case "mark": dream.mark()
    case "seed":
      if let i = value {
        var v = dream.atlas.settings
        v.seed = i
        regenerate(v)
      }
    case "fly": viewMode(1)
    case "orbit": viewMode(2)
    case "walk": viewMode(0)
    case "bounds": diagnostic(2)
    default: notice = "go 0…15 · seed 23 · orb · mark · fly · orbit · walk"
    }
  }
  func regenerate(_ v: AtlasSettings) {
    guard v.valid else { return }
    let quality = dream.settingsIndex
    let depth = dream.depth
    dream = AtriumSession(v)
    dream.settingsIndex = quality
    dream.depth = depth
    viewMode(0)
    notice = "Palm Court · Seed \(v.seed)"
  }
}
struct AtlasBar: View {
  @ObservedObject var s: Studio
  @State var command = ""
  @State var configure = false
  @State var settings = AtlasSettings()
  static let qualities = ["Performance", "Balanced", "High", "Cinematic"]
  static let modes = ["Dreamwalker", "Architect", "Observer"]
  var body: some View {
    VStack(spacing: 6) {
      HStack {
        Text("Relativity Atrium").font(.system(.title3, design: .serif))
        Spacer()
        if s.captured {
          Text(Self.modes[s.mode] + "   ·   Esc to release").foregroundStyle(.secondary)
        } else {
          Picker("Mode", selection: Binding(get: { s.mode }, set: { s.viewMode($0) })) {
            ForEach(0..<3, id: \.self) { i in Text(Self.modes[i]).tag(i) }
          }.labelsHidden().pickerStyle(.segmented).frame(maxWidth: 310)
          Menu("Travel") {
            Button("Cathedral of Gravity") {
              s.sacred = true
              s.debug = false
              s.viewMode(0)
            }
            Divider()
            ForEach(0..<16, id: \.self) { i in Button(GravityAtlas.names[i]) { s.jumpTo(i) } }
            Divider()
            Button("Original Atrium") {
              s.grand = false
              s.spatial = false
              s.notice = ""
              s.debug = false
            }
            Button("Standalone Staircase") {
              s.grand = false
              s.spatial = true
              s.notice = ""
              s.debug = false
            }
          }
          Button("World") {
            settings = s.dream.atlas.settings
            configure.toggle()
          }
          .popover(isPresented: $configure) { worldPanel }
          Button("Console") { s.debug.toggle() }
        }
      }.frame(height: 46)
      if !s.captured && (s.debug || s.mode != 0) {
        HStack {
          if s.mode == 2 {
            Text("Explode")
            Slider(value: $s.explode, in: 0...17).frame(width: 110)
            Menu(s.isolate < 0 ? "All districts" : GravityAtlas.names[s.isolate]) {
              Button("All") { s.isolate = -1 }
              ForEach(0..<6, id: \.self) { i in Button(GravityAtlas.names[i]) { s.isolate = i } }
            }.frame(width: 135)
          } else {
            Button("Drop orb") { s.dream.drop() }
            Button("Bounds") { s.diagnostic(2) }
          }
          Button("Graph") { s.diagnostic(3) }
          Button("Unfold") { s.diagnostic(6) }
          TextField("go 0…15 / seed 23 / mark / orb", text: $command).onSubmit {
            s.console(command)
            command = ""
          }
        }.padding(.bottom, 8)
      }
    }.padding(.horizontal, 16)
  }
  var worldPanel: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("World generator").font(.headline)
      TextField("Seed", value: $settings.seed, format: .number)
      Text("Width  \(Int(2*settings.radius)) m")
      Slider(value: $settings.radius, in: 30...46, step: 1)
      Text("Surrealism  \(Int(settings.surrealism*100))%")
      Slider(value: $settings.surrealism, in: 0...1)
      Text("Gravity  \(Int(settings.gravity)) m/s²")
      Slider(value: $settings.gravity, in: 2...24, step: 1)
      Text("Plant height")
      Slider(value: $settings.vegetation, in: 0...2)
      Text("Gallery density")
      Slider(value: $settings.density, in: 0.5...1.5)
      Button("Generate and reset exploration") {
        s.regenerate(settings)
        configure = false
      }
      Divider()
      Picker(
        "Graphics",
        selection: Binding(
          get: { s.dream.settingsIndex },
          set: {
            s.objectWillChange.send()
            s.dream.settingsIndex = $0
          })
      ) {
        ForEach(0..<4, id: \.self) { i in Text(Self.qualities[i]).tag(i) }
      }
      Stepper(
        "Portal depth  \(s.dream.depth)",
        value: Binding(
          get: { s.dream.depth },
          set: {
            s.objectWillChange.send()
            s.dream.depth = $0
          }), in: 1...5)
      Toggle("Adaptive resolution", isOn: $s.adaptive)
    }.padding(20).frame(width: 320)
  }
}

struct AtlasHUD: View {
  @ObservedObject var s: Studio
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      if s.debug || s.mode != 0 { Text(s.details).font(.system(.caption, design: .monospaced)) }
      if s.flags.contains(3) || s.mode != 0 {
        SwiftUI.Canvas { ctx, size in
          let atlas = s.dream.atlas
          func point(_ i: Int) -> CGPoint {
            if i >= 12 { return CGPoint(x: 380, y: 26 + (i - 12) * 40) }
            if i < 6 {
              let a = Double(i) * Double.pi / 3
              return CGPoint(x: 85 + 63 * cos(a), y: 86 + 63 * sin(a))
            }
            return CGPoint(x: 222 + (i % 2) * 84, y: 26 + (i - 6) / 2 * 40)
          }
          func edge(_ i: Int, _ j: Int, _ c: Color) {
            var p = Path()
            p.move(to: point(i))
            p.addLine(to: point(j))
            ctx.stroke(p, with: .color(c), lineWidth: 1.5)
          }
          for r in atlas.routes { edge(r.a, r.b, .gray) }
          for e in atlas.graph.portals where e.id % 2 == 0 {
            edge(e.source, e.destination, .orange)
          }
          for i in 0..<16 {
            let p = point(i)
            ctx.fill(
              Path(ellipseIn: CGRect(x: p.x - 13, y: p.y - 13, width: 26, height: 26)),
              with: .color(s.landing == i ? .mint : .gray))
            ctx.draw(Text("\(i)").foregroundColor(.black), at: p)
          }
        }.frame(width: 405, height: 175)
      }
      if s.flags.contains(6) {
        Text("Unfolded portal paths").font(.caption.bold())
        Text(s.unfolded).font(.system(.caption, design: .monospaced))
      }
      if s.captured && !s.notice.isEmpty { Text(s.notice).foregroundStyle(.orange) }
    }.padding(12).background(.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 10))
      .opacity(
        s.debug || s.mode != 0 || s.flags.contains(3) || s.flags.contains(6)
          || s.captured && !s.notice.isEmpty ? 1 : 0
      )
      .padding(12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }
}
