"""Decode the deliverable, then sample its encoded video, not the source artwork."""
import io,re,subprocess
from PIL import Image,ImageDraw
from render import OUT,FF
movie=next(OUT.glob('*.mp4'))
cmd=[FF,'-hide_banner','-xerror','-nostats','-i',str(movie),'-vf','blackdetect=d=0.4:pix_th=0.06','-af','ebur128=peak=true','-f','null','-']
r=subprocess.run(cmd,stdout=subprocess.DEVNULL,stderr=subprocess.PIPE,encoding='utf8',errors='replace',check=True)
log=r.stderr
fmt=re.search(r'Duration: (\S+),',log).group(1)
assert '1080x1920' in log and '24 fps' in log and re.search(r'Audio: aac.*48000 Hz, stereo',log)
assert not re.search(r'black_start:',log)
assert re.search(r'frame=\s*4380\b',log)
lines=[s for s in log.splitlines() if 'Stream #0:' in s or 'Duration:' in s or 'frame=' in s]
qa='\n'.join(lines[:8])+ '\n'+log[log.rfind('Summary:'):]+'\nFull decode OK; 4380 frames; no black run >= 0.4s.\n'
(OUT/'decode.txt').write_text(qa,'utf8')
times=[2,6.2,11.5,29,58,66,85.8,88.35,97,109,129,140,159.5,170.6,181]
sheet=Image.new('RGB',(230*5,430*3),'#1b2223');d=ImageDraw.Draw(sheet)
for i,t in enumerate(times):
    png=subprocess.check_output([FF,'-v','error','-ss',str(t),'-i',str(movie),'-frames:v','1','-vf','scale=225:400','-f','image2pipe','-vcodec','png','-'])
    x=i%5*230;y=i//5*430;sheet.paste(Image.open(io.BytesIO(png)),(x,y))
    d.text((x+8,y+406),f'{int(t//60):02}:{t%60:04.1f}',fill='#ecd8af')
sheet.save(OUT/'成片抽帧.jpg',quality=90)
print(qa)
