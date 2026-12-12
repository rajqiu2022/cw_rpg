"""Five-second chapter leaders. Keep the reviewed 300-second masters immutable."""
from functools import lru_cache
from pathlib import Path
from math import sin, cos, pi
import argparse
import hashlib
import os
import shutil
import subprocess

import av
import cv2
import imageio_ffmpeg
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from scipy import signal

ROOT=Path(__file__).resolve().parents[3]
ART=ROOT/'game/art'
OUT=ROOT/'output/anime/linxi-motion-comic'
RELEASE=OUT/'正式发布'
FF=imageio_ffmpeg.get_ffmpeg_exe()
TITLES={1:'山道无名人',2:'贴告示的人家',3:'不响的铃铛',4:'狼巢里的货单',5:'左袖上的蓝布'}
NUM='一二三四五'
W,H,FPS,RATE=1080,1920,24,48000
cv2.setNumThreads(2)


def names(n):
    stem=f'云影侠传_第{NUM[n-1]}段_{TITLES[n]}'
    return OUT/f'part0{n}'/(stem+'_五分钟剧情动画修订版.mp4'),RELEASE/(stem+'.mp4')


def ease(x):
    x=max(0,min(1,x))
    return x*x*(3-2*x)


@lru_cache(1)
def scenery():
    bg=np.array(Image.open(ART/'backgrounds/title_mountain_inn_20261124.png').convert('RGB'))
    yy,xx=np.mgrid[:H,:W].astype('f')
    shade=.98-.14*((xx-540)/540)**2-.06*((yy-960)/960)**2
    shade-=.51*np.exp(-((yy-235)/447)**2)
    shade-=.36*np.exp(-((xx-147)/313)**2-((yy-1107)/684)**4)
    shade-=.23*np.clip((yy-1490)/430,0,1)
    shadow=np.float32([9,21,32])
    return bg,shade[:,:,None],shadow*(1-shade[:,:,None])


def glyph(ch,size,font='STXINGKA.TTF',stroke=0):
    f=ImageFont.truetype('C:/Windows/Fonts/'+font,size)
    m=Image.new('L',(size*2,size*2))
    ImageDraw.Draw(m).text((size,size),ch,font=f,anchor='mm',fill=255,stroke_width=stroke)
    return m.crop(m.getbbox())


def centered(layer,mark,x,y):
    layer.paste(mark,(int(x-mark.width/2),int(y-mark.height/2)))


@lru_cache(2)
def plates(n):
    logo=Image.open(ART/'ui/title/title_yunying_brush_20261124.png').convert('RGBA')
    logo=logo.resize((953,318),Image.Resampling.LANCZOS)
    top=Image.new('L',(940,100))
    for k,c in enumerate('第一章第'+NUM[n-1]+'回'):
        centered(top,glyph(c,65,'STLITI.TTF',1),470+(-235,-155,-75,75,155,235)[k],49)
    d=ImageDraw.Draw(top)
    for x,length,r in [(470,0,7),(172,-132,4),(768,132,4)]:
        d.polygon([(x-r,50),(x,50-r),(x+r,50),(x,50+r)],fill=255)
        if length:
            d.line((x,50,x+length,50),fill=203,width=2)
    title=Image.new('L',(212,924))
    count=len(TITLES[n])
    pitch=150 if count==6 else 166
    for k,ch in enumerate(TITLES[n]):
        centered(title,glyph(ch,150 if count==6 else 159,stroke=1),106,86+pitch*k)
    stamp=Image.new('RGBA',(84,135),(167,43,24,246))
    d=ImageDraw.Draw(stamp)
    d.rectangle((4,4,79,130),outline='#f9d7ac',width=2)
    for ch,y in zip('云影',(37,94)):
        m=glyph(ch,55,'STLITI.TTF',1)
        stamp.paste('#ffe7bb',(42-m.width//2,y-m.height//2,42-m.width//2+m.width, y-m.height//2+m.height),m)
    stamp=stamp.rotate(-4,Image.Resampling.BICUBIC,expand=True)
    rng=np.random.default_rng(42)
    def layer(mat,x,y,color,mode):
        mask=np.asarray(mat) if mat.mode=='L' else np.asarray(mat)[:,:,3]
        h,w=mask.shape
        rgb=np.float32(color) if color is not None else np.float32(np.asarray(mat)[:,:,:3])
        a=mask.astype('f')/255
        if mode=='seal':
            a*=rng.uniform(.85,1,a.shape)
            a[rng.random(a.shape)<.034]*=.25
        yy,xx=np.mgrid[:h,:w].astype('f')
        grain=rng.normal(0,1,(h,w)).astype('f')
        fog=cv2.resize(rng.standard_normal((max(3,h//12),max(3,w//13))).astype('f'),(w,h),interpolation=cv2.INTER_CUBIC)
        if mode=='logo':
            delay=.13+.98*(xx+.23*yy+24*fog+9*grain)/(w+.23*h)
        elif mode=='head':
            delay=1.06+.34*np.abs(xx-w*.5)/(w*.5)
        elif mode=='name':
            delay=1.52+.215*np.floor(yy/pitch)+.16*((yy%pitch)+12*fog+4*grain)/pitch
        else:
            delay=3.04
        return x,y,rgb,a,delay
    return [layer(logo,64,129,None,'logo'),layer(top,70,454,(255,221,152),'head'),
            layer(title,93,665,(255,241,201),'name'),
            layer(stamp,152,665+pitch*(count-1)+193,None,'seal')]


def frame(n,t):
    bg,shade,tone=scenery()
    scale=H/bg.shape[0]*(1+.044*ease(t/5))
    cx=1235+14*ease(t/5)
    mat=np.float32([[scale,0,W*.5-cx*scale],[0,scale,H*.5-471*scale]])
    img=cv2.warpAffine(bg,mat,(W,H),flags=cv2.INTER_CUBIC,borderMode=cv2.BORDER_REPLICATE)
    img=img*shade+tone
    # Lanterns breathe against the eaves. Keep the walker and bridge rigid.
    for k,(ax,ay) in enumerate([(1391,302),(1545,330),(1117,413)]):
        x,y=round(540+(ax-cx)*scale),round(960+(ay-471)*scale)
        l,r=max(0,x-126),min(W,x+126)
        if r<=l: continue
        v,u=np.ogrid[-126:126,l-x:r-x]
        heat=np.exp(-(u*u+v*v)/4600)*(.69+.20*sin(t*4.5+k)+.09*sin(7.1*t))
        img[y-126:y+126,l:r]+=heat[:,:,None]*np.float32([55,27,3])
    for i,(x,y,rgb,alpha,delay) in enumerate(plates(n)):
        h,w=alpha.shape
        a=np.clip((t-delay)/(.095 if i==3 else .22),0,1)
        a=alpha*a*a*(3-2*a)
        if i==3 and t<3.04: continue
        if i==3: y-=round(17*(1-ease((t-3.03)/.14)))
        if i==1: y-=round(14*ease((t-.99)/.58))
        if i==2: x+=round(9*(1-ease((t-1.5)/1.3)))
        if i==0:
            glint=np.exp(-((np.arange(w,dtype='f')-w*(t-2.92)/1.05)/70)**2)
            rgb=rgb+glint[None,:,None]*np.array([55,51,31],dtype='f')
        patch=img[y:y+h,x:x+w]
        blur=cv2.GaussianBlur(a,(0,0),5)
        patch*=1-.78*blur[:,:,None]
        patch+=(rgb-patch)*a[:,:,None]
    return np.clip(img*(.68+.32*ease(t/.29))*(1-.78*ease((t-4.56)/.47)),0,255).astype('uint8')


def sound(n):
    music=ART/'audio/bgm/bgm_title_ferry_at_dusk.ogg'
    raw=subprocess.check_output([FF,'-v','error','-i',str(music),'-t','5','-ar','48000',
                                 '-ac','2','-f','f32le','-'])
    x=np.frombuffer(raw,'<f4').copy().reshape(-1,2)
    x*=.074/np.sqrt(np.mean(x*x))
    rng=np.random.default_rng(44)
    def lay(t,s,pan=.5):
        a=round(t*RATE)
        x[a:a+len(s)]+=s[:,None]*np.sqrt([1-pan,pan])
    def brush(t,d,vol,low,high,pan):
        u=np.arange(round(d*RATE))/RATE
        f=signal.butter(2,[low,high],fs=RATE,btype='bandpass',output='sos')
        grain=signal.sosfilt(f,rng.normal(size=len(u)))
        weight=np.sin(pi*u/d)**1.6*(.84+.11*np.sin(89*u)+.05*np.sin(221*u))
        lay(t,vol*weight*grain/np.std(grain),pan)
    brush(.055,.66,.026,130,1720,.28)
    brush(.51,.59,.023,250,2520,.68)
    # Soft bronze overtone at the chapter rule.
    u=np.arange(RATE*2)/RATE
    tone=sum(g*np.sin(2*pi*f*u)*np.exp(-u*k) for f,g,k in
             [(879,.055,2.9),(1766,.016,4.7),(2314,.014,5.6),(3530,.006,8)])
    lay(1.09,tone*(1-np.exp(-u*320)),.62)
    for k in range(len(TITLES[n])):
        brush(1.52+.215*k,.18,.013 if k%2==0 else .01,620,3800,.31)
    # A low wooden contact with a short slap and room return.
    u=np.arange(RATE//2)/RATE
    knock=(.23*np.sin(2*pi*(128*u+2*u*np.exp(-12*u)))+.10*np.sin(2*pi*298*u)
           +.047*np.sin(2*pi*670*u))*(1-np.exp(-u*880))*np.exp(-u*22)
    lay(3.114,knock,.35)
    brush(3.092,.071,.060,90,2160,.4)
    lay(3.183,knock*.16,.71)
    x[:3800]*=np.linspace(0,1,3800)[:,None]
    x[-35000:]*=np.sin(np.linspace(pi/2,0,35000))[:,None]**2
    x*=min(1,.76/np.max(abs(x)))
    return x.astype('<f4')


def leader(n,work):
    film=work/f'head{n}.mp4'
    args=[FF,'-v','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s','1080x1920','-r','24',
          '-i','-','-vf','setsar=1,format=yuv420p','-c:v','libx264','-threads','6',
          '-preset','veryfast','-crf','16','-an',str(film)]
    with subprocess.Popen(args,stdin=subprocess.PIPE) as p:
        for j in range(120):
            p.stdin.write(frame(n,j/FPS).tobytes())
    if p.returncode: raise RuntimeError(p.returncode)
    music=work/f'head{n}.m4a'
    # 240000 samples aren't an integer number of AAC blocks. Use a 640-sample
    # initial edit instead of 1024, preserving the master's complete preroll.
    subprocess.run([FF,'-v','error','-y','-f','f32le','-ar','48000','-ac','2','-i','-',
                    '-c:a','aac','-b:a','224k',str(music)],input=sound(n)[384:].tobytes(),check=True)
    print('head rendered',n,flush=True)


def join(n,work):
    source,release=names(n)
    target=work/release.name
    with av.open(str(source)) as body, av.open(str(work/f'head{n}.mp4')) as head, \
         av.open(str(work/f'head{n}.m4a')) as audio, \
         av.open(str(target),'w',options={'movflags':'+faststart','movie_timescale':'48000',
                                         'video_track_timescale':'12288'}) as out:
        inputs=[head.streams.video[0],audio.streams.audio[0]]
        streams=[out.add_stream_from_template(s) for s in body.streams]
        for s,orig in zip(streams,body.streams):
            s.time_base=orig.time_base
        for s,orig in zip(inputs,body.streams):
            assert s.time_base==orig.time_base
            assert s.codec_context.extradata==orig.codec_context.extradata,(s.codec_context.extradata,orig.codec_context.extradata)
        counts=[0,0]
        def write(p,idx,offset):
            p.pts+=offset
            p.dts+=offset
            p.stream=streams[idx]
            out.mux(p)
            counts[idx]+=1
        for p in head.demux(video=0):
            if p.size: write(p,0,0)
        for p in audio.demux(audio=0):
            if p.size and counts[1]<234: write(p,1,384)
        assert counts==[120,234],counts
        for p in body.demux():
            if p.size: write(p,p.stream.index,int(5/p.time_base))
    print('joined',counts,flush=True)
    verify(source,target)


def verify(src,path):
    with av.open(str(path)) as c:
        print('duration',c.duration,[(s.frames,s.duration,s.start_time,s.time_base) for s in c.streams])
        assert c.duration==305000000
        assert c.streams.video[0].frames==7320 and c.streams.audio[0].duration==305*48000
    # Compare every compressed packet, including PTS/DTS and audio priming.
    def digest(file,skip,shift):
        hashes=[hashlib.sha256(),hashlib.sha256()]
        with av.open(str(file)) as c:
            for p in c.demux():
                if not p.size: continue
                i=p.stream.index
                if skip[i]>0:
                    skip[i]-=1
                    continue
                delta=int(shift/p.time_base)
                hashes[i].update(str((p.pts-delta,p.dts-delta,p.duration,p.size)).encode())
                hashes[i].update(bytes(p))
        return [h.hexdigest() for h in hashes]
    before=digest(src,[0,0],0)
    after=digest(path,[120,234],5)
    assert before==after,(before,after)
    print('body packets match',before,flush=True)


def publish(work,parts=None):
    # Stage and check both files before updating the two canonical filenames.
    RELEASE.mkdir(exist_ok=True)
    prepared=[]
    parts=list(parts or TITLES)
    for n in parts:
        master,dest=names(n)
        film=work/dest.name
        verify(master,film)
        tmp=OUT/(dest.stem+'.staged.mp4')
        shutil.copyfile(film,tmp)
        assert tmp.read_bytes()==film.read_bytes()
        prepared.append((tmp,dest))
    for tmp,dest in prepared:
        os.replace(tmp,dest)
    if not {1,2}.issubset(parts):
        return
    preview=OUT/'云影侠传_两回片头连播.mp4'
    subprocess.run([FF,'-v','error','-y','-t','5','-i',str(names(1)[1]),
                    '-t','5','-i',str(names(2)[1]),'-filter_complex',
                    '[0:v][0:a][1:v][1:a]concat=n=2:v=1:a=1[v][a]',
                    '-map','[v]','-map','[a]','-c:v','libx264','-threads','6','-preset','veryfast',
                    '-crf','15','-c:a','aac','-b:a','224k','-movflags','+faststart',str(preview)],check=True)
    with av.open(str(preview)) as c:
        assert c.streams.video[0].frames==240 and c.duration==10000000


if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('--work',type=Path,required=True)
    parser.add_argument('--reuse',action='store_true')
    parser.add_argument('--publish',action='store_true')
    parser.add_argument('--part',type=int,choices=TITLES)
    args=parser.parse_args()
    args.work.mkdir(parents=True,exist_ok=True)
    for n in ([args.part] if args.part else TITLES):
        if not args.reuse: leader(n,args.work)
        join(n,args.work)
    if args.publish:
        publish(args.work,[args.part] if args.part else TITLES)

