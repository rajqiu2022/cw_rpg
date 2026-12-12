"""The Knock | Rigged 2D cels in the inn's 3D set."""
from film import *
from render import view,perspective,gl
from story_scenes import C

# UVs are in design pixels. The full body rigs move through world coordinates.
# A stance foot remains fixed through the support half-cycle. During the
# swing half-cycle the ankle advances on a cubic curve with a lifted toe.
FULL="""#version 430
in vec2 grid;
out vec2 texel;
uniform mat4 vp;
uniform vec3 root, stride, rightward;
uniform vec4 cell;
uniform vec4 physique; // centre, height, split between heels, direction
uniform vec4 gait; // step, weight, clock, breath
uniform float skirt;
void main(){
 texel=cell.xy+grid*cell.zw;
 float h=physique.y, q=grid.y;
 float dx=(texel.x-physique.x)/cell.w;
 float side=2.*smoothstep(-.018,.018,(texel.x-physique.z)/cell.w)-1.;
 float beat=gait.x, strength=gait.y;
 float b=mod(beat+step(0.,side),2.);
 float swing=sin(3.14159*max(0.,b-1.));
 float reach=(.5-b+2.*smoothstep(1.,2.,b))*strength;
 float lift=swing*swing*strength;
 float legs=smoothstep(mix(.54,.86,skirt),mix(.922,.993,skirt),q);
 float arms=smoothstep(.15,.44,q)*(1.-smoothstep(.5,.65,q))*smoothstep(.068,.135,abs(dx));
 float drape=sin(3.14*beat+2.*q)*strength*smoothstep(.46,.89,q)*(1.-legs);
 float sway=.018*strength*sin(beat*3.14159)+.004*sin(gait.z*2.);
 float breath=gait.w*(1.-smoothstep(.21,.58,q));
 float rising=.015*strength*(1.-cos(beat*6.28318));
 float y=(1.-q)*h+(breath+rising)*(1.-legs)+lift*.073*legs;
 float lean=.045*arms*strength*side*cos(beat*3.14159);
 float x=dx*h+sway*(1.-legs)+.025*drape+.018*arms*side*strength*sin(beat*3.14159);
 vec3 p=root+rightward*x+vec3(0.,y,0.)+stride*(reach*legs-.04*strength*(1.-legs));
 p.z+=lean;
 gl_Position=vp*vec4(p,1.);
}"""
INK="""#version 430
in vec2 texel;
uniform sampler2D art,dep;
uniform float light;
out vec4 frag;
void main(){
 vec2 d=gl_FragCoord.xy/vec2(textureSize(dep,0));
 float z=.038*70./(70.-texture(dep,d).r*(70.-.038));
 if(z+.044<1./gl_FragCoord.w)discard;
 vec4 a=texture(art,texel/vec2(textureSize(art,0)));
 frag=vec4(a.rgb*vec3(1.02,.977,.952)*light+vec3(.028,.019,.019),smoothstep(.085,.88,a.a));
}"""
FLOOR="""#version 430
out vec2 uv;
void main(){uv=vec2((gl_VertexID<<1)&2,gl_VertexID&2);gl_Position=vec4(uv*2.-1.,0,1);}"""
SHADE="""#version 430
in vec2 uv;
out vec4 frag;
uniform mat4 inv;
uniform sampler2D dep;
uniform vec3 root;
uniform vec3 leftFoot,rightFoot;
float contact(vec3 p,vec3 foot){
 vec2 d=(p.xz-foot.xz)/vec2(.104,.127);
 return .56*exp(-dot(d,d)-foot.y*20.);
}
void main(){
 vec4 p=inv*vec4(2.*uv-1.,2.*texture(dep,uv).r-1.,1.);
 vec3 delta=p.xyz/p.w-root;
 if(abs(delta.y)>.085)discard;
 vec2 x=delta.xz;
 float r=dot(x/vec2(.37,.172),x/vec2(.37,.172));
 float a=exp(-r*1.29)*.25+contact(delta,leftFoot)+contact(delta,rightFoot);
 vec2 d=vec2(.76,-.56);
 float l=clamp(dot(x,d)/dot(d,d),0.,1.6);
 vec2 k=x-l*d;
 a+=.206*exp(-dot(k,k)/(.032+l*.036));
 frag=vec4(.075,.035,.037,min(.68,a));
}"""

# Neck, forearm and wrist weights are painted analytically in source coordinates.
CLOSE="""#version 430
in vec2 grid;
out vec2 texel;
uniform vec4 cell,screen,head,hand,gesture;
uniform vec2 neck;
uniform float clock;
mat2 turn(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}
void main(){
 texel=cell.xy+grid*cell.zw;
 vec2 p=texel;
 float shoulder=smoothstep(.04,.68,grid.y);
 float h=1.-smoothstep(neck.y-.15*cell.w,neck.y+.076*cell.w,p.y);
 float wrist=1.-smoothstep(hand.z,hand.w,length((p-hand.xy)*vec2(.94,1.06)));
 vec2 elbow=hand.xy+vec2(-124.,.131*cell.w);
 p+=wrist*((turn(gesture.z)-mat2(1.))*(p-elbow)+gesture.xy);
 p+=h*((turn(head.x)-mat2(1.))*(p-neck)+head.yz);
 p.y-=gesture.w*(1.-shoulder);
 p.x+=head.w*(1.-smoothstep(.19,1.,grid.y));
 vec2 xy=screen.xy+(p-cell.xy)/cell.zw*screen.zw;
 gl_Position=vec4(xy.x*2.-1.,1.-xy.y*2.,0,1);
}"""
FACE="""#version 430
in vec2 texel;
out vec4 frag;
uniform sampler2D art;
uniform vec4 lips,eye1,eye2,act;
uniform vec2 res;
uniform vec4 tint;
float sq(float x){return x*x;}
vec4 lookup(vec2 q){return texture(art,q/vec2(textureSize(art,0)));}
vec2 axes(vec2 p,vec4 band){
 vec2 u=normalize(band.zw-band.xy);
 vec2 r=p-band.xy;
 return vec2(dot(r,u)/length(band.xy-band.zw),dot(r,vec2(-u.y,u.x)));
}
void eye(inout vec4 c,vec2 p,vec4 line){
 vec2 d=axes(p,line);
 float m=length(line.zw-line.xy);
 float f=clamp(1.-sq((d.x-.5)*1.71),0.,1.);
 float rim=sqrt(f);
 float mask=smoothstep(.0,.26,f)*(1.-smoothstep(.15,.34,abs(d.y)/m));
 if(mask<=0.)return;
 float blink=act.y;
 c=lookup(p-vec2(act.z*mask,0.));
 // Sample cheek values beyond the lash line. Keep the brow fixed.
 float upper=m*rim*mix(-.19,.101*rim,blink);
 float lower=m*rim*mix(.174,.101*rim,blink);
 float toEdge=smoothstep(-.25*m,-.163*m,d.y)*smoothstep(-1.9,1.5,upper-d.y);
 float underEdge=(1.-smoothstep(.156*m,.274*m,d.y))*smoothstep(-1.5,2.,d.y-lower);
 vec3 skin=vec3(0.);
 for(int n=-3;n<=3;n++)skin+=lookup(p+vec2(.042*m*n,.321*m-.78*d.y)).rgb/7.;
 vec3 pigment=mix(skin*vec3(.873,.795,.762),skin*1.035,smoothstep(-.205,.04,d.y/m));
 float amount=smoothstep(.01,.55,blink)*min(1.,toEdge+underEdge)*smoothstep(0.,.29,f);
 c.rgb=mix(c.rgb,pigment,amount);
 float width=.16+1.11*f;
 float stroke=1.-smoothstep(width*.41,width+1.48,abs(d.y-upper));
 c.rgb=mix(c.rgb,vec3(.185,.079,.042),smoothstep(.0,.25,f)*stroke*smoothstep(.06,.57,blink)*.89);
}
void main(){
 vec2 p=texel;
 vec2 d=axes(p,lips);
 float w=length(lips.zw-lips.xy);
 float f=max(0.,1.-sq(2.*d.x-1.));
 float y=d.y-act.w*f;
 float jaw=act.x*w*.147;
 float opening=jaw*f;
 float lip=1.-smoothstep(0.,1.55,abs(y-opening*.21)-opening*.56);
 float jawRegion=(1.-smoothstep(0.,1.01,abs(d.x-.5)))*(1.-smoothstep(.38,1.21,abs(y)/w));
 p.y-=jaw*jawRegion*(smoothstep(-2.,max(3.,.68*opening),y)-.22);
 vec4 a=lookup(p);
 vec3 inside=mix(vec3(.161,.054,.046),vec3(.60,.21,.16),smoothstep(.16,.78,y/max(1.,opening)));
 float teeth=smoothstep(.69,.96,act.x)*smoothstep(.14,.24,f)*(1.-smoothstep(-.26,-.10,y/max(1.,opening)));
 inside=mix(inside,vec3(.938,.774,.627),teeth*.86);
 a.rgb=mix(a.rgb,inside,lip*smoothstep(.5,2.5,opening));
 eye(a,p,eye1);eye(a,p,eye2);
 vec2 q=gl_FragCoord.xy/res;
 float shade=1.-.48*(1.-smoothstep(.022,.3,q.y))-.16*dot(q-.5,q-.5);
 vec3 c=(a.rgb*tint.rgb+vec3(.017,.011,.015))*shade;
 c+=vec3(.069,.033,.009)*exp(-distance(q,vec2(.11,.93))*4.3);
 frag=vec4(c,smoothstep(.075,.94,a.a)*tint.a);
}"""


# Full-body cels: bounds of each figure, centre under pelvis, heel split.
BODY={
 'back':{'Q':(38,43,524,1011,303,305),'G':(545,8,962,1010,767,766),'T':(1053,27,1440,1008,1244,1248)},
 'front':{'Q':(40,15,458,881,260,262),'G':(496,3,860,883,674,673),'T':(916,18,1270,883,1084,1085),'I':(1340,41,1720,881,1525,1527)}
}
# Sheet, rectangle, neck, wrist, lip corners, eye corners, curvature, composition centre
FACE_RIG={
 'I':('keeper',(0,0,1024,1536),(477,588),(380,1134,150,388),(476,491,566,461),(373,362,445,339),(507,325,559,302),-3,482),
 'G':('hero',(0,0,1024,1536),(468,530),(332,1008,139,354),(485,419,576,389),(422,325,487,315),(535,304,580,282),7.85,459),
 'T':('tang',(0,0,1024,1536),(510,590),(392,901,162,401),(558,446,642,413),(492,366,555,350),(601,325,639,302),10,482),
 'D':('qing',(0,0,763,1024),(426,516),(607,579,99,210),(552,458,599,439),(510,385,557,374),(587,348,617,332),2,393),
 'Q':('qing',(774,0,762,1024),(1242,494),(1273,705,126,270),(1303,395,1351,376),(1234,310,1287,291),(1326,287,1356,259),1,1204),
}

def cue(t,beats):
 return sum(a*np.exp(-((t-w)/d)**2) for w,d,a in beats)

def details():
 # Raised midrib, short veins and dew on the single green leaf.
 node('dewdrop')
 def surface(u,l=0):
  return (trans(-2.272,.012,1.103)@ry(1.02)@v(.477*(l*sin(pi*u)**.83*.147+.12*sin(pi*u)),.477*(.121-.04*abs(l))*sin(pi*u)+.00105,.477*u,1))[:3]
 path([surface(i/20) for i in range(21)],[.0018-i*.000079 for i in range(21)],'cedc68')
 for i in range(1,8):
  for side in [-1,1]:
   path([surface(.094*i+k*.045,side*k*.206) for k in range(5)],[.00074]*5,'94b453')
 for u,l,r in [(.615,.33,.009),(.659,.255,.003),(.792,-.43,.004),(.437,-.265,.0055)]:
  p=surface(u,l)
  ball(p,(r,.82*r,r),'82aa35',0,16)
  ball(p+v(-.44,.66,.42)*r,.21*r,'fffcb6',7,8)

class Hybrid(Render):
 def __init__(self,w,h):
  super().__init__(w,h)
  g=self.g
  images={p.stem:p for p in (HERE/'cels').glob('*.png')}
  images['hero']=C/'hero_dialogue/easy_smile.png'
  self.art={}
  for key,f in images.items():
   img=Image.open(f).convert('RGBA')
   tx=g.texture(img.size,4,img.tobytes())
   tx.repeat_x=tx.repeat_y=False
   tx.build_mipmaps()
   self.art[key]=tx
  # Tessellated planes allow the shoulders, head, skirt and feet to move separately.
  nx,ny=100,152
  grid=np.mgrid[0:ny+1,0:nx+1].reshape(2,-1)[::-1].T/[nx,ny]
  vb=g.buffer(grid.astype(F).copy())
  n=np.arange((nx+1)*(ny+1)).reshape(ny+1,nx+1)[:-1,:-1].ravel()
  ib=g.buffer((n[:,None]+[0,1,nx+1,1,nx+2,nx+1]).astype('i').copy())
  self.layers={}
  for label,vs,fs in [('stage',FULL,INK),('shadow',FLOOR,SHADE),('face',CLOSE,FACE)]:
   shader=g.program(vertex_shader=vs,fragment_shader=fs)
   if 'art' in shader:shader['art'].value=4
   if 'dep' in shader:shader['dep'].value=2
   vao=g.vertex_array(shader,[]) if label=='shadow' else g.vertex_array(shader,[(vb,'2f','grid')],ib)
   self.layers[label]=shader,vao
  g.blend_func=gl.SRC_ALPHA,gl.ONE_MINUS_SRC_ALPHA
 def paint(self,label,**values):
  p,o=self.layers[label]
  for k,val in values.items():
   if isinstance(val,np.ndarray) and val.ndim==2:p[k].write(val.T.astype(F).copy())
   else:p[k].value=float(val) if np.isscalar(val) else tuple(val)
  if label=='shadow':o.render(vertices=3)
  else:o.render()
 def group(self,j,t,cam,roles):
  eye,aim,fov,_=cam
  vp=perspective(fov,self.aspect)@view(eye,aim)
  inv=np.linalg.inv(vp)
  ink=[]
  for k in roles:
   start,end,a,b,count,*_=walkcycle(k,t)
   u=sat((t-a)/(b-a))
   root=start+u*(end-start)
   if k=='I' and t<3.612:
    # Wait until the swinging door has cleared the jamb.
    u=ease(t,2.34,3.59)
    root=start+u*(end-start)
   sheet='front' if k=='I' or 351<=j<416 else 'back'
   x,y,r,bottom,c,m=BODY[sheet][k]
   height=dict(G=1.91,T=1.815,I=1.714,Q=1.732)[k]
   weight=bell(u,-.025,1.024,.132)
   phase=t*2.87+ord(k)
   breath=.006*sin(phase)+.004*sin(phase*.54)
   if 415<=j<486 and k=='I':breath-=.018*bell(t,17.48,19.57,.72)
   right=unit(np.cross((0,1,0),eye-aim))
   def foot(s):
    phase2=(u*count+(s>0))%2
    travel=(.5-phase2+2*sm(phase2-1))*weight
    lift=.073*sin(pi*max(0.,phase2-1))**2*weight
    span={'T':.172,'G':.145,'I':.129,'Q':.088}[k]
    return right*s*span+v(0,lift,0)+(end-start)*travel/count
   self.paint('shadow',inv=inv,root=root,leftFoot=foot(-1),rightFoot=foot(1))
   brightness=.7+.187*u if k=='I' else .976
   ink.append((np.linalg.norm(eye-root),sheet,dict(vp=vp,root=root,stride=(end-start)/count,rightward=right,cell=(x,y,r-x,bottom-y),
     physique=(c,height,m,1),gait=(u*count,weight,phase,breath),skirt=float(k=='Q'),light=brightness)))
  for _,sheet,params in sorted(ink,reverse=True):
   self.art[sheet].use(4)
   self.paint('stage',**params)
 def close(self,k,j,t):
  img,cell,neck,hand,mouth,left,right,curve,focus=FACE_RIG[k]
  self.art[img].use(4)
  line='Q' if k=='D' else k
  amplitude=levels[line][j]
  rhythm=sin(t*2.74+ord(k))
  impulse=cue(t,[(4.15,.16,1),(4.99,.164,.85),(6.38,.173,.68),(7.98,.21,.86),(9.27,.185,.98),(10.57,.206,.76),
    (12.41,.233,.86),(13.97,.22,-1),(20.91,.235,.71),(22.96,.24,-.94),(23.93,.145,.56),
    (25.08,.21,1.22),(26.84,.175,.83),(28.35,.18,1),(31.6,.26,.5),(33.44,.185,.56),(35.45,.205,.73),(36.78,.24,-.72)])
  blink=cue(t,[(x,.059,1.03) for x in [4.48,6.82,8.35,10.95,12.94,21.78,24.92,27.08,35.03,36.95]])
  glance=1.3*rhythm
  scale=1.085;top=.04;cx=.5;angle=0;dx=0;dy=0
  lift=0;sweep=0;turn=0
  if k=='I':
   if j<183:
    u=ease(j,81,188)
    scale=1.079+.122*u;top=.059-.024*u;cx=.485-.047*u
    lift=bell(t,3.65,7.68,.53)*.86
    glance-=6*bell(t,5,6.15,.185)
    angle=-.063*bell(t,4.77,6.68,.58)
   elif j<351:
    u=ease(j,269,360)
    scale=1.334+.205*u;top=.024-.085*u;cx=.404+.076*u
    lift=.17+.4*ease(t,13.41,13.96)
    angle=.095*bell(t,11.83,13.54,.51)-.032
    glance-=7*bell(t,11.84,13.43,.263)
   else:
    u=ease(j,577,701)
    scale=1.265-.187*u;top=.026+.039*u;cx=.464-.024*u
    lift=.27+.64*bell(t,24.57,28.83,.32)
    angle=.061*sin((t-24.41)*8)*bell(t,24.41,25.94,.29)
    sweep=-53*bell(t,25.89,28.94,.41)*(.67+.34*cos(t*7.46))
    glance-=6.7*bell(t,26.12,28.98,.32)
   turn=-.092*lift+sweep*.0011
   dx=angle*92;dy=6*sin(t*4.)
  if k=='G':
   u=ease(j,178,273)
   scale=1.13+.158*u;top=.068-.036*u;cx=.578-.039*u
   lift=.35+.41*bell(t,8.19,10.44,.48)
   angle=.071*bell(t,8.97,11.39,.58)-.031
   glance-=4.6*bell(t,8.56,9.56,.24)
   turn=.072*rhythm
  if k=='T':
   u=ease(j,485,591)
   scale=1.08+.158*u;top=.043-.008*u;cx=.565-.034*u
   lift=.31+.64*bell(t,21.91,24.26,.42)
   angle=.077*bell(t,21.96,24.4,.44)-.035
   sweep=43*lift;turn=-.089*lift
   glance-=5.6*bell(t,20.79,21.97,.26)
  if k=='D':
   u=ease(j,741,831)
   scale=1.013+.052*u;top=.065;cx=.319-.044*u
   lift=.16*rhythm;angle=.015*rhythm-.026*ease(j,797,830)
   blink=0;glance=0
  if k=='Q':
   u=ease(j,821,904)
   scale=1.071+.167*u;top=.06-.066*u;cx=.449+.013*u
   lift=.22+.56*bell(t,34.53,37.21,.54)
   angle=.047-.082*ease(t,34.57,35.41)
   sweep=-13*ease(t,35.47,36.77);turn=-.09*lift
   glance-=3.6*bell(t,34.53,35.5,.24)
  width=scale*cell[2]/cell[3]/self.aspect*(-1 if k in 'GT' else 1)
  sx=cx-(focus-cell[0])/cell[2]*width
  screen=(sx,top,width,scale)
  size=cell[3]/1536
  head=(angle+.012*rhythm+.031*impulse,(dx+4*rhythm)*size,(dy+14*impulse+3*amplitude)*size,8*size*rhythm)
  gesture=(sweep,-size*(96*lift+6.3*rhythm+15*impulse),turn,9*rhythm*size)
  self.paint('face',cell=cell,screen=screen,neck=neck,hand=hand,head=head,gesture=gesture,
    lips=mouth,eye1=left,eye2=right,act=(amplitude,min(1.,blink),glance,curve),res=self.size,tint=(.981,.943,.925,1.) if k=='I' else (1.,.989,.994,1.))

def setup(w=432,h=768):
 town();details()
 return Hybrid(w,h)

def frame(r,j):
 t=j/24
 breeze(t)
 clue=697<=j<748
 idx=752+(j-697)*1.46 if clue else (697+(j-748)*.68 if 748<=j<828 else j)
 cam=camera(idx,t,None)
 if clue:
  u=ease(j,689,752)
  cam=v(-2.277+.24*u,.752-.253*u,2.11-.09*u),v(-2.024+.054*u,.087,1.272),44-3.3*u,1.02
 if j<47:
  eye,aim,angle,ap=cam
  cam=eye+v(.087,.02,.02),aim+v(.072,0,0),angle+7,ap
 if 47<=j<88:
  eye,aim,angle,ap=cam
  cam=eye+v(0,0,.344),aim-v(0,.212,0),angle+4,ap
 if 351<=j<416:
  u=ease(j,341,423)
  cam=v(.011,1.78+.13*u,.174+.132*u),v(.01,1.041,2.65),102+9*u,.52
 if 416<=j<486:
  u=ease(j,404,495)
  cam=v(-1.56+.69*u,4.53+.21*u,6.45-.41*u),v(-.153,1.064,1.87),68,.52
 r.draw(t,cam,False)
 r.g.enable(gl.BLEND)
 if j<47:r.group(j,t,cam,'GTQ')
 elif j<88:r.group(j,t,cam,'I')
 elif 351<=j<486:r.group(j,t,cam,'GTQ' if j<416 else 'GTQI')
 elif not clue:
  k='I' if j<183 or 271<=j<351 or 586<=j<697 else 'G' if j<271 else 'T' if j<586 else 'D' if j<828 else 'Q'
  r.close(k,j,t)
 r.g.disable(gl.BLEND)
 return np.frombuffer(r.final.read(components=3,alignment=1),np.uint8).reshape(r.size[1],r.size[0],3)[::-1].copy()

if __name__=='__main__':
 make(setup,frame,'hybrid.mp4')

