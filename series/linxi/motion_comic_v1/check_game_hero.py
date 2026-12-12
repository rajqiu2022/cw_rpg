"""Check candidate pronunciations without fetching a model or changing game assets."""
import argparse
from difflib import SequenceMatcher
import json
from pathlib import Path
import re

from faster_whisper import WhisperModel
import numpy as np
from pypinyin import lazy_pinyin
import soundfile as sf

from record_game_hero import jobs


def syllables(text):
    return lazy_pinyin(re.sub(r'[^\u3400-\u9fff]', '', text))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('takes', type=Path)
    parser.add_argument('whisper', type=Path)
    args = parser.parse_args()
    model = WhisperModel(str(args.whisper), device='cpu', compute_type='int8', cpu_threads=4,
                         local_files_only=True)
    for path in sorted(args.takes.glob('*.wav')):
        cue, seed = path.stem.rsplit('-',1)
        x, rate = sf.read(path)
        voiced = np.flatnonzero(abs(x)>.006)
        seconds = (voiced[-1]-voiced[0])/rate
        out, _ = model.transcribe(str(path), language='zh', beam_size=4,
                                  condition_on_previous_text=False, vad_filter=False,
                                  initial_prompt='简体中文。孤云、沈青禾、唐行舟、林西、竹尾村。')
        text = ''.join(s.text for s in out).strip()
        score = SequenceMatcher(None,syllables(jobs()[cue]),syllables(text),autojunk=False).ratio()
        print(json.dumps({'cue': cue, 'seed': seed, 'sec': round(seconds,3), 'score': round(score,3),
                          'recognized': text}, ensure_ascii=False), flush=True)
