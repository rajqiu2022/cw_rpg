"""Add the previously silent series-only line without re-encoding picture."""
import argparse
from pathlib import Path
import re
import shutil

import numpy as np
from add_shadow_tag import OUT, ASSETS, ff, FF

SOURCE = OUT/'云影侠传_第一段_山道无名人_官府暗线版.mp4'
DEST = OUT/'云影侠传_第一段_山道无名人_游戏原声线版.mp4'
TAKE = ASSETS/'hero-game-voice/hero-red-thread.wav'
SRT = OUT.parent.parent/'linxi_series_ep01/山道无名人.srt'
LINE = '把线系上。往后换我来找你。'


def seconds(stamp):
    h,m,s=stamp.replace(',','.').split(':')
    return int(h)*3600+int(m)*60+float(s)


def patch(work):
    import subprocess

    work = work.resolve()
    work.mkdir(parents=True,exist_ok=True)
    srt=SRT.read_text('utf-8-sig')
    start,end=re.search(r'(\d\d:\d\d:\d\d,\d\d\d) --> (\d\d:\d\d:\d\d,\d\d\d)\s*'+re.escape(LINE),srt).groups()
    body_offset=117.5  # existing 2204-frame prologue + 240-frame order + 376-frame meeting
    gap=seconds(end)-seconds(start)
    assert abs(gap-2.6)<.01
    at=round((body_offset+seconds(start)+.06)*1000)
    rate=48000
    pcm=subprocess.check_output([FF,'-v','error','-i',str(TAKE),'-ac','1','-ar',str(rate),
                                 '-f','f32le','-'])
    x=np.frombuffer(pcm,'<f4')
    audible=np.flatnonzero(abs(x)>.006)
    a=max(0,audible[0]/rate-.032)
    b=min(len(x)/rate,audible[-1]/rate+.070)
    pace=max(1,(b-a)/(gap-.14))
    assert pace<=1.12, 'Select a more naturally timed take rather than rushing the line'
    duration=(b-a)/pace
    gain=min(.45/max(abs(x)),.079/np.sqrt(np.mean(x[round(a*rate):round(b*rate)]**2)))
    filters=(f'[1:a]atrim=start={a:.6f}:end={b:.6f},asetpts=PTS-STARTPTS,'
             f'atempo={pace:.6f},highpass=f=70,volume={gain:.5f},'
             f'afade=t=in:d=0.020,afade=t=out:st={duration-.06:.6f}:d=0.06,'
             f'adelay={at}:all=1[voice];[0:a][voice]amix=inputs=2:duration=first:normalize=0[a]')
    ff('-i',SOURCE,'-i',TAKE,'-filter_complex',filters,'-map','0:v','-map','[a]',
       '-c:v','copy','-c:a','aac','-b:a','224k','-movflags','+faststart','red-thread-full.mp4',cwd=work)
    shutil.copyfile(work/'red-thread-full.mp4',DEST)
    clip=OUT/'片段_红线游戏原声线.mp4'
    ff('-ss',f'{at/1000-1.75:.3f}','-i',DEST,'-t','8.50','-c:v','libx264',
       '-threads','4','-preset','veryfast','-crf','18','-c:a','aac','-movflags','+faststart',clip,cwd=work)
    print(f'{DEST}, insert {at/1000:.3f}s, {duration:.3f}s, atempo={pace:.3f}')


if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('--work',type=Path,required=True)
    patch(parser.parse_args().work)
