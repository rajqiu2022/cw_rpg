"""Render named series dialogue through the production's existing Edge voice stack."""
import argparse
import asyncio
import json
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
TOOL = ROOT/'assets/processed/audio/wuxia_voice_sfx_expansion_20261022/runtime/edge_tts_731'
sys.path.insert(0,str(TOOL))
import edge_tts

CAST = {'hero':('zh-CN-YunxiNeural', 5, 3),
        'qinghe':('zh-CN-XiaoyiNeural', -7, -2),
        'tang':('zh-CN-YunxiNeural', 2, 7),
        'woman':('zh-CN-XiaoyiNeural', -14, -13)}


async def record(rows, dest):
    dest.mkdir(parents=True, exist_ok=True)
    sem = asyncio.Semaphore(4)
    async def one(cue):
        name, role, line = cue['id'], cue['role'], cue['text']
        out = dest/f'{name}.mp3'
        if out.is_file() and out.stat().st_size > 1000:
            return
        voice, rate, pitch = CAST[role]
        async with sem:
            error = None
            for attempt in range(2):
                try:
                    take = out.with_suffix('.part')
                    synth = edge_tts.Communicate(line,voice,rate=f'{cue.get("rate",rate):+d}%',
                                                pitch=f'{cue.get("pitch",pitch):+d}Hz')
                    await asyncio.wait_for(synth.save(take),timeout=14)
                    if take.stat().st_size <= 1000:
                        raise RuntimeError('Empty voice')
                    take.replace(out)
                    print(out.name,flush=True)
                    return
                except (Exception, asyncio.TimeoutError) as e:
                    error=e
                    if attempt == 0:
                        await asyncio.sleep(0.65)
            raise RuntimeError(f'{name} / {voice}: {error!r}') from error
    await asyncio.gather(*(one(cue) for cue in rows))


if __name__ == '__main__':
    p=argparse.ArgumentParser()
    p.add_argument('plan',type=Path)
    p.add_argument('output',type=Path)
    p.add_argument('--role',choices=CAST)
    args=p.parse_args()
    plan=json.loads(args.plan.read_text('utf8'))
    rows=plan.get('lines') or [cue for block in plan['blocks'] for cue in block['lines']]
    if args.role:
        rows=[cue for cue in rows if cue['role']==args.role]
    asyncio.run(record(rows,args.output))
