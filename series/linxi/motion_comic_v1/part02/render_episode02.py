"""Render the paced, voiced part 02; all new production assets stay in series/."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import json
from pathlib import Path
import re
import shutil
import subprocess
import wave

import numpy as np
from PIL import Image
from scipy import signal

import render_preview as pv

HERE, ROOT, ART, ASSETS = pv.HERE, pv.ROOT, pv.ART, pv.ASSETS
OUTPUT = pv.OUTPUT
SOURCE = OUTPUT/'云影侠传_第二段_贴告示的人家_游戏原声线版.mp4'
SOURCE_TIMING = OUTPUT/'第二段_游戏原声线对白时间轴.json'
DEST = OUTPUT/'云影侠传_第二段_贴告示的人家_切磋对白修订版.mp4'
PICKUP_DEST = OUTPUT/'云影侠传_第二段_贴告示的人家_对白情绪修订版.mp4'
PLAN = json.loads((HERE/'episode02.json').read_text('utf8'))
FPS, W, H, RATE = 24, 1080, 1920, 48000
NAMES = {'hero':'冷孤云','qinghe':'沈青禾','tang':'唐行舟','woman':'焦急妇人'}
CUT_START, CUT_END = 99, 123
CUT_SECONDS = 11.75
SPAR_TALK = CUT_END-CUT_SECONDS
BRIDGE_AT = 147-CUT_SECONDS


def stamp(old):
    if old<=CUT_START:
        return old
    if old>=CUT_END:
        return old-CUT_SECONDS
    return CUT_START+(old-CUT_START)*(SPAR_TALK-CUT_START)/(CUT_END-CUT_START)


def revised_shots(spoken, previous_cut=False):
    # Remove the repeated overhead road. The opening now establishes the gate,
    # and the return to a wide view shows the pair actually leaving.
    shots=[s[:] for s in PLAN['shots'] if s[1]<=92.8]
    shots[0][2:4]=['linxi-gate-treatment.png','gate']
    next(s for s in shots if s[0]==42)[2:4]=['leave-linxi-v2.png','stage']
    shots.extend([
        [92.8,96.25,'tang-sparring-triptych-v1.png','hero',''],
        [96.25,99,'tang-sparring-triptych-v1.png','ready',''],
        [99,101.25,'tang-sparring-triptych-v1.png','feet',''],
        [101.25,102.58,'spar-shift-v2.png','wide',''],
        [102.58,103.85,'spar-drive.png','wide',''],
        [103.85,104.25,'tang-sparring-triptych-v1.png','contact',''],
        [104.25,106.2,'spar-release-v2.png','wide',''],
        [106.2,108.85,'tang-sparring-triptych-v1.png','recover',''],
    ])
    coverage=[('spar-01','talk-qing-tang-v2.png','talk-tang'),
              ('spar-02','tang-sparring-triptych-v1.png','hero-recoil'),
              ('spar-03','talk-qing-tang-v2.png','talk-qing'),
              ('spar-04','talk-qing-tang-v2.png','talk-tang'),
              ('spar-05','talk-qing-tang-v2.png','stage')]
    beats=[min(c['start'] for c in spoken if c['id']==key) for key,_,_ in coverage]
    beats[0]=SPAR_TALK
    beats.append(BRIDGE_AT)
    if previous_cut:
        shots.append([108.85,SPAR_TALK,'talk-qing-tang-v2.png','stage',''])
    else:
        # Stay with the two sparring partners through Tang's first question.
        # Qinghe first appears on spar-03, after Guyun has finished his reply.
        shots.append([108.85,beats[1],'spar-talk-guyun-tang-v1.png','spar-talk',''])
    for i,(_,asset,mode) in enumerate(coverage):
        if not previous_cut and i==0:
            continue
        shots.append([beats[i],beats[i+1],asset,mode,''])
    shots.extend([[stamp(a),stamp(b),asset,mode,tag]
                  for a,b,asset,mode,tag in PLAN['shots'] if a>=147])
    return shots


def decode(path, channels):
    binary = subprocess.check_output([pv.FF,'-v','error','-i',str(path),'-ar',str(RATE),
                                      '-ac',str(channels),'-f','f32le','-'])
    return np.frombuffer(binary,'<f4').reshape(-1,channels)


def dry(cue, path=None):
    hero=cue['role']=='hero'
    folder, ext = ('hero-game-voice','.wav') if hero else ('voices-v1','.mp3')
    raw = decode(path or ASSETS/folder/(cue['id']+ext),1).ravel()
    gate = np.flatnonzero(np.abs(raw)>.008)
    assert len(gate)>500, cue['id']
    out = raw[max(0,gate[0]-1440):gate[-1]+3250].copy()
    if hero:
        out = signal.sosfilt(signal.butter(2,70,btype='highpass',output='sos',fs=RATE),out)
    else:
        out = signal.sosfilt(signal.butter(2,[85,6200],btype='bandpass',output='sos',fs=RATE),out)
    out[:300] *= np.linspace(0,1,300)
    out[-1000:] *= np.linspace(1,0,1000)
    out *= min(.38/max(abs(out)), .102/max(.001,np.sqrt(np.mean(out**2))))
    return out


def atempo(raw, speed):
    if speed<=1.005:
        return raw
    result = subprocess.run([pv.FF,'-v','error','-f','f32le','-ar',str(RATE),'-ac','1','-i','-',
                            '-af',f'atempo={speed:.7f}','-f','f32le','-'],
                            input=raw.astype('<f4').tobytes(),stdout=subprocess.PIPE,check=True)
    return np.frombuffer(result.stdout,'<f4')


STOP='，。？！；：、…」』）'
NAMES_TEXT=('唐行舟','冷孤云','沈青禾','竹尾村','告示栏','青木护元诀')


def cue_screens(text,width=17):
    """Keep short consecutive sentences together; avoid orphan and leading punctuation."""
    def usable(i):
        return i==len(text) or (text[i] not in STOP and not any(
            term in text[max(0,i-len(term)+1):i+len(term)-1]
            and any(text[i-k:i-k+len(term)]==term for k in range(1,len(term)))
            for term in NAMES_TEXT))
    def line_cost(i,j):
        n=j-i
        preferred=j==len(text) or text[j-1] in STOP
        return max(0,7-n)**2*3+(0 if preferred else 4)+(.45*(width-n))

    def two_rows(i,j):
        if j-i<=width:
            return text[i:j], line_cost(i,j)
        splits=[s for s in range(max(i+1,j-width),min(j,i+width)+1) if usable(s)]
        if not splits:
            return None
        def penalty(s):
            return abs((s-i)-(j-s))*.65+line_cost(i,s)+line_cost(s,j)
        s=min(splits,key=penalty)
        return text[i:s]+'\n'+text[s:j],penalty(s)

    # Dynamic programming minimizes screens first, and then poor breaks.
    best={len(text):(0,[])}
    for i in range(len(text)-1,-1,-1):
        for j in range(i+1,min(len(text),i+width*2)+1):
            if j not in best or not usable(j):
                continue
            c=two_rows(i,j)
            if c:
                label,score=c
                cost=best[j][0]+100+score+(25 if j<len(text) and j-i<10 else 0)
                if i not in best or cost<best[i][0]:
                    best[i]=(cost,[label,*best[j][1]])
    assert all(row[0] not in STOP and len(row)<=width for s in best[0][1] for row in s.splitlines())
    return best[0][1]


def stage_mix(work, pickup_dir=None, original_timing=None):
    duration=stamp(PLAN['duration']); count=round(duration*RATE)
    sound=np.zeros((count,2),'float32')

    def add(waveform, sec, gains=1):
        i=int(round(sec*RATE)); n=min(len(waveform),count-i)
        assert n>0
        sound[i:i+n] += waveform[:n]*gains

    # Set up the sound of each place before laying dialogue over it.
    tracks=[(0,51,'outskirts_zhuxi_linxi',.027), (48,101,'exploration_journey',.026),
            (99,119,'story_tension',.016),(117,188,'bgm_jianghu_journey_v4',.026),
            (186,266,'story_warm',.020),(263,298,'story_tension',.018)]
    for a,b,name,target in tracks:
        bg=(ART/'audio/bgm'/f'{name}.wav' if name=='bgm_jianghu_journey_v4'
            else ART/'audio/bgm/wuxia_20261011'/f'{name}.ogg')
        s=decode(bg,2)
        a,b=stamp(a),stamp(b)
        n=round((b-a)*RATE)
        s=np.tile(s,(int(np.ceil(n/len(s))),1))[:n].copy()
        s *= target/max(.001,np.sqrt(np.mean(s**2)))
        fade=min(RATE*2,n//2)
        s[:fade] *= np.linspace(0,1,fade)[:,None]
        s[-fade:] *= np.linspace(1,0,fade)[:,None]
        add(s,a)

    # Continuous creek only along the bridge and road; transitions keep their geography.
    rng=np.random.default_rng(8202)
    ambient=decode(ART/'audio/ambience/amb_rain_mountain_soft_v1.wav',2)
    creek=signal.sosfilt(signal.butter(2,[190,2450],btype='bandpass',fs=RATE,output='sos'),ambient,axis=0)
    for a,b,loud in [(48,99,.005),(99,147,.006),(147,185,.009)]:
        a,b=stamp(a),stamp(b)
        n=round((b-a)*RATE)
        buf=np.tile(creek,(int(np.ceil(n/len(creek))),1))[:n].copy()
        buf*=loud/max(.001,np.sqrt(np.mean(buf**2)))
        buf[:RATE]*=np.linspace(0,1,RATE)[:,None]
        buf[-RATE:]*=np.linspace(1,0,RATE)[:,None]
        add(buf,a)

    def foley(times, mode):
        for sec,pan in times:
            t=np.arange(ROUND)/RATE
            refl=signal.sosfilt(signal.butter(2,[300,3100],btype='bandpass',fs=RATE,output='sos'),rng.standard_normal(len(t)))
            if mode=='paper':
                x=.055*refl*np.exp(-((t-.086)/.062)**2)
            elif mode=='board':
                x=(.06*np.sin(t*np.pi*2*142)*np.exp(-26*t)+.04*refl*np.exp(-15*t))*(1-np.exp(-390*t))
            else:
                x=(.055*np.sin(t*np.pi*2*96)*np.exp(-28*t)+.06*refl*np.exp(-24*t))*(1-np.exp(-520*t))
            add(x[:,None],sec,np.sqrt([1-pan,pan]))
    ROUND=RATE//3
    def old_foley(times,mode):
        foley([(stamp(t),pan) for t,pan in times],mode)
    old_foley([(1.23,.27),(2.05,.37),(4.68,.48),(45.6,.60),(47.48,.52),(54.75,.62),(57.13,.66),
               (260.2,.46),(262.55,.67),(266.5,.51)],'stone')
    foley([(99.12,.31),(100.36,.72),(101.71,.69),(103.12,.28),(104.50,.67),(105.25,.35)],'stone')
    old_foley([(149.52,.50),(151.14,.61),(152.8,.66),(153.52,.50),(154.26,.35),(156.5,.37),
               (157.25,.48),(158.05,.61),(160.0,.56)],'board')
    old_foley([(6.19,.47),(25.55,.46),(27.21,.46),(190.93,.59),(193.8,.48),(204.7,.54),
               (222.46,.48),(226.85,.43),(248.9,.47),(290.5,.51)],'paper')
    hit=decode(ART/'audio/battle/basic_staff_hit.wav',1)
    hi=int(np.argmax(abs(hit.ravel())))
    clip=hit[max(0,hi-2400):hi+int(RATE*.28)].copy()
    hit_at=103.85
    add(clip*.58,round(hit_at*FPS)/FPS-min(hi,2400)/RATE,[.82,1])
    whoosh=decode(ART/'audio/free/sfx_staff_whoosh_wuxia_v2.wav',1)
    add(whoosh[:RATE//3]*.16,101.62,[.55,1])

    spoken=[]

    def place(row,voice,start):
        add(voice[:,None],start)
        end=start+len(voice)/RATE
        screens=cue_screens(row['text'])
        weights=[max(6,len(s.replace('\n',''))) for s in screens]
        first=start
        for i,(screen,weight) in enumerate(zip(screens,weights)):
            last=(end+.14 if i==len(screens)-1 else first+(end-start)*weight/sum(weights))
            spoken.append({'id':row['id'],'start':first,'end':last,'text':screen,'name':NAMES[row['role']]})
            first=last

    pickups={}
    if pickup_dir:
        assert original_timing, 'Pickups must use the approved timing'
        pickups=json.loads((HERE/'dialogue_pickups.json').read_text('utf-8'))
        old_cues={}
        for cue in original_timing:
            old_cues.setdefault(cue['id'],[]).append(cue)

    for block in PLAN['blocks']:
        b0,b1=stamp(block['start']),stamp(block['end']); span=b1-b0
        rows=block['lines']
        voices=[dry(c) for c in rows]
        secs=sum(len(v) for v in voices)/RATE
        gap=min(.72,max(.21,(span-secs-.22)/max(1,len(voices)-1)))
        speed=max(1,secs/max(.1,span-gap*(len(voices)-1)-.17))
        if speed>1.23:
            raise ValueError(f'Block {b0} too tightly written, atempo={speed:.2f}')
        voices=[atempo(v,speed) for v in voices]
        if pickups:
            # Preserve the exact placement and EQ of everything except the new takes.
            starts=[old_cues[row['id']][0]['start'] for row in rows]
            for i,(row,voice,start) in enumerate(zip(rows,voices,starts)):
                key=row['id']
                if key not in pickups:
                    add(voice[:,None],start)
                    spoken.extend(old_cues[key])
                    continue
                row={**row,**pickups[key]}
                voice=dry(row,pickup_dir/f'{key}.wav')
                # Hold the sliver before the next voice for a breath, not a cross-talk overlap.
                deadline=starts[i+1]-.085 if i+1<len(rows) else b1-.10
                pace=max(1,len(voice)/RATE/(deadline-start))
                if pace>1.12:
                    raise ValueError(f'{key}: take too long for its cue (tempo {pace:.3f})')
                voice=atempo(voice,pace)
                assert start+len(voice)/RATE<=deadline+.05, key
                place(row,voice,start)
                print(f'Pickup {key} {start:.3f}s, duration {len(voice)/RATE:.3f}s (tempo {pace:.3f})',flush=True)
            continue
        cursor=b0
        for row, voice in zip(rows,voices):
            end=cursor+len(voice)/RATE
            assert end<=b1+.085, (row['id'],end,b1)
            place(row,voice,cursor)
            cursor=end+gap
        print(f'Dialogue {b0:06.2f}–{cursor-gap:06.2f}, rate {speed:.3f}',flush=True)

    peak=float(abs(sound).max())
    assert peak<.96
    with wave.open(str(work/'episode-mix.wav'),'wb') as f:
        f.setparams((2,2,RATE,0,'NONE',''))
        f.writeframes((sound*32767).astype('<i2').tobytes())
    return spoken


# Normalized apertures except for the existing three painted battle panels.
CROPS={
 'bag':(.32,.48,.96,1),'gate':(0,0,1,1),'gate-two':(.06,.02,.94,.98),'ribbon':(.40,.51,.88,.985),
 'qing':(.00,.14,.46,.69),'bridge-foot':(.08,.52,.88,1),'look-back':(.22,.19,.80,.73),
 'mother':(.55,.24,.982,.94),'notice-qing':(.01,.08,.54,.85),'trace':(.08,.47,.86,.91),
 'talk-tang':(.47,.095,.99,.650),'talk-qing':(.00,.085,.57,.68),
 'spar-talk':(.04,.09,.96,.96),
}
SPAR={
 'ready':(8,7,1008,584),'hero':(8,9,436,576),'tang':(615,8,400,583),
 'tang-feet':(570,347,441,241),'feet':(26,403,977,183),
 'contact':(8,603,1008,360),'tang-recoil':(474,986,540,530),
 'hero-recoil':(8,983,517,526),'recover':(8,979,1008,544)
}
MATTE={'ready','tang-feet','feet','contact','recover','wide','notice'}


def shot(job,work):
    i,(a,b,asset,mode,_) = job
    total=round(b*FPS)-round(a*FPS)
    assert total>0
    src=ASSETS/asset
    if not src.is_file():
        src=ROOT/'series/linxi/plates'/asset
    with Image.open(src) as im:
        sw,sh=im.size
    if mode in SPAR:
        x,y,cw,ch=SPAR[mode]
    elif mode in CROPS:
        x0,y0,x1,y1=CROPS[mode]
        x,y=round(x0*sw),round(y0*sh)
        cw,ch=round(x1*sw)-x,round(y1*sh)-y
    elif mode=='stage' and sw/sh>1:
        cw=round(sh*W/H);ch=sh;x=(sw-cw)//2;y=0
    else:
        x=y=0;cw,ch=sw,sh
    assert x+cw<=sw and y+ch<=sh,(asset,mode,(sw,sh),(x,y,cw,ch))
    crop=f'crop={cw}:{ch}:{x}:{y}'
    delta = 0 if mode in ('notice','contact','feet','wide') else (.064 if mode in ('stage','bridge','trace') else .044)
    if mode in MATTE:
        ratio=min(1028/cw,1490/ch)
        fw,fh=(int(v*ratio/2)*2 for v in (cw,ch))
        px,py=(W-fw)//2,(H-fh)//2-35
        frame=f',pad={W}:{H}:{px}:{py}:0x171e1a,drawbox=x={px-2}:y={py-2}:w={fw+4}:h={fh+4}:c=0x9d8460@0.72:t=2'
        size=f'scale={fw*2}:{fh*2}'
    else:
        fw,fh=W,H
        frame=''
        size='scale=2160:3840:force_original_aspect_ratio=increase,crop=2160:3840'
    move=(f"zoompan=z='1+{delta}*(1-cos(on*PI/{max(1,total-1)}))/2':"
          f"x='(iw-iw/zoom)*0.50':y='(ih-ih/zoom)*0.54':s={fw}x{fh}:d={total}:fps=24")
    chain=f'{crop},{size},{move}{frame},setsar=1,format=yuv420p'
    name=f'p{i:02d}.mp4'
    pv.ff('-i',src,'-vf',chain,'-frames:v',total,'-filter_threads',1,'-threads',2,
          '-c:v','libx264','-crf',16,'-preset','veryfast',name,cwd=work)
    return name,total


def make_ass(work,spoken,shots):
    fonts=work/'fonts';fonts.mkdir(exist_ok=True)
    pv.prepare_caption_font(fonts)
    shutil.copyfile(ART/'fonts/LXGWWenKaiLite-Regular.ttf',fonts/'WenKai.ttf')
    header=pv.subtitles({'tag':'','speaker':'','caption':''},1).split('Dialogue:',1)[0]
    records=[]
    soft=r'{\bord1.8\3a&H26&\blur0.8}'
    margin = 143
    def event(style,text,a,b,v=0):
        records.append(pv.dialogue(style,text,a,b,v))
    event('Name',r'{\an8\pos(540,168)\fs51\bord3\3a&H0C&\blur0.9}第二段 · 贴告示的人家',.20,3.57)
    for a,b,_,mode,tag in shots:
        if tag:
            at=max(0.2,a) if a else 0.2
            # keep the first title legible above the location line
            placement=r'{\pos(540,247)}' if not a else r'{\pos(540,118)}'
            event('Tag',placement+soft+tag,at,min(b,at+3.4))
        if mode=='notice':
            # Derived from the blank paper on the registered full image; shot does not pan.
            event('Paper',r'{\pos(466,636)}寻人',a,b)
    for cue in spoken:
        a,b,text,who=(cue[key] for key in ('start','end','text','name'))
        event('Talk',soft+text,a,b,margin)
        event('Name',soft+who,a,b,margin+pv.TALK_LINE_STEP*len(text.splitlines())+10)
    (work/'episode.ass').write_text(header+''.join(records),'utf8')


def build(work, picture_cache=None, lock_audio=False, pickups=None):
    work=work.resolve();work.mkdir(parents=True,exist_ok=True)
    if picture_cache and picture_cache.resolve()==work:
        raise ValueError('The picture cache and working directory must be separate')
    if lock_audio and pickups:
        raise ValueError('New takes cannot be combined with locked audio')
    original_timing=json.loads(SOURCE_TIMING.read_text('utf-8')) if lock_audio or picture_cache or pickups else None
    spoken=original_timing if lock_audio else stage_mix(work,pickups,original_timing)
    all_shots=revised_shots(original_timing if pickups else spoken)
    assert all(round(a[1]*FPS)==round(b[0]*FPS) for a,b in zip(all_shots,all_shots[1:]))
    assert all_shots[0][0]==0 and all_shots[-1][1]==stamp(PLAN['duration'])
    make_ass(work,spoken,all_shots)
    prior={}
    if picture_cache:
        prior={tuple(s):picture_cache/f'p{i:02d}.mp4'
               for i,s in enumerate(revised_shots(original_timing,previous_cut=not pickups))}

    def render_shot(job):
        i,(a,b,*_)=job
        frames=round(b*FPS)-round(a*FPS)
        name=f'p{i:02d}.mp4'
        cached=prior.get(tuple(job[1]))
        if cached and cached.is_file():
            shutil.copyfile(cached,work/name)
            return name,frames
        return shot(job,work)

    with ThreadPoolExecutor(max_workers=4) as pool:
        clips=list(pool.map(render_shot,enumerate(all_shots)))
    assert sum(n for _,n in clips)==round(stamp(PLAN['duration'])*FPS)
    join=''.join(f"file '{f}'\nduration {n/FPS:.9f}\n" for f,n in clips)
    (work/'join.txt').write_text(join,'ascii')
    print(f'Compositing {len(clips)} shots, {len(spoken)} timed subtitles',flush=True)
    audio=('-c:a','copy') if lock_audio else ('-c:a','aac','-b:a','224k')
    pv.ff('-f','concat','-safe',0,'-i','join.txt','-i',SOURCE if lock_audio else 'episode-mix.wav',
          '-map','0:v','-map','1:a:0',
          '-vf','setpts=N/(24*TB),ass=episode.ass:fontsdir=fonts','-r',24,'-fps_mode','cfr',
          '-c:v','libx264','-preset','veryfast','-crf',18,'-threads',6,'-pix_fmt','yuv420p',
          *audio,'-movflags','+faststart','episode02.mp4',cwd=work)
    OUTPUT.mkdir(parents=True,exist_ok=True)
    title=PICKUP_DEST if pickups else DEST
    shutil.copyfile(work/'episode02.mp4',title)
    timeline='第二段_对白情绪修订时间轴.json' if pickups else '第二段_切磋对白修订时间轴.json'
    (OUTPUT/timeline).write_text(json.dumps(spoken,ensure_ascii=False,indent=2),'utf8')
    print(title,flush=True)


if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('--work',type=Path,required=True)
    p.add_argument('--picture-cache',type=Path,
                   help='Prior raw shots: 切磋对白修订版 with pickups, otherwise 游戏原声线版')
    p.add_argument('--lock-audio',action='store_true',help='Copy the existing final audio and keep all cue times')
    p.add_argument('--pickups',type=Path,help='Approved WAV stems for the dialogue pickups')
    args=p.parse_args()
    build(args.work,args.picture_cache,args.lock_audio,args.pickups)
