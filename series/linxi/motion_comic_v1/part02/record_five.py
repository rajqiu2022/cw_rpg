"""Local synthetic takes for the additional bridge, notice and alley beats."""
from pathlib import Path
import json

HERE=Path(__file__).resolve().parent
LINES={
    'wait1':('hero','行舟，慢一步。'),
    'wait2':('tang','怎么，刚才还赶着进村呢。'),
    'wait3':('hero','桥板松了。青禾，踩我走过的这边。'),
    'wait4':('qinghe','你小时候过这座桥，哪回不是拉着我的袖子？'),
    'wait5':('hero','那你今儿也拉我一回。'),
    'wait6':('qinghe','好啊。把没受伤的那边给我。'),
    'sleeve1':('qinghe','大嫂，您说认得那件褂子。我们要是见着了，怎么认？'),
    'sleeve2':('woman','看他左边的袖口。那儿破过一回，我拿蓝布补的。'),
    'sleeve3':('woman','他嫌我针脚歪，自己拆了重缝。缝到一半，又来求我。'),
    'sleeve4':('woman','一半是他的针脚，一半是我的。你们一看就知道了。'),
    'sleeve5':('hero','左袖口，蓝布，两样针脚。我记住了。'),
    'turn1':('tang','在这儿站着，还能看见那块告示。再往前走两步呢？'),
    'turn2':('hero','看不见了。正好让这堵墙给挡住了。'),
    'turn3':('qinghe','那她追到街口的时候，人兴许还在这儿。'),
    'turn4':('tang','嘘，先别往前走。你看脚底下。')
}


def record(root,out,seeds):
    import sys,hashlib
    import torch,soundfile as sf
    sys.path.insert(0,str(HERE.parent))
    from record_game_hero import ANCHOR_SHA256,ANCHOR_TEXT
    from record_dialogue_pickups import model,TANG_TEXT
    hero=root/'voice-reference.wav'
    assert hashlib.sha256(hero.read_bytes()).hexdigest()==ANCHOR_SHA256
    refs={'hero':(hero,ANCHOR_TEXT),'tang':(out/'tang.wav',TANG_TEXT),
          'qinghe':(out/'qinghe.wav','那就先问人。真少了一个，最先察觉的不会是管路引的。'),
          'woman':(HERE/'assets/dialogue-pickups-v1/notice-10.wav','旧客栈后头。转过去就看不见了。')}
    m=model(root,'0.6B-Base')
    for seed in seeds:
        for who,(path,words) in refs.items():
            keys=[k for k,(role,text) in LINES.items() if role==who and not (out/f'{k}-{seed}.wav').exists()]
            if not keys:
                continue
            prompt=m.create_voice_clone_prompt(ref_audio=str(path),ref_text=words)
            torch.manual_seed(seed)
            ys,rate=m.generate_voice_clone(text=[LINES[k][1] for k in keys],language='Chinese',
                    voice_clone_prompt=prompt*len(keys),max_new_tokens=168)
            for k,y in zip(keys,ys,strict=True):
                sf.write(out/f'{k}-{seed}.wav',y,rate,subtype='PCM_16')
                print(k,seed,len(y)/rate,flush=True)


if __name__=='__main__':
    import sys
    record(Path(sys.argv[1]),Path(sys.argv[2]),[int(x) for x in sys.argv[3:]])

