"""Decode delivered files and verify timing, v7 audio and unaffected sequences."""
from render import OUT, SRC, FULL, SHORT, START, END, run, c
import hashlib, json, subprocess
import cv2, numpy as np
def audio(file):
    return hashlib.sha256(subprocess.check_output([c.FF,'-v','error','-i',str(file),'-map','0:a','-f','s16le','-'])).hexdigest()
def open_video(file):
    v=cv2.VideoCapture(str(file))
    assert v.isOpened() and tuple(v.get(i) for i in (3,4,5))==(1080,1920,24)
    return v
def frame(v,k):
    v.set(1,k);ok,bgr=v.read();assert ok
    return cv2.resize(bgr,(216,384),interpolation=cv2.INTER_AREA)
if __name__=='__main__':
    prev=open_video(SRC);film=open_video(FULL)
    n=int(film.get(7));assert n==int(prev.get(7))
    assert audio(FULL)==audio(SRC)
    difference={str(k):round(float(cv2.absdiff(frame(film,k),frame(prev,k)).mean()),2)
                for k in (225,320,525,800,START-1,END,1612,n-2)}
    assert max(difference.values())<3,difference
    frames={}
    for f,count in [(FULL,n),(SHORT,END-705),(OUT/'五派与烈云盟_审稿.mp4',END)]:
        run(['-xerror','-i',f,'-f','null','-'])
        v=open_video(f);frames[f.name]=int(v.get(7));v.release();assert frames[f.name]==count
    for k in (1050,1150,1230,1290):
        assert cv2.absdiff(frame(film,k),frame(prev,k)).mean()>10
    sheet=np.hstack([frame(film,k) for k in (985,1050,1150,1230,1290)])
    cv2.imencode('.jpg',sheet)[1].tofile(str(OUT/'讣信到渡口_成片抽帧.jpg'))
    (OUT/'核验.json').write_text(json.dumps(dict(decoded_frames=frames,unchanged_audio=True,outside_delta=difference),indent=2,ensure_ascii=False),'utf8')
    print(frames,difference)
