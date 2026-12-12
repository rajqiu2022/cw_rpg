"""Extract two complete original voice phrases for quick editorial review."""
import subprocess,cv2,numpy as np
from render_cast import live,cut,OUT,INSERT
intervals=[(261,358),(468,553)]
def slice_filters():
    fs=[]
    for i,(a,b) in enumerate(intervals):
        fs.extend([f'[0:v]trim=start_frame={a}:end_frame={b},setpts=PTS-STARTPTS[v{i}]',
                   f'[0:a]atrim=start={a/24}:end={b/24},asetpts=PTS-STARTPTS[a{i}]'])
    return ';'.join(fs+['[v0][a0][v1][a1]concat=n=2:v=1:a=1[v][a]'])
subprocess.run([cut.FF,'-v','error','-y','-i',str(INSERT),'-filter_complex',slice_filters(),'-map','[v]','-map','[a]','-c:v','libx264','-crf','18','-preset','veryfast','-c:a','aac','-movflags','+faststart',str(OUT/'只看华山与凌月.mp4')],check=True)
before=cv2.VideoCapture(str(live.INSERT));after=cv2.VideoCapture(str(INSERT))
def fr(clip,n):
    clip.set(cv2.CAP_PROP_POS_FRAMES,n);ok,im=clip.read();assert ok
    return cv2.resize(im,(252,448),interpolation=cv2.INTER_AREA)
for n in (10,200,270,390,475,610):
    d=np.abs(fr(before,n).astype(float)-fr(after,n)).mean()
    assert d<2,(n,d)
grid=np.vstack([np.hstack([fr(clip,n) for n in (285,314,503,524)]) for clip in (before,after)])
cv2.imencode('.jpg',grid)[1].tofile(str(OUT/'上旧下新_同帧.jpg'))
