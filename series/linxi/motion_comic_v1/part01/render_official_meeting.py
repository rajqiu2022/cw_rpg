"""Insert the anonymous court meeting after the sect's order, before Linxi."""
import argparse
import importlib.util
import json
from pathlib import Path
import shutil
import wave

import numpy as np
from scipy import signal

from add_shadow_tag import HERE, ROOT, OUT, ASSETS, ff, pcm, FPS, RATE

SOURCE = OUT / '云影侠传_第一段_山道无名人_序幕密令版.mp4'
OUTPUT = OUT / '云影侠传_第一段_山道无名人_官府暗线版.mp4'
CLIP = OUT / '片段_官府暗线.mp4'
PLAN = json.loads((HERE / 'official_meeting.json').read_text('utf8'))
N = PLAN['duration_frames']
INSERT = PLAN['insert_at_frame']
TRIM_PAD = 0.09


def audio_and_cues(work):
    length = N * RATE // FPS
    track = ROOT/'game/art/audio/bgm/wuxia_20261011/story_tension.ogg'
    bed = pcm(track,2)[19*RATE:19*RATE+length].copy()
    assert len(bed) == length
    bed *= .015 / np.sqrt(np.mean(bed**2))
    for secs, side in [(0.32, 'first'), (1.12, 'last')]:
        k = round(RATE * secs)
        if side == 'first':
            bed[:k] *= np.linspace(0,1,k)[:,None]
        else:
            bed[-k:] *= np.linspace(1,0,k)[:,None]
    records = ASSETS / 'mandarin-official-meeting'
    cues = []
    for line in PLAN['lines']:
        raw = pcm(records / (line['id']+'.wav'),1).ravel()
        gate = np.flatnonzero(np.abs(raw) > .009)
        assert len(gate) > 100
        raw = raw[max(0, gate[0]-round(TRIM_PAD*RATE)):gate[-1]+round(TRIM_PAD*RATE)].copy()
        low, high = (65, 5000) if line['role']=='leader' else (115, 5600)
        raw = signal.sosfilt(signal.butter(2, [low, high], btype='bandpass', fs=RATE, output='sos'),raw)
        raw[0:240] *= np.linspace(0,1,240)
        raw[-720:] *= np.linspace(1,0,720)
        raw *= (.37 if line['role']=='leader' else .32) / np.max(np.abs(raw))
        start = round(line['start']*RATE)
        end = start + len(raw)
        assert end < length
        bed[start:end] += raw[:,None] * ([1,.94] if line['role']=='leader' else [.94,1])
        cues.append((line['start']+.01, end/RATE+.26, line['text']))
    assert all(a[1] < b[0] for a,b in zip(cues,cues[1:])), cues
    # A short wood-and-bronze knock places the closed case before the first word.
    t = np.arange(RATE//4) / RATE
    tap = .045*(np.sin(t*np.pi*2*149)+.21*np.sin(t*np.pi*2*575))*np.exp(-t*38)*(1-np.exp(-750*t))
    k = int(.66*RATE)
    bed[k:k+len(tap)] += tap[:,None] * [.73,1]
    assert abs(bed).max() < .95
    with wave.open(str(work/'meeting.wav'),'wb') as f:
        f.setparams((2,2,RATE,0,'NONE',''))
        f.writeframes((bed*32767).astype('<i2').tobytes())
    return cues


def render_clip(work):
    spec = importlib.util.spec_from_file_location('meeting_lisu', HERE.parent/'part02/render_preview.py')
    style = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(style)
    (work/'fonts').mkdir(exist_ok=True)
    style.prepare_caption_font(work/'fonts')
    cues = audio_and_cues(work)
    header = style.subtitles({'tag':'','speaker':'','caption':''},N/FPS).split('Dialogue:',1)[0]
    (work/'meeting.ass').write_text(header+''.join(style.dialogue('Talk',text,a,b,166)
                                                   for a,b,text in cues),'utf8')

    def shot(count, zoom, push, cx, cy):
        return ('scale=2160:3840:force_original_aspect_ratio=increase,crop=2160:3840,'
                f"zoompan=z='{zoom}+{push}*(1-cos(PI*on/{count-1}))/2':"
                f"x='(iw-iw/zoom)*{cx}':y='(ih-ih/zoom)*{cy}':d={count}:s=1080x1920:fps=24,"
                'setsar=1,format=yuv420p')

    timings = [(101,1,.052,.50,.44), (94,1.58,.115,.48,.68), (N-195,1,.075,.44,.40)]
    filters = ';'.join(f'[{i}:v]{shot(*timing)}[p{i}]' for i,timing in enumerate(timings))
    filters += ';[p0][p1][p2]concat=n=3:v=1:a=0,ass=meeting.ass:fontsdir=fonts[v]'
    wide = ASSETS/'official-meeting-table.png'
    near = ASSETS/'official-meeting-reply.png'
    ff('-i',wide,'-i',wide,'-i',near,'-i','meeting.wav','-filter_complex_threads',2,
       '-filter_complex',filters,'-map','[v]','-map','3:a','-c:v','libx264','-threads',4,
       '-preset','veryfast','-crf',16,'-c:a','aac','-b:a','224k','-movflags','+faststart',
       'meeting.mp4',cwd=work)
    print('Cues:', cues, flush=True)


def build(work):
    work = work.resolve()
    work.mkdir(exist_ok=True,parents=True)
    render_clip(work)
    at = INSERT/FPS
    filters = (
        f'[0:v]trim=end_frame={INSERT},setpts=N/(24*TB)[before];'
        f'[1:v]trim=end_frame={N},setpts=N/(24*TB)[added];'
        f'[0:v]trim=start_frame={INSERT},setpts=N/(24*TB)[after];'
        '[before][added][after]concat=n=3:v=1:a=0[v];'
        f'[0:a]atrim=end={at:.9f},asetpts=PTS-STARTPTS,afade=t=out:st={at-.07:.9f}:d=0.07[a0];'
        f'[1:a]atrim=end={N/FPS:.9f},asetpts=PTS-STARTPTS[a1];'
        f'[0:a]atrim=start={at:.9f},asetpts=PTS-STARTPTS,afade=t=in:d=0.045[a2];'
        '[a0][a1][a2]concat=n=3:v=0:a=1[a]'
    )
    ff('-i',SOURCE,'-i','meeting.mp4','-filter_complex_threads',3,'-filter_complex',filters,
       '-map','[v]','-map','[a]','-r',24,'-fps_mode','cfr','-c:v','libx264','-threads',6,
       '-preset','veryfast','-crf',18,'-pix_fmt','yuv420p','-c:a','aac','-b:a','224k',
       '-movflags','+faststart','opening-official.mp4',cwd=work)
    shutil.copyfile(work/'opening-official.mp4',OUTPUT)
    shutil.copyfile(work/'meeting.mp4',CLIP)
    print(OUTPUT, flush=True)


if __name__=='__main__':
    p = argparse.ArgumentParser()
    p.add_argument('--work',required=True,type=Path)
    build(p.parse_args().work)
