import sys,json,re
from difflib import SequenceMatcher
from record import script,MODEL,fname
from pypinyin import lazy_pinyin
from faster_whisper import WhisperModel
p=next((MODEL/'asr-cache/hub/models--Systran--faster-whisper-base/snapshots').iterdir())
m=WhisperModel(str(p),device='cpu',compute_type='int8',cpu_threads=5)
def sounds(s):
    return lazy_pinyin(re.sub(r'[^\u3400-\u9fff]','',s))
for n in map(int,sys.argv[1:]):
 for i,(key,who,txt) in enumerate(script(n)):
    f=fname(n,i)
    if not f.exists():continue
    chunks,_=m.transcribe(str(f),language='zh',beam_size=2,condition_on_previous_text=False,initial_prompt="简体中文。冷孤云，沈青禾，唐行舟，林西，竹尾，赵无忌。")
    heard=''.join(c.text for c in chunks)
    print('%.2f'%SequenceMatcher(None,sounds(txt),sounds(heard)).ratio(),i,who,txt,heard,flush=True)
