"""Decode actual delivery files. Check timestamp continuity, PCM, and subtitle sources."""
import argparse,json,hashlib
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
import av
import numpy as np
from PIL import Image,ImageDraw
from chapter_intro import names
from .record import CAST,script
from .stage import STAGES
SAMPLES={3:[1,2,5,13,17,26,43,49,58,66,71],4:[0,10,17,23,27,32,36,42,60,71,81],5:[1,7,15,27,30,47,51,66,70,82,85]}

def check(n,qa,live=False):
    src,dest=names(n)
    file=dest if live else qa/dest.name
    work=qa/f'part0{n}'
    ev=json.loads((work/'edit.json').read_text('utf8'))
    lines=(work/'words.ass').read_text('utf8').splitlines()
    talks=[s.split(',',9)[9].split('}',1)[1].replace(r'\N','') for s in lines if ',Talk,' in s and s.startswith('Dialogue:')]
    who=[s.split(',',9)[9].split('}',1)[1] for s in lines if ',Name,' in s and s.startswith('Dialogue:')]
    assert list(zip(who,talks))==[(CAST[role],text) for k,role,text in script(n) if role!='-']
    assert ev[0]['a']==0 and ev[-1]['b']==7200
    assert all(x['b']==y['a'] for x,y in zip(ev,ev[1:]))
    points=[76]+[120+(ev[i]['a']+ev[i]['b'])//2 for i in SAMPLES[n]]
    sheet=Image.new('RGB',(4*207,3*383))
    draw=ImageDraw.Draw(sheet)
    count=samples=0
    peak=0.
    with av.open(str(file)) as c:
        v=c.streams.video[0];a=c.streams.audio[0]
        assert (v.width,v.height,v.average_rate,a.rate,a.channels)==(1080,1920,24,48000,2)
        assert c.duration==305000000 and v.frames==7320 and a.duration==14640000
        v.codec_context.thread_count=4
        for pkt in c.demux(v,a):
            for f in pkt.decode():
                if isinstance(f,av.AudioFrame):
                    assert f.pts==samples,(samples,f.pts)
                    samples+=f.samples
                    peak=max(peak,float(np.max(abs(f.to_ndarray()))))
                else:
                    assert f.pts*f.time_base*24==count
                    if count in points:
                        i=points.index(count)
                        x,y=i%4*207,i//4*383
                        sheet.paste(f.to_image(width=207,height=368),(x,y))
                        draw.text((x,y+368),f'{count//1440:02}:{count//24%60:02}.{count%24:02}')
                    count+=1
    assert count==7320 and 14640000<=samples<14641024 and .12<peak<1,(count,samples,peak)
    sheet.save(qa/f'verified{n}.jpg',quality=93)
    info=dict(file=file.name,frames=count,audio_samples=samples,peak_db=round(20*np.log10(peak),2),
              speech=len(talks),events=len(ev),sprite_shots=sum(e['shot'] in STAGES for e in ev),
              sha256=hashlib.sha256(file.read_bytes()).hexdigest())
    print(json.dumps(info,ensure_ascii=False),flush=True)
    (work/'verified.json').write_text(json.dumps(info,ensure_ascii=False,indent=2),'utf8')
if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('--work',type=Path,required=True)
    p.add_argument('--live',action='store_true')
    p.add_argument('parts',nargs='*',type=int,default=[3,4,5])
    args=p.parse_args()
    with ThreadPoolExecutor(max_workers=3) as pool:
        list(pool.map(lambda n:check(n,args.work,args.live),args.parts))
