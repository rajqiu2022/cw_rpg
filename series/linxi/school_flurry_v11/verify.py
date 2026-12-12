from flurry import *
from make_power import pcm,RATE
from make_cut import ff
from check import cap,get
import cv2,json
def main():
    decoded={}
    for file,frames in ((FULL,2204),(SHORT,182),(REVIEW,1379)):
        ff(['-xerror','-i',file,'-f','null','-'])
        v=cap(file);decoded[file.name]=int(v.get(7));v.release();assert decoded[file.name]==frames
    v=cap(FULL);s=cap(SHORT)
    old=c.ROOT/'output/anime/linxi_school_power_v10/江湖风声_剑气棍风版.mp4';prev=cap(old)
    outside=max(cv2.absdiff(get(v,n),get(prev,n)).mean() for n in (12,271,358,411,484,553,1216,1914))
    assert outside<3
    data={}
    for i,start,excerpt0 in ((1,278,17),(3,485,114)):
        timings=[]
        for a,b,move in BEATS[i]:
            # Check the visible foreground region changes on every scored beat,
            # and that the short edit shows the same master frame on that beat.
            crop=np.s_[220:475,60:330]
            diff=cv2.absdiff(get(v,start+a)[crop],get(v,start+b)[crop]).mean()
            assert diff>1,(i,a,b,diff)
            assert cv2.absdiff(get(v,start+b),get(s,excerpt0+b)).mean()<2.5
            timings.append({'move':move,'start':a,'arrival':b,'travel_ms':round((b-a)/24*1000)})
        data[str(i)]=timings
    a=pcm(FULL,2);b=pcm(c.ROOT/'output/anime/linxi_school_motion_v9/江湖风声_剑棍定稿试剪.mp4',2)
    n=min(len(a),len(b));d=a[:n]-b[:n]
    for f,*_ in sounds():
        sub=d[int((f/24-.075)*RATE):int((f/24+.075)*RATE)]
        assert np.sqrt(np.mean(sub*sub))>.001
    assert np.sqrt(np.mean(d[45*RATE:47*RATE]**2))<.005
    (OUT/'快招核验.json').write_text(json.dumps(dict(decoded=decoded,active_beats=data,unchanged_picture_mae=round(float(outside),2),original_voice_timing=True),ensure_ascii=False,indent=2),'utf8')
    print(decoded)
if __name__=='__main__':main()
