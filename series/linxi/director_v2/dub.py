"""Neural male actor. Render complete clauses, never individual syllables."""
import asyncio,hashlib,json,sys
from pathlib import Path
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[2]
DEST=ROOT/'output/anime/linxi_prologue_director_v2'
TAKES=DEST/'素材/旁白分轨'
sys.path.insert(0,str(ROOT/'assets/processed/audio/wuxia_voice_sfx_expansion_20261022/runtime/edge_tts_731'))
import edge_tts
SCORE=json.loads((HERE/'score.json').read_text('utf8'))
VOICE='zh-CN-YunjianNeural'
def name(key,i,row):
    return TAKES/f'{key}-{i+1}-{hashlib.sha256(str((VOICE,row[:3])).encode()).hexdigest()[:8]}.mp3'
async def record():
    TAKES.mkdir(parents=True,exist_ok=True);sem=asyncio.Semaphore(3)
    async def one(key,i,row):
        text,rate,pitch,pause=row;final=name(key,i,row)
        if final.exists() and final.stat().st_size>1500:return
        async with sem:
            for k in range(3):
                try:
                    tmp=final.with_suffix('.partial')
                    await asyncio.wait_for(edge_tts.Communicate(text,VOICE,rate=f'{rate:+d}%',pitch=f'{pitch:+d}Hz').save(str(tmp)),35)
                    if tmp.stat().st_size<1500:raise ValueError('empty voice')
                    tmp.replace(final);return
                except Exception:
                    if k==2:raise
                    await asyncio.sleep(1+k)
    await asyncio.gather(*(one(key,i,r) for key,title,rows in SCORE for i,r in enumerate(rows)))
if __name__=='__main__':asyncio.run(record())
