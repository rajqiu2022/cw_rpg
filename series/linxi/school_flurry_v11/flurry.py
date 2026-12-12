"""Two continuous, frame-scored film exercises at native 24fps. No retiming
of finished footage, duplicates of the body, or change to the narrative clock."""
from pathlib import Path
from functools import lru_cache
import sys,math
import numpy as np
from PIL import Image,ImageDraw,ImageFilter,ImageOps
from scipy.interpolate import PchipInterpolator
D=Path(__file__).resolve().parent
sys.path.insert(0,str(D.parent/'school_power_v10'))
from make_power import export,c,live
from power import rig,stamp,game_fx
V=np.float32
# Blade/pole angle, grip x/y, pelvis x/y, chest x/y in source-art space.
S={1:{
 'up':[-43,-31,-17,-10,12,-15,5], 'check':[-30,-20,-4,-6,15,-7,9],
 'cut':[22,36,9,22,14,28,9], 'parry':[-35,9,-28,2,6,7,0],
 'tuck':[-8,-34,18,-12,21,-16,13], 'thrust':[11,49,-8,27,13,33,5],
 'low':[25,24,23,14,20,21,15], 'guard':[-19,-10,-10,0,5,1,0]},
 3:{'up':[-24,-15,-9,-8,15,-12,9], 'sink':[-28,-18,2,-10,24,-15,16],
 'sweep':[36,31,8,27,19,33,13], 'low':[27,24,22,17,23,23,17],
 'butt':[-26,-12,-22,4,9,-1,2], 'load':[9,-9,10,-9,25,-12,19],
 'drive':[34,39,-2,27,12,35,7], 'guard':[-13,-7,-5,-3,7,-4,4]}}
SCORE={1:[(0,'up'),(2,'check'),(5,'cut'),(8,'low'),(12,'parry'),
          (17,'up'),(22,'check'),(25,'tuck'),(29,'thrust'),(32,'cut'),
          (38,'check'),(43,'up'),(47,'low'),(52,'cut'),(57,'parry'),
          (60,'tuck'),(64,'thrust'),(67,'cut'),(73,'guard'),(79,'up')],
       3:[(0,'up'),(2,'sink'),(6,'sweep'),(10,'low'),(14,'butt'),
          (18,'up'),(23,'load'),(26,'sink'),(30,'drive'),(34,'sweep'),
          (40,'low'),(44,'butt'),(48,'up'),(51,'load'),(55,'sweep'),
          (58,'low'),(62,'guard'),(67,'up')]}
# Per-beat scoring also drives tip FX and audio transients.
BEATS={1:[(2,5,'cut'),(8,12,'parry'),(25,29,'thrust'),(43,47,'cut'),(60,64,'thrust')],
       3:[(2,6,'sweep'),(10,14,'butt'),(26,30,'drive'),(40,44,'butt'),(51,55,'sweep')]}
curves={i:PchipInterpolator([f for f,k in seq],[S[i][k] for f,k in seq],axis=0) for i,seq in SCORE.items()}
def channel(i,f):
    # rig.pose's input domain is [0,1]; stage time is kept in frames elsewhere.
    return curves[i](np.clip(f,0,SCORE[i][-1][0]))
def feet(i,f):
    # Each shoe travels only during its own lift interval. Gather the back leg
    # between attacks and take a second advancing step on the last combination.
    seq=([(0,5,1,43,15),(13,20,0,49,20),(20,27,1,58,25),(32,40,0,59,23),
           (53,61,1,41,17),(68,76,0,27,15)] if i==1 else
         [(0,5,1,36,16),(15,23,0,45,21),(22,28,1,56,25),(33,40,0,44,19),
          (45,52,1,39,17),(57,65,0,26,14)])
    a=np.zeros((2,2),'float32')
    for s,e,k,dist,h in seq:
        t=float(np.clip((f-s)/(e-s),0,1));q=t*t*(3-2*t)
        a[k]+=V([dist*q,-h*math.sin(math.pi*q)])
    return a
def geometry(i,f):
    pts,M=rig.pose(i,0,lambda _:channel(i,f))
    shifts=feet(i,f); center=.46*shifts[0]+.54*shifts[1];center[1]*=.34
    # Translate the travelling body *outside* the original atlas so fast steps
    # cannot clip the tip. Inside the atlas only the stance changes.
    _,_,_,src,groups,_=rig.parts(i)
    for j,(p,g) in enumerate(zip(src,groups)):
        if g=='pin' and 90<p[0]<400 and p[1]>408:
            pts[j]+=shifts[int(p[0]>(223 if i==1 else 247))]-center
        elif g in ('knee','hem'):
            w=np.clip((p[0]-(174 if i==1 else 185))/91,0,1)
            pts[j]+=((1-w)*shifts[0]+w*shifts[1]-center)*(.78 if g=='knee' else .43)
    return pts,M,center
def prop(i,f,move):
    _,m,center=geometry(i,f)
    pt=([469,103] if i==1 else [181,405] if move=='butt' else [394,48])
    return m[:,:2]@V(pt)+m[:,2]+64+center
def layer(i,f):
    *_,center=geometry(i,f)
    p=rig.render(i,0,lambda *_:geometry(i,f)[:2]);co=Image.new('RGBA',p.size)
    feet0=([[182,491],[284,471]] if i==1 else [[161,464],[331,466]])
    sh=Image.new('RGBA',p.size);dr=ImageDraw.Draw(sh)
    for pos,off in zip(feet0,feet(i,f)):
        x,y=V(pos)+[off[0],0]-center+64
        dr.ellipse((x-20,y-4,x+18,y+4),fill=(25,24,23,round(130/(1+abs(off[1])*.09))))
    co.alpha_composite(sh.filter(ImageFilter.GaussianBlur(2)))
    for start,end,move in BEATS[i]:
        if not start<f<end+4:continue
        rgb=(152,229,255) if i==1 else (248,209,145)
        strength=min(1,(f-start)*1.4)*min(1,(end+4-f)/3)
        hi=min(f,end);lo=max(start,hi-2.6);u=np.linspace(0,1,20)
        path=np.array([prop(i,z,move)-center for z in lo+(hi-lo)*u])
        d=np.gradient(path,axis=0);d/=np.maximum(.001,np.linalg.norm(d,axis=1)[:,None])
        advance=max(0,f-end);path+=d[-1]*advance*9
        normal=np.column_stack((-d[:,1],d[:,0]));dr=ImageDraw.Draw(co)
        for width,alpha in ((13,80),(6,150),(1.9,225)):
            w=normal*(np.sin(np.pi*u)**.75 *width*strength)[:,None]
            dr.polygon([tuple(pt) for pt in np.vstack((path+w,(path-w*.35)[::-1]))],fill=(*rgb,int(alpha*strength)))
        if f>=end and i==1 and move=='thrust':
            stamp(co,game_fx(1),path[-1],35,33,.62*strength)
    co.alpha_composite(p)
    return co,center
def actor(im,i,f,h,x,y,flip=False):
    co,center=layer(i,f);scale=h/(475 if i==1 else 450);cx=(217 if i==1 else 232)+64
    if flip:co=ImageOps.mirror(co);cx=640-cx
    x+=center[0]*scale*(-1 if flip else 1);y+=center[1]*scale
    co=co.resize((round(640*scale),)*2,Image.Resampling.LANCZOS)
    im.paste(co,(round(x-cx*scale),round(y-((491 if i==1 else 466)+64)*scale)),co)
def practice(i,t,end):
    f=int(round(t*24));im=live.plate(i).copy()
    if i==1:
        actor(im,1,max(0,f*.91-2),177,575,688,True)
        actor(im,1,f,318,178,900)
    else:actor(im,3,f,350,248,882)
    im=c.cam(im,1.09+.055*c.ease(t/end),.46+.08*c.ease(t/end),.59)
    c.label(im,(48,86),c.names[i]+'　·　'+live.names[i],34,'#fff1cf','lm',2)
    return im
OUT=live.ROOT/'output/anime/linxi_school_flurry_v11'
FULL=OUT/'江湖风声_快招版.mp4';SHORT=OUT/'华山凌月_快招连式.mp4';REVIEW=OUT/'五派与烈云盟_快招审稿.mp4'
def sounds():
    audio=c.ART/'audio';result=[]
    for i,start0 in ((1,278),(3,485)):
        for a,b,k in BEATS[i]:
            name=('battle/basic_sword_swing.wav' if k!='thrust' else 'battle/skills/sword_single_release.wav') if i==1 else ('battle/basic_staff_swing.wav' if k=='butt' else 'free/sfx_staff_whoosh_wuxia_v2.wav')
            result.append((start0+(a+b)/2,audio/name,.14 if i==1 else .19,.12 if i==1 else .14,-.1 if i==1 else .12))
    return result
if __name__=='__main__':export(OUT,FULL,SHORT,REVIEW,practice,sounds())
