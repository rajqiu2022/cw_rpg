"""Series-only dialogue. Uses local game voices and the established Linxi prompts."""
import sys,os,time,hashlib,re
from pathlib import Path
HERE=Path(__file__).resolve().parent
BASE=HERE.parent
sys.path[:0]=[str(BASE),str(BASE/'part02')]
V=HERE/'voices'
ROOT=BASE.parents[2]/'game/art/audio/voices/ch1'
REF=Path('G:/YunYing-QA/linxi-five-20261212/takes')
MODEL=Path('C:/RPGReleaseQA_20261122/hero_voice_20261128')
CAST={'G':'冷孤云','Q':'沈青禾','T':'唐行舟','I':'客栈掌柜','P':'护商镖师','S':'守村人','H':'被掳男子','W':'焦急妇人','B':'废宅守卫','Z':'赵无忌'}
def script(n):
    lines=[]
    for row in (HERE/f'{n}.txt').read_text('utf-8-sig').splitlines():
        if not row.strip() or row.startswith('#'):continue
        key,who,txt=row.split(' ',2)
        lines.append((key,who,txt))
    return lines
def fname(n,i):
    return V/f'{n}-{i:03}.wav'
def run(nums,seed):
    from record_game_hero import ANCHOR_TEXT
    from record_dialogue_pickups import model,TANG_TEXT
    import torch,soundfile as sf,numpy as np
    refs={'G':(MODEL/'voice-reference.wav',ANCHOR_TEXT),
          'Q':(REF/'qinghe.wav','那就先问人。真少了一个，最先察觉的不会是管路引的。'),
          'T':(REF/'tang.wav',TANG_TEXT),
          'W':(BASE/'part02/assets/dialogue-pickups-v1/notice-10.wav','旧客栈后头。转过去就看不见了。'),
          'I':(ROOT/'ch1_s2_inn_keeper_repeat/客栈老板_reply_seg01_dialog.mp3','那以后再没见着那伙人。沾了湿泥的货箱一事，少侠可以去问问村口守卫。'),
          'P':(ROOT/'ch1_s2_scout_main_clue/护商镖师_start_seg01_dialog.mp3','我巡到村东时，看见一群野兽从后山密林里惊逃出来，林里像有什么东西把它们逼疯了。'),
          'S':(ROOT/'ch1_s2_guard_report/守村人_reply_seg01_dialog.mp3','那就对上了。林里原有一处兽穴，近来夜里常有车辙通向那里。少侠若要查，务必小心。'),
          'H':(ROOT/'ch1_s3_bound_man_guarded/被绑男子_start_seg01_dialog.mp3','嘘，守卫就在那儿盯着。现在解绳，我还没出院门就会被他抓回去。'),
          'B':(ROOT/'ch1_s3_outer_guard/废宅守卫_start_seg01_dialog.mp3','站住。这里不是你该来的地方。'),
          'Z':(ROOT/'ch1_s3_ruin_boss/赵无忌_start_seg01_dialog.mp3','画像上的人果然来了。你从山道追到兽穴，又摸进外院，比名单上写的更难缠。')}
    for role,(file,_) in refs.items():assert file.exists(),file
    jobs=[]
    for n in nums:
        for i,(k,role,txt) in enumerate(script(n)):
            if role=='-' or fname(n,i).exists():continue
            jobs.append((fname(n,i),role,txt.replace('行舟','形舟').replace('青禾','青禾').replace('车辙','车哲').replace('一宿','一宿')))
    if not jobs:return
    m=model(MODEL,'0.6B-Base')
    refcache={}
    for who in sorted(set(row[1] for row in jobs)):
        path,txt=refs[who]
        audio,rate=sf.read(str(path),dtype='float32')
        if audio.ndim==2:audio=audio.mean(1)
        refcache[who]=m.create_voice_clone_prompt(ref_audio=(audio,rate),ref_text=txt)[0]
    jobs.sort(key=lambda row:len(row[2]))
    for start in range(0,len(jobs),10):
        chunk=jobs[start:start+10]
        torch.manual_seed(seed+start)
        ts=time.monotonic()
        waves,sr=m.generate_voice_clone(text=[x[2] for x in chunk],language='Chinese',voice_clone_prompt=[refcache[x[1]] for x in chunk],max_new_tokens=min(200,50+len(chunk[-1][2])*5))
        for (path,role,txt),y in zip(chunk,waves,strict=True):
            sf.write(str(path),y,sr,subtype='PCM_16')
            print(path.stem,role,round(len(y)/sr,2),txt,flush=True)
        print('BATCH',start,len(jobs),round(time.monotonic()-ts,2),flush=True)
if __name__=='__main__':
    run([int(x) for x in sys.argv[1:]],int(os.environ.get('VOICE_SEED','9132')))
