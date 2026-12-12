"""Decode the combined release; check the join against both original videos and audio."""
import io,json,re,subprocess
import numpy as np
from PIL import Image
from prologue import OUT,ORIGINAL,FILM,INTRO,OLD,FF,FPS,RATE,parse

def call(args):
    return subprocess.check_output([FF,'-v','error',*map(str,args)])
def frames(path,frame,count):
    return call(['-i',path,'-vf',f"select=between(n\\,{frame}\\,{frame+count-1}),scale=180:320",'-frames:v',count,'-fps_mode','passthrough','-f','rawvideo','-pix_fmt','rgb24','-'])
def sound(path,t):
    data=call(['-ss',str(t),'-i',path,'-t',1,'-vn','-ar',RATE,'-ac',1,'-f','f32le','-'])
    return np.frombuffer(data,'<f4')
m=json.loads((OUT/'剪辑点.json').read_text());n=m['prelude_frames'];s=n/FPS
r=subprocess.run([FF,'-hide_banner','-nostats','-xerror','-i',str(FILM),'-vf','blackdetect=d=0.4:pix_th=0.06','-af','ebur128=peak=true','-f','null','-'],stderr=subprocess.PIPE,check=True)
log=r.stderr.decode('utf8','replace')
assert '1080x1920' in log and '24 fps' in log and re.search(r'Audio: aac.*48000 Hz, stereo',log)
assert 'black_start:' not in log and re.search(rf'frame=\s*{n+4380}\b',log)
assert frames(INTRO,n-4,4)+frames(OLD,0,4)==frames(FILM,n-4,8)
correlations=[]
for src,a,b in [(INTRO,s-1.2,s-1.2),(OLD,.15,s+.15),(OLD,5,s+5),(OLD,180,s+180)]:
    x=sound(src,a);y=sound(FILM,b);c=float(np.corrcoef(x,y)[0,1]);assert c>.97,c;correlations.append(round(c,4))
pre=parse(OUT/'江湖风声.srt');both=parse(OUT/'第一集_含序幕.srt');base=parse(ORIGINAL/'山道无名人.srt')
assert both[:len(pre)]==pre and len(both)==len(pre)+len(base)
for (a,b,c),(i,j,k) in zip(both[len(pre):],base):
    assert c==k and abs(a-i-s)<.0011 and abs(b-j-s)<.0011
times=[(t+.5*k)/FPS for _,t,k in m['shots']]+[s+1,s+5]
sheet=Image.new('RGB',(900,960))
for i,t in enumerate(times):
    jpg=call(['-ss',str(t),'-i',FILM,'-frames:v','1','-vf','scale=180:320','-f','image2pipe','-vcodec','mjpeg','-'])
    sheet.paste(Image.open(io.BytesIO(jpg)),(i%5*180,i//5*320))
sheet.save(OUT/'剪辑抽帧.jpg',quality=92)
report=dict(total_frames=n+4380,prelude_seconds=s,episode_seconds=182.5,audio_correlation=correlations,join_frames_match=8,subtitle_cues=len(both),black_runs_over_400ms=0)
(OUT/'核验.json').write_text(json.dumps(report,indent=2),'utf8');print(report)
