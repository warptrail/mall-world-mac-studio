import simd
import Foundation

// Local construction frames keep ornament, colliders and gravity aligned.
// Top byte is the material. The other bytes are display RGB.
final class ArcadeMesh {
  var vertices=[Vertex]()
  var frame=Rigid()
  let marble=0x2edd7bb,bronze=0x3eab670, ink=0x212034, lamp=0x1ffe8b9, teal=0x125452
  let accents=[0x1ffad82,0x169f8ec,0x1ff9cbe,0x1df75ff,0x198baff,0x1e7eeac]
  func quad(_ a:V,_ b:V,_ c:V,_ d:V,_ color:Int,_ axis:V?=nil) {
    let n=cross(b-a,d-a)
    guard length_squared(n)>1e-14 else{return}
    let rgb=SIMD4<Float>(Float(color>>16&255)/255,Float(color>>8&255)/255,Float(color&255)/255,Float(color>>24))
    let normal=frame.vector(axis ?? normalize(n))
    for p in [a,b,c,a,c,d] {vertices.append(Vertex(position:frame.point(p),normal:normal,color:rgb))}
  }
  func box(_ p:V,_ size:V,_ color:Int) {
    let v=[east*size.x/2,zenith*size.y/2,south*size.z/2]
    for i in 0..<3 {
      for k:Float in [-1,1] {
        let o=p+v[i]*k, a=v[(i+1)%3]*k,b=v[(i+2)%3]
        quad(o-a-b,o+a-b,o+a+b,o-a+b,color)
      }
    }
  }
  func beam(_ a:V,_ b:V,_ w:Float,_ c:Int) {
    if length(b-a)<0.00001 {return}
    let base=frame
    let up=abs(normalize(b-a).y)>0.98 ? east:zenith
    // Keep beam axis parallel to the endpoints even on inclined flights.
    let z=normalize(a-b),x=normalize(cross(up,z))
    frame=base * Rigid((a+b)/2,x:x,y:cross(z,x),z:z)
    box(.zero,V(w,w,length(a-b)+w*0.18),c)
    frame=base
  }
  func ring(_ p:V,_ a:V,_ b:V,_ r:Float,_ w:Float,_ c:Int,_ sweep:Float=2 * .pi,_ n:Int=28) {
    var last=p+a*r
    for i in 1...n {
      let t=Float(i)*sweep/Float(n)
      let point=p+(cos(t)*a+sin(t)*b)*r
      beam(last,point,w,c);last=point
    }
  }
  func sphere(_ p:V,_ r:Float,_ c:Int,_ n:Int=5) {
    func pt(_ i:Int,_ j:Int)->V {
      let a=Float(i)*Float.pi/Float(n) - Float.pi/2
      let b=Float(j)*Float.pi/Float(n)
      return p+V(cos(a)*cos(b),sin(a),cos(a)*sin(b))*r
    }
    for i in 0..<n {for j in 0..<(n*2) {
      let a=pt(i,j),b=pt(i,j+1),d=pt(i+1,j),e=pt(i+1,j+1)
      if i==0 {quad(d,e,b,a,c)} else {quad(a,b,e,d,c)}
    }}
  }
  func palm(_ p:V,_ h:Float) {
    box(p+zenith*0.41,V(1.48,0.82,1.48),teal)
    box(p+zenith*0.84,V(1.57,0.09,1.57),bronze)
    let crown=p+zenith*h
    beam(p+zenith,crown,0.24,0x805139)
    for i in 0..<17 {
      let a=Float(i)*2.399
      let d=V(cos(a),0,sin(a)),side=cross(d,zenith)
      let size=Float(i%5)*0.28+1.25
      var prev=crown
      for j in 1...5 {
        let t=Float(j)*0.2
        let end=crown+d*t*size+zenith*(sin(t*2.8)*1.28-t*t*size*0.52)
        let w=side*(0.03+0.26*sin(t*2.98))
        quad(prev-w,prev+w,end+w*0.76,end-w*0.76,i%3==0 ? 0x4a9872:0x1c694f)
        prev=end
      }
    }
  }
  func fountain(_ p:V,_ color:Int) {
    box(p+zenith*0.23,V(3.4,0.46,3.4),marble)
    box(p+zenith*0.48,V(3.14,0.04,3.14),0x464dfed)
    ring(p+zenith*0.55,east,south,1.63,0.12,bronze)
    for j in 0..<10 {
      let a=Float(j)*Float.pi/5
      let d=east*cos(a)+south*sin(a)
      var v=p+zenith*1.8
      for i in 1...10 {
        let t=Float(i)/10
        let q=p+d*t*1.38+zenith*(1.8+3*t-4.3*t*t)
        beam(v,q,0.067,0x46ad5fa);v=q
      }
    }
    beam(p,p+zenith*1.85,0.37,bronze)
    sphere(p+zenith*1.94,0.35,color)
  }
  func doorway(_ e:SpatialPortal,_ c:Int) {
    let saved=frame
    frame=e.from
    for x in [-e.halfWidth,e.halfWidth] {
      box(V(x,2.27,0),V(0.25,4.54,0.38),bronze)
      box(V(x,2.25,-0.21),V(0.046,4.5,0.045),c)
    }
    box(V(0,4.87,0),V(e.halfWidth*2+0.3,0.75,0.5),ink)
    box(V(0,4.58,-0.27),V(e.halfWidth*2,0.06,0.07),c)
    // Roman tally corresponds to the destination index.
    let count=e.destination+1
    for i in 0..<count {box(V((Float(i)-Float(count-1)/2)*0.18,4.96,-0.26),V(0.055,0.35,0.04),lamp)}
    frame=saved
  }
  func flight(_ r:Concourse,_ color:Int) {
    let w=r.width/2
    let start=r.radius==0 ? 0:r.run
    let steps=max(1,Int(r.rise/0.15))
    let n=48
    var a=r.start
    for i in 1...(steps+n) {
      let s=i<=steps ? start*Float(i)/Float(steps) : start+(r.length-start)*Float(i-steps)/Float(n)
      let b=r.sample(s).frame
      let h=i<=steps ? r.rise/Float(steps):0
      let x=a.x*w
      let top=a.offset+a.y*h
      if h>0 {quad(a.offset-x,a.offset+x,top+x,top-x,teal)}
      quad(top-x,top+x,b.offset+x,b.offset-x,r.motor ? 0x383444:marble)
      if h>0 {
        let q=top+a.y*0.012
        let d=b.offset-top
        quad(q-x,q+x,q+x+d*0.12,q-x+d*0.12,r.motor ? 0x5fdd775:bronze,r.motor ? d:nil)
      }
      quad(a.offset-x-a.y*0.42,a.offset+x-a.y*0.42,b.offset+x-b.y*0.42,b.offset-x-b.y*0.42,ink)
      for side:Float in [-1,1] {
        let l=a.offset+x*side, m=b.offset+x*side
        quad(l-a.y*0.42,l+a.y*0.15,m+b.y*0.15,m-b.y*0.42,teal)
        beam(l+a.y*1.04,m+b.y*1.04,0.11,bronze)
        beam(l+a.y*0.13,m+b.y*0.13,0.055,color)
        if i%2==0 {beam(m,m+b.y*1.04,0.057,bronze)}
      }
      a=b
    }
  }
  func district(_ atlas:GravityAtlas,_ id:Int,_ low:Bool) {
    let base=atlas.frames[id], c=accents[id]
    frame=base
    let stone=id==3 ? 0x23c334f:id==5 ? 0x29a9788:marble
    box(V(0,-0.42,0),V(24,0.84,24),stone)
    for rad:Float in [1.8,2,3.6,3.76] {ring(V(0,0.015,0),east,south,rad,0.037,rad==2 ? c:bronze)}
    for i in 0..<12 {
      let a=Float(i)*Float.pi/6
      let d=V(cos(a),0,sin(a)),v=cross(zenith,d)*0.23
      let o=zenith*0.019
      quad(o+d*0.38,o+d*1.3+v,o+d*3.44,o+d*1.3-v,i%2==0 ? teal:bronze)
    }
    let decor=atlas.obstacles(id)
    fountain(V(-5,0,1),c)
    if !low {
      for (j,p) in decor.dropFirst().enumerated() {
        palm(V(p.x,0,p.z),3.4+Float(j)*atlas.settings.vegetation)
      }
      if id==4 {
        for a:Float in [0,0.7,1.4] {ring(V(-5,4,1),V(cos(a),0,sin(a)),zenith,1.7,0.07,bronze)}
      }
      for x:Float in [-8,8] {
        box(V(x,0.52,3.6),V(2.9,0.27,0.8),0x76364c)
        for k:Float in [-1,1] {box(V(x+k,0.25,3.6),V(0.18,0.55,0.72),bronze)}
        box(V(x,1.05,4),V(2.9,0.86,0.18),0x773245)
      }
    }
    // Three tiers of colonnades extend behind the promenades.
    let span=atlas.settings.surrealism<0.25 ? 17:atlas.settings.radius
    box(V(0,-6.5,0),V(span*2,0.28,span*2),id==4 ? 0x7566383:0x392943)
    for j in 0..<4 {
      frame=base*Rigid(.zero,rotation:simd_quatf(angle:Float(j)*Float.pi/2,axis:zenith))
      let exit=atlas.routes.first { r in
        (r.a==id && dot(-r.start.z,-frame.z)>0.98) || (r.b==id && dot(r.end.z,-frame.z)>0.98)
      }
      let w=exit.map{$0.width/2} ?? 0
      for s:Float in [-1,1] {
        let door=j==0 && (s<0 || id==3) || j==2 && id==3 && s<0
        for k in 0..<2 {
          let from:Float = k==0 ? w:9.15
          let to:Float = k==0 ? 4.85:12
          let l=door ? from:w, h=door ? to:12
          if !door && k==1 {continue}
          let p=V((l+h)*0.5*s,0.5,-11.91)
          box(p,V(h-l,1,0.08),0x7598c92)
          box(p+zenith*0.57,V(h-l,0.09,0.13),bronze)
        }
      }
      for s:Float in [-1,1] {
        let x=s*10.8
        box(V(x,0,-10.8),V(1.05,12,1.05),stone)
        for y:Float in [0.4,5.7] { box(V(x,y,-10.8),V(1.37,0.28,1.37),bronze) }
      }
      // Each shop has a dark recessed window framed by lit stone arches.
      let bays=Int(atlas.settings.density*4)+1
      for i in (-bays)...bays {
        let x=Float(i)*5
        if abs(x)>span-2.5 {continue}
        let z = -span+0.6
        box(V(x,-0.8,z),V(5,11,0.42),ink)
        box(V(x,-0.4,z+0.3),V(4.42,6,0.13),id==3 ? 0x50164f:teal)
        box(V(x,-0.55,z+0.52),V(4.62,0.12,0.12),c)
        box(V(x+2.39,-0.66,z+0.37),V(0.38,11.2,0.83),stone)
        if !low {
          ring(V(x,1.6,z+0.54),east,zenith,2.14,0.27,stone,.pi,12)
          ring(V(x,1.6,z+0.73),east,zenith,1.94,0.063,c,.pi,12)
          for k in -2...2 { box(V(x+Float(k)*0.77,-1.55,z+0.52),V(0.05,6.2,0.08),bronze) }
        }
      }
      for y:Float in [-4,4.4] {
        box(V(0,y,-span+1.75),V(span*2,0.58,3.5),stone)
        box(V(0,y,-span+3.55),V(span*2,0.11,0.1),c)
      }
    }
    frame=base
    // Cantilevered canopy and chandelier over the left-hand rotunda.
    let o=V(-7,6.1,6.7)
    box(o,V(8,0.4,8),teal)
    ring(o-zenith*0.25,east,south,2.3,0.13,c)
    for i in 0..<12 {
      let a=Float(i)*Float.pi/6
      let p=o+V(cos(a),0,sin(a))*1.3
      let q=p-zenith*(1.33+Float(i%3)*0.36)
      beam(p,q,0.045,bronze);sphere(q,0.14,lamp,3)
    }
    if id==3 {
      for k in 0..<3 {
        let p=V(8,1.2,Float(k)*1.4-4)
        box(p,V(1.3,2.4,1.2),ink)
        box(p-east*0.66,V(0.04,1.75,0.95),k==1 ? c:lamp)
      }
      sphere(V(6,1.6,0),0.68,0x6ffaa55)
    }
    if id==2 {
      for i in 0..<5 {
        let p=V(8,0,Float(i)*1.6-5)
        beam(p,p+zenith,0.11,bronze)
        box(p+zenith,V(1.38,0.12,1.38),marble)
      }
    }
    frame=Rigid()
    for e in atlas.graph.portals where e.source==id {doorway(e,c)}
  }
  func store() {
    box(V(0,-0.31,0),V(36,0.62,36),marble)
    box(V(0,7,0),V(36,0.45,36),ink)
    for s:Float in [-1,1] {
      box(V(18.2*s,3,0),V(0.4,8,36),teal)
      for x:Float in [-10,10] {box(V(x,3.5,18.2*s),V(16,7,0.4),0x593446)}
      for j in -2...2 {
        let z=Float(j)*6
        box(V(s*6,3.4,z),V(1,6.8,1),marble)
        box(V(s*12,1,z),V(8,2,2),teal)
        box(V(s*12,2,z),V(8.2,0.1,2.2),bronze)
        box(V(s*4,6.7,z),V(0.18,0.1,5.6),lamp)
      }
    }
  }
  func ribbon() {
    var a=Ribbon.frame(0)
    for i in 1...160 {
      let b=Ribbon.frame(Float(i)*Ribbon.lap/160)
      let x=a.x*2.7, y=b.x*2.7
      quad(a.offset-x,a.offset+x,b.offset+y,b.offset-y,marble)
      for sign:Float in [-1,1] {
        beam(a.offset+x*sign,b.offset+y*sign,0.15,accents[4])
        if i%5==0 {beam(a.offset-x,a.offset+x,0.06,bronze)}
      }
      a=b
    }
    sphere(V(-13,0,0),1.8,lamp,10)
    ring(V(-13,0,0),east,south,3.8,0.09,bronze)
  }
}
