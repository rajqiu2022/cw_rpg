"""Offline series pickups: lock both men's identities and cast the woman's urgency."""
import argparse
import gc
import hashlib
import json
from pathlib import Path
import sys

import numpy as np
import soundfile as sf
import torch
from qwen_tts import Qwen3TTSModel

HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE.parent))
from record_game_hero import ANCHOR_SHA256, ANCHOR_TEXT

LINES=json.loads((HERE/'dialogue_pickups.json').read_text('utf-8'))
ACTING=('这是古代武侠剧的普通话现场对白。说话者是四十多岁到五十岁出头的村里妇人，'
        '嗓音稍粗、微哑，中音，不是少女，也不是老奶奶。丈夫被带走后，她找了三天，'
        '终于抓到可能帮忙的人。要明显听出焦急、紧张，话会赶一点，气息偶尔微颤，'
        '情绪是忍着的，不喊、不大哭、不夸张，不端着，也不要朗诵腔或新闻腔。'
        '重读关键线索，停顿短而自然，嘴贴近话筒，干声，无音乐、无回声。')
TANG_TEXT='我叫唐行舟，从洛阳来的。你落脚很稳，手却一直压着剑鞘。有话问我便是。'
WOMAN_ANCHOR='notice-10'
DELIVERY={
    'notice-02':'第三天！头一张下雨泡烂了。再不补，没人认得字了。',
    'notice-03':'我夫君那天出了门，说回来洗那只碗。后来听见有人喊，我追到街头，看见一伙黑衣人带他往城西去了！',
    'notice-04':'隔着那条街，我认不清脸，可认得他那件褂子！家里那只碗……我到现在还给他扣着。',
    'notice-08':'我午后都在这儿！只要雨不大。',
}


def model(root, kind):
    return Qwen3TTSModel.from_pretrained(str(root/'models'/f'Qwen3-TTS-12Hz-{kind}'),
        device_map='cuda:0',dtype=torch.bfloat16,attn_implementation='sdpa',local_files_only=True)


def save(path, samples, rate):
    waveform=np.asarray(samples,dtype=np.float32).reshape(-1)
    assert len(waveform)>rate*.5 and np.isfinite(waveform).all()
    sf.write(path,waveform,rate,subtype='PCM_16')
    print(f'{path.name}: {len(waveform)/rate:.2f}s',flush=True)


def collect(root,out):
    out.mkdir(exist_ok=True,parents=True)
    woman=LINES[WOMAN_ANCHOR]
    anchor=out/f'{WOMAN_ANCHOR}-4701.wav'
    if not anchor.exists():
        design=model(root,'1.7B-VoiceDesign')
        for seed in (4701,4782):
            torch.manual_seed(seed)
            waves,rate=design.generate_voice_design(text=woman['text'],language='Chinese',
                   instruct=ACTING+woman['direction'],max_new_tokens=195)
            save(out/f'{WOMAN_ANCHOR}-{seed}.wav',waves[0],rate)
        del design
        gc.collect()
        torch.cuda.empty_cache()

    hero=root/'voice-reference.wav'
    assert hashlib.sha256(hero.read_bytes()).hexdigest()==ANCHOR_SHA256
    refs={'woman':(anchor,woman['text']), 'hero':(hero,ANCHOR_TEXT),
          'tang':(HERE/'assets/voices-v1/stone-03.mp3',TANG_TEXT)}
    base=model(root,'0.6B-Base')
    for role,seeds in [('hero',(9132,18105)),('tang',(7814,10719)),('woman',(4701,4782))]:
        path,transcript=refs[role]
        if role=='tang':
            # qwen_tts/soundfile builds without MP3 support can share the WAV provided by the production export.
            path=out/'tang-reference.wav' if (out/'tang-reference.wav').exists() else path
        ref=base.create_voice_clone_prompt(ref_audio=str(path),ref_text=transcript)
        for seed in seeds:
            keys=[key for key,row in LINES.items() if row['role']==role and key!=WOMAN_ANCHOR
                  and not (out/f'{key}-{seed}.wav').exists()]
            if not keys:
                continue
            torch.manual_seed(seed)
            words=[DELIVERY.get(key,LINES[key]['text']) for key in keys]
            waves,rate=base.generate_voice_clone(text=words,language='Chinese',voice_clone_prompt=ref*len(keys),
                max_new_tokens=min(600,max(120,max(map(len,words))*7+60)))
            for key,y in zip(keys,waves,strict=True):
                save(out/f'{key}-{seed}.wav',y,rate)


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--game-voice-root',type=Path,required=True)
    p.add_argument('--out',type=Path,required=True)
    args=p.parse_args()
    collect(args.game_voice_root,args.out)
