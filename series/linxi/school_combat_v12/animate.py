"""Transfer the six authored game poses, with a single cel per exposure.
No weapon pivots, body warps, optical flow or turntable motion."""
from pathlib import Path
from functools import lru_cache
from bisect import bisect_right
import sys, math
import cv2,numpy as np
from PIL import Image,ImageDraw,ImageFilter,ImageOps
from reference import D,SCHOOLS,STAGES,texture
sys.path.insert(0,str(D.parent/'school_power_v10'))
from make_power import c,live,export
from power import game_fx,stamp

# The explicit contact beat uses signature_03, which is contact index 2
# for the four signature frames in the game. No reshuffling of attack cels.
SCORE=[(0,0),(4,1),(7,2),(10,3),(12,4),(15,5),(21,0)]
HIT=12
# Measured boot soles and weapon tips in the full painting; absolute atlas px.
FEET={
 'huashan':[((154,473),(303,473)),((626,471),(856,473)),((1127,473),(1375,473)),
            ((90,959),(368,960)),((486,960),(850,961)),((1090,958),(1370,960))],
 'lingyue':[((136,460),(395,461)),((701,447),(775,463)),((1241,462),(1312,446)),
            ((102,947),(325,945)),((594,943),(885,948)),((1177,948),(1390,943))]}
TIPS={'huashan':(1035,694),'lingyue':(1017,709)}
CROWN={'huashan':[57,68,69,587,602,588],'lingyue':[92,94,93,598,609,598]}
# Hold the rear boot on the drive. The chamber and return open up from that
# plant. The transient crossed leg gets its own stance placement.
STANCE={'huashan':[-2,6,6,6,6,6],'lingyue':[0,117,179,24,24,24]}
def cel_at(f):return SCORE[bisect_right([a for a,_ in SCORE],f)-1][1] if f>=0 else 0
@lru_cache(None)
def drawings(s):
    return atlas(D/(s+'.png'),tuple(CROWN[s]))
@lru_cache(None)
def atlas(path,crown):
    rgba=np.array(Image.open(path).convert('RGBA'))
    assert rgba.shape==(1024,1536,4)
    count,mask,stats,centers=cv2.connectedComponentsWithStats((rgba[:,:,3]>100).astype('uint8'))
    rows=[[k for k in range(1,count) if stats[k,4]>25000 and (centers[k,1]>=512)==bottom] for bottom in (False,True)]
    assert list(map(len,rows))==[3,3],rows
    out=[]
    for k in [k for row in rows for k in sorted(row,key=lambda q:centers[q,0])]:
        x,y,w,h=stats[k,:4]; x=max(0,x-2);y=max(0,y-2);w+=4;h+=4
        p=rgba[y:y+h,x:x+w].copy()
        comp=(mask[y:y+h,x:x+w]==k)
        p[:,:,3]=(np.clip((p[:,:,3].astype('float32')-101)/147,0,1)*255*comp).astype('uint8')
        out.append((Image.fromarray(p),(int(x),int(y))))
    for j,(_,xy) in enumerate(out):
        assert abs(xy[1]-crown[j])<30
    return out

@lru_cache(None)
def scaled(s,j,scale,flip):
    p,offset=drawings(s)[j]
    p=p.resize((round(p.width*scale),round(p.height*scale)),Image.Resampling.LANCZOS)
    if flip:p=ImageOps.mirror(p)
    return p,offset

def fx(im,s,pos,y,scale,flip,f):
    if not HIT<=f<HIT+6:return
    age=f-HIT; p=Image.new('RGBA',im.size); dr=ImageDraw.Draw(p)
    sign=-1 if flip else 1; x=pos+sign*(12+age*13)*scale
    opacity=(1-age/6)**1.5
    color=(150,226,255) if s=='huashan' else (192,222,247)
    length=(105+14*age)*scale
    for width,alpha in ((10,68),(4.5,144),(1.5,219)):
        w=max(1,width*scale)
        dr.polygon([(x,y-w),(x+sign*length,y),(x,y+w),(x-sign*length*.26,y+.3*w)],fill=(*color,round(alpha*opacity)))
    stamp(p,game_fx(1),(x,y),42*scale,31*scale,.56*opacity)
    im.paste(p,mask=p.getchannel('A'))
def actor(im,s,f,h,x,y,flip=False, *, cels=scaled, feet=None, stance=None, tip=None, reference_height=None):
    j=cel_at(f);scale=h/(reference_height or (420 if s=='huashan' else 372))
    p,(ax,ay)=cels(s,j,scale,flip)
    feet=FEET[s] if feet is None else feet
    stance=STANCE[s] if stance is None else stance
    rear,front=feet[j]
    side=-1 if flip else 1
    floor=max(rear[1],front[1])
    center=x+side*stance[j]*scale
    dx0=round(center-side*(rear[0]-ax)*scale-(p.width if flip else 0))
    dy=round(y-(floor-ay)*scale)
    sh=Image.new('RGBA',im.size); dr=ImageDraw.Draw(sh)
    for foot in (rear,front):
        a=center+side*(foot[0]-rear[0])*scale
        depth=(foot[1]-floor)*scale
        planted=abs(depth)<9*scale
        dr.ellipse((a-18*scale,y+min(depth,0)*.29-3,a+18*scale,y+min(depth,0)*.29+4),
                   fill=(24,22,24,126 if planted else 53))
    sh=sh.filter(ImageFilter.GaussianBlur(2));im.paste(sh,mask=sh.getchannel('A'))
    if HIT<=f<HIT+6:
        tx,ty=TIPS[s] if tip is None else tip
        cr=feet[4][0]; fy=max(k[1] for k in feet[4])
        fx(im,s,x+side*(stance[4]+tx-cr[0])*scale,y+(ty-fy)*scale,scale,flip,f)
    im.paste(p,(dx0,dy),p)
COURT={1:'huashan',3:'lingyue'}
def timing(i,f):
    if i==1:return (f-7,f-41)
    return (f-4 if f<36 else f-40,)
def practice(i,t,end):
    f=round(t*24);im=live.plate(i).copy()
    if i==1:
        a,b=timing(1,f)
        actor(im,'huashan',b,190,626,716,True)
        actor(im,'huashan',a,292,159,898)
        im=c.cam(im,1.11+.034*c.ease(t/end),.48,.58)
    else:
        # Cut in closer between the two passes, after the first recovery.
        a,=timing(3,f)
        actor(im,'lingyue',a,310 if f<36 else 351,154 if f<36 else 118,895)
        im=c.cam(im,1.09 if f<36 else 1.17,.49,.60)
    c.label(im,(48,86),c.names[i]+'　·　'+live.names[i],34,'#fff1cf','lm',2)
    return im

OUT=live.ROOT/'output/anime/linxi_school_combat_v12'
FULL=OUT/'江湖风声_门派战斗招式版.mp4'
SHORT=OUT/'华山一剑与凌月点星棍.mp4'
REVIEW=OUT/'五派与烈云盟_招式审稿.mp4'
def sounds():
    a=c.ART/'audio/battle/skills'
    return [(278+7+HIT,a/'sword_single_release.wav',.195,.15,-.21),
            (278+41+HIT,a/'sword_single_release.wav',.176,.09,.22),
            (485+4+HIT,a/'staff_single_release.wav',.23,.17,-.13),
            (485+40+HIT,a/'staff_single_release.wav',.22,.15,.06)]
if __name__=='__main__':export(OUT,FULL,SHORT,REVIEW,practice,sounds())
