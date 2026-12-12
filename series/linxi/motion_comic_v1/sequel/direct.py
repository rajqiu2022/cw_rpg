"""Render the three sequels with the original 24fps chapter leaders."""
import argparse,json,subprocess,time
from pathlib import Path
from functools import lru_cache
from math import sin,cos,pi
import numpy as np
import cv2
from PIL import Image
from chapter_intro import FF,names,join,leader,publish
from story_scenes import W,H,A,ease,grade
from .stage import stage,STAGES

BASE=Path(__file__).resolve().parent
DETAIL={'knock':'zhuwei-inn-footprint','patch':'blue-patch','bowl':'household-bowl'}
CUT={'clay':'inn3','rain':'cart0','shards':'cart2','ruts':'cart3','pause':'lamp3','bell':'home2',
     'ford':'river0','herbs':'river0','sunrise':'river3','rag':'trail0','snag':'trail1','release':'trail2',
     'alpha':'den0','howl':'den1','outwolf':'trail3','piles':'den3','tube':'cave3','order':'den2',
     'bar':'lantern0','push':'action0','crash':'action1','water':'rescue1','clash':'action2',
     'distract':'action3','portrait':'ledger1','ring':'lantern1','hug':'reunion2','wash':'reunion3','ink':'ledger1'}
# Character camera centres (fraction of the original drawing, including breathing space).
CENTRES={
 'inn0':(.48,.42),'inn1':(.48,.35),'inn2':(.41,.38),'inn3':(.49,.34),
 'room0':(.49,.36),'room1':(.55,.34),'room2':(.42,.36),'room3':(.48,.37),
 'cart1':(.43,.45),'cart3':(.53,.56),'cart0':(.51,.48),'home1':(.57,.39),
 'night0':(.53,.36),'night1':(.52,.34),'night2':(.47,.57),'home0':(.49,.35),
 'gate0':(.46,.39),'gate1':(.51,.38),'gate2':(.52,.37),'gate3':(.54,.39),
 'lamp0':(.55,.36),'lamp1':(.48,.4),'lamp2':(.45,.39),'lamp3':(.52,.42),
 'dawn0':(.49,.36),'dawn1':(.58,.34),'dawn2':(.54,.36),'dawn3':(.52,.58),
 'wolf0':(.45,.4),'wolf1':(.61,.37),'wolf2':(.52,.39),'wolf3':(.61,.35),
 'river2':(.46,.4),'river1':(.59,.38),'trail1':(.46,.48),'trail2':(.51,.57),
 'cave0':(.5,.33),'cave1':(.48,.35),'cave2':(.54,.32),'cave3':(.49,.60),
 'house0':(.55,.35),'house1':(.46,.33),'house2':(.50,.36),'house3':(.51,.35),
 'rescue0':(.48,.32),'rescue2':(.48,.37),'rescue3':(.52,.42),'rescue1':(.52,.56),
 'action0':(.43,.39),'action2':(.36,.41),'action3':(.49,.45),'lantern0':(.34,.61),
 'ledger0':(.55,.36),'ledger1':(.5,.43),'ledger3':(.44,.37),'lantern3':(.5,.38),
 'reunion0':(.46,.34),'reunion1':(.49,.37),'reunion2':(.47,.37),'reunion3':(.52,.59),
 'lantern1':(.52,.33),'patch':(.52,.55),'knock':(.62,.56),'bowl':(.43,.59)}
REPLACE={3:{40:'lamp2',41:'lamp1',42:'lamp2',43:'lamp1',45:'lamp2',46:'home1',48:'lamp0',53:'lamp2',
            59:'lamp1',62:'lamp0',64:'lamp1',69:'lamp0',70:'gate2'},
         4:{67:'den3',1:'gate2',2:'lamp1',3:'lamp0',6:'lamp1',7:'lamp2',8:'lamp0',13:'river2',
            14:'river1',16:'river2',17:'river1',18:'river2',19:'river1',20:'river2',
            47:'trail0',57:'den0'},
         5:{37:'rescue2',11:'house2',12:'house3',30:'lantern2',38:'rescue0',52:'lamp1',53:'lamp2',
            54:'rescue0',57:'gate2',58:'rescue0',61:'lamp2',69:'reunion0',76:'lamp1',
            77:'lamp2',79:'lamp1',80:'gate2',82:'lantern3',85:'lantern3'}}
# Inserts occupy a discrete cut, with no dissolves between different people.
INSERTS={(3,17):(.65,'room0','cart0'),(3,38):(.49,'room0','home3'),
         (3,50):(.42,'home3','home0'),(3,54):(.63,'home0','home3'),
         (3,68):(.53,'gate1','night2'),(4,4):(.55,'cart3','river0'),
         (4,15):(.52,'river0','river2'),
         (4,59):(.32,'den0','den1'),(4,66):(.59,'cave2','cave3'),
         (4,73):(.58,'cave1','den2'),(5,36):(.38,'rescue1','rescue0'),(5,10):(.65,'house3','patch'),
         (5,47):(.23,'lantern2','escape'),
         (5,66):(.64,'lantern1','reunion1'),(5,75):(.27,'bowl','reunion3')}

@lru_cache(50)
def panel(k):
    if k=='cart1':
        with Image.open(BASE/'art'/'carter-rain-v2.png') as src:
            return np.array(src.convert('RGB'))
    if k in DETAIL:
        return np.array(Image.open(A/(DETAIL[k]+'.png')).convert('RGB'))
    i=int(k[-1])
    with Image.open(BASE/'art'/(k[:-1]+'.png')) as src:
        x=i%2*src.width//2;y=i//2*src.height//2
        im=src.crop((x+7,y+7,x+src.width//2-7,y+src.height//2-7))
        return np.array(im.convert('RGB'))

@lru_cache(1)
def manifest_type():
    """Project brush lettering onto each plane of the folded bill during the insert."""
    from chapter_intro import centered,glyph
    planes=[([[327,281],[500,378],[461,491],[273,385]],
             ['今夜交货','城西旧宅','十三客栈','十一药铺','初八米铺','初三染坊']),
            ([[274,387],[456,495],[357,548],[187,436]],
             ['照单收讫','验印交割','四箱','三箱','二箱','一箱'])]
    result=[]
    for i,(quad,lines) in enumerate(planes):
        plane=Image.new('L',(960,560))
        for col,txt in enumerate(lines):
            for row,c in enumerate(txt):
                mark=glyph(c,103 if not i else 94,stroke=2)
                # Start beneath the torn edge, keep the lower rows clear of fingers.
                centered(plane,mark,880-col*160,88+row*(101 if col<3 and not i else 116)+(98 if col<3 and not i else 0))
        matrix=cv2.getPerspectiveTransform(np.float32([[0,0],[960,0],[960,560],[0,560]]),np.float32(quad))
        result.append((np.asarray(plane),matrix))
    return result


def camera(k,p,idx,raw,close):
    im=panel(k)
    h,w=im.shape[:2]
    u=ease(p)
    fx,fy=CENTRES.get(k,(.5,.5))
    # Dolly into a clue, pull back to establish locations.
    z=1.01+.105*u
    if idx%3==1:z=1.132-.11*u
    if close:z+=.216
    if k in ('den3','trail2','den1','river3','action3','night2','lamp3','river0'):
        z=1.025+.032*u
        fx=.45+.10*u
    if k=='lantern0':fx=.54-.2*u;fy=.48+.17*u;z=1.04+.31*u
    if raw=='clay':fx=.67-.02*u;fy=.46;z=1.38+.19*u
    if raw in ('crash','shards','clash','wolf1','wolf0','distract'):
        z=1.03+.176*(1-(1-p)**5)
        fx+=.018*sin(43*p)*(1-p)**3
    if raw in ('ink','patch','bell','ruts','rag','tube','snag','order'):z=1.09+.265*u
    if raw=='ring' and k=='lantern1':fx=.73-.18*u;fy=.28;z=1.47-.42*u
    if raw=='hug':z=1.05+.224*u;fy=.32
    if raw=='knock':z=1.015+.16*u
    if raw=='rain':z=1.02+.116*u
    if k=='cart1':
        # Stay wide for the handoff. Return on his face for the quoted line.
        fx,fy,z=(.52,.468,1.025+.078*u) if idx==18 else (.47,.412,1.17+.158*u)
    if raw=='cart0' and k=='cart0':z=1.37-.102*u
    if k=='den0':fx=.625;fy=.35;z=1.055+.125*u
    if k=='gate1' and idx<15:z=1.63+.06*u;fy=.287
    if k=='river1':fx=.64;z=max(1.17,z)
    if k=='cave0' and idx<67:z=1.54+.1*u;fy=.285;fx=.45
    if k=='cave1' and idx<67:z=1.73+.09*u;fy=.26
    if k=='den2':
        fx=.6+.121*u;fy=.55+.04*u;z=1.2+.29*u
        if idx==73:fx=.716;fy=.58;z=1.60+.16*u
    scale=max(H/h,W/w)*z
    dx=W/scale*.5;dy=H/scale*.5
    cx=np.clip((fx+(.041 if idx%2 else -.041)*(u-.5))*w,dx,w-dx)
    cy=np.clip(fy*h,dy,h-dy)
    mat=np.float32([[scale,0,W/2-scale*cx],[0,scale,H/2-scale*cy]])
    view=cv2.warpAffine(im,mat,(W,H),flags=cv2.INTER_CUBIC,borderMode=cv2.BORDER_REPLICATE)
    if k=='den2':
        ink=cv2.max(*[cv2.warpPerspective(layer,np.vstack((mat,[0,0,1])) @ proj,(W,H)) for layer,proj in manifest_type()])
        view=cv2.multiply(view,cv2.cvtColor(255-cv2.convertScaleAbs(ink,alpha=.74),cv2.COLOR_GRAY2RGB),scale=1/255)
    return view

def atmosphere(img,t,rain,lantern):
    # Independent foreground detail, never warp faces or legs.
    mist=img.copy()
    if rain:
        for j in range(139):
            x=int((j*421-t*187+21*sin(j))%(W+18))
            y=int((j*261+t*(717+j%7*54))%(H+47))
            cv2.line(mist,(x,y),(x-5,y+20+j%17),(181,206,213),1,cv2.LINE_AA)
    else:
        for j in range(19):
            x=int((j*453+19*sin(j*71+t*.31)+t*(8+j%5))%W)
            y=int((j*296+36*cos(j*51+t*.38)-t*(12+j%7))%H)
            if W*.19<x<W*.81 and y<H*.65:continue
            cv2.circle(mist,(x,y),1+(j%3),(251,211,134) if lantern else (247,227,163),-1,cv2.LINE_AA)
    strength=.26 if rain else .17+.073*cos(2.3*t)
    return cv2.addWeighted(img,1-strength,mist,strength,0)

def frame(n,e,j):
    p=(j-e['a'])/(e['b']-e['a'])
    raw=e['shot'];idx=e['i']
    k=REPLACE[n].get(idx,CUT.get(raw,raw))
    if (n,idx) in INSERTS:
        split,a,b=INSERTS[n,idx]
        if p<split:k,p=a,p/split
        else:k,p=b,(p-split)/(1-split)
    if k in STAGES:
        rgb=stage(k,p)
    else:
        close=idx%4 in (0,3) and e['role']!='-' and k not in ('lantern2','ledger1','den2')
        rgb=camera(k,p,idx,raw,close)
        night=k.startswith(('lamp','night','cave','ledger','gate','reunion','den'))
        rgb=atmosphere(rgb,j/24,n==3 and k.startswith('cart'),night)
        rgb=cv2.multiply(rgb,grade(),dtype=cv2.CV_8U)
    if j>=7176:
        rgb=cv2.convertScaleAbs(rgb,alpha=ease((7200-j)/24))
    return rgb

def render(n,qa,build=True):
    from .score import build as score
    work=qa/f'part0{n}'
    events=score(n,work) if build else json.loads((work/'edit.json').read_text('utf8'))
    target=names(n)[0];target.parent.mkdir(parents=True,exist_ok=True)
    film=work/'master.mp4'
    ff=[FF,'-v','error','-y','-filter_threads','3','-f','rawvideo','-pix_fmt','rgb24',
        '-s','720x1280','-r','24','-i','-','-f','f32le','-ar','48000','-ac','2','-i','mix.f32',
        '-vf','scale=1080:1920:flags=lanczos,setsar=1,ass=words.ass:fontsdir=fonts,format=yuv420p',
        '-c:v','libx264','-threads','7','-preset','veryfast','-crf','16','-pix_fmt','yuv420p',
        '-r','24','-fps_mode','cfr','-c:a','aac','-b:a','224k','-movflags','+faststart',str(film)]
    tic=time.monotonic()
    with subprocess.Popen(ff,stdin=subprocess.PIPE,cwd=work) as proc:
        for e in events:
            for j in range(e['a'],e['b']):
                proc.stdin.write(memoryview(frame(n,e,j)))
                if j%1200==1199:print(n,j+1,round(time.monotonic()-tic,1),'s',flush=True)
    if proc.returncode:raise RuntimeError(proc.returncode)
    import shutil
    shutil.copyfile(film,target)
    join(n,qa)

def run(args):
    n,qa,reuse=args
    if not reuse:leader(n,qa)
    render(n,qa,not reuse)

if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    parser=argparse.ArgumentParser()
    parser.add_argument('--work',type=Path,required=True)
    parser.add_argument('--reuse',action='store_true',help='Reuse already rendered leaders and score')
    parser.add_argument('--publish',action='store_true')
    parser.add_argument('parts',nargs='*',type=int,default=[3,4,5])
    args=parser.parse_args()
    args.work.mkdir(parents=True,exist_ok=True)
    with ProcessPoolExecutor(max_workers=3) as pool:
        list(pool.map(run,[(n,args.work.resolve(),args.reuse) for n in args.parts]))
    if args.publish:publish(args.work,args.parts)
