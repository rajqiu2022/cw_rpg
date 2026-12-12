"""Rebuild the V14 opening picture without its old burned-in captions.

Only renders series masters. The finished V14 audio is copied without encoding.
"""
import argparse
import importlib.util
from pathlib import Path
import subprocess
import sys

import cv2

HERE = Path(__file__).resolve().parent
LINXI = HERE.parent
ROOT = LINXI.parents[1]
sys.path.insert(0, str(LINXI))
import render as episode

OPENING = ROOT / 'series/season01_review/dist/media/opening-live-v14.mp4'
OUTPUT = ROOT / 'output/anime/linxi-motion-comic/part01/云影侠传_第一段_山道无名人_隶书字幕.mp4'
FPS = 24
PROLOGUE = 2204
BODY = 4380


def load(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    mod = importlib.util.module_from_spec(spec)
    sys.modules[name] = mod
    sys.path.insert(0, str(path.parent))
    try:
        spec.loader.exec_module(mod)
    finally:
        # The historical renderers can insert sibling directories, too.
        sys.path.remove(str(path.parent))
    return mod


def ff(*args, cwd=None):
    subprocess.run([episode.FF, '-v', 'error', '-y', *map(str, args)], cwd=cwd, check=True)


def raw_export(dest, width, height, frames):
    with subprocess.Popen([episode.FF, '-v', 'error', '-y', '-f', 'rawvideo',
                           '-pix_fmt', 'rgb24', '-s', f'{width}x{height}', '-r', '24', '-i', '-',
                           '-vf', 'scale=1080:1920:flags=lanczos,setsar=1', '-an',
                           '-c:v', 'libx264', '-threads', '4', '-preset', 'veryfast', '-crf', '16',
                           '-pix_fmt', 'yuv420p', str(dest)], stdin=subprocess.PIPE) as enc:
        try:
            for frame in frames:
                enc.stdin.write(frame.tobytes())
        finally:
            enc.stdin.close()
        if enc.wait():
            raise RuntimeError(f'Picture export failed: {dest}')


def opening_picture(work):
    forge = load('forge_delivery', LINXI / 'du_forge_v14/forge.py')
    pair, cut = forge.prev, forge.c
    lieyun = load('lieyun_delivery', LINXI / 'lieyun_v8/render.py')
    director = load('director_delivery', LINXI / 'director_v2/edit.py')
    cues, _, shots, marks, count = director.plan_picture(work)
    assert count == 2138 and round(marks['letters'] * FPS) == cut.CUT == 705
    assert round(marks['ferry'] * FPS) >= lieyun.START and lieyun.END == 1379
    director.encode_picture(shots, work)
    ff('-f', 'concat', '-safe', 0, '-i', 'shots.txt', '-map', '0:v', '-c:v', 'copy',
       work / 'director-clean.mp4', cwd=work)
    print('Narrator picture master rebuilt', flush=True)

    # c.frame is the common atlas/scene layout. Suppress live text while retaining geography labels.
    cut.cues = []
    assert lieyun.c is cut

    def school(i, t, end):
        if i == 1:
            return pair.v12.practice(i, t, end)
        if i == 3:
            return pair.practice(i, t, end)
        return pair.live.practice(i, t, end)

    raw_export(work / 'schools.mp4', 720, 1280, (cut.frame(n, school) for n in range(cut.CUT)))
    raw_export(work / 'lieyun.mp4', 720, 1280,
               (lieyun.frame(n) for n in range(lieyun.START, lieyun.END)))
    print('Five schools, twin pupils and Lieyun rebuilt', flush=True)

    def smith():
        cap = cv2.VideoCapture(str(work / 'director-clean.mp4'))
        try:
            cap.set(cv2.CAP_PROP_POS_FRAMES, forge.A)
            ok, frame = cap.read()
            assert ok
            track = forge.PlateTrack(frame)
            for n in range(forge.B - forge.A):
                if n:
                    ok, frame = cap.read()
                    assert ok
                xy, scale = track.at(frame)
                yield forge.frame(frame, xy, scale, n)
            assert track.error < 1.5, track.error
        finally:
            cap.release()

    raw_export(work / 'forge.mp4', 1080, 1920, smith())
    before = sys.argv
    try:
        sys.argv = [str(LINXI / 'riders_v3/build.py'), str(work), '--grounded']
        riders = load('riders_delivery', LINXI / 'riders_v3/build.py')
        riders.render()
    finally:
        sys.argv = before
    assert riders.CUT + riders.N == PROLOGUE
    return cues, [(work / 'schools.mp4', 0, cut.CUT),
                  (work / 'director-clean.mp4', cut.CUT, lieyun.START),
                  (work / 'lieyun.mp4', 0, lieyun.END - lieyun.START),
                  (work / 'director-clean.mp4', lieyun.END, forge.A),
                  (work / 'forge.mp4', 0, forge.B - forge.A),
                  (work / 'director-clean.mp4', forge.B, riders.CUT),
                  (work / 'pass.mp4', 0, riders.N)]


def write_captions(part02, work, pre, shots, body):
    styles = part02.subtitles({'tag': '', 'speaker': '', 'caption': ''}, 1).split('Dialogue:', 1)[0]
    # Matching LiSu palette and proportions. The opening is full-bleed, so the
    # safe area is a little higher and the text has a soft, barely visible shadow.
    bottom = 248
    styles = styles.replace(f',{part02.TALK_BOTTOM},1\n', f',{bottom},1\n')
    path = work / 'fonts'
    path.mkdir(exist_ok=True)
    part02.prepare_caption_font(path)
    from shutil import copyfile
    copyfile(episode.ART / 'fonts/LXGWWenKaiLite-Regular.ttf', path / 'WenKai.ttf')

    def format_line(text):
        # Use punctuation breaks that keep no more than 17 characters per row.
        if len(text) <= 17:
            return text
        low, high = max(1, len(text) - 17), min(17, len(text) - 1)
        balance = len(text) / 2
        breaks = [i for i in range(low, high + 1) if text[i - 1] in '，。？！、；：']
        split = min(breaks or list(range(low, high + 1)), key=lambda i: abs(i - balance))
        return text[:split] + '\n' + text[split:]

    events = []
    soften = r'{\bord1.6\3a&H50&\blur0.8}'
    def caption(a, b, text, name):
        lines = format_line(text)
        events.append(part02.dialogue('Talk', soften + lines, a, b))
        if name and name != '旁白':
            margin = bottom + part02.TALK_LINE_STEP * len(lines.splitlines()) + 10
            events.append(part02.dialogue('Name', soften + name, a, b, margin))

    for a, b, text in pre:
        caption(a, b, text, '')
    lead = PROLOGUE / FPS
    titles = {'院': '林西村　·　师徒院落／清晨', '铺': '林西村　·　杜家铁铺',
              '路': '林西村外　·　后山道', '归': '回到师徒院落', '村': '林西村　·　村口'}
    for group, title in titles.items():
        start = next(s['start'] for s in shots if s['group'] == group) + lead
        events.append(part02.dialogue('Tag', r'{\an7\pos(72,148)}' + soften + title,
                                      start + .15, start + 3.05))
    for a, b, text, name in body:
        if len(text) > 34:
            cut = next((i for i in range(20, 32) if text[i - 1] in '，。？！、；：'), 30)
            t = a + (b - a) * cut / len(text)
            caption(lead + a, lead + t, text[:cut], name)
            caption(lead + t, lead + b, text[cut:], name)
        else:
            caption(lead + a, lead + b, text, name)
    (work / 'opening-lisu.ass').write_text(styles + ''.join(events), 'utf8')


def main(work):
    work = work.resolve()
    work.mkdir(exist_ok=True, parents=True)
    part02 = load('part02_caption_delivery', HERE / 'part02/render_preview.py')
    shots, dialogue = episode.plan()
    body = work / 'body-clean.mp4'
    assert sum(s['frames'] for s in shots) == BODY
    if not body.exists():
        episode.assemble(shots, dialogue, work, picture_master=body)
    pre, parts = opening_picture(work)
    assert sum(end - start for _, start, end in parts) == PROLOGUE
    write_captions(part02, work, pre, shots, dialogue)
    parts.append((body, 0, BODY))
    args, filters = [], []
    for i, (path, a, b) in enumerate(parts):
        args.extend(['-threads', 2, '-i', path])
        filters.append(f'[{i}:v]trim=start_frame={a}:end_frame={b},setpts=N/(24*TB)[v{i}]')
    filters.append(''.join(f'[v{i}]' for i in range(len(parts)))
                   + f'concat=n={len(parts)}:a=0:v=1,ass=opening-lisu.ass:fontsdir=fonts[v]')
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    temp = work / 'opening-lisu.mp4'
    print('Encoding subtitled opening; copying V14 audio', flush=True)
    ff(*args, '-i', OPENING, '-filter_complex_threads', 3, '-filter_complex', ';'.join(filters),
       '-map', '[v]', '-map', f'{len(parts)}:a:0', '-c:a', 'copy', '-c:v', 'libx264',
       '-threads', 6, '-preset', 'veryfast', '-crf', 18, '-pix_fmt', 'yuv420p',
       '-r', 24, '-fps_mode', 'cfr', '-movflags', '+faststart', temp, cwd=work)
    from shutil import copyfile
    copyfile(temp, OUTPUT)
    print(OUTPUT, flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--work', type=Path, required=True)
    main(parser.parse_args().work)
