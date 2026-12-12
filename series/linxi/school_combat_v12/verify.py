"""Look at contact/recovery directly in the encoded video; compare with source cels."""
from animate import *
from make_cut import ff
from make_power import pcm,RATE,SRC
from check import cap,get
import json
from PIL import ImageFont

def main():
    frames={}
    for file,n in ((FULL,2204),(SHORT,182),(REVIEW,1379)):
        ff(['-xerror','-i',file,'-f','null','-'])
        v=cap(file);frames[file.name]=int(v.get(7));v.release()
        assert frames[file.name]==n
    master=cap(FULL);prev=cap(SRC);short=cap(SHORT)
    unchanged=max(cv2.absdiff(get(master,n),get(prev,n)).mean() for n in (18,275,374,482,560,1100,1300,1620,2099))
    assert unchanged<3
    k=[0,4,7,10,12,15]
    assert [cel_at(n) for n in k]==list(range(6))
    sheet=Image.new('RGB',(6*228,4*219),'#313638')
    for row,(s,offset,sh) in enumerate([('huashan',285,24),('lingyue',489,118)]):
        for j,n in enumerate(k):
            a=texture(s,STAGES[j]);a.thumbnail((220,213),Image.Resampling.LANCZOS)
            sheet.paste(a,(j*228+4,row*438),a)
            b=get(master,offset+n)
            assert cv2.absdiff(b,get(short,sh+n)).mean()<2.5
            if j:
                assert cv2.absdiff(b[200:475],get(master,offset+k[j-1])[200:475]).mean()>.8
            b=Image.fromarray(cv2.cvtColor(b[224:484],cv2.COLOR_BGR2RGB)).resize((228,219),Image.Resampling.LANCZOS)
            sheet.paste(b,(j*228,row*438+219))
    sheet.save(OUT/'上游戏下漫剧_动作对照.jpg',quality=94)
    a=pcm(FULL,2);b=pcm(SRC,2);n=min(len(a),len(b));d=a[:n]-b[:n]
    for f,*_ in sounds():
        q=d[int((f/24-.07)*RATE):int((f/24+.07)*RATE)]
        assert np.sqrt(np.mean(q*q))>.001
    assert np.sqrt(np.mean(d[43*RATE:49*RATE]**2))<.005
    (OUT/'核验.json').write_text(json.dumps(dict(frames=frames,pose_sequence=STAGES,contact_cel='signature_03',unchanged_frame_mae=round(float(unchanged),2),matched_sound_cues=4),ensure_ascii=False,indent=2),'utf8')
    print('Decoded master and previews; six game pose references per school; four synced release cues.')
if __name__=='__main__':main()
