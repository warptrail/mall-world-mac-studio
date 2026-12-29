#include <metal_stdlib>
using namespace metal;
struct AtlasVertex {float3 point, normal; float4 color;};
struct Lens {float4 eye,right,up,forward,light,motion;};
struct Cut {float4 origin,normal,side,up;};
struct Surface {
 float4 clip [[position]];
 float3 point,normal;
 float4 material;
};
vertex Surface atlasVertex(uint i [[vertex_id]],device const AtlasVertex *mesh [[buffer(0)]],constant Lens &c [[buffer(1)]]) {
 AtlasVertex v=mesh[i];
 if (v.color.a==5) {
   v.point += v.normal*fract(c.light.x*1.8/max(.01,length(v.normal)));
   v.color.a=1;
 }
 if(c.motion.w==25) {
   // Lorentz boost by the negative observer position in Klein coordinates.
   float2 k=c.eye.xz/18., p=v.point.xz/18.;
   float gamma=rsqrt(max(.001,1.-dot(k,k)));
   float2 u=gamma*k;
   float2 q=p+u*(dot(u,p)/(1.+gamma)-1.);
   v.point.xz=c.eye.xz+18.*q/max(.001,gamma-dot(u,p));
 }
 float3 d=v.point-c.eye.xyz;
 float z=dot(d,c.forward.xyz);
 return {float4(dot(d,c.right.xyz)*c.right.w,dot(d,c.up.xyz)*c.up.w,(z-.035)*1.0001591,z),v.point,v.normal,v.color};
}
fragment float4 atlasSurface(Surface in [[stage_in]],constant Lens &c [[buffer(1)]],constant Cut *portals [[buffer(2)]],constant float4x4 &local [[buffer(3)]]) {
 float3 v=in.point-c.eye.xyz;
 float prev=0;
 for(int i=0;i<int(c.motion.y);i++){
   Cut g=portals[i];
   float d=dot(g.origin.xyz-c.eye.xyz,g.normal.xyz), denom=dot(v,g.normal.xyz);
   bool parent=i>=int(c.motion.x);
   if(denom<=0 || d<-.0001 || denom<d-.0001){
     if(!parent) discard_fragment();
     continue;
   }
   float t=d/denom;
   float3 hit=c.eye.xyz+v*t-g.origin.xyz;
   float x=dot(hit,g.side.xyz),y=dot(hit,g.up.xyz);
   bool inside=abs(x)<g.side.w && y>=-.001 && y<g.up.w;
   if(parent ? (inside && t>prev) : (!inside || t<prev-.0001)) discard_fragment();
   if(!parent) prev=t;
 }
 float3 p=(local*float4(in.point,1)).xyz;
 float3 n=normalize((local*float4(in.normal,0)).xyz);
 float3 dir=normalize((local*float4(v,0)).xyz);
 if(dot(n,dir)>0) n=-n;
 float3 ray=reflect(dir,n);
 float3 col=in.material.rgb;
 int tag=int(in.material.a);
 float f=pow(1.-abs(dot(n,dir)),4.);
 float dist=length(v);
 float3 sky=mix(float3(.82,.44,.58),float3(.25,.25,.57),smoothstep(-.2,.8,ray.y));
 float sun=saturate(dot(n,normalize(float3(-.6,.85,.2))));
 float3 rgb=col*(float3(.43,.39,.56)+sun*float3(.59,.53,.43));
 float3 q=p-float3(-5,2.,1);
 rgb+=float3(.12,.62,.73)*2./(1.+dot(q,q));
 float3 spot=p-float3(-7,4.5,6.7);
 rgb+=float3(1.,.55,.18)*6./(1.+dot(spot,spot));
 if(tag==2 || tag==-1) {
   float3 grid=abs(fract(p*.68+.5)-.5)+abs(n);
   float edge=min(grid.x,min(grid.y,grid.z));
   float pattern=sin(6.*p.z+3.*sin(p.x*3.+sin(p.z*5.)));
   rgb*=.95+.036*pattern-.19*(1.-smoothstep(.001,.012,edge))*(1.-smoothstep(7.,22.,dist));
   float3 probe=sky;
   if(c.light.w>0 && ray.y>.01){
     float3 sample=p+ray*(6.-p.y)/ray.y;
     float w=length(sample.xz-float2(-7,6.7));
     probe+=float3(.95,.53,.2)*exp(-.8*abs(w-2.3));
     probe+=float3(.2,.11,.17)*smoothstep(.25,.49,abs(fract(sample.x/4.)-.5));
   }
   rgb=mix(rgb,probe,.11+.39*f);
   if(abs(p.y)<.08 && c.motion.z<6) {
     float2 plan=p.xz;
     float2 a1=plan-float2(5.,-5.),a2=plan-float2(5.,6.),a3=plan-float2(-6.,6.);
     float nearest=min(dot(a1,a1),min(dot(a2,a2),dot(a3,a3)));
     rgb*=1.-.4*exp(-.54*nearest);
     float2 bench=abs(float2(abs(p.x)-8.,p.z-3.7));
     rgb*=1.-.38*exp(-dot(bench*float2(.6,1.6),bench*float2(.6,1.6)));
     float2 trace=abs(fract(p.xz*5.)-.5);
     rgb+=.017*float3(sin(88.*trace.x+20.*trace.y))*saturate(1.-dist/8.);
     rgb+=.08*float3(.2,1.,.8)*exp(-abs(length(plan)-3.7)*6.);
     rgb*=1.-.55*exp(-.24*dot(q.xz,q.xz));
   }
 }
 if(tag==3) rgb=col*(.44+.76*saturate(ray.y)+.8*pow(abs(ray.z),14.))+.14*sky;
 if(tag==4) rgb=mix(col,sky,.34)+.21*sin(p.y*19.+c.light.y*14.)+.17;
 if(tag==7) rgb=mix(col*.68,sky,.23+f*.47)+.12*pow(abs(ray.x),10.);
 if(tag==6) rgb=col*(c.light.z>0 ? 1.75:.7+.38*ray.y);
 if(tag==1) rgb=col*1.38;
 if(c.light.z>0) {
   float3 r=p-(c.motion.z==8 ? float3(-1.95,1.6,-1.6):float3(6,1.6,0));
   rgb+=float3(.96,.43,.13)*2.4/(1.+dot(r,r));
 }
 if(tag==0 && c.motion.z==16) {
    float3 modulated=abs(sin(in.point*3.14159*5.));
    rgb+=0.034*(modulated.x+modulated.y+modulated.z);
 }
 if(c.motion.w==24 && c.motion.z>=32) {
   float r=length(p.xz);
   float wall=abs(r-15.);
   if(p.y<.08 && tag==2) {
     rgb*=1.-.54*exp(-.89*wall);
     rgb+=float3(.5,.28,.09)*exp(-.5*abs(r-12.5));
   }
   if(tag==7) rgb+=float3(.23,.13,.03)*pow(saturate(sin(p.y*4.+.5)),8.);
   if(tag==0 || tag==7) {
     rgb*=.68+.33*smoothstep(0.,1.8,p.y);
     rgb+=float3(.29,.16,.06)*exp(-1.46*abs(p.y-4.23));
   }
 }
 float fog=1.-exp(-(c.motion.w==24 ? .000071:.000112)*dist*dist);
 rgb=mix(rgb,float3(.51,.38,.58),fog);
 if(c.motion.w>=24) {
   float3 gold=float3(1.,.72,.4);
   float halo=exp(-.011*dot(in.point,in.point));
   rgb+=gold*(.26*halo+.065*max(0.,n.y));
   if(tag==1) rgb=mix(col*1.45,rgb,.44);
   if(tag==2 && abs(p.y)<.06) {
     float edge=length(p.xz);
     rgb*=.83+.17*smoothstep(0.,6.,abs(edge-14.));
     rgb+=gold*.18*exp(-abs(edge-3.75)*1.4);
   }
 }
 if(tag==9) return float4(mix(col,sky,.36)+.22*f,.29+.51*f);
 if(tag==8) rgb=col;
 return float4(rgb,1);
}
