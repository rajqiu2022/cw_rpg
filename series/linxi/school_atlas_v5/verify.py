"""Decode delivered video, check duration/audio and compare the unchanged story tail."""
import subprocess, hashlib, json
import cv2, numpy as np
from cut import OUT,SOURCE,FF,CUT,FPS
import argparse
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--clip',type=type(OUT),default=OUT/'序幕试剪_五派山河.mp4')
parser.add_argument('--full',type=type(OUT),default=OUT/'江湖风声_山河练功版.mp4')
args=parser.parse_args()

clip=args.clip;final=args.full;OUT=clip.parent
def sample(p):
    v=cv2.VideoCapture(str(p)); assert v.isOpened()
    assert (v.get(3),v.get(4),v.get(5))==(1080,1920,24)
    return v,round(v.get(cv2.CAP_PROP_FRAME_COUNT))
def at(v,n):
    v.set(cv2.CAP_PROP_POS_FRAMES,n);ok,fr=v.read();assert ok
    return cv2.resize(fr,(243,432),interpolation=cv2.INTER_AREA)
def audio(p):
    return hashlib.sha256(subprocess.check_output([FF,'-v','error','-i',str(p),'-map','0:a','-f','s16le','-'])).hexdigest()
for f in [clip,final]:
    subprocess.run([FF,'-v','error','-xerror','-i',str(f),'-f','null','-'],check=True)
old,nold=sample(SOURCE); new,nnew=sample(final); ins,nins=sample(clip)
assert nold==nnew and nins==CUT
assert audio(final)==audio(SOURCE)
diffs={}
for n in (CUT,CUT+1,850,1300,1750,nold-2):
    diffs[n]=float(np.abs(at(old,n).astype(float)-at(new,n)).mean())
assert max(diffs.values())<4,diffs
sheet=np.hstack([at(new,round(t*FPS)) for t in (3.6,8.7,12.7,17.1,21.6,25.9)])
cv2.imencode('.jpg',sheet)[1].tofile(str(OUT/'五派分镜.jpg'))
report={'insert_frames':nins,'insert_seconds':nins/FPS,'prologue_frames':nnew,'prologue_seconds':nnew/FPS,'tail_difference_8bit':diffs,'decoded_audio_identical':True,'original':SOURCE.name}
(OUT/'核验.json').write_text(json.dumps(report,indent=2,ensure_ascii=False),'utf8')
print(report)
