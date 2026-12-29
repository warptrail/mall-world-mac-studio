import Foundation
import simd
@main struct AtlasChecks {
 static func main() throws {
  for seed in 0..<1000 {
    let a=GravityAtlas(AtlasSettings(seed:seed,radius:30+Float(seed%17),surrealism:Float(seed%11)/10))
    try a.validate()
    for r in a.routes {
      let f=r.sample(r.length-0.001).frame
      precondition(length(f.offset-r.end.offset)<0.002 && dot(f.y,r.end.y)>0.999,"seed \(seed) route \(r.a)")
    }
  }
  print("1,000 generated graphs reachable and endpoints continuous")
  var atlas=GravityAtlas()
  let u=normalize(V(1,2,3))
  precondition(abs(dot(Rigid(origin:.zero,up:u,forward:east).y,u)-1)<0.0001)
  atlas.volumes=[GravityVolume(center:atlas.frames[0].offset,radius:2,magnitude:2,priority:1),GravityVolume(center:atlas.frames[0].offset,radius:2,magnitude:0,priority:2)]
  precondition(atlas.gravity(Pose(floor:atlas.frames[0].offset)).magnitude==0)
  precondition(dot(Ribbon.frame(Ribbon.lap).y,zenith)<(-0.999) && dot(Ribbon.frame(2*Ribbon.lap).y,zenith)>0.999)
  for seed in [0,1,3,23,2107,4128,9947] {
    let world=GravityAtlas(AtlasSettings(seed:seed,surrealism:seed==0 ? 0:1))
    for r in world.routes {
      for reverse in [false,true] {
        let f=reverse ? r.end:r.start
        let direction=reverse ? f.z:-f.z
        let dest=reverse ? r.a:r.b
        var p=SpatialPlayer(spawn:reverse ? r.b:r.a)
        p.walker.pose=Pose(floor:f.offset-direction,up:f.y,facing:direction,court:p.region)
        p.advance(Controls(jump:true),world,belt:false)
        precondition(dot(p.walker.position-p.walker.pose.floor,f.y)>0)
        for _ in 0..<2600 {
          let up=p.walker.pose.up
          p.advance(Controls(forward:1),world,belt:false)
          precondition(dot(up,p.walker.pose.up)>0.999)
          if p.region==dest {break}
        }
        precondition(p.region==dest && p.walker.grounded && dot(p.walker.pose.up,world.frames[dest].y)>0.999,"seed \(seed) \(r.a) -> \(r.b) reverse \(reverse) \(p.walker.pose)")
      }
    }
    for e in world.graph.portals {
      var p=SpatialPlayer(spawn:e.source)
      p.walker.pose=Pose(floor:e.from.offset-e.from.z*0.001,up:e.from.y,facing:e.from.z,court:e.source)
      p.walker.velocity=e.from.z*3.45
      p.advance(Controls(forward:1),world,belt:false)
      precondition(p.region==e.destination && p.lastPortal==e.id && abs(length(p.walker.velocity)-3.45)<0.001,"portal \(e.id)")
    }
  }
  var s=AtriumSession()
  for _ in 0..<710 {s.step(Controls(forward:1))}
  for _ in 0..<3200 {s.step(Controls())}
  precondition(s.person.region==1 && s.person.walker.pose.link == -1,"belt \(s.person.walker.pose)")
  s.mark(); s.drop()
  for _ in 0..<180 {s.step(Controls())}
  precondition(s.orb!.walker.height<0.01)
  let loaded=try AtriumSession.restore(JSONEncoder().encode(s))
  precondition(loaded.person.walker.position==s.person.walker.position && loaded.markers.count==1)
  print("Seven layouts, bidirectional bends, six-axis jumping, all door sweeps, belt, orb, ribbon, gravity priority and session passed")
 }
}
