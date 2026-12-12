"""Practice staging, using the approved single-exposure ink rigs. All effect
geometry is measured from the transformed prop, before mirroring or camera zoom."""
from pathlib import Path
import sys,math
from functools import lru_cache
import numpy as np
from PIL import Image,ImageDraw,ImageOps,ImageFilter
from scipy.interpolate import PchipInterpolator
D=Path(__file__).resolve().parent
sys.path.insert(0,str(D.parent/'school_motion_v9'))
import rig
from make_cut import c,live
V=np.float32
# angle, grip, pelvis, shoulders. On the plant the pelvis is already driving
# forward while the hand is still loaded. Braking the wrist comes last.
K={1:[
 [0,-28,-19,-9,-5,1,-6,0],[.14,-40,-32,-15,-12,8,-12,4],
 [.29,-47,-42,-13,-15,17,-18,10],[.36,-46,-41,-12,-2,24,-9,13],
 [.41,-34,-25,-7,8,23,8,12],[.48,12,34,-1,23,15,27,9],
 [.52,17,40,1,26,16,30,10],[.59,16,38,1,22,19,26,13],
 [.72,-2,14,-1,12,13,16,8],[.89,-26,-17,-8,-1,7,-3,3],
 [1,-29,-20,-9,-3,4,-5,1]],
 3:[[0,-15,-6,-4,-3,0,-4,0],[.14,-24,-15,-4,-11,10,-14,5],
 [.29,-30,-20,-5,-15,21,-21,12],[.36,-29,-19,-3,2,30,-6,18],
 [.42,-20,-5,4,16,29,14,21],[.52,30,31,8,29,20,34,13],
 [.57,34,34,7,29,21,34,14],[.63,33,31,6,23,22,30,16],
 [.72,18,19,5,10,18,17,13],[.81,-10,-3,-3,-2,11,-3,6],
 [.91,-17,-9,-5,-5,8,-8,4],[1,-14,-6,-4,-4,6,-6,3]]}
curve={i:PchipInterpolator(V(keys)[:,0],V(keys)[:,1:],axis=0) for i,keys in K.items()}
def ramp(a,b,t):
    z=np.clip((t-a)/(b-a),0,1);return z*z*(3-2*z)
def stride(i,t):
    a=ramp(.17,.385,t);return V([(62 if i==1 else 45)*a,-(21 if i==1 else 16)*math.sin(math.pi*a)])
def pose(i,t):
    coords,M=rig.pose(i,t,curve[i]);_,_,_,src,groups,_=rig.parts(i)
    leg=stride(i,t)
    # Advance only the leading leg; the back boot never slides. Carry the
    # shoulders and the rigid weapon with the translation of the rib cage.
    carry=V([leg[0]*.44,0]); coords+=carry;M[:,2]+=carry
    for j,(p,g) in enumerate(zip(src,groups)):
        if g=='pin':
            coords[j]-=carry
            if 90<p[0]<400 and p[1]>408 and p[0]>(223 if i==1 else 247):coords[j]+=leg
        if g in ('knee','hem'):
            front=np.clip((p[0]-(174 if i==1 else 185))/91,0,1)
            coords[j]+=(leg*front-carry)*(.66 if g=='knee' else .44)
    return coords,M
ENDS={1:V([469,103]),3:V([394,48])}
def tip(i,t):
    M=pose(i,t)[1];return M[:,:2]@ENDS[i]+M[:,2]+64
def gust(i,t,step,dim):
    out=Image.new('RGBA',(640,640))
    # The air displaced by the strike keeps travelling after the metal/wood
    # brakes. Expand the curvature from measured tip positions, not a duplicate prop.
    launch=.465 if i==1 else .505
    if launch<t<launch+.17:
        q=(t-launch)/.17
        start=.41 if i==1 else .415
        ts=np.linspace(start,launch,36);arc=np.array([tip(i,z) for z in ts]);u=np.linspace(0,1,len(ts))
        arc+=(arc-arc[-1])*(.24+.63*q)
        arc+=V([(86 if i==1 else 65)*q,16*q])
        g=np.gradient(arc,axis=0);g/=np.maximum(.001,np.linalg.norm(g,axis=1)[:,None])
        norm=np.column_stack((-g[:,1],g[:,0]));strength=dim*min(1,q*9)*(1-q)**1.45
        color=(162,239,255) if i==1 else (241,207,147)
        for width,alp in [(19,65),(9,137),(2.7,210)]:
            thickness=(width*(1+.35*q)*np.sin(np.pi*u)**.7)[:,None]
            hull=np.vstack((arc+norm*thickness,(arc-norm*thickness*.22)[::-1]))
            ImageDraw.Draw(out).polygon([tuple(v) for v in hull],fill=(*color,round(alp*strength)))
    # Emit only on the two powered motions, not a persistent second blade.
    windows=[(.405,.49,.555)] if i==1 else [(.41,.53,.606),(.735,.803,.846)]
    for start,crest,off in windows:
        if not start<t<off:continue
        strength=float(ramp(start,start+.03,t)*(1-ramp(crest,off,t)))*dim
        start_t=max(start-.018,t-3.2*step)
        ts=np.linspace(start_t,t,20)
        path=np.array([tip(i,z) for z in ts]);g=np.gradient(path,axis=0);g/=np.maximum(.001,np.linalg.norm(g,axis=1)[:,None])
        normals=np.column_stack((-g[:,1],g[:,0]));u=np.linspace(0,1,len(ts))
        width=(15 if i==1 else 24)*np.sin(np.pi*u)**.72*strength
        rgb=(143,226,250) if i==1 else (222,186,130)
        def band(k,opacity,col):
            a=path+normals*width[:,None]*k;b=path-normals*width[:,None]*k*.28
            ImageDraw.Draw(out).polygon([tuple(v) for v in np.vstack((a,b[::-1]))],fill=(*col,int(opacity*strength)))
        band(1.6,62,rgb);band(.85,142,rgb);band(.24,200,(231,253,255) if i==1 else (255,233,184))
        # Brief air filaments fan away from the outer edge of the swept arc.
        dr=ImageDraw.Draw(out)
        for k in range(3):
            q=path+normals*((19+8*k)*np.sin(np.pi*u))[:,None]
            vs=q[3+k:14+k];dr.line([tuple(v) for v in vs],fill=(*rgb,int(118*strength)),width=2)
    return out
@lru_cache(None)
def game_fx(i):
    typ='sword' if i==1 else 'staff'
    pic=Image.open(c.ART/f'battle_vfx/basic_weapon_v1/vfx_basic_{typ}_4frame_v1.png').convert('RGBA')
    h=pic.height//2;w=pic.width//2
    s=pic.crop((0,h,w,2*h));return s.crop(s.getbbox())
def stamp(canvas,src,at,width,height,opacity):
    p=src.resize((max(1,int(width)),max(1,int(height))),Image.Resampling.LANCZOS)
    p.putalpha(p.getchannel('A').point(lambda a: a*min(1,max(0,opacity))))
    canvas.alpha_composite(p,(round(at[0]-width/2),round(at[1]-height/2)))
def actor(im,i,t,step,height,x,y,flip=False,fx=True):
    p=rig.render(i,t,pose);co=Image.new('RGBA',p.size)
    leg=stride(i,t);A=np.array([284,471] if i==1 else [331,466])+leg+64;B=np.array([182,491] if i==1 else [161,464])+64
    ink=Image.new('RGBA',p.size);dr=ImageDraw.Draw(ink)
    for at,lift in [(A,abs(leg[1])),(B,0)]:
        foot=at+V([0,lift]);dr.ellipse((foot[0]-21,foot[1]-4,foot[0]+18,foot[1]+5),fill=(36,28,23,int(135/(1+lift*.085))))
    co.alpha_composite(ink.filter(ImageFilter.GaussianBlur(2.4)))
    if fx:
        co.alpha_composite(gust(i,t,step,.73 if flip else 1))
        if .368<t<.54:
            q=(t-.368)/.172
            stamp(co,game_fx(3),A+[6,1],42+95*q,12+15*q,(1-q)*(.45 if i==1 else .82))
        if i==1 and .45<t<.53:
            q=(t-.45)/.08;stamp(co,game_fx(1),tip(i,t),39,42,.79*math.sin(math.pi*q))
    co.alpha_composite(p)
    if flip:co=ImageOps.mirror(co)
    scale=height/(475 if i==1 else 450);cx=(217 if i==1 else 232)+64;cy=(491 if i==1 else 466)+64
    if flip:cx=640-cx
    co=co.resize((round(640*scale),)*2,Image.Resampling.LANCZOS);im.paste(co,(round(x-cx*scale),round(y-cy*scale)),co)
def practice(i,t,end,fx=True):
    u=np.clip(t/end,0,1);im=live.plate(i).copy()
    if i==1:
        actor(im,i,max(0,(u-.12)/.88),1/(80*.88),199,503,710,True,fx)
        actor(im,i,min(1,u*1.04),1.04/80,315,250,899,False,fx)
    else:actor(im,i,u,1/68,350,311,882,False,fx)
    im=c.cam(im,1.08+.055*c.ease(u),.5,.59)
    c.label(im,(48,86),c.names[i]+'　·　'+live.names[i],34,'#fff1cf','lm',2)
    return im
