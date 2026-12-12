from render_pair import *
from check import cap,get
import cv2,json
def main():
    for file,count in [(FULL,2204),(SHORT,85),(REVIEW,1379)]:
        ff(['-xerror','-i',file,'-f','null','-'])
        v=cap(file);assert int(v.get(7))==count;v.release()
    orig=cap(v12.FULL);full=cap(FULL);small=cap(SHORT)
    outside=max(cv2.absdiff(get(orig,n),get(full,n)).mean() for n in (60,316,484,553,1065,1311,2200))
    assert outside<2,outside
    cues=[start+v12.HIT for start in MALE_STARTS]
    for n in cues:
        now=get(full,A+n)
        assert cv2.absdiff(now,get(small,A+n-468)).mean()<2
        assert cv2.absdiff(now[125:223,165:335],get(orig,A+n)[125:223,165:335]).mean()>2
    src,dest=pcm(v12.FULL,2),pcm(FULL,2);n=min(len(src),len(dest));delta=dest[:n]-src[:n]
    def rms(t0,t1):return float(np.sqrt(np.mean(delta[int(t0*RATE):int(t1*RATE)]**2)))
    mixed=[rms((A+n)/24-.06,(A+n)/24+.07) for n in cues]
    assert min(mixed)>.001 and rms(44,47)<.005
    sheet=np.hstack([get(full,A+n)[105:475] for n in (16,28,52,60)])
    cv2.imencode('.jpg',sheet)[1].tofile(str(OUT/'凌月双人_成片抽帧.jpg'))
    (OUT/'核验.json').write_text(json.dumps(dict(male_contact_frames=cues,male_cue_rms=mixed,unaffected_mae=outside),indent=2),'utf8')
    print('Full and previews decoded; two new action/audio cues verified.')
if __name__=='__main__':main()
