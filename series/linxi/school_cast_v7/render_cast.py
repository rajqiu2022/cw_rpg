"""Two original six-pose cutouts. Warp the adjacent poses onto a common skeleton
before blending them (premultiplied alpha); never merely dissolve a double staff.
Unchanged shots still call the v6 compositor with its captured Godot plates.
"""
from pathlib import Path
from functools import lru_cache
import sys
import cv2
import numpy as np
from scipy.spatial import Delaunay
from PIL import Image,ImageOps,ImageDraw,ImageFilter

D=Path(__file__).resolve().parent
sys.path.insert(0,str(D.parent/'school_live_v6'))
import render_live as live
from render_live import cut
OUT=live.ROOT/'output/anime/linxi_school_cast_v7'
OUT.mkdir(exist_ok=True,parents=True)
INSERT=OUT/'门派试剪_华山凌月重绘.mp4'; FULL=OUT/'江湖风声_华山凌月重绘版.mp4'

# 512px design cells: crown, face, near shoulder, hip, trailing/front boot,
# prop upper tip, prop lower tip, upper/lower hand (Huashan: sword/free hand).
H=[
 [(210,19),(238,51),(211,103),(239,211),(181,485),(283,468),(361,20),(252,172),(267,140),(309,259)],
 [(213,19),(239,51),(213,102),(240,212),(183,485),(287,469),(405,60),(238,165),(254,147),(315,261)],
 [(215,19),(242,51),(214,102),(241,211),(184,485),(289,469),(472,104),(281,167),(298,153),(320,260)],
 [(210,19),(241,52),(215,105),(242,213),(182,486),(284,470),(498,132),(312,147),(331,136),(312,260)],
 [(213,19),(242,52),(214,104),(241,212),(183,486),(286,469),(416,54),(274,155),(288,138),(313,260)],
 [(211,19),(239,51),(211,103),(239,211),(183,486),(284,469),(357,22),(242,163),(264,139),(310,260)]]
L=[
 [(225,20),(247,56),(232,108),(247,223),(230,465),(268,459),(298,14),(299,458),(296,120),(296,202)],
 [(210,31),(234,62),(213,110),(227,222),(201,465),(265,455),(328,18),(236,430),(304,132),(268,202)],
 [(210,38),(235,69),(215,112),(226,218),(158,460),(337,462),(398,44),(180,402),(337,148),(277,195)],
 [(239,41),(265,79),(229,120),(216,224),(159,472),(347,471),(428,72),(189,407),(342,175),(281,203)],
 [(220,34),(243,68),(219,111),(221,222),(204,472),(264,460),(345,27),(231,407),(313,134),(280,201)],
 [(210,28),(235,64),(213,111),(229,225),(225,470),(260,463),(290,24),(294,469),(293,130),(290,210)]]
corners=[(0,0),(511,0),(511,511),(0,511),(0,256),(511,256),(256,0),(256,511)]
seq={1:H,3:L}
@lru_cache(None)
def source(i,k):
    img=Image.open(D/('huashan.png' if i==1 else 'lingyue.png'))
    x=k%3*512;y=k//3*512
    a=np.array(img.crop((x,y,x+512,y+512)),dtype=np.float32)
    # Generated alpha includes a low-opacity studio halo; retain solid ink and fine edges.
    alpha=np.clip((a[:,:,3]-108)/137,0,1)
    a[:,:,:3]*=alpha[:,:,None];a[:,:,3]=alpha*255
    return a
@lru_cache(None)
def points(i,k):
    pts=seq[i][k]
    # Extra samples along the shaft/blade keep the long thin silhouette registered.
    extra=[np.add(np.multiply(pts[6],w),np.multiply(pts[7],1-w)) for w in (.19,.49,.73)]
    return np.float32(pts+extra+corners)
@lru_cache(None)
def triangles(i,k):
    return Delaunay((points(i,k)+points(i,k+1))*.5).simplices
def morph(i,k,v):
    if v<.02:return source(i,k)
    if v>.98:return source(i,k+1)
    a,b=points(i,k),points(i,k+1)
    mid=a*(1-v)+b*v
    out=np.zeros((512,512,4),'float32')
    for indexes in triangles(i,k):
        m=mid[indexes];x,y,w,h=cv2.boundingRect(m)
        if w<=0 or h<=0:continue
        local=m-np.float32([x,y]);mask=np.zeros((h,w),np.uint8)
        cv2.fillConvexPoly(mask,np.round(local*16).astype('int32'),1,shift=4)
        if not mask.any():continue
        blend=None
        for s,r,weight in [(a,k,1-v),(b,k+1,v)]:
            affine=cv2.getAffineTransform(s[indexes],local)
            patch=cv2.warpAffine(source(i,r),affine,(w,h))
            if blend is None:blend=patch*weight
            else:blend+=patch*weight
        np.copyto(out[y:y+h,x:x+w],blend,where=mask[:,:,None].astype(bool))
    return out
def place(canvas,i,u,height,x,y,mirror=False):
    times=([.07,.23,.40,.54,.77,.94] if i==1 else [.06,.21,.45,.59,.78,.95])
    p=np.interp(u,times,range(6));k=min(4,int(p));v=float(p-k)
    a=morph(i,k,v);alpha=a[:,:,3:4]
    rgba=np.concatenate([a[:,:,:3]*255/np.maximum(alpha,1),alpha],axis=2)
    im=Image.fromarray(np.clip(rgba,0,255).astype('uint8'))
    feet=(1-v)*np.array(seq[i][k][4:6])+v*np.array(seq[i][k+1][4:6])
    # First half: pivot around the trailing foot. Recovery: the new front foot bears weight.
    if i==3:
        dx=[pose[4][0]-seq[i][0][4][0] for pose in seq[i][:4]]
        dx.extend(dx[3]+seq[i][j][5][0]-seq[i][3][5][0] for j in (4,5))
        anchorx=250+(1-v)*dx[k]+v*dx[k+1]
    else:anchorx=217
    anchory=max(feet[:,1])+5
    if mirror:im=ImageOps.mirror(im);anchorx=512-anchorx
    scale=height/(475 if i==1 else 450); side=round(512*scale)
    im=im.resize((side,side),Image.Resampling.LANCZOS)
    px=round(x-anchorx*scale);py=round(y-anchory*scale)
    shadow=Image.new('RGBA',canvas.size);sd=ImageDraw.Draw(shadow)
    for fx,fy in feet:
        if mirror:fx=512-fx
        cx=px+fx*scale;cy=py+(fy+4)*scale
        sd.ellipse((cx-18*scale,cy-4*scale,cx+20*scale,cy+5*scale),fill=(23,23,30,113))
    sh=shadow.filter(ImageFilter.GaussianBlur(2));canvas.paste(sh,mask=sh.getchannel('A'));canvas.paste(im,(px,py),im)
def practice(i,t,end):
    if i not in seq:return live.practice(i,t,end)
    im=live.plate(i).copy();u=t/end
    if i==1:
        place(im,i,np.clip((u-.07)/.93,0,1),185,507,718,True)
        place(im,i,min(1,u*1.12),278,256,895)
    else:
        # One soloist: her grounded step is readable without synchronized clones.
        place(im,i,u,310,322,875)
    im=cut.cam(im,1+.085*cut.ease(u),.50,.55)
    cut.label(im,(48,86),cut.names[i]+'　·　'+live.names[i],34,'#fff1cf','lm',2)
    return im
def frame(n):return cut.frame(n,practice)
if __name__=='__main__':cut.main(INSERT,FULL,frame)
