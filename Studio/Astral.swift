import MetalKit
import SwiftUI

let courts = ["Iris", "Solstice", "Opal", "Vesper", "Orion", "Lyra"]
struct Project: Codable {
  var version = 1, seed = 2107, route = 0
  var distance: Float = 0, yaw: Float = 0, pitch: Float = 0
  var intro = true, reverse = false
  var exposure: Float = 1, lamps: Float = 1, halo: Float = 1
}

final class Studio: ObservableObject {
  @Published var project = Project()
  @Published var walking = false
  @Published var stats = "Preparing Metal…"
  @Published var inspector = false
  var routes = [RouteEdge]()
  var edge: RouteEdge? { routes.indices.contains(project.route) ? routes[project.route] : nil }
  var destination: String {
    guard let e = edge else { return "Iris Court" }
    return courts[Int(project.reverse ? e.b : e.a)] + " → "
      + courts[Int(project.reverse ? e.a : e.b)]
  }
  func reset() {
    walking = false
    project.route = 0
    project.intro = true
    project.distance = 0
    project.reverse = false
    project.pitch = 0
    project.yaw = 0
  }
  func walk() {
    project.intro = false
    walking.toggle()
  }
  func turn() {
    project.reverse.toggle()
    project.yaw = 0
  }
  func advance(_ dt: Float) {
    guard walking, let e = edge else { return }
    let d = project.distance + (project.reverse ? -1 : 1) * dt * 3.6
    if d <= 0 || d >= Float(e.length) {
      walking = false
      project.route = (project.route + (project.reverse ? 5 : 1)) % 6
      project.distance = project.reverse ? Float(edge!.length) : 0
      project.yaw = 0
    } else {
      project.distance = d
    }
  }
  func save() {
    walking = false
    let panel = NSSavePanel()
    panel.nameFieldStringValue = "Iris Court.json"
    guard panel.runModal() == .OK, let url = panel.url else { return }
    do {
      let encoder = JSONEncoder()
      encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
      try encoder.encode(project).write(to: url, options: .atomic)
    } catch { NSApp.presentError(error) }
  }
  func load() {
    walking = false
    let panel = NSOpenPanel()
    guard panel.runModal() == .OK, let url = panel.url else { return }
    do {
      let p = try JSONDecoder().decode(Project.self, from: Data(contentsOf: url))
      guard p.version == 1, p.seed == 2107, routes.indices.contains(p.route), p.distance >= 0,
        p.distance <= Float(routes[p.route].length), (0.4...1.6).contains(p.exposure),
        (0...2).contains(p.lamps), (0...2).contains(p.halo), abs(p.pitch) <= 1.35,
        abs(p.yaw) < 100000
      else { throw CocoaError(.fileReadCorruptFile) }
      project = p
    } catch { NSApp.presentError(error) }
  }
}

@main struct Astral: App {
  @StateObject var studio = Studio()
  var body: some Scene {
    Window("Astral", id: "studio") {
      Workspace(s: studio).preferredColorScheme(.dark)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) {
          _ in studio.walking = false
        }
        .onAppear { NSApp.activate(ignoringOtherApps: true) }
    }.defaultSize(width: 1160, height: 760)
      .commands {
        CommandGroup(replacing: .newItem) {
          Button("Open Project…") { studio.load() }.keyboardShortcut("o")
          Button("Save Project As…") { studio.save() }.keyboardShortcut("s")
        }
      }
  }
}

struct Workspace: View {
  @ObservedObject var s: Studio
  @State var lighting = true
  let brass = Color(red: 1, green: 0.81, blue: 0.55)
  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 14) {
        Image(systemName: "sun.max").foregroundStyle(brass)
        Text("RELATIVITY").tracking(2.2).font(.caption.bold())
        Divider().frame(height: 18)
        Text("Seed 2107").monospacedDigit().foregroundStyle(.secondary)
        Spacer()
        Button("Reset", systemImage: "arrow.counterclockwise") { s.reset() }.keyboardShortcut(
          "r", modifiers: [])
        Button("Reverse", systemImage: "arrow.uturn.backward") { s.turn() }.disabled(
          s.project.intro || s.project.distance == 0)
        Button(s.walking ? "Pause" : "Walk", systemImage: s.walking ? "pause.fill" : "play.fill") {
          s.walk()
        }.keyboardShortcut(.space, modifiers: []).buttonStyle(.borderedProminent).tint(brass)
          .foregroundStyle(.black)
        Button {
          s.inspector.toggle()
        } label: {
          Image(systemName: "sidebar.right")
        }.help("Scene inspector")
      }.padding(.horizontal, 18).frame(height: 52)
      Divider()
      HStack(spacing: 0) {
        ZStack(alignment: .bottomLeading) {
          MetalViewport(studio: s)
          LinearGradient(
            colors: [.clear, .black.opacity(0.78)], startPoint: .top, endPoint: .bottom
          ).frame(height: 125).allowsHitTesting(false)
          VStack(alignment: .leading, spacing: 5) {
            Text(s.project.intro ? "Iris Court" : s.destination).font(
              .system(size: 29, weight: .medium, design: .serif))
            Text(
              s.project.intro
                ? "Iris → Lyra    /    14 steps up" : "Flight \(s.project.route+1) of 6"
            ).font(.callout).foregroundStyle(brass)
          }.padding(22).allowsHitTesting(false)
        }
        if s.inspector {
          Divider()
          VStack(alignment: .leading, spacing: 16) {
            Text("SCENE").font(.caption.bold()).tracking(2).foregroundStyle(.secondary)
            ForEach([false, true], id: \.self) { item in
              Button {
                lighting = item
              } label: {
                Label(
                  item ? "Sun & lighting" : "Iris Court", systemImage: item ? "sun.max" : "cube"
                ).padding(8).frame(maxWidth: .infinity, alignment: .leading).background(
                  lighting == item ? brass.opacity(0.15) : Color.clear,
                  in: RoundedRectangle(cornerRadius: 6))
              }.buttonStyle(.plain)
            }
            if lighting {
              Divider()
              Text("Exposure")
              Slider(value: $s.project.exposure, in: 0.4...1.6)
              Text("Rail & gallery lights")
              Slider(value: $s.project.lamps, in: 0...2)
              Text("Solar glow")
              Slider(value: $s.project.halo, in: 0...2)
            } else {
              Text("Main ascent").foregroundStyle(.secondary)
              ForEach(s.routes.indices, id: \.self) { i in
                Button(courts[Int(s.routes[i].a)] + " → " + courts[Int(s.routes[i].b)]) {
                  s.reset()
                  s.project.intro = false
                  s.project.route = i
                }
              }
            }
            Spacer()
          }.tint(brass).padding(20).frame(width: 230)
        }
      }
      Divider()
      HStack {
        Text("Drag to look    ·    Space to walk or pause    ·    R to reset")
        Spacer()
        Text(s.stats).monospacedDigit()
      }.font(.caption).foregroundStyle(.secondary).padding(.horizontal, 18).frame(height: 34)
    }.frame(minWidth: 800, minHeight: 510).background(Color(red: 0.085, green: 0.08, blue: 0.115))
  }
}
