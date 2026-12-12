"""One ink exposure per frame. Pose artwork #3, separated rigid props and a
single deforming body mesh. Coordinates below are in the approved 512 px cell."""
from pathlib import Path
from functools import lru_cache
import sys, math
import cv2, numpy as np
from PIL import Image
from scipy.spatial import Delaunay
from scipy.interpolate import PchipInterpolator
D=Path(__file__).resolve().parent
sys.path.insert(0,str(D.parent/'school_cast_v7'))
import render_cast as v7
V=np.float32
G={1:(302,154),3:(283,227)}
# t, weapon turn from ink pose (screen degrees), grip x/y, hips x/y, chest x/y.
KEY={
1:[[0,-35,-29,-12,-4,1,-5,0],[.13,-41,-34,-16,-8,3,-10,1],
   [.29,-30,-24,-10,-5,5,-6,4],[.49,12,31,1,12,4,18,3],
   [.60,13,34,2,14,3,19,3],[.78,-4,10,1,4,2,8,2],
   [1,-27,-18,-8,-2,1,-2,0]],
3:[[0,-22,-11,-8,-12,0,-12,-2],[.18,-27,-18,-7,-15,5,-17,3],
   [.37,-14,-7,5,-6,13,-5,10],[.61,20,23,4,16,9,20,6],
   [.70,22,24,2,18,7,21,4],[.87,4,8,-5,7,3,9,0],
   [1,-13,-4,-8,-3,1,-4,-2]]}
curves={i:PchipInterpolator(V(a)[:,0],V(a)[:,1:],axis=0) for i,a in KEY.items()}
def rotation(a):
    t=math.radians(a);return V([[math.cos(t),-math.sin(t)],[math.sin(t),math.cos(t)]])
def poly(mask,pts):
    cv2.fillPoly(mask,[np.int32(pts)],255)
def parts(i):
    a=np.array(v7.source(i,2),'uint8')
    shaft=np.zeros((512,512),'uint8');hand=shaft.copy()
    if i==1:
        poly(shaft,[(313,147),(321,143),(319,136),(331,132),(337,138),(474,99),(476,107),(339,151),(339,158),(324,162),(320,154),(313,159)])
        poly(shaft,[(282,161),(300,155),(306,162),(285,171),(279,169)])
        shaft[84:172,320:]=255  # bevel and glint belong to the blade, not the sleeve
        poly(hand,[(286,142),(298,143),(311,146),(320,151),(322,157),(315,163),(302,167),(295,164),(284,158)])
    else:
        cv2.line(shaft,(181,405),(395,46),255,13)
        poly(hand,[(322,146),(327,136),(335,133),(342,135),(345,140),(343,147),(338,155),(331,159),(323,155)])
        poly(hand,[(270,222),(278,214),(286,214),(293,218),(296,223),(291,231),(285,238),(276,237),(270,232)])
    weapon=cv2.bitwise_and(a,a,mask=shaft)
    weapon[hand>0]=0
    # Where a pole crosses cloth, reconstruct only the pixels underneath it;
    # transparent exterior must stay transparent, including the gap between legs.
    rm=cv2.bitwise_and(shaft,cv2.bitwise_not(hand))
    body=a.copy();body[rm>0]=0
    if i==3:
        yy,xx=np.indices(rm.shape)
        hole=(rm>0)&(yy>=235)&(yy<=405)
        repaired=np.dstack([cv2.inpaint(a[:,:,j],rm,5,cv2.INPAINT_TELEA) for j in range(4)])
        body[hole>0]=repaired[hole>0]
        # Tight shaft silhouette across the robe, retaining the silver end cap.
        weight=np.clip((5.0-np.abs(xx-(395-(yy-46)*.598)))*1.2,0,1)
        weight[(yy<235)|(yy>390)]=1
        weapon=(weapon*weight[:,:,None]).astype('uint8')
    hands=cv2.bitwise_and(a,a,mask=hand)
    # A little slack in the tassel below the hilt, pinned to its attachment.
    points=[];groups=[]
    def add(group,coords):
        for xy in coords:points.append(xy);groups.append(group)
    add('pin',[(0,0),(511,0),(0,511),(511,511),(0,256),(511,256)])
    if i==1:
        add('head',[(194,14),(249,16),(262,54),(253,80),(211,85),(197,57)])
        add('chest',[(188,107),(241,98),(260,111),(199,136)])
        add('hip',[(202,197),(247,198),(273,196),(202,236),(263,243)])
        add('elbow',[(189,135),(226,124),(256,132),(219,160),(181,177)])
        add('grip',[(281,139),(317,143),(319,163),(283,169)])
        add('tail',[(280,177),(270,204),(261,234)])
        add('free',[(300,222),(321,245),(325,275),(307,264)])
        add('knee',[(174,314),(257,318),(287,338),(100,348),(144,377)])
        add('hem',[(106,383),(162,423),(230,442),(280,426)])
        add('pin',[(173,465),(194,467),(182,491),(249,465),(280,461),(305,470)])
    else:
        add('head',[(192,34),(244,34),(258,70),(247,98),(210,102),(192,77)])
        add('chest',[(199,116),(230,107),(258,125),(213,157),(248,156)])
        add('hip',[(204,210),(247,216),(195,241),(247,249)])
        add('elbow',[(210,180),(225,197),(244,194),(251,207)])
        add('far_elbow',[(269,150),(277,169),(296,164)])
        # Both hand patches rotate as a rigid pair with the same staff transform.
        add('grip',[(318,135),(342,129),(349,150),(328,163),
                    (267,215),(287,208),(299,226),(279,241)])
        add('knee',[(152,312),(191,335),(182,376),(268,317),(306,351),(300,382)])
        add('hem',[(151,328),(180,348),(222,310),(281,290)])
        add('pin',[(151,420),(145,445),(176,464),(299,418),(309,450),(350,466)])
    pts=V(points)
    return body,weapon,hands,pts,groups,Delaunay(pts).simplices
parts=lru_cache(None)(parts)
def pose(i,t,channels=None):
    a,gx,gy,hx,hy,cx,cy=(curves[i] if channels is None else channels)(np.clip(t,0,1))
    grip=V(G[i]);d=V([gx,gy]);hip=V([hx,hy]);chest=V([cx,cy]);R=rotation(a)
    body,weapon,hands,pts,groups,tris=parts(i)
    dest=pts.copy()
    for j,(p,g) in enumerate(zip(pts,groups)):
        if g=='pin':continue
        dp=(p-grip)@R.T+grip+d-p
        if g=='grip': dest[j]+=dp if i==3 else d+.22*(dp-d)
        elif g=='tail': dest[j]+=hip+(d-hip)*np.clip((235-p[1])/80,0,.60)
        elif g=='elbow':dest[j]+=.53*d+.47*chest
        elif g=='far_elbow':dest[j]+=.49*dp+.51*chest
        elif g=='free':dest[j]+=chest*.66+hip*.34
        elif g=='head':dest[j]+=chest*.90+V([0,-abs(cx)*.11])
        elif g=='chest':dest[j]+=chest
        elif g=='hip':dest[j]+=hip
        elif g=='hem':dest[j]+=hip*.37
        elif g=='knee':dest[j]+=hip*.59
    return dest, np.column_stack((R,grip+d-R@grip)).astype('float32')
def render(i,t,pose_fn=pose):
    body,weapon,hands,pts,groups,tris=parts(i); dest,rigid=pose_fn(i,t)
    # Output is padded above the upper hand for the high guard. Render exactly
    # one time sample, with no exposure blending, previous image or optical flow.
    pad=V([64,64]);dest=dest+pad
    indices=np.full((640,640),-1,np.int32)
    for k,tri in enumerate(tris):
        cv2.fillConvexPoly(indices,np.int32(np.round(dest[tri]*16)),k,shift=4)
    inv=np.array([cv2.getAffineTransform(dest[tri],pts[tri]) for tri in tris],np.float32)
    # Only compute mappings in the active part of the atlas.
    yy,xx=np.where(indices>=0);m=inv[indices[yy,xx]];maps=np.full((640,640,2),-1,np.float32)
    maps[yy,xx]=m[:,:,0]*xx[:,None]+m[:,:,1]*yy[:,None]+m[:,:,2]
    skin=cv2.remap(body,maps,None,cv2.INTER_LINEAR)
    rigid[:,2]+=pad
    prop=cv2.warpAffine(weapon,rigid,(640,640)); hand=cv2.warpAffine(hands,rigid,(640,640))
    # Place the uninterrupted shaft on top of cloth; only where the hand meets
    # the prop does the original grip cover it. No second copy of the fingers.
    f=prop[:,:,3:4].astype('float32')/255
    ink=prop+skin*(1-f)
    replace=(hand[:,:,3]>24)&(prop[:,:,3]>0)
    ink[replace]=hand[replace]
    al=ink[:,:,3:4]
    rgba=np.concatenate((ink[:,:,:3]*255/np.maximum(1,al),al),axis=2)
    return Image.fromarray(np.clip(rgba,0,255).astype('uint8'))
