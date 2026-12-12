"""Render an isolated motion-comic animatic, never a game resource."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from tempfile import TemporaryDirectory
import json
import os
import shutil
import subprocess

from PIL import Image
from imageio_ffmpeg import get_ffmpeg_exe

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
ART = ROOT / 'game/art'
OUTPUT = ROOT / 'output/anime/linxi-motion-comic/part02'
ASSETS = HERE / 'assets'
TITLE = '云影侠传_第二段_贴告示的人家_隶书字幕v3'
FPS = 24
W, H = 1080, 1920
FF = get_ffmpeg_exe()
TALK_BOTTOM = 130
TALK_LINE_STEP = 72


def prepare_caption_font(fonts):
    """Use the installed LiSu face for rendering; don't bundle the font."""
    source = Path(os.environ.get('MOTION_COMIC_LISU_FONT',
                                str(Path(os.environ.get('WINDIR', 'C:/Windows'))
                                    / 'Fonts/SIMLI.TTF')))
    if not source.is_file():
        raise FileNotFoundError('Set MOTION_COMIC_LISU_FONT to an installed LiSu SIMLI.TTF.')
    shutil.copyfile(source, fonts / 'LiSu.ttf')


def ff(*args, cwd=None):
    subprocess.run(
        [FF, '-hide_banner', '-loglevel', 'error', '-y', *map(str, args)],
        cwd=cwd, check=True,
    )


def ass_time(seconds):
    n = round(seconds * 100)
    return f'{n // 360000}:{n // 6000 % 60:02}:{n // 100 % 60:02}.{n % 100:02}'


def dialogue(style, line, start, end, bottom_margin=0):
    line = line.replace('\n', r'\N')
    return f'Dialogue: 0,{ass_time(start)},{ass_time(end)},{style},,0,0,{bottom_margin},,{line}\n'


def subtitles(shot, length):
    header = f'''[Script Info]
ScriptType: v4.00+
PlayResX: 1080
PlayResY: 1920
WrapStyle: 2
ScaledBorderAndShadow: yes
[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Tag,LXGW WenKai Lite,37,&H00B1C4D4,&H00B1C4D4,&H00101D20,&H00101D20,0,0,0,0,100,100,1.5,0,1,0,0,8,52,52,106,1
Style: Talk,LiSu,68,&H00E0EDF3,&H00E0EDF3,&H000E1817,&H000E1817,0,0,0,0,82,102,0,0,1,0,0,2,64,64,{TALK_BOTTOM},1
Style: Name,LiSu,43,&H00A5C4D7,&H00A5C4D7,&H000E1817,&H000E1817,0,0,0,0,94,102,3,0,1,0,0,2,64,64,0,1
Style: Footer,LXGW WenKai Lite,23,&H009EAAA7,&H009EAAA7,&H00101D20,&H00101D20,0,0,0,0,100,100,1.5,0,1,0,0,7,36,36,34,1
Style: Paper,LXGW WenKai Lite,35,&H00263137,&H00263137,&H00000000,&H00000000,1,0,0,0,100,100,10,0,1,0,0,5,0,0,0,1
[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
'''
    lines = [
        dialogue('Footer', '云影侠传　／　第二段预演', 0, length),
        dialogue('Tag', shot['tag'], 0, length),
    ]
    if shot['caption']:
        if shot['speaker']:
            # Anchor the name to the text block, not to a fixed spot in the frame.
            name_margin = TALK_BOTTOM + len(shot['caption'].splitlines()) * TALK_LINE_STEP + 10
            lines.append(dialogue('Name', shot['speaker'], 0.2, length, name_margin))
        lines.append(dialogue('Talk', shot['caption'], 0.2, length))
    if shot.get('notice'):
        # Type is placed in post, keeping the original clean illustration.
        lines.append(dialogue('Paper', r'{\pos(465,598)}寻人', 0, length))
    return header + ''.join(lines)


def render_shot(shot, folder):
    frames = round(shot['seconds'] * FPS)
    seconds = frames / FPS
    source = ASSETS / shot['asset']
    with Image.open(source) as ref:
        sw, sh = ref.size
    crop = shot.get('crop', [sw, sh, 0, 0])
    cw, ch, x, y = crop
    if not (cw + x <= sw and ch + y <= sh):
        raise ValueError(f'{shot["id"]}: crop outside source {sw}×{sh}')
    ratio = min(1030 / cw, 1500 / ch)
    fw, fh = (int(d * ratio / 2) * 2 for d in (cw, ch))
    pad_x = (W - fw) // 2
    pad_y = (H - fh) // 2 - 54
    name = shot['id']
    (folder / f'{name}.ass').write_text(subtitles(shot, seconds), 'utf8')
    zoom = shot['zoom']
    movement = (
        f',scale={fw * 2}:{fh * 2},zoompan=z=\'1+{zoom}*on/{max(1,frames - 1)}\''
        f':x=\'iw*(1-1/zoom)*0.5\':y=\'ih*(1-1/zoom)*0.45\':d=1:s={fw}x{fh}:fps={FPS}'
        if zoom else f',scale={fw}:{fh}'
    )
    pipeline = (
        f'crop={cw}:{ch}:{x}:{y}{movement},setsar=1,'
        f'pad={W}:{H}:{pad_x}:{pad_y}:0x171e1a,'
        f'drawbox=x={pad_x-2}:y={pad_y-2}:w={fw+4}:h={fh+4}:c=0x9d8460@0.75:t=2,'
        f'ass={name}.ass:fontsdir=fonts,format=yuv420p'
    )
    ff('-loop', 1, '-framerate', FPS, '-i', source, '-vf', pipeline,
       '-an', '-frames:v', frames, '-c:v', 'libx264', '-threads', 2,
       '-preset', 'veryfast', '-crf', 21, f'{name}.mp4', cwd=folder)
    return frames


def main():
    shots = json.loads((HERE / 'shotlist.json').read_text('utf8'))
    OUTPUT.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(prefix='animatic-', dir=OUTPUT) as temp:
        folder = Path(temp)
        (folder / 'fonts').mkdir()
        (folder / 'fonts/LXGWWenKaiLite-Regular.ttf').write_bytes(
            (ART / 'fonts/LXGWWenKaiLite-Regular.ttf').read_bytes()
        )
        prepare_caption_font(folder / 'fonts')
        with ThreadPoolExecutor(max_workers=3) as pool:
            frames = list(pool.map(lambda shot: render_shot(shot, folder), shots))
        time = 0
        timing = []
        for shot, count in zip(shots, frames):
            timing.append({'id':shot['id'], 'start':time / FPS, 'end':(time+count) / FPS})
            time += count
        duration = time / FPS
        contact = next(meta['start'] for meta, shot in zip(timing, shots) if shot.get('sfx') == 'wood')
        (folder / 'join.txt').write_text(''.join(
            f"file '{shot['id']}.mp4'\nduration {count / FPS:.8f}\n"
            for shot, count in zip(shots, frames)
        ), 'utf8')
        mix = (
            f'[1:a]volume=0.22,afade=t=in:d=1.7,afade=t=out:st={duration-3.5:.5f}:d=3.5[bed];'
            f'[2:a]volume=0.5,adelay={round(contact*1000)}:all=1[accent];'
            '[bed][accent]amix=inputs=2:duration=first:normalize=0[mix]'
        )
        movie = folder / 'preview.mp4'
        ff('-f','concat','-safe',0,'-i','join.txt','-stream_loop',-1,'-i',
           ART / 'audio/bgm/bgm_jianghu_journey_v4.wav','-i',ART / 'audio/battle/basic_staff_hit.wav',
           '-filter_complex',mix,'-map','0:v','-map','[mix]', '-t',duration,
           '-c:v','copy','-c:a','aac','-b:a','160k','-movflags','+faststart',movie,cwd=folder)
        movie.replace(OUTPUT / f'{TITLE}.mp4')
        (OUTPUT / 'shot-timing.json').write_text(json.dumps(timing, indent=2), 'utf8')
    print(f'{len(shots)} shots, {duration:.3f} s, {OUTPUT / (TITLE + ".mp4")}')


if __name__ == '__main__':
    main()
