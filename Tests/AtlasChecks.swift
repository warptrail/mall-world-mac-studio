import Foundation
import simd

@main struct AtlasChecks {
  static func main() throws {
    // A second process reconstructs a saved mid-bend pose and compares
    // it with an independently driven reference, including the next tick.
    if CommandLine.arguments.count == 3 {
      let url = URL(fileURLWithPath: CommandLine.arguments[2])
      var session = AtriumSession()
      for _ in 0..<1080 { session.step(Controls(forward: 1)) }
      precondition(
        session.person.walker.pose.link >= 0 && abs(session.person.walker.pose.up.x) > 0.1)
      session.mark()
      session.drop()
      if CommandLine.arguments[1] == "save" {
        try JSONEncoder().encode(session).write(to: url, options: .atomic)
        return
      }
      var restored = try AtriumSession.restore(Data(contentsOf: url))
      for _ in 0..<240 {
        precondition(restored.person.walker.position == session.person.walker.position)
        precondition(restored.person.walker.look == session.person.walker.look)
        precondition(restored.orb?.walker.position == session.orb?.walker.position)
        session.step(Controls(forward: 1))
        restored.step(Controls(forward: 1))
      }
      precondition(restored.markers.count == 1)
      print("Separate-process bend save/reopen and 240 continuation ticks passed")
      return
    }
    for seed in 0..<1000 {
      let a = GravityAtlas(
        AtlasSettings(seed: seed, radius: 30 + Float(seed % 17), surrealism: Float(seed % 11) / 10))
      try a.validate()
      for r in a.routes {
        let f = r.sample(r.length - 0.001).frame
        precondition(
          length(f.offset - r.end.offset) < 0.002 && dot(f.y, r.end.y) > 0.999,
          "seed \(seed) route \(r.a)")
      }
    }
    print("1,000 generated graphs reachable and endpoints continuous")
    var atlas = GravityAtlas()
    let u = normalize(V(1, 2, 3))
    precondition(abs(dot(Rigid(origin: .zero, up: u, forward: east).y, u) - 1) < 0.0001)
    atlas.volumes = [
      GravityVolume(center: atlas.frames[0].offset, radius: 2, magnitude: 2, priority: 1),
      GravityVolume(center: atlas.frames[0].offset, radius: 2, magnitude: 0, priority: 2),
    ]
    precondition(atlas.gravity(Pose(floor: atlas.frames[0].offset)).magnitude == 0)
    precondition(
      dot(Ribbon.frame(Ribbon.lap).y, zenith) < (-0.999)
        && dot(Ribbon.frame(2 * Ribbon.lap).y, zenith) > 0.999)
    for seed in [0, 1, 3, 23, 2107, 4128, 9947] {
      let world = GravityAtlas(AtlasSettings(seed: seed, surrealism: seed == 0 ? 0 : 1))
      for r in world.routes {
        for reverse in [false, true] {
          let f = reverse ? r.end : r.start
          let direction = reverse ? f.z : -f.z
          let dest = reverse ? r.a : r.b
          var p = SpatialPlayer(spawn: reverse ? r.b : r.a)
          p.walker.pose = Pose(
            floor: f.offset - direction, up: f.y, facing: direction, court: p.region)
          p.advance(Controls(jump: true), world, belt: false)
          precondition(dot(p.walker.position - p.walker.pose.floor, f.y) > 0)
          for _ in 0..<2600 {
            let up = p.walker.pose.up
            p.advance(Controls(forward: 1), world, belt: false)
            precondition(dot(up, p.walker.pose.up) > 0.999)
            if p.region == dest { break }
          }
          precondition(
            p.region == dest && p.walker.grounded
              && dot(p.walker.pose.up, world.frames[dest].y) > 0.999,
            "seed \(seed) \(r.a) -> \(r.b) reverse \(reverse) \(p.walker.pose)")
        }
      }
      for e in world.graph.portals {
        var p = SpatialPlayer(spawn: e.source)
        p.walker.pose = Pose(
          floor: e.from.offset - e.from.z * 0.001, up: e.from.y, facing: e.from.z, court: e.source)
        p.walker.velocity = e.from.z * 3.45
        p.advance(Controls(forward: 1), world, belt: false)
        precondition(
          p.region == e.destination && p.lastPortal == e.id
            && abs(length(p.walker.velocity) - 3.45) < 0.001, "portal \(e.id)")
      }
    }
    for seed in [3, 23, 2107] {
      let a = GravityAtlas(AtlasSettings(seed: seed))
      var lamps = [V]()
      for id in 0..<6 {
        let m = ArcadeMesh()
        m.district(a, id, false)
        precondition(m.vertices.count % 3 == 0)
        for v in m.vertices {
          precondition(length(v.position).isFinite && abs(length(v.normal) - 1) < 0.001)
          if v.color.w == 1 { lamps.append(v.position) }
        }
      }
      for r in a.routes where r.motor {
        for i in 0...48 {
          let f = r.sample(r.length * Float(i) / 48).frame
          let eye = f.offset + f.y * 1.42
          precondition(
            !lamps.contains { length_squared($0 - eye) < 0.85 }, "lamp on route \(seed) \(r.a)")
        }
      }
    }
    struct Lens: PortalLens {
      let eye: Row
      let right = Row(1, 0, 0, 1), up = Row(0, 1, 0, 1), forward = Row(0, 0, -1, 1)
    }
    let lens = Lens(eye: Row(0, 1, 4, 1))
    let door = SpatialPortal(
      id: 0, reverse: 1, source: 0, destination: 1, from: Rigid(), to: Rigid(), halfWidth: 1,
      height: 2, openSides: false)
    let aperture = AtriumPath.window(Rigid(), door, lens, Row(-1, -1, 1, 1))
    precondition(aperture == Row(-0.25, -0.25, 0.25, 0.25))
    precondition(AtriumPath.window(Rigid(east * 10), door, lens, Row(-1, -1, 1, 1)) == nil)
    let through = AtriumPath.paths(atlas, 6, lens, 4, 10)
    precondition(through.contains { $0.domain == 0 && $0.clips.count == 1 } && through.count <= 10)
    let unfolded = AtriumPath.paths(atlas, 8, lens, 5, 16)
    precondition(unfolded.count <= 16 && unfolded.filter { $0.domain == 8 }.count > 1)
    print("Aperture projection, offscreen culling, nested views and budget passed")
    var flow = Rigid()
    for i in 0..<4 {
      let t = Cascade.transfer(i, atlas)
      precondition(length(t.vector(atlas.frames[i].y) - atlas.frames[(i + 1) % 4].y) < 0.0001)
      precondition(
        dot(
          Cascade.particle(Float(i) + 0.8, atlas) - Cascade.particle(Float(i) + 0.1, atlas),
          atlas.frames[i].y) < 0)
      flow = t * flow
    }
    precondition(length(flow.offset - 20.6 * zenith) < 0.001)
    var ribbon = AtriumSession()
    ribbon.spawn(7)
    for i in 0..<5685 {
      ribbon.step(Controls(forward: 1))
      if i == 2845 { precondition(dot(ribbon.person.walker.pose.up, zenith) < (-0.99)) }
    }
    precondition(dot(ribbon.person.walker.pose.up, zenith) > 0.99)
    var test = AtriumSession()
    test.spawn(8)
    _ = test.interact()
    for _ in 0..<4 {
      for i in 0..<695 { test.step(Controls(forward: i < 680 ? 3 / 3.45 : 0)) }
      test.person.walker.rotate(Float.pi / 2, 0)
    }
    precondition(
      test.person.region == 8 && test.person.walker.crossings == 4
        && test.atlas.graph.regions[8].lit)
    precondition(abs(test.person.gain - 12) < 0.001 && length(test.person.walker.position) < 0.001)
    var portal = AtriumSession()
    let e = portal.atlas.graph.portals[2]
    portal.spawn(6)
    portal.person.walker.pose.floor = e.from.offset - e.from.z * 0.25
    portal.drop()
    for _ in 0..<120 { portal.step(Controls()) }
    precondition(portal.orb?.region == 2 && portal.orb?.walker.pose.up == -zenith)
    print(
      "Gravity orb through store, integrated infinite ascent, two Möbius laps, mesh normals and motor eye clearance passed"
    )
    var s = AtriumSession()
    for _ in 0..<710 { s.step(Controls(forward: 1)) }
    for _ in 0..<3200 { s.step(Controls()) }
    precondition(
      s.person.region == 1 && s.person.walker.pose.link == -1, "belt \(s.person.walker.pose)")
    s.mark()
    s.drop()
    for _ in 0..<180 { s.step(Controls()) }
    precondition(s.orb!.walker.height < 0.01)
    let loaded = try AtriumSession.restore(JSONEncoder().encode(s))
    precondition(
      loaded.person.walker.position == s.person.walker.position && loaded.markers.count == 1)
    print(
      "Seven layouts, bidirectional bends, six-axis jumping, all door sweeps, belt, orb, ribbon, gravity priority and session passed"
    )
  }
}
