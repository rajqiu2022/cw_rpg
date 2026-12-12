"""Re-cut the order into the prologue and repair Qinghe's address, series only."""
import argparse
import importlib.util
from pathlib import Path
import shutil
import sys
import wave

import numpy as np
from scipy import signal

from add_shadow_tag import HERE, ROOT, OUT, SOURCE, ASSETS, ff, pcm, FPS, RATE

sys.path.insert(0, str(HERE.parent))
import render_opening_delivery as opening

EPISODE = opening.episode
BEFORE_LINXI = 1379  # 57.458 s, after the last line at the ferry
SECTION_FRAMES = 240
DEST = OUT / '云影侠传_第一段_山道无名人_序幕密令版.mp4'
CUES = [(1.12, 3.20, '挡我者死！'), (3.82, 5.78, '盟主威武！')]


def order_audio(work):
    length = SECTION_FRAMES * RATE // FPS
    source = ROOT / 'game/art/audio/bgm/wuxia_20261011/story_tension.ogg'
    bed = pcm(source, 2)[RATE*4:RATE*4+length].copy()
    bed *= .024 / np.sqrt(np.mean(bed**2))
    bed[:RATE//5] *= np.linspace(0, 1, RATE//5)[:, None]
    bed[-RATE:] *= np.linspace(1, 0, RATE)[:, None]
    voices = ASSETS / 'mandarin-order'

    def take(name):
        return pcm(voices / f'{name}.wav', 1).ravel()

    def add(buf, clip, t, gains):
        start = round(t * RATE)
        buf[start:start+len(clip)] += clip[:, None]*gains

    leader = take('leader-winrt')
    eq = signal.sosfilt(signal.butter(2, [70, 5300], btype='bandpass', fs=RATE, output='sos'), leader)
    # Add a little chest resonance without obscuring consonants.
    eq += .28*signal.sosfilt(signal.butter(2, [95, 285], btype='bandpass', fs=RATE, output='sos'), eq)
    eq *= .38 / np.max(np.abs(eq))
    add(bed, eq, 1.18, [1, 1])
    group = np.zeros_like(bed)
    for n, delay, pan, shift, level in [(1, 0, .50, 1, 1.40), (2, .018, .77, .995, .62),
                                         (3, .032, .31, 1, .58), (1, .050, .11, .95, .44),
                                         (2, .064, .89, 1.06, .38)]:
        raw = take(f'group-{n:02d}')
        raw = signal.resample(raw, round(len(raw)/shift))
        raw /= np.max(np.abs(raw))
        add(group, raw, 3.92 + delay, level*np.sqrt([1-pan, pan]))
    group *= .57 / np.max(np.abs(group))
    bed += group
    # Short sidewall reflections of the group only; no long echo on the lead.
    for ms, gain in [(40, .085), (71, .047)]:
        delay = RATE * ms // 1000
        bed[delay:] += group[:-delay, ::-1]*gain
    # A brief swell of cloth on the exact cut to raised fists.
    rng = np.random.default_rng(8771)
    n = RATE//3
    t = np.arange(n)/RATE
    dust = signal.sosfilt(signal.butter(2, [260, 4200], btype='bandpass', fs=RATE, output='sos'),
                         rng.standard_normal(n))
    dust = dust / np.max(abs(dust)) * .052 * np.exp(-((t-.10)/.056)**2)
    add(bed, dust, 3.72, [.72, 1])
    assert np.max(abs(bed)) < .95
    with wave.open(str(work / 'order.wav'), 'wb') as file:
        file.setparams((2, 2, RATE, 0, 'NONE', ''))
        file.writeframes((bed*32767).astype('<i2').tobytes())


def order_picture(work, style):
    order_audio(work)
    header = style.subtitles({'tag':'', 'speaker':'', 'caption':''}, 10).split('Dialogue:', 1)[0]
    ass = header + ''.join(style.dialogue('Talk', text, a, b, 172) for a,b,text in CUES)
    (work / 'order.ass').write_text(ass, 'utf8')

    def move(count, base, zoom):
        return ('scale=2160:3840:force_original_aspect_ratio=increase,crop=2160:3840,'
                f"zoompan=z='{base}+{zoom}*(1-cos(PI*on/{count-1}))/2':"
                f"x='(iw-iw/zoom)*0.50':y='(ih-ih/zoom)*0.46':d={count}:s=1080x1920:fps=24,"
                'setsar=1,format=yuv420p')
    shots = [(28, 1., .027), (64, 1., .09), (148, 1.014, .045)]
    filters = ';'.join(f'[{i}:v]{move(*shot)}[s{i}]' for i,shot in enumerate(shots))
    filters += ';[s0][s1][s2]concat=n=3:v=1:a=0,ass=order.ass:fontsdir=fonts[v]'
    ff('-i', ASSETS/'shadow-sect-hall.png', '-i', ASSETS/'shadow-sect-command.png',
       '-i', ASSETS/'shadow-sect-chant.png', '-i', 'order.wav', '-filter_complex_threads', 2,
       '-filter_complex', filters, '-map', '[v]', '-map', '3:a', '-c:v', 'libx264',
       '-threads', 4, '-crf', 16, '-preset', 'veryfast', '-c:a', 'aac', '-b:a', '224k',
       '-movflags', '+faststart', 'sect-order.mp4', cwd=work)


def qinghe_patch(work, style, body):
    shots, all_cues = EPISODE.plan()
    if body is None:
        body = work / 'body-clean.mp4'
        if not body.is_file():
            EPISODE.assemble(shots, all_cues, work, picture_master=body)
    ask = next(shot for shot in shots if shot['key']=='Q/ask_to_go')
    start = round(ask['start']*FPS)
    end = start + ask['frames']
    assert any(text == '孤云，带我一道去，好不好？' for _,_,text,_ in all_cues)
    opening.write_captions(style, work, [], shots, all_cues)
    EPISODE.mix_episode(shots, work)
    video = (f'trim=start_frame={start}:end_frame={end},'
             f'setpts=(N+{opening.PROLOGUE+start})/(24*TB),'
             'ass=opening-lisu.ass:fontsdir=fonts,setpts=N/(24*TB)')
    audio = (f'atrim=start={start/FPS:.9f}:end={end/FPS:.9f},asetpts=PTS-STARTPTS,'
             f'afade=t=in:d=0.02,afade=t=out:st={(end-start)/FPS-.02:.9f}:d=0.02')
    ff('-threads', 3, '-i', body, '-i', 'mix.wav', '-map', '0:v', '-map', '1:a',
       '-vf', video, '-af', audio, '-r', 24, '-c:v', 'libx264', '-crf', 16,
       '-preset', 'veryfast', '-threads', 4, '-c:a', 'pcm_s16le', 'qinghe-patched.mkv', cwd=work)
    return opening.PROLOGUE+start, opening.PROLOGUE+end


def build(work, body):
    work = work.resolve()
    work.mkdir(parents=True, exist_ok=True)
    style = opening.load('opening_style_recut', HERE.parent/'part02/render_preview.py')
    (work/'fonts').mkdir(exist_ok=True)
    style.prepare_caption_font(work/'fonts')
    order_picture(work, style)
    a, b = qinghe_patch(work, style, body)
    total = opening.PROLOGUE+opening.BODY
    clips = [(0,0,BEFORE_LINXI), (1,0,SECTION_FRAMES), (0,BEFORE_LINXI,a), (2,0,b-a), (0,b,total)]
    vid, aud = [], []
    for i,(src,start,end) in enumerate(clips):
        vid.append(f'[{src}:v]trim=start_frame={start}:end_frame={end},setpts=N/(24*TB)[v{i}]')
        fade = ''
        if i in (2,4):
            fade = ',afade=t=in:d=0.02'
        if i in (0,2):
            fade += f',afade=t=out:st={(end-start)/FPS-.02:.9f}:d=0.02'
        aud.append(f'[{src}:a]atrim=start={start/FPS:.9f}:end={end/FPS:.9f},asetpts=PTS-STARTPTS{fade}[a{i}]')
    filters = ';'.join(vid+aud)
    filters += ';[v0][v1][v2][v3][v4]concat=n=5:v=1:a=0[v]'
    filters += ';[a0][a1][a2][a3][a4]concat=n=5:v=0:a=1[audio]'
    print(f'Order at {BEFORE_LINXI/FPS:.3f}s; Qinghe address patch {a/FPS:.3f}s–{b/FPS:.3f}s in source', flush=True)
    ff('-i', SOURCE, '-i', 'sect-order.mp4', '-i', 'qinghe-patched.mkv',
       '-filter_complex_threads', 3, '-filter_complex', filters, '-map', '[v]', '-map', '[audio]',
       '-r', 24, '-fps_mode', 'cfr', '-c:v', 'libx264', '-threads', 6, '-preset', 'veryfast',
       '-crf', 18, '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '224k', '-movflags', '+faststart',
       'opening-recut.mp4', cwd=work)
    shutil.copyfile(work/'opening-recut.mp4', DEST)
    shutil.copyfile(work/'sect-order.mp4', OUT/'片段_序幕密令.mp4')
    print(DEST)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--work', type=Path, required=True)
    parser.add_argument('--body-master', type=Path)
    opts = parser.parse_args()
    build(opts.work, opts.body_master.resolve() if opts.body_master else None)
