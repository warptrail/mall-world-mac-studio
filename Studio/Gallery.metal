#include <metal_stdlib>
using namespace metal;

struct GalleryVertex { float3 p,n; float4 material; };
struct Observer { float4 eye,right,up,forward,light,motion; };
struct Projection {
  float4 clip [[position]];
  float3 p,n;
  float4 material;
};
vertex Projection galleryVertex(uint id [[vertex_id]],device const GalleryVertex *v [[buffer(0)]],
                                constant Observer &c [[buffer(1)]]) {
  GalleryVertex a=v[id];
  float3 d=a.p-c.eye.xyz;
  float z=dot(d,c.forward.xyz);
  return {float4(dot(d,c.right.xyz)*c.right.w,dot(d,c.up.xyz)*c.up.w,(z-.025)*1.00025,z),a.p,a.n,a.material};
}
struct Gate {
  float4 origin, normal, side, up;
};
// Gates are already transformed into the final local camera's coordinates.
// For open galleries, rays outside the framed wall can also arrive via
// the central void. The jambs and lintel still mask the door.
fragment float4 gallerySurface(Projection a [[stage_in]],constant Observer &c [[buffer(1)]],
                               constant Gate *gates [[buffer(2)]]) {
  float3 p=a.p, v=p-c.eye.xyz;
  float previous=0;
  for(int i=0;i<int(c.motion.w);i++) {
    Gate g=gates[i];
    float near=dot(g.origin.xyz-c.eye.xyz,g.normal.xyz);
    float denom=dot(v,g.normal.xyz);
    bool open=g.origin.w>0;
    if(near<-.0001 || denom<=0) {
      if(!open) discard_fragment();
      continue;
    }
    float t=near/denom;
    float3 hit=c.eye.xyz+t*v-g.origin.xyz;
    float x=dot(hit,g.side.xyz), y=dot(hit,g.up.xyz);
    if(open && (t>1.0001 || abs(x)>g.side.w+.18 || y<-.5 || y>g.up.w+.45)) continue;
    if(t<previous-.0001 || t>1.0001 || abs(x)>g.side.w+.001 || y<-.001 || y>g.up.w)
      discard_fragment();
    previous=t;
  }
  float3 n=normalize(a.n),d=normalize(v);
  if(dot(n,d)>0)n=-n;
  float3 base=a.material.rgb;
  int tag=int(a.material.a);
  float3 ray=reflect(d,n);
  float3 dusk=mix(float3(.94,.48,.55),float3(.14,.12,.36),smoothstep(-.15,.72,ray.y));
  float fres=pow(1.-abs(dot(n,d)),3.);
  float3 sun=normalize(float3(3,5,-2));
  float3 color=base*(float3(.43,.39,.54)+saturate(dot(sun,n))*float3(.52,.49,.45));
  float h=clamp((-p.z-3)*.375,0.,3.);
  float3 lamp=p-float3(-2,h+3.9,0);
  lamp.z=fract((p.z+1)/2.)*2.-1.;
  color+=base*float3(1,.59,.26)*1.65/(1.+dot(lamp,lamp));
  color+=float3(.24,.075,.10)*exp(-abs(p.x+2.8))*c.light.y;
  if(tag==-1) {
    float vein=sin(p.x*5.+3.*sin(2.*p.z+sin(p.x*4.))+p.z*6.);
    float3 grid=abs(fract(p+.5)-.5)+abs(n);
    color*=.96+.04*vein-.18*(1.-smoothstep(.002,.012,min(grid.x,min(grid.y,grid.z))));
    color=mix(color,dusk,.08+.29*fres);
    // Analytic ceiling reflection, no secondary camera or sampling history.
    float3 ceiling=p+ray*(8.-p.y)/max(.05,ray.y);
    float rib=abs(fract(ceiling.z/3.4)-.5);
    color+=float3(.18,.12,.13)*smoothstep(.03,.13,rib)*smoothstep(.15,.45,ray.y);
  }
  // Contact shade at the skirting, plinth, planters and stair nosings.
  if(n.y>.8 && p.y<3.1) {
    float shade=1.-.37*exp(-4.*abs(p.x+2.83))-.25*exp(-6.*abs(p.z-3.));
    if(p.z< -3. && p.z> -11.) shade*=1.-.23*exp(-8.*fract((p.z+11.)*2.5));
    if(tag==-1) {
      float2 pot=p.xz-float2(-2.42,2.34);
      float2 fox=p.xz-float2(-1.95,-1.6);
      shade*=1.-.69*exp(-2.8*dot(pot,pot))-.76*c.motion.z*exp(-3.*dot(fox,fox));
    }
    color*=shade;
  }
  if(tag==5 || tag==7) {
    color=base*(.48+1.05*saturate(ray.y)+.65*pow(abs(ray.z),12.));
    color+=float3(.84,.58,.31)*pow(saturate(dot(ray,sun)),24.);
    if(tag==7 && c.motion.x>0) color+=float3(.6,.34,.08);
  }
  if(tag==6) color=mix(base*.67,dusk,.28+.32*fres)+.1*sin(p.y*3.);
  if(tag==1) color=base*1.35*c.light.y;
  if(c.motion.x>0) {
    float3 r=p-float3(-1.95,1.48,-1.6);
    color+=float3(.95,.42,.05)*.75/(.45+dot(r,r));
  }
  if(c.motion.y>0) color=mix(color,float3(.12,.85,.73),.23);
  float dist=length(v);
  color=mix(color,float3(.59,.44,.63),1.-exp(-.00075*dist*dist));
  if(tag==8) color=base;
  return float4(color*c.light.x,1);
}
vertex float4 skyVertex(uint i [[vertex_id]]) {
  return float4(float2(i==1?3:-1,i==2?3:-1),.999999,1);
}
fragment float4 skyColor(float4 pos [[position]],constant Observer &c [[buffer(1)]]) {
  float2 s=pos.xy/c.motion.xy*2.-1.;
  float3 d=normalize(c.forward.xyz+s.x*c.right.xyz/c.right.w-s.y*c.up.xyz/c.up.w);
  float3 sky=mix(float3(.97,.58,.56),float3(.15,.11,.36),smoothstep(-.1,.85,d.y));
  sky=mix(sky,float3(.21,.12,.32),smoothstep(.02,.75,-d.y));
  sky+=float3(.13,.09,.095)*exp(-abs(d.y*12.));
  return float4(sky,1);
}
