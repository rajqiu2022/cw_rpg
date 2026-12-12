"""Yunying | The knock. GPU-rendered animated short, 24 fps."""
from motion import *
from town import town,breeze
from render import Render
import cv2,subprocess,imageio_ffmpeg,time,shutil
from PIL import Image,ImageDraw
from scipy.ndimage import gaussian_filter1d
BASE=HERE.parent
SRC=Path('G:/YunYing-QA/linxi-3-5/part03')
OUT=BASE.parents[2]/'output/anime/linxi-motion-comic/3D样片'
TOTAL=912
marks=json.loads((SRC/'edit.json').read_text('utf8'))[:9]
def sync():
 levels={k:np.zeros(TOTAL) for k in 'GTQI'}
 for e in marks:
  if not e['line']:continue
  with wave.open(str(BASE/f'sequel/voices/3-{e["i"]:03}.wav')) as f:
   x=np.frombuffer(f.readframes(f.getnframes()),'<i2').astype(F)/32768
  live=np.flatnonzero(abs(x)>.008)
  y=x[max(0,live[0]-850):live[-1]+1500]
  rms=np.sqrt(np.mean(np.pad(y,(0,(-len(y))%1000)).reshape(-1,1000)**2,axis=1))
  amp=np.clip((rms/np.percentile(rms,86)-.083)*.93,0,1)
  levels[e['role']][e['at']:e['at']+len(rms)]=gaussian_filter1d(amp,.56)
 return levels
levels=sync()
def camera(j,t,heads):
 if j<47:
  u=ease(j,-5,61)
  return v(-.45+.33*u,2.61-.53*u,7.83-.58*u),v(-.07,1.31-.17*u,2.31-.86*u),80-8*u,.37
 if j<88:
  u=ease(j,42,95)
  return v(-.078-.164*u,1.26+.21*u,2.674-.427*u),v(-.184-.247*u,1.15+.068*u,.06+.44*u),52,.64
 if j<183:
  u=ease(j,79,194)
  return v(.034-.28*u,1.61-.1*u,1.849-.042*u),v(-.465,1.389,.52),52-2.*u,1.19
 if j<271:
  u=ease(j,171,281)
  return v(-.923+.483*u,1.59-.094*u,.91+.025*u),v(-.20,1.37,2.21),51,1.47
 if j<351:
  u=ease(j,257,355)
  return v(.024+.567*u,1.58,1.86-.08*u),v(-.425,1.399,.54),49-4*u,1.08
 if j<416:
  u=ease(j,331,430)
  return v(-.024+.014*u,2.136+.145*u,.407+.274*u),v(-.122,1.114,2.59),107+10*u,.42
 if j<486:
  u=ease(j,404,495)
  return v(-1.56+.39*u,4.53+.21*u,5.865-.182*u),v(-.23,1.144,1.87),68,.52
 if j<586:
  u=ease(j,476,601)
  return v(-.117+.25*u,1.607-.148*u,.932-.033*u),v(.927,1.31,2.084),51-1.*u,1.45
 if j<697:
  u=ease(j,573,706)
  return v(.648-.626*u,1.62-.11*u,1.987-.176*u),v(-.452,1.291,.56),46+9*u,.88
 if j<752:
  u=ease(j,689,765)
  return v(-1.635-.273*u,1.45-.09*u,.419),v(-1.812-.117*u,1.28-.085*u,1.32),66+3*u,1.05
 if j>=828:
  u=ease(j,819,909)
  return v(-1.967+.294*u,1.274+.196*u,.417),v(-1.798,1.195+.068*u,1.475),64-10*u,1.08
 u=ease(j,749,837)
 return v(-2.511+.195*u,.467-.16*u,2.03-.126*u),v(-2.058,.103,1.277),43-7*u,1.09
def setup(w=432,h=768):
 town()
 for k in 'GTQI':body(k)
 return Render(w,h)
def frame(r,j):
 t=j/24
 breeze(t)
 heads={k:pose(k,t,levels[k][j]) for k in 'GTQI'}
 # Switch off reverse-angle foreground cast outside the shot.
 hide=('G' if 47<=j<183 or 271<=j<351 or 586<=j<697 else 'I' if 183<=j<271 or 351<=j<416 or 486<=j<586 else '')
 if hide:
  for name in names:
   if name.startswith(hide):matrices[names[name]]=trans(0,-80,0)
 return r.draw(t,camera(j,t,heads))
def contact(points,name='cut',cols=5,wide=198):
 r=setup()
 hh=round(wide*16/9)
 out=Image.new('RGB',(wide*cols,(hh+17)*((len(points)+cols-1)//cols)))
 d=ImageDraw.Draw(out)
 for i,j in enumerate(points):
  x,y=i%cols*wide,i//cols*(hh+17)
  out.paste(Image.fromarray(frame(r,j)).resize((wide,hh)),(x,y));d.text((x,y+hh),f'{j}     {j/24:.2f}s')
 out.save(QA/(name+'.jpg'),quality=93)


def mix():
 # Reuse the actual dialogue and score, with a new door hinge, steps and a plucked cue.
 from scipy.signal import butter,sosfilt
 rate=48000
 y=np.zeros((TOTAL*2000,2),'f')
 y[:897*2000]=np.fromfile(SRC/'mix.f32',dtype='<f4',count=897*4000).reshape(-1,2)
 y[885*2000:897*2000]*=np.linspace(1,0,24000)[:,None]
 rng=np.random.default_rng(217)
 def layer(x,start,pan=.5):
  a=int(rate*start);n=min(len(x),len(y)-a)
  if a>=0 and n>0:y[a:a+n]+=x[:n,None]*np.sqrt([1-pan,pan])
 def noise(t,f1,f2):
  a=sosfilt(butter(2,[f1,f2],fs=rate,output='sos',btype='bandpass'),rng.normal(size=len(t)))
  return a/a.std()
 def line(d):return np.arange(int(d*rate))/rate
 t=line(.28)
 for n,(start,dt,count,g) in enumerate([(.1,.46,5,.046),(.22,.47,6,.038),(.12,.44,6,.026),(3.04,.625,2,.059),(26.91,.51,4,.035)]):
  for j in range(count):
   sample=(.52*noise(t,58,350)+.28*noise(t,780,3220)+np.sin(t*2*pi*rng.uniform(98,156)))*np.exp(-t*24)*np.minimum(1,t*270)*g
   layer(sample,start+j*dt,[.52,.33,.71,.48,.36][n])
 t=line(1.46);en=np.sin(np.pi*t/1.46)**1.2
 layer((.014*noise(t,155,770)+.024*np.sin(2*pi*(193*t+39*t*t+np.sin(t*19)*.84))*(.87+.13*np.sin(t*73)))*en,1.797,.39)
 t=line(2.7)
 for start,pitch,g in [(17.41,293.66,.026),(18.29,220,.024),(19.17,196,.024),(31.47,659.25,.038),(31.68,987.77,.016),(36.97,329.63,.046),(37.23,659.25,.026)]:
  x=sum(np.sin(2*pi*t*(pitch*k+(.5 if k==2 else 0)))*np.exp(-(2+k)*t)/k for k in [1,2,3,5])
  layer(x*np.minimum(1,400*t)*g,start,.59)
 t=line(TOTAL/24)
 layer(noise(t,145,995)*.0019*(1+.4*np.sin(t*1.35)),0,.56)
 y[-17300:]*=np.linspace(1,0,17300)[:,None]
 y*=min(1,.86/np.max(np.abs(y)))
 y.tofile(QA/'inn.f32')
def subtitles():
 shutil.copytree(SRC/'fonts',QA/'fonts',dirs_exist_ok=True)
 ls=(SRC/'words.ass').read_text('utf-8-sig').splitlines()[:30]
 assert '院里' in ls[-2]
 ls[15]=ls[15].replace('竹尾村　·　旧客栈后巷','竹尾村　·　旧客栈后巷').replace('0:00:02.75','0:00:01.94')
 (QA/'words.ass').write_text('\n'.join(ls)+'\n','utf8')
def make(setup=setup,frame=frame,destination='inn.mp4'):
 mix();subtitles()
 start=time.monotonic()
 r=setup(1440,2560)
 args=[imageio_ffmpeg.get_ffmpeg_exe(),'-v','error','-y','-filter_threads','3','-f','rawvideo','-pix_fmt','rgb24','-s','1440x2560','-r','24','-i','-','-f','f32le','-ar','48000','-ac','2','-i','inn.f32','-vf','scale=1080:1920:flags=lanczos,setsar=1,ass=words.ass:fontsdir=fonts,fade=t=in:s=0:n=6,fade=t=out:s=895:n=17,format=yuv420p','-c:v','libx264','-threads','8','-crf','15','-preset','fast','-c:a','aac','-b:a','224k','-movflags','+faststart','inn.mp4']
 args[-1]=destination
 with subprocess.Popen(args,cwd=QA,stdin=subprocess.PIPE) as proc:
  for j in range(TOTAL):
   img=frame(r,j)
   proc.stdin.write(memoryview(img))
   if j%120==0:print(j,round(time.monotonic()-start,1),flush=True)
 if proc.returncode:raise RuntimeError(proc.returncode)
 print('output',round(time.monotonic()-start,1),flush=True)
if __name__=='__main__':make()

