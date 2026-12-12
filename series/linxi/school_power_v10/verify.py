"""Decode master and excerpts; verify the encoded action, sound cues and holds."""
from make_power import *
from power import gust,stride
from check import cap,get
import cv2,json
def check():
    for p,n in ((FULL,2204),(SHORT,182),(REVIEW,1379)):
        ff(['-xerror','-i',p,'-f','null','-']);v=cap(p);assert int(v.get(7))==n;v.release()
    new,old=cap(FULL),cap(SRC)
    dif={n:float(cv2.absdiff(get(old,n),get(new,n)).mean()) for n in (20,276,358,440,484,553,1080,1311,2180)}
    assert max(dif.values())<3
    effects={}
    for i,n in ((1,80),(3,68)):
        trail=[bool(gust(i,j/n,1/n,1).getbbox()) for j in range(n)]
        assert not any(trail[:n//3]) and not any(trail[-5:]) and sum(trail)>8
        assert stride(i,.4)[0]>40 and abs(stride(i,.4)[1])<.01
        effects[i]=sum(trail)
    a,b=pcm(SRC,2),pcm(FULL,2);n=min(len(a),len(b));d=a[:n]-b[:n]
    def rms(t0,t1):return float(np.sqrt(np.mean(d[int(t0*RATE):int(t1*RATE)]**2)))
    audio=[rms(12.95,13.7),rms(21.4,21.9),rms(22.2,22.65)]
    assert min(audio)>.001 and rms(45,46)<.005,(audio,rms(45,46))
    ns=[[297,312,315,318,324],[505,515,519,524,540]]
    sheet=np.vstack([np.hstack([get(new,n)[198:480,18:353] for n in row]) for row in ns])
    cv2.imencode('.jpg',sheet)[1].tofile(str(OUT/'蓄势出锋收势_成片抽帧.jpg'))
    (OUT/'核验.json').write_text(json.dumps(dict(decoded_frames=[2204,182,1379],active_gust_frames=effects,unaffected_picture_mae=dif,sound_cue_delta_rms=audio),indent=2),'utf8')
    print(effects,audio)
if __name__=='__main__':check()
