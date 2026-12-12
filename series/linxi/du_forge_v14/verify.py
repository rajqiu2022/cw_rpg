from forge import *
from check import cap,get
import json

def main():
    for file,n in ((FULL,2204),(SHORT,B-A),(REVIEW,B)):
        ff(['-xerror','-i',file,'-f','null','-'])
        v=cap(file);assert int(v.get(7))==n;v.release()
    old,new,excerpt=cap(prev.FULL),cap(FULL),cap(SHORT)
    static=max(cv2.absdiff(get(old,n),get(new,n)).mean() for n in (20,288,506,1120,A-1,B,1900,2198))
    assert static<2
    s=pcm(prev.FULL,2);r=pcm(FULL,2);n=min(len(s),len(r));delta=r[:n]-s[:n]
    times=[];poses=[]
    for hit in HITS:
        k=A+hit
        act=get(new,k);old_frame=get(old,k)
        assert cv2.absdiff(act[305:425,125:250],old_frame[305:425,125:250]).mean()>4
        assert cv2.absdiff(act[450:593],old_frame[450:593]).mean()<1.5,'caption changed'
        assert cv2.absdiff(act,get(excerpt,hit)).mean()<2.5
        pos=k*(RATE//24)
        around=delta[pos-1920:pos+1920]
        rms=float(np.sqrt(np.mean(around**2)))
        assert rms>.006
        peak=np.argmax(np.convolve(np.mean(around**2,axis=1),np.ones(192),'same'))-1920
        assert abs(peak)<RATE/48,(k,peak)
        times.append(dict(frame=k,sound_peak_offset_ms=round(1000*peak/RATE,2),rms=round(rms,4)))
        poses.extend([get(new,k-5)[275:434,125:250],act[275:434,125:250]])
    (OUT/'核验.json').write_text(json.dumps(dict(contact_cues=times,unaffected_max_mae=static),ensure_ascii=False,indent=2),'utf8')
    cv2.imencode('.jpg',np.hstack(poses))[1].tofile(str(OUT/'举锤与落锤_成片抽帧.jpg'))
    print(times)
if __name__=='__main__':main()
