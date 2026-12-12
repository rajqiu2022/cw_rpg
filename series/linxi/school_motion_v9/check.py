"""Decode the delivered cuts; inspect the thin end of both weapons on EVERY
practice frame (including the second swordsman), not only on selected poses."""
from make_cut import *
from rig import pose
import cv2,numpy as np,hashlib,json
def cap(file):
    v=cv2.VideoCapture(str(file))
    assert v.isOpened() and (v.get(3),v.get(4),v.get(5))==(1080,1920,24)
    return v
def audio(file):
    return hashlib.sha256(subprocess.check_output([c.FF,'-v','error','-i',str(file),'-map','0:a','-f','s16le','-'])).hexdigest()
def get(v,n):
    v.set(1,n);ok,im=v.read();assert ok;return cv2.resize(im,(360,640),interpolation=cv2.INTER_AREA)
def check_ink(i,t):
    im=np.asarray(render(i,t))[:,:,3];M=pose(i,t)[1]
    a,b=(np.array([329,146]),np.array([469,103])) if i==1 else (np.array([334,146]),np.array([394,48]))
    direction=b-a;normal=np.array([-direction[1],direction[0]])/np.linalg.norm(direction)
    for w in (.58,.73,.85):
        center=a*(1-w)+b*w
        loc=(center+np.linspace(-13,13,53)[:,None]*normal)@M[:,:2].T+M[:,2]+64
        line=cv2.remap(im,loc[:,0].astype('float32')[:,None],loc[:,1].astype('float32')[:,None],cv2.INTER_LINEAR).ravel()>80
        assert sum(np.diff(np.r_[False,line].astype(int))==1)==1 and not (line[0] or line[-1]),(i,t,w)
    return (b@M[:,:2].T+M[:,2]).tolist()
if __name__=='__main__':
    counts={}
    for f,n in [(FULL,2204),(SELECT,182),(REVIEW,1379)]:
        ff(['-xerror','-i',f,'-f','null','-']); v=cap(f);counts[f.name]=int(v.get(7));v.release();assert counts[f.name]==n
    assert audio(SRC)==audio(FULL)
    new,old=cap(FULL),cap(SRC)
    outside={n:float(cv2.absdiff(get(old,n),get(new,n)).mean()) for n in (0,276,358,400,484,553,1088,1310,2070)}
    assert max(outside.values())<3,outside
    tips={}; tracks=0
    for i,(s,e) in zip((1,3),RANGES):
        for who in ('front','rear') if i==1 else ('solo',):
            path=[]
            for n in range(s,e):
                u=(n-s)/(e-s)
                t=(min(1,u*1.07) if who=='front' else max(0,(u-.08)/.92)) if i==1 else u
                path.append(check_ink(i,t));tracks+=1
            tips[who]=round(float(np.linalg.norm(np.diff(path,axis=0),axis=1).max()),2)
    sheet=np.vstack([np.hstack([get(new,n)[150:530] for n in ns]) for ns in ((282,302,318,330,351),(490,510,523,536,550))])
    cv2.imencode('.jpg',sheet)[1].tofile(str(OUT/'出手与收势_成片抽帧.jpg'))
    (OUT/'核验.json').write_text(json.dumps(dict(frames=counts,audio_identical=True,verified_actor_frames=tracks,prop_cross_sections=tracks*3,tip_max_step_px_in_art=tips,unchanged_shot_MAE=outside),ensure_ascii=False,indent=2),'utf8')
    print(tracks,tips)
