"""Render the independent series prelude and prepend it without re-encoding episode pictures."""
import argparse, concurrent.futures, io, json, math, re, shutil, subprocess, wave
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance, ImageOps
from render import ART,HERE,ROOT,W,H,FF,FPS,RATE,OUT as ORIGINAL, full,picture,cut,layer,letter,pcm,srtclk,clk

OUT=ROOT/'output/anime/linxi_series_ep01_prologue'
INTRO=OUT/'序幕_江湖风声.mp4'
FILM=OUT/'云影侠传_第一集_含序幕.mp4'
OLD=ORIGINAL/'云影侠传_第一集_山道无名人.mp4'
CIN=ART/'cutscenes'; OP=CIN/'opening_intro'; STORY=CIN/'story_cinematics'
schools=dict(wudang='v1',huashan='v1',gufeng='v2',lingyue='v2',mingwu='v2')
def run(args,cwd):
    subprocess.run([FF,'-hide_banner','-loglevel','error','-y',*map(str,args)],cwd=cwd,check=True)

def art(key,title):
    if key in schools:
        # One continuous illustrated gazetteer: the actual five world-map compounds,
        # kept whole against a desaturated mountain wash rather than zooming into a roof.
        im=full(OP/'intro_01_five_sects.jpg',(.55,.5)).filter(ImageFilter.GaussianBlur(9))
        im=ImageOps.colorize(ImageOps.grayscale(im),'#414f47','#d6c39c')
        im=Image.blend(im,Image.new('RGB',im.size,'#c6bb9e'),.54)
        pic=cut(ART/'maps/world_map_v15/entities'/f'sect_{key}_compound_{schools[key]}.png')
        layer(im,pic,.50,.655,.44,.91)
        d=ImageDraw.Draw(im); letter(d,W*.50,H*.15,'江 湖 山 门 志',39,'#43463b')
        for i,c in enumerate(title):letter(d,W*.50+(i-(len(title)-1)/2)*108,H*.246,c,89,'#25372e')
        d.line((W*.405,H*.291,W*.595,H*.291),fill='#8f674e',width=3)
    elif key in ['master','boy','yard','village']:
        im=picture('yard' if key in ['master','yard'] else 'village',
                   {'master':'master','boy':'smile','yard':'lesson','village':'plain'}[key])
        if key in ['master','boy']:
            d=ImageDraw.Draw(im)
            for i,c in enumerate(title):letter(d,W*.125,H*.205+i*68,c,56,'#f7dfb0')
    else:
        src,fx={'mountains':(OP/'intro_01_five_sects.jpg',.39),'letters':(STORY/'m3_02.jpg',.61),
                'ferry':(STORY/'s4_02.jpg',.66),'rumour':(OP/'intro_02_dark_conspiracy.jpg',.48)}[key]
        im=full(src,(fx,.5))
    # Leave a consistent readable lower field without boxing in the illustrations.
    y=np.linspace(0,1,H); fade=1-.65*np.clip((y-.66)/.29,0,1)
    return Image.fromarray((np.asarray(im)*fade[:,None,None]).astype('uint8'))

def fmtsec(s):
    h,m,sec=s.replace(',','.').split(':');return int(h)*3600+int(m)*60+float(sec)
def srt(path,cues):
    path.write_text('\n\n'.join(f'{n}\n{srtclk(a)} --> {srtclk(b)}\n{txt}' for n,(a,b,txt) in enumerate(cues,1))+'\n','utf-8-sig')
def parse(path):
    out=[]
    for block in path.read_text('utf-8-sig').strip().split('\n\n'):
        _,times,*txt=block.splitlines();a,b=times.split(' --> ');out.append((fmtsec(a),fmtsec(b),'\n'.join(txt)))
    return out
def chunks(text,limit=16):
    out=[];now=''
    for phrase in re.findall(r'[^，、：。？！]+[，、：。？！]*',text):
        if len(now)+len(phrase)>limit and now:out.append(now);now=''
        now+=phrase
    if now:out.append(now)
    return out

def render(work):
    work.mkdir(parents=True,exist_ok=True);OUT.mkdir(parents=True,exist_ok=True)
    cfg=HERE/'prologue.json';rows=json.loads(cfg.read_text('utf8'))
    subprocess.run(['pwsh','-NoProfile','-File',str(HERE/'prologue_voice.ps1'),'-Edit',str(cfg),'-Work',str(work)],check=True)
    sounds=[];jobs=[];cues=[];marks=[];cursor=0
    for index,(key,title,text) in enumerate(rows):
        a=pcm(work/(key+'.wav'));energy=np.max(np.abs(a),axis=1);pos=np.flatnonzero(energy>.003)
        a=a[max(0,pos[0]-2400):pos[-1]+2400]; duration=len(a)/RATE
        lead=.65 if not index else .18;tail=.88 if key=='yard' else .36
        frames=math.ceil((lead+duration+tail)*FPS); start=cursor/FPS
        sounds.append((start+lead,a));marks.append([key,cursor,frames])
        parts=chunks(text);elapsed=0;t0=0
        # Snap subtitle changes to a nearby speech trough, not the midpoint of a syllable.
        e=np.array([np.mean(np.abs(a[i:i+960])) for i in range(0,len(a),960)])
        for j,bit in enumerate(parts):
            elapsed+=len(bit);approx=duration*elapsed/len(text)
            if j==len(parts)-1:t1=duration
            else:
                lo=max(round((t0+.25)*50),round((approx-.28)*50));hi=min(len(e),round((approx+.28)*50)+1)
                t1=(lo+int(np.argmin(e[lo:hi])))/50 if hi>lo else approx
            cues.append((start+lead+t0,start+lead+t1,bit));t0=t1
        art(key,title).save(work/f'{key}.jpg',quality=96)
        jobs.append((key,frames,index));cursor+=frames
    sec=cursor/FPS
    def enc(job):
        key,n,i=job;z=f'1.065-0.06*on/{n}' if i%2 else f'1+0.065*on/{n}'
        vf=f"scale=1620:2880,zoompan=z='{z}':x='(iw-iw/zoom)*0.5':y='(ih-ih/zoom)*0.45':d={n}:s=1080x1920:fps=24,setsar=1,format=yuv420p"
        run(['-i',key+'.jpg','-vf',vf,'-frames:v',n,'-filter_threads',1,'-c:v','libx264','-threads',3,'-preset','ultrafast','-crf',16,key+'.mp4'],work)
    with concurrent.futures.ThreadPoolExecutor(4) as ex:list(ex.map(enc,jobs))
    sound=np.zeros((cursor*(RATE//FPS),2),'float32')
    def mix(at,data,level):
        i=round(at*RATE); a=data[:len(sound)-i]; sound[i:i+len(a)]+=a*level/max(.001,np.sqrt((a*a).mean()))
    def music(track,a,b):
        n=round((b-a)*RATE);p=pcm(ART/'audio/bgm/wuxia_20261011'/f'{track}.ogg')
        v=np.tile(p,(math.ceil(n/len(p)),1))[:n].copy();fade=min(n//2,RATE*2)
        v[:fade]*=np.linspace(0,1,fade)[:,None];v[-fade:]*=np.linspace(1,0,fade)[:,None];mix(a,v,.036)
    t={k:f/FPS for k,f,n in marks}
    music('exploration_journey',0,t['letters']+.65);music('story_tension',t['letters']-.6,t['village']+.55)
    music('outskirts_zhuxi_linxi',t['village']-.55,sec)
    for at,a in sounds:mix(at,a,.108)
    with wave.open(str(work/'score.wav'),'wb') as f:
        f.setparams((2,2,RATE,0,'NONE','NONE'));f.writeframes((sound*min(1,.92/max(.001,abs(sound).max()))*32767).astype('<i2').tobytes())
    (work/'edit.txt').write_text(''.join(f"file '{k}.mp4'\n" for k,n,i in jobs),'ascii')
    srt(OUT/'江湖风声.srt',cues)
    header='''[Script Info]
ScriptType: v4.00+
PlayResX: 1080
PlayResY: 1920
WrapStyle: 0
[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Main,Microsoft YaHei,59,&H00F8F6EF,&H0,&H00211C16,&H70000000,0,0,0,0,100,100,1,0,1,3,1,2,54,66,275,1
[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
'''
    (work/'prelude.ass').write_text(header+''.join(f'Dialogue: 0,{clk(a)},{clk(b)},Main,,0,0,0,,{txt}\n' for a,b,txt in cues),'utf-8-sig')
    run(['-f','concat','-safe',0,'-i','edit.txt','-i','score.wav','-vf',
        'ass=prelude.ass',
        '-c:v','libx264','-threads',8,'-preset','veryfast','-crf',19,'-c:a','aac','-b:a','192k','-movflags','+faststart',INTRO],work)
    # Remux just the video streams; timestamp the join by actual frame count, not the AAC tail.
    for name,src in [('head',INTRO),('body',OLD)]:
        run(['-i',src,'-map','0:v:0','-c','copy','-an',name+'.mp4'],work)
    (work/'join.txt').write_text(f"file 'head.mp4'\nduration {sec:.9f}\nfile 'body.mp4'\n",'ascii')
    run(['-f','concat','-safe',0,'-i','join.txt','-i','score.wav','-i',OLD,'-filter_complex',
         '[1:a][2:a]concat=n=2:v=0:a=1[a]','-map','0:v','-map','[a]','-c:v','copy','-c:a','aac','-b:a','192k','-movflags','+faststart',FILM],work)
    srt(OUT/'第一集_含序幕.srt',cues+[(sec+a,sec+b,txt) for a,b,txt in parse(ORIGINAL/'山道无名人.srt')])
    (OUT/'剪辑点.json').write_text(json.dumps(dict(fps=FPS,prelude_frames=cursor,shots=marks),indent=2),'utf8')
    print('INTRO',sec,'TOTAL',sec+182.5,flush=True)
if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('work',type=Path);render(parser.parse_args().work.resolve())
