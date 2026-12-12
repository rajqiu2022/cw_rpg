"""Linear motion-comic editorial. No game scripts, save slots or branching dialogue are executed."""
import argparse, concurrent.futures, json, math, os, re, subprocess, wave
from pathlib import Path
from functools import lru_cache
import imageio_ffmpeg
import numpy as np
from PIL import Image as I, ImageDraw, ImageFont, ImageFilter, ImageOps, ImageEnhance

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]; ART=ROOT/'game/art'
OUT=ROOT/'output/anime/linxi_series_ep01'
FF=imageio_ffmpeg.get_ffmpeg_exe()
FPS=24; RATE=48000; W,H=1080,1920
P='ch1/ch1_'; L='lin/linxi_companion_shen_qinghe'
voices={k:(P+dialog,name) for ks,dialog,names in [
 ('MY','tutorial_xingfantian',['刑樊天','冷孤云']),('DN','tutorial_duqingshan',['杜青衫','旁白']),
 ('RE','road_corpse',['冷孤云','江湖散兵']),('AB','road_after_battle',['旁白','冷孤云']),
 ('FG','return_to_master',['刑樊天','冷孤云'])] for k,name in zip(ks,names)}
voices.update(Q=(L,'沈青禾'),H=(L,'冷孤云'))
def voice(key):
    who,part=key.partition('@')[0].split('/');folder,name=voices[who]
    if part=='toast':return ART/'audio/voices'/folder/'冷孤云_toast.mp3'
    node,num,typ=(part.split(':')+['01','dialog'])[:3] if ':' not in part else (part.split(':')+['dialog'])[:3]
    return ART/'audio/voices'/folder/f'{name}_{node}_seg{num}_{typ}.mp3'
def pcm(path):
    cmd=[FF,'-v','error','-i',str(path),'-f','f32le','-ac','2','-ar',str(RATE),'pipe:1']
    return np.frombuffer(subprocess.check_output(cmd),'<f4').reshape(-1,2)
def wrap(s,limit=19):
    # Prefer punctuation to a break in the middle of someone's name.
    if len(s)<=limit:return s
    ends=[i+1 for i,c in enumerate(s[:limit]) if c in '，。？！、；' and i>limit//2]
    cut=ends[-1] if ends else limit
    return s[:cut]+r'\N'+wrap(s[cut:],limit)
def clk(t):
    n=round(t*100);return f'{n//360000}:{n//6000%60:02}:{n//100%60:02}.{n%100:02}'
def srtclk(t):
    n=round(t*1000);return f'{n//3600000:02}:{n//60000%60:02}:{n//1000%60:02},{n%1000:03}'
def plan():
    shots=[]; subs=[]; start=0
    for group,bg,shot,key,pause,text in json.loads((HERE/'episode01.json').read_text('utf8')):
        a=pcm(voice(key)) if key else None
        if '@' in key:
            begin,end=key.split('@')[1].split(',')
            a=a[round(float(begin)*RATE):round(float(end)*RATE) if end else None]
        speech=len(a)/RATE if key else pause
        secs=speech+(.19 if key else 0)+(.38 if key else 0)
        frames=math.ceil(secs*FPS)
        shots.append(dict(group=group,bg=bg,shot=shot,key=key,frames=frames,start=start,seconds=frames/FPS,raw=a))
        if text and shot not in ['wide','end']:
            bits=text.split('|'); weights=[max(4,len(x.rstrip('。，？！——'))) for x in bits];t=start+(.14 if key else 0)
            for bit,w in zip(bits,weights):
                end=t+speech*w/sum(weights)
                subs.append((t,end,bit,voices[key[0]][1] if key else ('冷孤云' if shot=='smile' else '')))
                t=end
        start+=frames/FPS
    return shots,subs

@lru_cache(maxsize=40)
def rgba(path):
    with I.open(path) as f:return f.convert('RGBA')
def cut(path,region=None):
    im=rgba(str(path));im=im.crop(region) if region else im
    return im.crop(im.getchannel('A').getbbox())
def layer(base,im,cx,bottom,height,maxw=1.36):
    ratio=min(height*H/im.height,maxw*W/im.width); sz=tuple(max(1,round(i*ratio)) for i in im.size)
    im=im.resize(sz,I.Resampling.LANCZOS);base.paste(im,(round(W*cx-sz[0]*.5),round(H*bottom-sz[1])),im)
def full(path,pos=(.5,.5)):
    return ImageOps.fit(rgba(str(path)).convert('RGB'),(W,H),method=I.Resampling.LANCZOS,centering=pos)
def letter(d,x,y,s,size,color,anchor='mm'):
    font=ImageFont.truetype(str(ART/'fonts/LXGWWenKaiLite-Regular.ttf'),size)
    d.text((x,y),s,font=font,fill=color,anchor=anchor,stroke_width=1,stroke_fill='#35362f')
def lens(img,zoom,x,y):
    w,h=img.size;ww=w/zoom;hh=h/zoom
    return img.crop((round((w-ww)*x),round((h-hh)*y),round((w-ww)*x+ww),round((h-hh)*y+hh))).resize((W,H),I.Resampling.LANCZOS)
def shadows(im,feet):
    mask=I.new('RGBA',im.size);d=ImageDraw.Draw(mask)
    for x,y,rx in feet:d.ellipse(((x-rx)*W,(y-.009)*H,(x+rx)*W,(y+.009)*H),fill=(22,19,16,83))
    mask=mask.filter(ImageFilter.GaussianBlur(7));im.paste(mask,(0,0),mask)
def picture(bg,kind,phase=0):
    if kind in ['iron','smith']:bg='forge'
    plate=HERE/'plates'/f'{bg}.png'; pos={'forge':.50,'gate':.74,'road':.41,'yard':.53,'bend':.65,'lane':.48,'village':.59}[bg]
    im=full(plate,(pos,.5))
    hero=ART/'characters/hero_dialogue'; master=ART/'characters/dialog_busts_hd/xing_fantian.png'
    q=ART/'characters/companion_dialogue/shen_qinghe'; atlas=ART/'characters/dialog_busts_hd/village.png'
    inserts=HERE/'inserts';thug=ART/'sprites/battle/linxi_spearmen/thug_lone'
    old=ART/'cutscenes/anime_evidence_20261208'
    if kind in ['sword','ribbon','knot','end','insert']:
        p={'sword':inserts/'sword.png','ribbon':inserts/'ribbon.png','knot':inserts/'ribbon.png','end':inserts/'ribbon.png','insert':inserts/'sword.png'}[kind]
        im=full(p)
        if kind=='knot':im=lens(im,1.56,.49,.91)
        if kind=='insert':im=lens(im,1.54,.38,.77)
    elif kind=='action':
        # A genuine two-shot after the hilt insert; neither body nor blade is mirrored.
        shadows(im,[(.29,.696,.12),(.79,.69,.11)])
        layer(im,cut(inserts/'duel.png'),.50,.70,.39,.96)
        if phase in [1,2]:
            c=627;v=ART/'battle_vfx/vfx_linxi_sword_one_4frame_v1.png'
            fx=cut(v,(phase%2*c,phase//2*c,(phase%2+1)*c,(phase//2+1)*c))
            layer(im,fx,.60,.62,.13,.30)
    elif kind=='worry':
        # The lower crop must continue below frame: no floating half-bodies.
        im=ImageEnhance.Brightness(im.filter(ImageFilter.GaussianBlur(10))).enhance(.76)
        layer(im,cut(inserts/'shoulder.png'),.50,1.035,.66,1.68)
    elif kind=='bandit':
        im=im.filter(ImageFilter.GaussianBlur(7))
        pic=cut(thug/'ready_01.png')
        # Tight upper-body reverse shot, built on the current road.
        pic=pic.crop((0,0,pic.width,round(pic.height*.64)))
        layer(im,pic,.49,1.01,.83,1.8)
    elif kind in ['corpse','corpseClose']:
        im=lens(im,1.65 if kind=='corpseClose' else 1.16,.45,.63)
    elif kind in ['lesson','lessonDetail','practice']:
        # Keep the adult scale and baseline in one group; animation cells are cropped to visible pixels.
        im=ImageEnhance.Brightness(im.filter(ImageFilter.GaussianBlur(2))).enhance(.83)
        if kind=='practice':
            a=ART/'characters/linxi_breathing_lesson.png';ix=phase%4
            spr=cut(a,(ix%2*627,ix//2*627,(ix%2+1)*627,(ix//2+1)*627))
            layer(im,spr,.52,.78,.36)
        else:
            shadows(im,[(.26,.778,.14),(.74,.778,.14)])
            spr=cut(inserts/'lesson.png');layer(im,spr,.50,.78,.52,.96)
            if kind=='lessonDetail':im=lens(im,1.49,.48,.55)
    elif kind in ['boy','sheep','smile','master','masterTight','smith','qing','worry']:
        im=ImageEnhance.Brightness(im.filter(ImageFilter.GaussianBlur(9))).enhance(.72)
        path={'boy':hero/'lend_hand.png','sheep':hero/'easy_smile.png','smile':hero/'easy_smile.png','master':master,'masterTight':master,'smith':atlas,'qing':q/'attentive.png'}[kind]
        spr=cut(path,(6,8,621,619) if kind=='smith' else None)
        if kind in ['master','masterTight']:spr=ImageOps.mirror(spr)
        wide=kind in ['qing','worry','smith'];layer(im,spr,.52 if kind in ['master','masterTight','worry'] else .48,1.095 if not wide else 1.04,.91 if not wide else .78,1.65)
        if kind=='masterTight':im=lens(im,1.17,.49,.27)
    elif kind in ['iron','grave','pass','fallen','gourd']:
        if kind=='iron':im=lens(im,1.32,.59,.30)
        im=ImageEnhance.Brightness(im.filter(ImageFilter.GaussianBlur(3 if kind in ['grave','fallen'] else 9))).enhance(.80)
        path={'iron':ART/'ui/inventory/icons/icon_linxi_iron_sword.png','gourd':ART/'ui/inventory/icons/icon_linxi_jiu.png','grave':ART/'modules/linxi_road_burial_20261113/roadside_grave.png','pass':ART/'ui/inventory/icons/icon_zhuwei_map.png','fallen':thug/f'defeat_{phase+1:02}.png'}[kind]
        layer(im,rgba(str(path)) if kind=='fallen' else cut(path),.52,.72,.30 if kind in ['gourd','grave'] else .43,.90)
    # Grade all views in the same contrast range; preserve shadows under the dialogue.
    grad=np.linspace(0,1,H)[:,None];shade=1-.45*np.clip((grad-.70)/.30,0,1)**1.3-.10*np.clip((.22-grad)/.22,0,1)
    im=I.fromarray((np.asarray(im)*shade[:,:,None]).astype('uint8'))
    if kind=='wide' and bg=='yard' or kind=='end':
        veil=I.new('RGB',im.size,'#141d1a');im=I.blend(im,veil,.50 if kind=='end' else .28);d=ImageDraw.Draw(im)
        ty=H*.66 if kind=='end' else H*.37
        letter(d,W*.5,ty-100,'云 影 侠 传',57,'#e2c896')
        letter(d,W*.5,ty,'竹尾问路' if kind=='end' else '山道无名人',101,'#fff4df')
        d.line((W*.33,ty+85,W*.67,ty+85),fill='#d3b279',width=2)
        letter(d,W*.5,ty+137,'下 集' if kind=='end' else '第 一 集　·　林 西 村',38,'#fff1d9')
    return im
def assemble(shots,subs,work,*,picture_master=None):
    # Measure each recorded take; never hold a subtitle through someone else's speech.
    header='''[Script Info]
ScriptType: v4.00+
PlayResX: 1080
PlayResY: 1920
WrapStyle: 2
[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Main,Microsoft YaHei,59,&H00F8F6EF,&H0,&H00211C16,&H70000000,0,0,0,0,100,100,1,0,1,3,1,2,54,66,275,1
Style: Who,Microsoft YaHei,35,&H00C9DFF2,&H0,&H00211C16,&H70000000,0,0,0,0,100,100,3,0,1,2,0,2,54,66,417,1
Style: Location,Microsoft YaHei,43,&H00DCF0F4,&H0,&H00211C16,&H70000000,0,0,0,0,100,100,3,0,1,2,0,7,72,66,148,1
[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
'''
    events=[]; subtitles=[]
    titles={'院':'林西村　·　师徒院落／清晨','铺':'林西村　·　杜家铁铺','路':'林西村外　·　后山道','归':'回到师徒院落','村':'林西村　·　村口'}
    for group,title in titles.items():
        s=next(s for s in shots if s['group']==group)
        events.append(f"Dialogue: 0,{clk(s['start']+.15)},{clk(s['start']+3.05)},Location,,0,0,0,,{title}")
    for i,(a,b,txt,who) in enumerate(subs,1):
        events.append(f'Dialogue: 0,{clk(a)},{clk(b)},Main,,0,0,0,,{wrap(txt)}')
        if who and who!='旁白':events.append(f'Dialogue: 0,{clk(a)},{clk(b)},Who,,0,0,0,,{who}')
        subtitles.append(f'{i}\n{srtclk(a)} --> {srtclk(b)}\n{txt}\n')
    if picture_master is None:
        (work/'episode.ass').write_text(header+'\n'.join(events),'utf-8-sig')
        (OUT/'山道无名人.srt').write_text('\n'.join(subtitles),'utf-8-sig')
        mix_episode(shots,work)
    encode_picture(shots,work)
    if picture_master is not None:
        subprocess.run([FF,'-v','error','-y','-f','concat','-safe','0','-i','edit.txt',
                        '-map','0:v','-c:v','copy',str(picture_master)],cwd=work,check=True)
        return
    final=OUT/'云影侠传_第一集_山道无名人.mp4'
    subprocess.run([FF,'-v','error','-y','-f','concat','-safe','0','-i','edit.txt','-i','mix.wav','-vf','ass=episode.ass','-c:v','libx264','-preset','veryfast','-threads','8','-crf','19','-c:a','aac','-b:a','192k','-movflags','+faststart',str(final)],cwd=work,check=True)
    print(final,flush=True)

def mix_episode(shots,work):
    total=round(sum(s['frames'] for s in shots)*RATE/FPS);sound=np.zeros((total,2),'float32')
    def mix(a,t,gain):
        start=round(t*RATE);n=min(len(a),total-start)
        if n>0:sound[start:start+n]+=a[:n]*gain
    for s in shots:
        if s['raw'] is not None:
            a=s['raw'];r=np.sqrt(np.mean(a*a))
            if s['key']=='Q/ask_to_go':
                a=trim_qinghe_address(a)
            mix(a,s['start']+.19,min(2.8,.115/max(r,.001)))
        if s['shot']=='action':
            for t,path in [(.02,'battle/basic_sword_swing.wav'),(.41,'free/sfx_hit_metal_wuxia_v2.wav')]:
                mix(pcm(ART/'audio'/path),s['start']+t,.30)
    tracks=[('序','outskirts_zhuxi_linxi'),('路','story_tension'),('归','story_warm')]
    starts=[next(s['start'] for s in shots if s['group']==grp) for grp,_ in tracks]+[total/RATE]
    for i,(_,track) in enumerate(tracks):
        a=pcm(ART/'audio/bgm/wuxia_20261011'/f'{track}.ogg');n=round((starts[i+1]-starts[i])*RATE)
        a=np.tile(a,(math.ceil(n/len(a)),1))[:n].copy();gain=.036/max(np.sqrt(np.mean(a*a)),.001)
        fade=min(RATE*2,n//2);a[:fade]*=np.linspace(0,1,fade)[:,None];a[-fade:]*=np.linspace(1,0,fade)[:,None]
        mix(a,starts[i],gain)
    with wave.open(str(work/'mix.wav'),'wb') as wf:
        wf.setparams((2,2,RATE,0,'NONE','NONE'));wf.writeframes((sound*min(1,.90/max(abs(sound).max(),.001))*32767).astype('<i2').tobytes())

def trim_qinghe_address(take):
    """Keep Qinghe's original series delivery; omit the surname only."""
    assert abs(len(take)/RATE-12.941916667)<.02, 'Qinghe take changed; recheck the name splice'
    out=take.copy()
    a,b=round(10.46*RATE),round(10.69*RATE)
    edge=round(.006*RATE)
    out[a-edge:a]*=np.linspace(1,0,edge)[:,None]
    out[a:b]=0
    out[b:b+edge]*=np.linspace(0,1,edge)[:,None]
    return out

def encode_picture(shots,work):
    jobs=[]
    for i,s in enumerate(shots):
        kind=s['shot'];bg=s['bg'];n=s['frames']
        parts=[(kind,0,1)]
        if kind in ['fallen','practice']:parts=[(kind,p,.25) for p in range(4)]
        elif kind=='action':parts=[('insert',0,.17),('action',1,.09),('action',2,.10),('action',3,.64)]
        elif n>FPS*8 and kind in ['master','masterTight','pass','qing','lessonDetail','smith']:
            reaction={'master':'boy','masterTight':'sheep','pass':'boy','qing':'sheep','lessonDetail':'master','smith':'iron'}[kind]
            parts=[(kind,0,.47),(reaction,0,.24),(kind,0,.29)]
        cursor=0
        for k,(pk,phase,frac) in enumerate(parts):
            end=n if k==len(parts)-1 else cursor+round(n*frac)
            name=f'v{i:02}_{k}'; picture(bg,pk,phase).save(work/(name+'.jpg'),quality=95)
            jobs.append((name,end-cursor,pk));cursor=end
    def enc(job):
        name,n,pk=job;strength=.14 if pk=='action' else .045
        vf=f"scale=1620:2880,zoompan=z='1+{strength}*on/{max(1,n-1)}':x='iw/2-iw/zoom/2':y='ih*0.43-ih/zoom*0.43':d={n}:s=1080x1920:fps={FPS},setsar=1,format=yuv420p"
        subprocess.run([FF,'-v','error','-y','-i',name+'.jpg','-vf',vf,'-frames:v',str(n),'-filter_threads','1','-c:v','libx264','-threads','3','-preset','ultrafast','-crf','16',name+'.mp4'],cwd=work,check=True)
    with concurrent.futures.ThreadPoolExecutor(max_workers=4) as ex:list(ex.map(enc,jobs))
    (work/'edit.txt').write_text(''.join(f"file '{j[0]}.mp4'\n" for j in jobs),'ascii')
if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('--work',type=Path,required=True);parser.add_argument('--plan-only',action='store_true');args=parser.parse_args()
    ss,subs=plan();print('duration',sum(s['frames'] for s in ss)/FPS,'s',flush=True)
    for s in ss:print(round(s['start'],2),s['shot'],s['key'],round(s['seconds'],2))
    if not args.plan_only:
        args.work.mkdir(exist_ok=True,parents=True);OUT.mkdir(exist_ok=True,parents=True)
        assemble(ss,subs,args.work)
