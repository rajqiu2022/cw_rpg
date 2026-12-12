"""Insert the series-only shadow beat before the original next-episode card."""
import argparse
import importlib.util
from pathlib import Path
import shutil
import subprocess
import wave

from imageio_ffmpeg import get_ffmpeg_exe
import numpy as np
from scipy import signal

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
OUT = ROOT / 'output/anime/linxi-motion-comic/part01'
SOURCE = OUT / '云影侠传_第一段_山道无名人_隶书字幕.mp4'
DEST = OUT / '云影侠传_第一段_山道无名人_门派密令版.mp4'
ASSETS = HERE / 'assets'
FF = get_ffmpeg_exe()
FPS, RATE = 24, 48000
INSERT_AT, END = 6502, 6584
DURATION = 10
VOICE_IN = 1.70
LINES = [(1.66, 3.09, '让他去竹尾。'), (4.07, 5.28, '别惊动他。')]


def ff(*args, cwd=None):
    subprocess.run([FF, '-v', 'error', '-y', *map(str, args)], cwd=cwd, check=True)


def pcm(path, channels):
    raw = subprocess.check_output([FF, '-v', 'error', '-i', str(path), '-ar', str(RATE),
                                   '-ac', str(channels), '-f', 'f32le', '-'])
    return np.frombuffer(raw, '<f4').reshape(-1, channels)


def sound(path):
    source = ROOT / 'game/art/audio/bgm/wuxia_20261011/story_tension.ogg'
    bed = pcm(source, 2)[4 * RATE:(4 + DURATION) * RATE].copy()
    bed *= .028 / np.sqrt(np.mean(bed**2))
    bed[:RATE//4] *= np.linspace(0, 1, RATE//4)[:, None]
    bed[-RATE:] *= np.linspace(1, 0, RATE)[:, None]
    voice = pcm(ASSETS / 'shadow-order-voice.wav', 1).ravel()
    voice = signal.sosfilt(signal.butter(2, [92, 5400], btype='bandpass', fs=RATE, output='sos'), voice)
    voice *= .38 / np.max(np.abs(voice))
    j = round(VOICE_IN * RATE)
    bed[j:j+len(voice)] += voice[:, None]

    # Quiet hall Foley: a short rustle as the assembled figures shift, then
    # the clustered heel taps that mark the group taking its leave.
    rng = np.random.default_rng(3203)
    n = round(.46 * RATE)
    t = np.arange(n) / RATE
    cloth = signal.sosfilt(signal.butter(2, [230, 3600], btype='bandpass', fs=RATE, output='sos'),
                          rng.standard_normal(n))
    envelope = .75*np.exp(-((t-.12)/.057)**2) + .45*np.exp(-((t-.23)/.037)**2)
    cloth = .052*cloth/np.max(np.abs(cloth))*envelope
    for offset, stereo in [(0.54, [1, .62]), (3.27, [.62, 1])]:
        k = round(offset * RATE)
        bed[k:k+n] += cloth[:, None] * stereo
    for at, pan, pitch in [(5.50, .22, 92), (5.72, .65, 117), (5.96, .38, 101)]:
        foot = (.045*np.sin(2*np.pi*pitch*t)*np.exp(-31*t)
                + .023*cloth*np.exp(-10*t))*(1-np.exp(-700*t))
        k = round(at * RATE)
        bed[k:k+n] += foot[:, None]*np.sqrt([1-pan, pan])
    with wave.open(str(path), 'wb') as wf:
        wf.setparams((2, 2, RATE, 0, 'NONE', ''))
        wf.writeframes((np.clip(bed, -.99, .99)*32767).astype('<i2').tobytes())


def captions(work):
    renderer = HERE.parent / 'part02/render_preview.py'
    spec = importlib.util.spec_from_file_location('accepted_caption_style', renderer)
    styles = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(styles)
    h = styles.subtitles({'tag': '', 'speaker': '', 'caption': ''}, DURATION).split('Dialogue:', 1)[0]
    (work / 'fonts').mkdir(exist_ok=True)
    styles.prepare_caption_font(work / 'fonts')
    (work / 'shadow.ass').write_text(h + ''.join(styles.dialogue('Talk', line, a, b, 172)
                                              for a, b, line in LINES), 'utf8')


def build(work):
    work = work.resolve()
    work.mkdir(parents=True, exist_ok=True)
    captions(work)
    sound(work / 'shadow.wav')
    wide = ASSETS / 'shadow-sect-hall.png'
    close = ASSETS / 'shadow-sect-command.png'
    # Establish the dais and both ranks before cutting nearer to the hooded
    # speaker. Keep the figure silhouettes and hall architecture consistent.
    def move(frames, start, delta, cx, cy):
        return ('scale=2160:3840:force_original_aspect_ratio=increase,crop=2160:3840,'
                f"zoompan=z='{start}+{delta}*(1-cos(PI*on/{frames-1}))/2':"
                f"x='(iw-iw/zoom)*{cx}':y='(ih-ih/zoom)*{cy}':d={frames}:s=1080x1920:fps=24,"
                'setsar=1,format=yuv420p')
    cats = f'[0:v]{move(85,1.0,.052,.50,.46)}[w];[1:v]{move(155,1.0,.115,.51,.44)}[c];'
    cats += '[w][c]concat=n=2:v=1:a=0,ass=shadow.ass:fontsdir=fonts[shot]'
    ff('-i', wide, '-i', close, '-i', 'shadow.wav', '-filter_complex_threads', 2,
       '-filter_complex', cats, '-map', '[shot]', '-map', '2:a', '-c:v', 'libx264',
       '-threads', 4, '-preset', 'veryfast', '-crf', 17, '-c:a', 'aac', '-b:a', '224k',
       'shadow.mp4', cwd=work)

    at = INSERT_AT / FPS
    merge = (
        f'[0:v]trim=end_frame={INSERT_AT},setpts=N/(24*TB)[head];'
        '[1:v]setpts=N/(24*TB)[insert];'
        f'[0:v]trim=start_frame={INSERT_AT}:end_frame={END},setpts=N/(24*TB)[tail];'
        '[head][insert][tail]concat=n=3:v=1:a=0[v];'
        f'[0:a]atrim=end={at:.9f},asetpts=PTS-STARTPTS,afade=t=out:st={at-.12:.9f}:d=0.12[a];'
        f'[1:a]atrim=end={DURATION},asetpts=PTS-STARTPTS[b];'
        f'[0:a]atrim=start={at:.9f}:end={END/FPS:.9f},asetpts=PTS-STARTPTS,afade=t=in:d=0.16[c];'
        '[a][b][c]concat=n=3:v=0:a=1[audio]'
    )
    ff('-i', SOURCE, '-i', 'shadow.mp4', '-filter_complex_threads', 3, '-filter_complex', merge,
       '-map', '[v]', '-map', '[audio]', '-c:v', 'libx264', '-threads', 6,
       '-preset', 'veryfast', '-crf', 18, '-pix_fmt', 'yuv420p', '-r', '24',
       '-c:a', 'aac', '-b:a', '224k', '-movflags', '+faststart', 'with-shadow.mp4', cwd=work)
    shutil.copyfile(work / 'with-shadow.mp4', DEST)
    shutil.copyfile(work / 'shadow.mp4', OUT / '片段_门派密令.mp4')
    print(DEST)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--work', required=True, type=Path)
    build(parser.parse_args().work)
