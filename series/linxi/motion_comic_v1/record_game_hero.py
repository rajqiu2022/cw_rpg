"""Record series-only pickups from the game's pinned Cold Guyun voice anchor."""
import argparse
import hashlib
import json
from pathlib import Path
import time

import numpy as np
import soundfile as sf
import torch
from qwen_tts import Qwen3TTSModel

HERE = Path(__file__).resolve().parent
ANCHOR_SHA256 = '4421e1a47a426cd25a80482a0b7c889f2d39e2ff292a732eac4f9a5b2bc4d02e'
ANCHOR_TEXT = '朋友，先坐。酒还有半壶，今晚的路也长。你慢慢说，这一趟，我陪你走。'
# The first line uses the spoken pronunciation jì; the visible script stays 系.
PERFORMANCE = {'hero-red-thread': '把线记上。往后，换我来找你。',
               'gate-03': '疼，带子一提就疼。'}


def jobs():
    plan = json.loads((HERE/'part02/episode02.json').read_text('utf-8'))
    lines = {row['id']: row['text'] for block in plan['blocks'] for row in block['lines']
             if row['role'] == 'hero'}
    assert len(lines) == 10
    return {'hero-red-thread': '把线系上。往后换我来找你。', **lines}


def record(voice_root, out, seeds, only=None):
    anchor = voice_root/'voice-reference.wav'
    if hashlib.sha256(anchor.read_bytes()).hexdigest() != ANCHOR_SHA256:
        raise ValueError('The reference must exactly match the original game voice anchor.')
    model = Qwen3TTSModel.from_pretrained(
        str(voice_root/'models/Qwen3-TTS-12Hz-0.6B-Base'),
        device_map='cuda:0', dtype=torch.bfloat16, attn_implementation='sdpa',
        local_files_only=True,
    )
    ref = model.create_voice_clone_prompt(ref_audio=str(anchor), ref_text=ANCHOR_TEXT)
    # Establish the sensitive pickup first; then batch similar-length lines.
    lines = jobs()
    pending = ([[key] for key in only] if only else
               [['hero-red-thread'], *[list(lines)[i:i+4] for i in range(1,len(lines),4)]])
    out.mkdir(parents=True, exist_ok=True)
    for seed in seeds:
        for keys in pending:
            keys = [key for key in keys if not (out/f'{key}-{seed}.wav').is_file()]
            if not keys:
                continue
            start = time.monotonic()
            torch.manual_seed(seed)
            words = [PERFORMANCE.get(key,lines[key]) for key in keys]
            waves, rate = model.generate_voice_clone(
                text=words, language='Chinese', voice_clone_prompt=ref*len(keys),
                max_new_tokens=max(130, max(map(len,words))*7+60),
            )
            for key, wave in zip(keys, waves, strict=True):
                x = np.asarray(wave, dtype=np.float32).reshape(-1)
                assert x.size and np.isfinite(x).all()
                sf.write(out/f'{key}-{seed}.wav', x, rate, subtype='PCM_16')
                print(f'{key} {seed} {len(x)/rate:.2f}s', flush=True)
            print(f'Batch {time.monotonic()-start:.1f}s', flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--game-voice-root', required=True, type=Path)
    parser.add_argument('--out', required=True, type=Path)
    parser.add_argument('--seeds', nargs='+', type=int, default=[7814,10719])
    parser.add_argument('--cues', nargs='+', choices=jobs())
    args = parser.parse_args()
    record(args.game_voice_root, args.out, args.seeds, args.cues)
