import moderngl as gl
from mesh import *
import cv2
def view(eye,center):
 z=unit(np.array(eye)-center);x=unit(np.cross((0,1,0),z));y=np.cross(z,x)
 m=trans();m[:3,:3]=np.stack([x,y,z])
 return m@trans(*-np.array(eye))
def ortho(w,h,n,f):
 m=sc(1/w,1/h,-2/(f-n));m[2,3]=-(f+n)/(f-n);return m
def perspective(deg,aspect,n=.038,f=70):
 a=1/np.tan(radians(deg*.5))
 return np.array([[a/aspect,0,0,0],[0,a,0,0],[0,0,-(f+n)/(f-n),-2*f*n/(f-n)],[0,0,-1,0]],F)
vert="""#version 430
layout (std430,binding=0) readonly buffer Poses {mat4 poses[];};
in vec3 pos;in vec3 norm; in vec3 color;in float kind; in float id;
uniform mat4 vp;
out vec3 p,N,C,L;flat out int K;
void main(){
 mat4 M=poses[int(id)];
 vec4 w=M*vec4(pos,1);
 p=w.xyz; N=transpose(inverse(mat3(M)))*norm;C=color;L=pos;K=int(kind);
 gl_Position=vp*w;
}"""
fs="""#version 430
in vec3 p,N,C,L;flat in int K;
uniform vec3 eye,sun;
uniform mat4 light;
uniform sampler2DShadow shadow;
uniform float clock;
out vec4 outc;
float hash(vec2 x){vec3 a=fract(vec3(x.xyx)*.1031);a+=dot(a,a.yzx+33.33);return fract((a.x+a.y)*a.z);}
float noise(vec2 x){vec2 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);}
float shadowing(vec3 n){
 vec3 q=(light*vec4(p+n*0.004,1.)).xyz*.5+.5;
 if(any(greaterThan(abs(q.xy-.5),vec2(.494))))return 1.;
 q.z-=.00011;
 float sum=0.;
 for(int i=0;i<12;i++){
  float a=float(i)*2.4;
  sum+=texture(shadow,q+vec3(vec2(cos(a),sin(a))*sqrt(float(i))*.00029,0));
 }
 return sum/12.;
}
void main(){
 vec3 n=normalize(N),v=normalize(eye-p),c=C;
 float ndl=dot(n,sun);
 float vis=shadowing(n);
 float rim=pow(1.-clamp(dot(n,v),0.,1.),3.);
 float grain=hash(floor(gl_FragCoord.xy))-.5;
 float spec=.026,shin=23.;
 if(K==1){spec=.54;shin=46.;}
 if(K==2){ // wood
  vec2 st=L.xy+L.z*vec2(.54,.28);
  float g=noise(st*vec2(51,3)+1.6*noise(st*4.));
  c*=.8+.19*g+.19*noise(st*vec2(193,11)+4.*g)+.04*grain;
 }
 if(K==3){
  vec2 st=L.xz+L.y*.6;
  float g=noise(st*5.)*.42+noise(st*28.)*.24+noise(st*103.)*.16+noise(st*320.)*.18;
  c*=.66+.62*g+.055*grain;
 }
 if(K==4){spec=.12;shin=27.;c+=vec3(.035,.027,.032)*smoothstep(.25,.69,n.y);}
 if(K==5){ // warm light through ears and cheeks
  spec=.043;shin=36.;
  float blush=exp(-pow((abs(L.x)-.123)*17.,2.)-pow((L.y+.038)*31.,2.))*smoothstep(.09,.16,L.z);
  c=mix(c,vec3(1.,.39,.27),blush*.42);
 }
 if(K==6){spec=.23;shin=64.;}
 if(K==8){spec=.043;c*=.99+.024*grain;}
 if(K==9){spec=.08;c*=.83+.24*noise(L.xz*6.+L.y);}
 float d=distance(p,eye);
 vec3 bounce=vec3(.09,.045,.021)*max(0.,-n.y);
 float direct=smoothstep(-.34,.54,ndl)*(.5+.50*max(0.,ndl));
 float dap=noise(p.xz*2.7+p.y*vec2(1.7,-1.9)+clock*.081);
 float l=vis*(.77+.23*smoothstep(.32,.62,dap));
 vec3 illum=vec3(.46,.46,.53)+vec3(.19,.22,.27)*(.6*n.y+.42)+bounce;
 illum+=vec3(.68,.55,.37)*direct*l;
 illum+=vec3(.19,.152,.126)*max(0.,dot(v,n));
 if(K==5) illum+=vec3(.135,.115,.096);
 vec3 final=c*illum;
 vec3 h=normalize(sun+v);
 final+=spec*pow(max(0.,dot(n,h)),shin)*l*vec3(1.,.88,.6);
 final+=vec3(1.,.70,.34)*rim*(.058+.29*l*max(0.,ndl)+.23*max(n.y,0.));
 for(int i=0;i<2;i++){
  vec3 r=vec3(i==0?-1.41:1.41,2.13,.74)-p;
  final+=vec3(.98,.42,.09)*(.18+max(0.,dot(n,normalize(r))))*.28/(.32+dot(r,r))*(1.+.055*sin(clock*6.+i));
 }
 if(K==7) final=c*(1.05+.22*max(0.,n.y)+.105*sin(clock*4.));
 if(K==10) final=c;
 float fog=1.-exp(-pow(d*.043,1.82));
 final=mix(final,vec3(.94,.81,.661),fog*.87);
 outc=vec4(final,1.);
}"""
post="""#version 430
uniform sampler2D im,dep;
uniform vec2 res;
uniform float focus,aperture,time,zoom;
in vec2 uv;
out vec4 frag;
float z(vec2 c){return .038*70./(70.-texture(dep,c).x*(70.-.038));}
float hash(vec2 a){return fract(52.982*fract(dot(a,vec2(.06711056,.00583715))));}
void main(){
 vec2 pix=1./res;
 float d=z(uv);
 vec3 c=texture(im,uv).rgb;
 if(d>67.)c=mix(vec3(1.,.906,.716),vec3(.53,.741,.81),uv.y);
 float ao=0.;
 float seed=hash(gl_FragCoord.xy);
 float coc=clamp(abs(1.-focus/d)*aperture,0.,1.)*res.y*.009;
 float w=1.;
 vec3 b=c;
 float r=clamp(.048*zoom/d,.002,.045);
 for(int i=0;i<18;i++){
  float f=float(i)+seed;
  float a=f*2.39996;
  vec2 dir=vec2(cos(a),sin(a))*pix;
  float h=sqrt(f/18.);
  float zd=d-z(uv+dir*(h*h*.92+.08)*r*res.y);
  ao+=smoothstep(.002,.047,zd)*(1.-smoothstep(.07,.33,zd));
  if(coc>.8){
    vec2 u=uv+dir*(coc*h);
    vec3 s=texture(im,u).rgb;
    float k=1.-smoothstep(.06,.6,d-z(u))*.91;
    b+=s*k;w+=k;
  }
 }
 c=mix(c*(1.-.52*ao/18.),b/w,smoothstep(.75,3.1,coc));
 c=clamp((c-.35)*1.045+.35,0.,1.);
 c*=1.-.36*dot(uv-.5,uv-.5);
 c*=1.-.26*(1.-smoothstep(.025,.267,uv.y));
 c+=vec3(.06,.033,.012)*exp(-distance(uv,vec2(.05,.9))*4.);
 frag=vec4(c+(seed-.5)*.006,1.);
}"""
class Render:
 def __init__(self,width=1080,height=1920):
  self.size=(width,height);self.aspect=width/height
  g=self.g=gl.create_standalone_context(require=430)
  data,faces=geometry()
  print('vertices',len(data),'triangles',len(faces)//3,'parts',len(matrices),flush=True)
  self.transforms=g.buffer(reserve=64*len(matrices));self.transforms.bind_to_storage_buffer(0)
  vb=g.buffer(data);ib=g.buffer(faces)
  self.world=g.program(vertex_shader=vert,fragment_shader=fs)
  self.light=g.program(vertex_shader=vert,fragment_shader='#version 430\nvoid main(){}')
  self.vao=g.vertex_array(self.world,[(vb,'3f 3f 3f f f','pos','norm','color','kind','id')],ib)
  self.sh=g.vertex_array(self.light,[(vb,'3f 28x f','pos','id')],ib)
  self.effect=g.program(vertex_shader="""#version 430
out vec2 uv;void main(){uv=vec2((gl_VertexID<<1)&2,gl_VertexID&2);gl_Position=vec4(uv*2.-1.,0,1);}""",fragment_shader=post)
  self.quad=g.vertex_array(self.effect,[])
  self.shadow=g.depth_texture((3072,3072));self.shadow.repeat_x=self.shadow.repeat_y=False
  self.depth=g.depth_texture(self.size);self.depth.compare_func='';self.depth.filter=(gl.NEAREST,gl.NEAREST)
  self.rgb=g.texture(self.size,4,dtype='f2')
  for tx in (self.depth,self.rgb):tx.repeat_x=tx.repeat_y=False
  self.sunbuf=g.framebuffer([],self.shadow)
  self.buf=g.framebuffer([self.rgb],self.depth)
  self.final=g.simple_framebuffer(self.size,components=4)
  sun=unit(v(-.76,1.,.56));o=v(0,1.,2.)
  self.proj=ortho(6,6,.1,34)@view(o+sun*14,o)
  self.world['sun'].value=tuple(sun)
  self.world['light'].write(self.proj.T.copy());self.world['shadow'].value=0
  self.light['vp'].write(self.proj.T.copy())
  self.effect['im'].value=1;self.effect['dep'].value=2
  self.effect['res'].value=self.size
 def draw(self,t,cam,readback=True):
  eye,aim,fov,ap=cam
  m=perspective(fov,self.aspect)
  g=self.g
  self.transforms.write(np.stack(matrices).transpose(0,2,1).astype(F).copy())
  self.sunbuf.use();self.sunbuf.clear(depth=1.);g.enable(gl.DEPTH_TEST)
  self.sh.render()
  self.buf.use();self.buf.clear(.96,.875,.725,1.,depth=1.)
  self.shadow.use(0)
  self.world['eye'].value=tuple(eye)
  self.world['clock'].value=t
  self.world['vp'].write((m@view(eye,aim)).T.copy())
  self.vao.render()
  self.final.use();g.disable(gl.DEPTH_TEST);self.rgb.use(1);self.depth.use(2)
  self.effect['focus'].value=float(np.linalg.norm(eye-aim))
  self.effect['aperture'].value=ap
  self.effect['zoom'].value=float(m[1,1])
  self.quad.render(vertices=3)
  if not readback:return
  return np.frombuffer(self.final.read(components=3,alignment=1),np.uint8).reshape(self.size[1],self.size[0],3)[::-1].copy()
