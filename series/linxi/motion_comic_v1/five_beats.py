"""Additional scenes for part two. Virtual source intervals follow the original reel."""
from functools import lru_cache
import subprocess
import numpy as np
from scipy import signal

from part02.record_five import LINES
from part02.render_preview import FF
from story_scenes import ART,A

RATE=48000
BEATS=[(300,320.5,'wait'),(321,349.5,'sleeve'),(350,350+454/24,'turn')]
TIMES={'wait':[.57,2.47,5.38,9.35,13.56,16.12],
       'sleeve':[.72,6.06,11.77,17.72,23.35],
       'turn':[.84,7.10,10.27,14.75]}
NAMES={'hero':'冷孤云','tang':'唐行舟','woman':'焦急妇人','qinghe':'沈青禾'}


def decode(path,n,offset=0,duration=40):
    buf=subprocess.check_output([FF,'-v','error','-ss',str(offset),'-i',str(path),'-t',str(duration),
                                 '-ac',str(n),'-ar','48000','-f','f32le','-'])
    return np.frombuffer(buf,'<f4').reshape(-1,n)


@lru_cache(16)
def take(key):
    wave=decode(A/'five-takes'/f'{key}.wav',1).ravel()
    live=np.flatnonzero(abs(wave)>.008)
    v=wave[max(0,live[0]-1750):live[-1]+3600].copy()
    v=signal.sosfilt(signal.butter(2,80,btype='highpass',fs=RATE,output='sos'),v)
    v*=min(.38/max(abs(v)),.092/np.sqrt(np.mean(v*v)))
    v[:320]*=np.linspace(0,1,320)
    v[-660:]*=np.linspace(1,0,660)
    return v


def wrap(s):
    if len(s)<=17:
        return s
    cut=min((j for j in range(len(s)-17,18) if s[j-1] in '，。？！'),key=lambda j:abs(len(s)-2*j))
    return s[:cut]+'\n'+s[cut:]


def cues():
    for begin,end,tag in BEATS:
        starts=TIMES[tag]
        for i,t in enumerate(starts):
            k=tag+str(i+1)
            role,text=LINES[k]
            last=t+len(take(k))/RATE+.12
            assert last<(starts+[end-begin])[i+1],(k,last)
            yield dict(id=k,start=begin+t,end=begin+last,text=wrap(text),name=NAMES[role])


def mix_more(full):
    tracks=ART/'audio/bgm/wuxia_20261011'
    result=np.zeros((370*RATE,2),'float32')
    result[:len(full)]=full
    for begin,end,tag in BEATS:
        file,offset,loud={'wait':(tracks.parent/'bgm_jianghu_journey_v4.wav',27,.021),
                          'sleeve':(tracks/'story_warm.ogg',24,.017),
                          'turn':(tracks/'story_tension.ogg',8,.014)}[tag]
        count=round(RATE*(end-begin+.3))
        sound=result[begin*RATE:begin*RATE+count]
        def bed(path,at,volume):
            wave=decode(path,2,at)
            if not len(wave):
                wave=decode(path,2)
            wave=np.tile(wave,(1+count//len(wave),1))[:count]
            sound[:]+=wave*(volume/max(.001,float(np.sqrt(np.mean(wave*wave)))))
        bed(file,offset,loud)
        if tag=='wait':
            bed(ART/'audio/ambience/amb_rain_mountain_soft_v1.wav',1,.006)
        sound[-RATE:]*=np.linspace(1,.35,RATE)[:,None]
    for line in cues():
        start=round(line['start']*RATE)
        v=take(line['id'])
        result[start:start+len(v)]+=v[:,None]
    return result

