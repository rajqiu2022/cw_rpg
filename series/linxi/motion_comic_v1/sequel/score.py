"""Frame-locked dialogue, music and foley for episodes 3–5."""
from pathlib import Path
import json,wave,shutil
import numpy as np
from scipy import signal
from .record import CAST,script,fname,V
from part02 import render_preview as style
from five_beats import decode,RATE
from story_scenes import ART
from chapter_intro import TITLES,NUM
FPS=24
SPF=2000
AUDIO=ART/'audio'
def take(n,i):
    path=fname(n,i)
    with wave.open(str(path)) as f:
        assert f.getframerate()==24000
        data=np.frombuffer(f.readframes(f.getnframes()),'<i2').astype('f')/32768
    live=np.flatnonzero(abs(data)>.008)
    x=signal.resample_poly(data[max(0,live[0]-850):live[-1]+1500],2,1)
    x=signal.sosfilt(signal.butter(2,76,fs=RATE,btype='highpass',output='sos'),x)
    x*=min(.62/max(abs(x)),.088/np.sqrt(np.mean(x*x)))
    x[:480]*=np.linspace(0,1,480)
    x[-1024:]*=np.linspace(1,0,1024)
    return x.astype('f')


def plan(n):
    events=[]
    for i,(shot,role,line) in enumerate(script(n)):
        a=role=='-'
        samples=None if a else take(n,i)
        span=0 if a else int(np.ceil(len(samples)/SPF))
        events.append(dict(shot=shot,role=role,line='' if a else line,i=i,span=span,
                           hold=float(line) if a else 0,voice=samples))
    rest=7200-sum(e['span'] for e in events)
    shots=sum(e['hold'] for e in events)*24
    # A reply breathes a little longer after a question. Leave room for action.
    pauses=[0 if e['hold'] else (1.15 if e['line'].endswith('？') else .73 if e['line'].endswith('！') else 1) for e in events]
    action=min(rest*.83,max(rest-16*sum(pauses),min(shots,rest-9*sum(pauses))))
    assert action/shots>.53,(n,rest,action,shots)
    print(n,'seconds voiced',(7200-rest)/24,'action',action/24,'pause',(rest-action)/sum(pauses)/24,flush=True)
    acc=0
    for e,weight in zip(events,pauses):
        e['a']=round(acc)
        acc+=e['span']+e['hold']*24*action/shots+weight*(rest-action)/sum(pauses)
        e['b']=round(acc)
        e['at']=e['a']+round((e['b']-e['a']-e['span'])*.46)
    assert events[-1]['b']==7200
    return events


def wrap(s):
    if len(s)<=16:return s
    k=min(range(max(1,len(s)-16),17),key=lambda j:abs(len(s)/2-j)+(0 if s[j-1] in '，。？、！……' else 6))
    return s[:k]+'\n'+s[k:]


LOC={3:{'knock':'竹尾村　·　旧客栈后巷','rain':'两夜前','depart':'入夜　·　竹尾村','light':'竹尾村　·　东门'},
     4:{'night2':'竹尾村外　·　浅滩','forest':'翌晨　·　后山密林','mouth':'后山　·　旧兽穴','west':'城西　·　废宅'},
     5:{'bar':'城西废宅　·　外院','return':'竹尾村　·　暮色','hall':'城西废宅　·　内堂'}}
MUSIC={3:[('knock','forest_mystery_v5'),('rain','cave_ominous_v5'),('sweep','linxi_village_v6'),('split','bailu_ferry_v6'),('light','mingwu_shadow_v6')],
       4:[('night2','forest_mystery_v4'),('herbs','linxi_village_v6'),('forest','mountain_path_v5'),('wolves','battle_mountain_v5'),('release','forest_mystery_v5'),('mouth','cave_ominous_v5'),('tube','mingwu_shadow_v6')],
       5:[('bar','cave_ominous_v4'),('push','battle_village_v5'),('runout','mountain_path_v5'),('return','bailu_ferry_v6'),('hall','mingwu_shadow_v6')]}
STEPS={'reveal':2,'peek':4,'sweep':4,'depart':9,'split':7,'light':5,'trail':8,'watch':4,
       'forest':9,'forest2':7,'dodge':3,'briar':5,'mouth':5,'den':5,'piles':5,'exitcave':7,
       'west':6,'guard':6,'steps':5,'recede':6,'guardsout':7,'pursuit':6,'block':4,'dash':5,'escape':9,'runout':6,'return':7}
def sound(n,events):
    rng=np.random.default_rng(617+n)
    total=7200*SPF
    out=np.zeros((total,2),'f')
    def add(start,y,pan=.5):
        a=int(start*RATE)
        if y.ndim==1:y=y[:,None]*np.sqrt([1-pan,pan])
        length=min(len(y),total-a)
        out[a:a+length]+=y[:length]
    def env(d):
        return np.arange(int(RATE*d))/RATE
    def noise(t,lo,hi):
        v=signal.sosfilt(signal.butter(2,[lo,hi],fs=RATE,btype='bandpass',output='sos'),rng.normal(size=len(t)))
        return v/np.std(v)
    def tap(s,pan=.5,hz=112,v=.046):
        t=env(.38)
        add(s,(np.sin(2*np.pi*t*hz)+.5*np.sin(2*np.pi*t*hz*1.87)+noise(t,310,2700)*.66)*np.exp(-t*22)*v*(1-np.exp(-900*t)),pan)
    def wind(s,d,v):
        t=env(d)
        add(s,noise(t,110,1300)*np.sin(t/d*np.pi)**2*v,.43)
    def bell(s):
        t=env(1.8)
        add(s,sum(np.sin(2*np.pi*t*f)*g*np.exp(-k*t) for f,g,k in [(1140,.088,3),(1796,.048,5),(3500,.036,9),(1146,.043,3)])*(1-np.exp(-1250*t)),.6)
    def sample(s,key,gain):
        x=decode(AUDIO/key,1,duration=3.2).ravel()
        x=x*gain/max(.001,max(abs(x)))
        x[-3200:]*=np.linspace(1,0,3200)
        add(s,x)
    def at(shot):return next(e['a']/24 for e in events if e['shot']==shot)
    for j,(k,name) in enumerate(MUSIC[n]):
        start=at(k)
        end=at(MUSIC[n][j+1][0]) if j+1<len(MUSIC[n]) else 300
        a=round(max(0,start-.78)*RATE)
        b=round(min(300,end+.65)*RATE)
        x=decode(AUDIO/'bgm'/('bgm_'+name+'.wav'),2,duration=(b-a)/RATE+1)
        if len(x)<b-a:
            overlap=min(len(x)//6,2*RATE)
            w=np.linspace(0,1,overlap)[:,None]
            while len(x)<b-a:
                x=np.vstack((x[:-overlap],x[-overlap:]*(1-w)+x[:overlap]*w,x[overlap:]))
        x=x[:b-a].copy()
        x*=(.032 if 'battle' in name else .022)/np.sqrt(np.mean(x*x))
        x[:RATE]*=np.linspace(0,1,RATE)[:,None]
        x[-RATE*2:]*=np.linspace(1,0,RATE*2)[:,None]
        out[a:b]+=x
    if n==3:
        s=at('rain')
        rain=decode(AUDIO/'ambience/amb_rain_mountain_soft_v1.wav',2,duration=19).copy()
        rain*=.014/np.sqrt(np.mean(rain*rain))
        rain[:24000]*=np.linspace(0,1,24000)[:,None]
        rain[-96000:]*=np.linspace(1,0,96000)[:,None]
        add(s,rain)
    for e in events:
        a,b=e['a']/24,e['b']/24
        k=e['shot']; d=b-a
        if e['voice'] is not None:
            v=e['voice']
            p=e['at']*SPF
            out[p:p+len(v)]+=v[:,None]
        else:wind(a,d,.006)
        if k in STEPS:
            count=STEPS[k]
            for i in range(count):tap(a+.16+i*(d-.36)/count,.36+.26*i/count,93+rng.integers(0,25),.029)
        if k in ('knock','bar','hall'):
            for dt in (0.36,.75):tap(a+dt,.45,157,.115)
        if k in ('shards','crash','clash'):
            tap(a+.24,.4,72,.21)
            for i in range(9):tap(a+.29+i*.096,.38+i*.04,900+i*257 if k=='shards' else 145+i*21,.052)
        if k in ('trail','night2','push','cart0','cart3','broken'):
            for f in np.arange(.08,d-.1,1.29):
                t=env(.39)
                add(a+f,.028*np.sin(np.pi*t/.39)**2*np.sin(2*np.pi*(410*t+65*t*t+np.sin(27*t)*1.7)),.58)
                tap(a+f+.1,hz=87)
        if k=='ring':
            for t in [.15,.68,1.7]:bell(a+t)
        if k=='wash' or k=='water':
            t=env(d)
            add(a,noise(t,930,5700)*(.017+.008*np.sin(25*t))*np.sin(t*np.pi/d),.5)
        if k in ('snag','tube','bowl','bell','order','patch','ink'):
            wind(a+.2,.57,.024);tap(a+.71,hz=265,v=.052)
        if k in ('wolves','alpha'):sample(a+.32,'animals/sfx_wolf_attack_20261110.wav',.22)
        if k=='howl':sample(a,'cc0/sfx_wolf_alpha_howl_cc0_v1.mp3',.23)
        if k in ('dodge','dash','rush','distract','clash'):sample(a+.12,'battle/basic_staff_swing.wav',.16)
        if k in ('forest','sunrise','depart','forest2','return'):
            for dt in (.17,.39,1.13):
                t=env(.17)
                add(a+dt,.018*np.sin(np.pi*t/.17)**2*np.sin(2*np.pi*(1880*t+1910*t*t)),.33)
    out[-46000:]*=np.linspace(1,0,46000)[:,None]
    out*=min(1,.84/max(abs(out.min()),out.max()))
    return out


def build(n,work):
    events=plan(n)
    fonts=work/'fonts';fonts.mkdir(parents=True,exist_ok=True)
    style.prepare_caption_font(fonts)
    shutil.copyfile(ART/'fonts/LXGWWenKaiLite-Regular.ttf',fonts/'wenkai.ttf')
    s=style.subtitles(dict(tag='',speaker='',caption=''),1).split('Dialogue:',1)[0]
    soft=r'{\bord2.2\3a&H1B&\blur0.75\fad(60,75)}'
    seen=set()
    for e in events:
        k=e['shot']
        if k in LOC[n] and k not in seen:
            s+=style.dialogue('Tag',r'{\bord2\fad(240,350)}'+LOC[n][k],e['a']/24+.12,e['a']/24+2.75)
            seen.add(k)
        if not e['line']:continue
        l=wrap(e['line'])
        a=max(e['a'],e['at']-1)/24;b=min(e['b'],e['at']+e['span']+4)/24
        s+=style.dialogue('Talk',soft+l,a,b,152)
        s+=style.dialogue('Name',soft+CAST[e['role']],a,b,162+len(l.splitlines())*72)
    (work/'words.ass').write_text(s,'utf8')
    sound(n,events).tofile(work/'mix.f32')
    for e in events: del e['voice']
    (work/'edit.json').write_text(json.dumps(events,ensure_ascii=False,indent=2),'utf8')
    return events

