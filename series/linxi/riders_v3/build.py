"""Versioned replacement for the last prologue shot. The backhill discovery in episode 1 stays later."""
import json, math, re, subprocess, sys, wave
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageOps
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from prologue import ROOT,ORIGINAL,OLD,ART,FF,RATE,FPS,pcm,run,parse,srt,clk
from render import wrap
V2=ROOT/'output/anime/linxi_prologue_director_v2'
OUT=ROOT/'output/anime/linxi_prologue_riders_v3'; AS=OUT/'素材'
GROUNDED='--grounded' in sys.argv[2:]
if GROUNDED:
    OUT=OUT.with_name('linxi_prologue_riders_v4');OUT.mkdir(parents=True,exist_ok=True)
WORK=Path(sys.argv[1]).resolve();WORK.mkdir(parents=True,exist_ok=True)
PREV=V2/'江湖风声_沉稳男声版.mp4'
W,H=1080,1920
last=parse(V2/'序幕.srt')[-1]
CUT=round((last[0]-.035)*FPS); START=CUT/FPS; N=166; END=(CUT+N)/FPS
# Entry, traverse time, image height basis, hoof height, coat grade, gallop period, phase.
RIDERS=[(.35,3.85,.81,.606,(.80,.84,.91),.53,.08),
        (1.32,3.75,.99,.658,(.72,.70,.70),.49,.25),
        (2.92,3.53,1.19,.727,(.94,.88,.82),.52,.41)]
def movement(t,i):
    entry,dt,k,y,grade,period,phase=RIDERS[i]
    u=(t-entry)/dt; cx=(-.34+1.68*u)*W
    cyc=((t-entry)/period+phase)%1
    return cx,cyc,(y-.017*u)*H
def render():
    bg=ImageOps.fit(Image.open(AS/'trail.png').convert('RGB'),(W+84,H+84))
    sheet=Image.open(AS/'riders.png').convert('RGBA')
    sprites=[]; contacts=[]
    for entry,dt,k,y,grade,period,phase in RIDERS:
        pack=[]
        for i in range(6):
            x=i%3*512;b=i//3*512
            # Anchor on saddle / trunk, not the changing extremes of the running legs.
            a=np.array(sheet.crop((x,b+86,x+512,b+469)))
            a[:,:,3]=np.clip((a[:,:,3].astype(float)-4)*255/248,0,255)
            a[:,:,:3]=np.clip(a[:,:,:3]*np.array(grade),0,255)
            spr=Image.fromarray(a).resize((round(570*k),round(426*k)),Image.Resampling.LANCZOS);pack.append(spr)
        sprites.append(pack)
        soles=[]
        for spr in pack:
            alpha=np.asarray(spr.getchannel('A'));rows,cols=np.nonzero(alpha>150)
            bottom=int(rows.max()); tip=int(np.median(cols[rows>=bottom-2]))
            soles.append((tip,bottom))
        contacts.append(soles)
    black=Image.new('L',(W,H));d=ImageDraw.Draw(black)
    for row in range(H):d.line((0,row,W,row),fill=int(115*max(0,(row/H-.71)/.29)**1.2))
    shade=Image.new('RGB',(W,H),'#111d27')
    pipe=subprocess.Popen([FF,'-y','-v','error','-f','rawvideo','-pixel_format','rgb24','-video_size','1080x1920','-framerate','24','-i','-','-an','-c:v','libx264','-crf','16','-preset','veryfast','-threads','5','-pix_fmt','yuv420p','pass.mp4'],cwd=WORK,stdin=subprocess.PIPE)
    try:
        for frame in range(N):
            t=frame/FPS;pan=round(80*t/(N/FPS));im=bg.crop((pan,30,pan+W,30+H))
            for i,r in enumerate(RIDERS):
                cx,cyc,ground=movement(t,i); k=r[2]; spr=sprites[i][int(cyc*6)]
                if not -spr.width/2<cx<W+spr.width/2:continue
                sw,sh=int(348*k),int(33*k)
                mask=Image.new('L',(sw,sh));ImageDraw.Draw(mask).ellipse((8,7,sw-8,sh-6),fill=69);mask=mask.filter(ImageFilter.GaussianBlur(5))
                im.paste((46,41,39),(int(cx-sw/2),int(ground-sh/2),int(cx-sw/2)+sw,int(ground-sh/2)+sh),mask)
                # Registration against the contact hoof in each cell; airborne cells lift naturally.
                xx=round(cx-spr.width*.5);yy=round(ground-389*k-4*k*math.sin(cyc*math.tau))
                if GROUNDED:
                    cell=int(cyc*6);toe,sole=contacts[i][cell]
                    # Collected hind contact, driving hind, extension, fore landing,
                    # release and gathered suspension. Do not floor-snap flight frames.
                    lift=(0,0,32,0,18,58)[cell]*k
                    yy=round(ground)-sole-round(lift)+1
                    if not lift:
                        # Pin the supporting toe during its short plant; merge a local dark
                        # wet-earth contact with the lowest opaque hoof pixel.
                        dwell=(cyc*6-cell)/6*r[5]
                        xx-=round(dwell*W*1.68/r[1])
                        hx,hy=xx+toe,round(ground)
                        contact=Image.new('L',(64,16));ImageDraw.Draw(contact).ellipse((7,4,57,12),fill=152)
                        contact=contact.filter(ImageFilter.GaussianBlur(2)).resize((round(54*k),round(12*k)))
                        im.paste((34,30,28),(hx-contact.width//2,hy-contact.height//2,hx-contact.width//2+contact.width,hy-contact.height//2+contact.height),contact)
                im.paste(spr,(xx,yy),spr)
            im=Image.composite(shade,im,black);pipe.stdin.write(im.tobytes())
    finally:pipe.stdin.close()
    assert pipe.wait()==0

def audio_mix():
    old=pcm(PREV);dry=pcm(V2/'素材/江湖风声_干声.wav')
    f=CUT*2000; n=(CUT+N)*2000;a=np.zeros((n,2),'float32')
    a[:f]=old[:f];m=min(len(dry),n);a[f:m]=dry[f:m]
    # Continue the same evening-to-dawn cue, without retaining v2's unrelated baked hoof taps.
    song=pcm(ART/'audio/bgm/wuxia_20261011/outskirts_zhuxi_linxi.ogg')
    onset=round((57.458333333333336-.4)*RATE)
    gain=.024/max(.001,np.sqrt(np.mean(song**2)))
    music=song[(np.arange(n-f)+f-onset)%len(song)]*gain
    music[-RATE:]*=np.linspace(1,0,RATE)[:,None];a[f:]+=music
    fade=4800;a[f:f+fade]=a[f:f+fade]*np.linspace(0,1,fade)[:,None]+old[f:f+fade]*np.linspace(1,0,fade)[:,None]
    sfx=np.zeros_like(a[f-int(.8*RATE):]);offset=f-int(.8*RATE);rng=np.random.default_rng(7243)
    for i,r in enumerate(RIDERS):
        entry,dt,k,_,_,period,phase=r
        for cycle in range(-4,12):
            for beat,force in [(0,.73),(.16,.51),(.39,1),(.54,.79)]:
                t=entry+(cycle+beat-phase)*period
                if not -.80<t<N/FPS-.18:continue
                cx,_,_=movement(t,i);near=math.exp(-((cx/W-.5)/.85)**2)
                u=np.arange(int(.13*RATE))/RATE
                fn=rng.uniform(125,185); x=(np.sin(2*np.pi*(fn*u+1.4*(1-np.exp(-45*u))))*np.exp(-42*u)+.44*rng.normal(size=len(u))*np.exp(-90*u))*(1-np.exp(-900*u))
                pan=np.clip(cx/W,.03,.97);g=np.array([math.sqrt(1-pan),math.sqrt(pan)])
                j=round((t+.8)*RATE);sfx[j:j+len(x)]+=x[:,None]*g*near*force*(.075+.019*i)
    wh=pcm(AS/'Wiehern.ogg');wh=wh/np.max(abs(wh))*.46
    at=round((last[1]+.16)*RATE)-offset
    pan=np.linspace(.42,.82,len(wh));wh=wh*np.stack([np.sqrt(1-pan),np.sqrt(pan)],axis=1)
    wh[:400]*=np.linspace(0,1,400)[:,None];wh[-3500:]*=np.linspace(1,0,3500)[:,None]
    sfx[at:at+len(wh)]+=wh
    sfx[-9600:]*=np.linspace(1,0,9600)[:,None];a[offset:]+=sfx
    with wave.open(str(WORK/'mix.wav'),'wb') as w:
        w.setparams((2,2,RATE,0,'NONE','NONE'));w.writeframes((np.clip(a,-.985,.985)*32767).astype('<i2').tobytes())
def export():
    head=OUT/'江湖风声_山道来骑.mp4';movie=OUT/'第一集_山道无名人_山道来骑.mp4';clip=OUT/'片段_后山来骑.mp4'
    # Only the new moving shot needs the existing final line burned in, at its original timing.
    srt(WORK/'last.srt',[(last[0]-START,last[1]-START,last[2])])
    header='''[Script Info]
ScriptType: v4.00+
PlayResX: 1080
PlayResY: 1920
[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: A,Microsoft YaHei,58,&H00F8F6EF,&H0,&H00211C16,&H70000000,0,0,0,0,100,100,0,0,1,3,1,2,58,64,270,1
[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
'''
    (WORK/'last.ass').write_text(header+f'Dialogue: 0,{clk(last[0]-START)},{clk(last[1]-START)},A,,0,0,0,,{wrap(last[2],16)}\n','utf-8-sig')
    run(['-i',PREV,'-i','pass.mp4','-i','mix.wav','-filter_complex',f'[0:v]trim=end_frame={CUT},setpts=PTS-STARTPTS,setsar=1,format=yuv420p[v];[1:v]ass=last.ass,setsar=1,format=yuv420p[p];[v][p]concat=n=2:v=1:a=0[out]','-map','[out]','-map','2:a','-c:v','libx264','-threads',8,'-crf',18,'-preset','veryfast','-c:a','aac','-b:a','192k','-movflags','+faststart',head],WORK)
    for src,k in [(head,'head'),(OLD,'body')]:run(['-i',src,'-map','0:v','-c','copy',k+'.mp4'],WORK)
    (WORK/'join.txt').write_text(f"file 'head.mp4'\nduration {END:.9f}\nfile 'body.mp4'\n",'ascii')
    run(['-f','concat','-safe',0,'-i','join.txt','-i','mix.wav','-i',OLD,'-filter_complex','[1:a][2:a]concat=n=2:v=0:a=1[a]','-map','0:v','-map','[a]','-c:v','copy','-c:a','aac','-b:a','192k','-movflags','+faststart',movie],WORK)
    run(['-ss',81.8,'-i',movie,'-t',END-81.8+.8,'-c:v','libx264','-preset','veryfast','-crf',18,'-c:a','aac','-b:a','192k','-movflags','+faststart',clip],WORK)
    pre=parse(V2/'序幕.srt');srt(OUT/'第一集.srt',pre+[(END+a,END+b,c) for a,b,c in parse(ORIGINAL/'山道无名人.srt')])
    for src,frames in [(head,CUT+N),(movie,CUT+N+4380)]:
        log=subprocess.run([FF,'-hide_banner','-xerror','-nostats','-i',str(src),'-vf','blackdetect=d=.4','-f','null','-'],stderr=subprocess.PIPE,check=True).stderr.decode(errors='replace')
        assert re.search(rf'frame=\s*{frames}\b',log) and 'black_start:' not in log
    print('cut, result:',START,END,END+182.5)
if __name__=='__main__':render();audio_mix();export()
