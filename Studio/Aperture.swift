import simd

typealias Row = SIMD4<Float>
protocol PortalLens {
  var eye: Row { get }
  var right: Row { get }
  var up: Row { get }
  var forward: Row { get }
}
extension SIMD4 where Scalar == Float {
  var xyz: V { V(x, y, z) }
}

struct Gate {
  var origin = Row.zero, normal = Row.zero, side = Row.zero, up = Row.zero
}

struct AtriumPath {
  var domain: Int
  var view = Rigid()
  var previous = -1, depth = 0
  var clips = [Gate]()
  var exits = [Gate]()
  var bounds = Row(-1, -1, 1, 1)
  // Positive-depth aperture projections are convex. Intersect their
  // conservative NDC bounds before paying for another copy of a district.
  static func window(_ f: Rigid, _ e: SpatialPortal, _ camera: some PortalLens, _ parent: Row)
    -> Row?
  {
    var a = Row(1, 1, -1, -1)
    for x in [-e.halfWidth, e.halfWidth] {
      for y in [Float(0), e.height] {
        let d = f.point(V(x, y, 0)) - camera.eye.xyz
        let z = dot(d, camera.forward.xyz)
        if z < 0.03 { return parent }
        let u = dot(d, camera.right.xyz) * camera.right.w / z
        let v = dot(d, camera.up.xyz) * camera.up.w / z
        a = Row(min(a.x, u), min(a.y, v), max(a.z, u), max(a.w, v))
      }
    }
    a = Row(max(a.x, parent.x), max(a.y, parent.y), min(a.z, parent.z), min(a.w, parent.w))
    return a.x < a.z && a.y < a.w ? a : nil
  }
  // Ancestor gates live in the root chart until binding a camera.
  static func paths(
    _ atlas: GravityAtlas, _ root: Int, _ camera: some PortalLens, _ limit: Int, _ budget: Int
  ) -> [AtriumPath] {
    var queue = [AtriumPath(domain: GravityAtlas.domain(root))]
    queue.reserveCapacity(budget)
    var i = 0
    while i < queue.count && queue.count < budget {
      let parent = queue[i]
      if parent.depth >= limit { break }
      for e in atlas.graph.portals
      where GravityAtlas.domain(e.source) == parent.domain && e.reverse != parent.previous {
        let f = parent.view.inverse * e.from
        let delta = f.offset - camera.eye.xyz
        let z = dot(delta, camera.forward.xyz)
        if !e.openSides {
          if dot(delta, f.z) < -0.0001 || z < -5 { continue }
          func outside(_ a: Row) -> Bool {
            abs(dot(delta, a.xyz)) * a.w - z > 5.5 * sqrt(1 + a.w * a.w)
          }
          if outside(camera.right) || outside(camera.up) { continue }
        }
        var child = AtriumPath(
          domain: GravityAtlas.domain(e.destination), view: e.transform * parent.view,
          previous: e.id, depth: parent.depth + 1, clips: parent.clips)
        child.bounds = parent.bounds
        if !e.openSides {
          guard let aperture = window(f, e, camera, parent.bounds) else { continue }
          child.bounds = aperture
          let gate = Gate(
            origin: Row(f.offset, 0), normal: Row(f.z, 0), side: Row(f.x, e.halfWidth),
            up: Row(f.y, e.height))
          child.clips.append(gate)
          queue[i].exits.append(gate)
        }
        queue.append(child)
        if queue.count == budget { break }
      }
      i += 1
    }
    return queue
  }
}
