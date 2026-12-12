"""Series-only cut. Reuse shared art / grade; never write to the former deliverables."""
import concurrent.futures,json,math,sys,wave,subprocess
from pathlib import Path
import numpy as np
from dub import SCORE,DEST,HERE,name
sys.path.insert(0,str(HERE.parent))
from prologue import ART,FF,FPS,RATE,OP,STORY,OLD,ORIGINAL,art,full,run,srt,parse,clk,pcm
from render import picture,wrap
insert=DEST/'素材/驿亭收讣信.png'
head=DEST/'江湖风声_沉稳男声版.mp4'; film=DEST/'第一集_山道无名人_沉稳男声版.mp4'
def wav(path,a):
    with wave.open(str(path),'wb') as w:
        w.setparams((2,2,RATE,0,'NONE','NONE'));w.writeframes((np.clip(a,-.98,.98)*32767).astype('<i2').tobytes())
def still(key,title,i):
    if key=='letters' and i in [0,2]:return full(insert,(.53 if i==0 else .62,.55))
    if key=='letters':return full(STORY/'m3_02.jpg',(.60,.5))
    if key=='rumour' and i==0:return full(STORY/'s4_02.jpg',(.37,.5))
    if key=='boy' and i==1:return picture('forge','plain')
    if key=='master' and i==1:return full(OP/'intro_04_cloud_blade.jpg',(.61,.5))
    if key=='yard' and i==1:return picture('road','plain')
    return art(key,title)

def plan_picture(work):
    cues=[];takes=[];shots=[];marks={};f=0
    for key,title,rows in SCORE:
        marks[key]=f/FPS
        for i,row in enumerate(rows):
            txt,rate,pitch,after=row
            a=pcm(name(key,i,row));active=np.flatnonzero(abs(a).max(axis=1)>.002)
            assert len(active)>RATE*.12,(key,i)
            a=a[max(0,active[0]-2200):active[-1]+3600].copy()
            a[:400]*=np.linspace(0,1,400)[:,None];a[-640:]*=np.linspace(1,0,640)[:,None]
            lead=.58 if f==0 else .035
            start=f/FPS+lead; end=start+len(a)/RATE
            cues.append((start,end,txt));takes.append((start,a))
            n=math.ceil((lead+len(a)/RATE+after)*FPS);idx=len(shots)
            # Two opening lines share one uninterrupted moving master shot.
            if i and key in ['mountains','ferry']:
                orig,count=shots[-1];shots[-1]=(orig,count+n)
            else:
                p=f's{idx:02d}';still(key,title,i).save(work/(p+'.jpg'),quality=96);shots.append((p,n))
            f+=n
    return cues,takes,shots,marks,f

def encode_picture(shots,work):
    def enc(job):
        i,(p,n)=job
        z=f'1.06-.05*on/{n}' if i%2 else f'1+.055*on/{n}'
        vf=f"scale=1620:2880,zoompan=z='{z}':x='(iw-iw/zoom)*.51':y='(ih-ih/zoom)*.45':d={n}:s=1080x1920:fps=24,setsar=1,format=yuv420p"
        run(['-i',p+'.jpg','-vf',vf,'-frames:v',n,'-filter_threads',1,'-c:v','libx264','-threads',3,'-preset','ultrafast','-crf',16,p+'.mp4'],work)
    with concurrent.futures.ThreadPoolExecutor(4) as ex:list(ex.map(enc,enumerate(shots)))
    (work/'shots.txt').write_text(''.join(f"file '{p}.mp4'\n" for p,n in shots),'ascii')

def main(WORK):
    WORK.mkdir(parents=True,exist_ok=True)
    cues,takes,shots,marks,f=plan_picture(WORK)
    sound=np.zeros((f*(RATE//FPS),2),'float32')
    for start,a in takes:
        i=round(start*RATE);sound[i:i+len(a)]+=a*(.112/max(.001,np.sqrt(np.mean(a*a))))
    peak=np.max(abs(sound));sound*=min(1,.91/peak)
    wav(DEST/'素材/江湖风声_干声.wav',sound)
    def bg(track,b,e,gain):
        p=pcm(ART/'audio/bgm/wuxia_20261011'/f'{track}.ogg');i=round(b*RATE);n=min(len(sound)-i,round((e-b)*RATE))
        v=np.tile(p,(math.ceil(n/len(p)),1))[:n].copy();g=min(n//2,int(RATE*1.6))
        v[:g]*=np.linspace(0,1,g)[:,None];v[-g:]*=np.linspace(1,0,g)[:,None]
        sound[i:i+n]+=v*gain/max(.001,np.sqrt(np.mean(v*v)))
    sec=f/FPS; bg('exploration_journey',0,marks['letters']+.3,.022);bg('story_tension',marks['letters']-.28,marks['village']+.45,.021)
    bg('outskirts_zhuxi_linxi',marks['village']-.4,sec,.024)
    # Two distant pairs of hoofbeats at the cut to the trail; short hollow impacts, not weapon SFX.
    rng=np.random.default_rng(831);t=np.arange(int(.19*RATE))/RATE
    for j,d in enumerate([0,.15,.44,.61]):
        x=np.sin(2*np.pi*(145*t+7*(1-np.exp(-18*t))))*np.exp(-31*t)+.42*rng.normal(size=len(t))*np.exp(-90*t)
        i=round((sec-.90+d)*RATE);sound[i:i+len(x)]+=x[:,None]*.085*(1-.12*j)*np.array([.77,1])
    wav(WORK/'mix.wav',sound*min(1,.95/np.max(abs(sound))))
    header='''[Script Info]
ScriptType: v4.00+
PlayResX: 1080
PlayResY: 1920
WrapStyle: 2
[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: A,Microsoft YaHei,58,&H00F8F6EF,&H0,&H00211C16,&H70000000,0,0,0,0,100,100,0,0,1,3,1,2,58,64,270,1
[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
'''
    (WORK/'voice.ass').write_text(header+''.join(f'Dialogue: 0,{clk(a)},{clk(b)},A,,0,0,0,,{wrap(txt,16)}\n' for a,b,txt in cues),'utf-8-sig')
    encode_picture(shots,WORK)
    run(['-f','concat','-safe',0,'-i','shots.txt','-i','mix.wav','-vf','ass=voice.ass','-c:v','libx264','-preset','veryfast','-crf',19,'-threads',8,'-c:a','aac','-b:a','192k','-movflags','+faststart',head],WORK)
    for src,out in [(head,'head'),(OLD,'body')]:run(['-i',src,'-map','0:v:0','-c','copy',out+'.mp4'],WORK)
    (WORK/'join.txt').write_text(f"file 'head.mp4'\nduration {sec:.9f}\nfile 'body.mp4'\n",'ascii')
    run(['-f','concat','-safe',0,'-i','join.txt','-i','mix.wav','-i',OLD,'-filter_complex','[1:a][2:a]concat=n=2:v=0:a=1[a]','-map','0:v','-map','[a]','-c:v','copy','-c:a','aac','-b:a','192k','-movflags','+faststart',film],WORK)
    run(['-ss',marks['letters'],'-i',head,'-t',marks['village']-marks['letters'],'-vn','-c:a','libmp3lame','-b:a','192k',DEST/'试听_讣信与传言.mp3'],WORK)
    srt(DEST/'序幕.srt',cues);srt(DEST/'第一集.srt',cues+[(sec+a,sec+b,c) for a,b,c in parse(ORIGINAL/'山道无名人.srt')])
    for src,expected in [(head,f),(film,f+4380)]:
        p=subprocess.run([FF,'-hide_banner','-xerror','-nostats','-i',str(src),'-vf','blackdetect=d=0.4:pix_th=0.06','-af','ebur128=peak=true','-f','null','-'],stderr=subprocess.PIPE,check=True)
        log=p.stderr.decode(errors='replace');import re
        assert re.search(rf'frame=\s*{expected}\b',log) and 'black_start:' not in log
        (WORK/(src.stem+'.log')).write_text(log,'utf8')
    (DEST/'制作记录.json').write_text(json.dumps(dict(voice='zh-CN-YunjianNeural',fps=24,frames=f,shots=marks,full_frames=f+4380,all_decoded=True),ensure_ascii=False,indent=2),'utf8')
    print(f,sec,sec+182.5)
if __name__=='__main__':main(Path(sys.argv[1]).resolve())
