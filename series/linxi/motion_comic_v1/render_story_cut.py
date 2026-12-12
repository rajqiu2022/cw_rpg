"""Build two independent review cuts from the approved voiced masters.
python render_story_cut.py 1 --work G:/YunYing-QA/linxi-five-20261212
python render_story_cut.py 2 --work G:/YunYing-QA/linxi-five-20261212
"""
import argparse
import json
import shutil
import subprocess
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor

import numpy as np
from scipy import signal
from part02 import render_preview as style
import story_scenes as stage
import five_beats as extra

OUT=stage.ROOT/'output/anime/linxi-motion-comic'
FF=style.FF
FPS=24
RATE=48000
SPF=RATE//FPS
SOURCE=['','云影侠传_第一段_山道无名人_游戏原声线版','云影侠传_第二段_贴告示的人家_对白情绪修订版']
# All boundaries refer to the approved masters, before editorial trims.
PATCH={
    1:[(126.58,134.125,'lesson'),(180.96,192.54,'road'),(211.375,216.54,'grave'),
       (229.42,232.42,'breathe'),(243.58,248.17,'village'),(296.58,300,'endcard')],
    2:[(25.70,30.33,'paper'),(49,55.8,'fork'),(59.29,88.67,'ask'),(94.96,99,'ready'),(99,108.85,'spar'),
       (124.91,127.38,'invitation'),(137.25,143.46,'crossing'),(170.46,179.05,'arrive'),
       (181.46,193.67,'notice'),(193.67,198.9,'memory'),(215.29,233.58,'promise'),
       (237.25,242.67,'leave'),(247.85,253.25,'trace'),(259,264.25,'clue'),(280.5,286.25,'door'),*extra.BEATS]
}
# Five minutes per master. The mountain road is revealed after the forge.
KEEP={
    1:[(0,300)],
    2:[(0,3.625),(6.9,22.42),(25.29,39.38),(44.5,55.8),(59.3,118.12),
       (124.91,131.25),(135.25,143.46),extra.BEATS[0][:2],(148.83,162.84),(165.83,179.05),
       (181.46,199.46),(201.04,210.083),extra.BEATS[1][:2],(215.29,233.58),(237.25,242.67),
       extra.BEATS[2][:2],(247.85,256.83),(259,286.25)]
}


def frame(s):
    return round(s*FPS)


def spoken(part,folder):
    if part==2:
        return json.loads((folder/'第二段_对白情绪修订时间轴.json').read_text('utf8'))+list(extra.cues())
    import render_opening_delivery as delivery
    shots,cues=delivery.episode.plan()
    assert sum(s['frames'] for s in shots)==4380
    return [dict(start=a+117.5,end=b+117.5,text=text,name=who) for a,b,text,who in cues]


def ass(work,part,talk,a,b,name):
    margin=248 if part==1 else 143
    events=[]
    soft=r'{\bord1.8\3a&H26&\blur0.8}'
    def cue(kind,text,start,end,y=0):
        l=max(start,a/FPS)-a/FPS
        r=min(end,b/FPS)-a/FPS
        if r>l:
            events.append(style.dialogue(kind,soft+text,l,r,y))
    for row in talk:
        s,e,text,speaker=[row[k] for k in ('start','end','text','name')]
        if e<=a/FPS or s>=b/FPS:
            continue
        if part==1 and len(text)>17:
            text=text.replace('。你','。\n你',1)
        cue('Talk',text,s,e,margin)
        if speaker and speaker!='旁白':
            cue('Name',speaker,s,e,margin+72*len(text.splitlines())+10)
    for key,label in {'road':'林西村外　·　后山道','village':'林西村　·　村口',
                      'fork':'往竹尾　·　岔路','arrive':'竹尾村','trace':'旧客栈　·　后巷'}.items():
        if key==name:
            cue('Tag',label,a/FPS+.15,a/FPS+3.15)
    header=style.subtitles(dict(tag='',speaker='',caption=''),1).split('Dialogue:',1)[0]
    (work/f'{name}.ass').write_text(header+''.join(events),'utf8')


def render(work,part,talk,job):
    a,b,name=job
    ass(work,part,talk,a,b,name)
    fn=getattr(stage,name)
    size='1080x1920' if name in ('spar','endcard') else '720x1280'
    cmd=[FF,'-y','-v','error','-f','rawvideo','-pix_fmt','rgb24','-s',size,'-r','24','-i','-',
         '-filter_threads','1','-vf',f'scale=1080:1920:flags=lanczos,setsar=1,ass={name}.ass:fontsdir=fonts,format=yuv420p',
         '-an','-c:v','libx264','-threads','3','-preset','veryfast','-crf','14',f'{name}.mp4']
    with subprocess.Popen(cmd,cwd=work,stdin=subprocess.PIPE) as proc:
        try:
            for i in range(b-a):
                rgb=fn(i/FPS,i/(b-a-1))
                assert rgb.nbytes==(1080*1920 if size=='1080x1920' else 720*1280)*3
                proc.stdin.write(rgb.tobytes())
        finally:
            proc.stdin.close()
        if proc.wait():
            raise RuntimeError(name)
    print(f'{name}: {b-a} frames',flush=True)


def edit(part,keep,patch):
    clips=[]
    for start,end in keep:
        cursor=start
        for a,b,name in patch:
            if b<=cursor or a>=end:
                continue
            if a>cursor:
                clips.append(('master',cursor,a))
            clips.append((name,max(a,cursor),min(b,end)))
            cursor=min(b,end)
        if cursor<end:
            clips.append(('master',cursor,end))
    return clips


def mix(src,work,part,keep):
    data=subprocess.check_output([FF,'-v','error','-i',str(src),'-vn','-ar','48000',
                                  '-ac','2','-f','f32le','-'])
    full=np.frombuffer(data,'<f4').reshape(-1,2).copy()
    if part==2:
        full=extra.mix_more(full)
    rng=np.random.default_rng(1212)
    def add(at,x,pan=.5):
        n=round(at*RATE)
        full[n:n+len(x)]+=x[:,None]*np.sqrt([1-pan,pan])
    def tap(at,pan,kind):
        t=np.arange(12000)/RATE
        hz={'step':95,'plank':154,'door':117}[kind]
        noise=signal.sosfilt(signal.butter(2,[330,3300],fs=RATE,btype='bandpass',output='sos'),
                             rng.normal(size=len(t)))
        vol={'step':.034,'plank':.036,'door':.116}[kind]
        tap=(np.sin(2*np.pi*t*hz)*.68+noise*1.42+.38*np.sin(2*np.pi*t*hz*2.32))
        add(at,tap*vol*np.exp(-t*(23 if kind=='step' else 18))*(1-np.exp(-620*t)),pan)
    if part==1:
        swipe=stage.ART/'audio/battle/basic_staff_swing.wav'
        x=np.frombuffer(subprocess.check_output([FF,'-v','error','-i',str(swipe),'-ar','48000','-ac','1',
                                               '-f','f32le','-']),'<f4')
        for at in [128.05,131.73]:
            add(at-np.argmax(abs(x))/RATE,x*.052/max(abs(x)),.38)
        steps=[(181.17,5,.45),(190.13,4,.43),(215.43,3,.415),(243.83,6,.465)]
    else:
        steps=[(49.29,9,.47),(95.11,2,.41),(170.71,12,.468),(194.05,9,.423),(237.9,9,.453),
               (248.16,7,.45),(259.15,2,.46),(350.15,4,.43),(354.25,6,.435),(360.18,4,.455)]
        for k in range(15):
            tap(137.25+10*k/24,.33,'plank')
        tap(300.16,.61,'plank')
        for at in [281.42,281.91]:
            tap(at,.62,'door')
    for start,count,interval in steps:
        for i in range(count):
            tap(start+i*interval+rng.uniform(-.021,.021),.35+.28*i/count,'step')
    out=[]
    for i,(a,b) in enumerate(keep):
        chunk=full[a*SPF:b*SPF].copy()
        assert len(chunk)==(b-a)*SPF
        if i:
            old=keep[i-1][1]*SPF
            # Use short handles over music, never bleed cut words across edits.
            span=round(RATE*(.035 if part==1 else .19))
            if part==2 and abs(old/RATE-210.08)<.04:
                span=round(.018*RATE)
            fade=np.linspace(0,1,span)[:,None]
            chunk[:span]=chunk[:span]*np.sqrt(fade)+full[old:old+span]*np.sqrt(1-fade)
        out.append(chunk)
    out[0][:1920]*=np.linspace(0,1,1920)[:,None]
    out[-1][-24000:]*=np.linspace(1,0,24000)[:,None]
    result=np.concatenate(out)
    print(f'audio peak {np.max(abs(result)):.3f}',flush=True)
    # Tame isolated overs in the decoded source without lowering dialogue.
    hot=np.abs(result)>.78
    result[hot]=np.sign(result[hot])*(.78+.145*np.tanh((np.abs(result[hot])-.78)/.145))
    result.astype('<f4').tofile(work/'mix.f32')


def main(part,work,only,cache):
    folder=OUT/f'part0{part}'
    src=folder/(SOURCE[part]+'.mp4')
    dest=folder/(SOURCE[part].rsplit('_',1)[0]+'_五分钟剧情动画修订版.mp4')
    work=work.resolve()/f'part0{part}'
    fonts=work/'fonts'
    fonts.mkdir(exist_ok=True,parents=True)
    style.prepare_caption_font(fonts)
    shutil.copyfile(stage.ART/'fonts/LXGWWenKaiLite-Regular.ttf',fonts/'WenKai.ttf')
    patch=sorted((frame(a),frame(b),k) for a,b,k in PATCH[part])
    keep=[(frame(a),frame(b)) for a,b in KEEP[part]]
    talk=spoken(part,folder)
    clips=edit(part,keep,patch)
    assert {name for name,_,_ in clips}=={'master',*(name for _,_,name in patch)}
    frames=sum(b-a for a,b in keep)
    assert sum(b-a for _,a,b in clips)==frames==300*FPS
    assert all(a<300*FPS or name!='master' for name,a,_ in clips)
    with ThreadPoolExecutor(3) as pool:
        jobs=[pool.submit(render,work,part,talk,job) for job in patch
              if not cache or job[2] in only or not (work/(job[2]+'.mp4')).exists()]
        mix(src,work,part,keep)
        for job in jobs:
            job.result()
    args=[]
    graph=[]
    timeline=[]
    total=0
    for i,(name,a,b) in enumerate(clips):
        source=src if name=='master' else work/(name+'.mp4')
        offset=a if name=='master' else a-next(k for k,_,s in patch if s==name)
        args.extend(['-threads','1','-ss',f'{offset/FPS:.9f}','-t',f'{(b-a)/FPS:.9f}','-i',str(source)])
        graph.append(f'[{i}:v]trim=end_frame={b-a},setsar=1,setpts=N/(24*TB)[v{i}]')
        timeline.append(dict(shot=name,source_frame=a,output_frame=total,frames=b-a))
        total+=b-a
    (work/'edit.json').write_text(json.dumps(timeline,indent=2),'utf8')
    graph.append(''.join(f'[v{i}]' for i in range(len(clips)))+f'concat=n={len(clips)}:v=1:a=0[video]')
    print(f'Encoding part {part}, {frames} frames',flush=True)
    subprocess.run([FF,'-v','error','-y',*args,'-f','f32le','-ar','48000','-ac','2','-i','mix.f32',
                    '-filter_complex_threads','2','-filter_complex',';'.join(graph),'-map','[video]',
                    '-map',f'{len(clips)}:a','-c:v','libx264','-preset','veryfast','-threads','8','-crf','16',
                    '-pix_fmt','yuv420p','-r','24','-fps_mode','cfr','-c:a','aac','-b:a','224k',
                    '-movflags','+faststart','story.mp4'],cwd=work,check=True)
    cap=stage.cv2.VideoCapture(str(work/'story.mp4'))
    assert cap.get(7)==frames,(cap.get(7),frames)
    cap.release()
    assert frames==300*FPS,frames
    shutil.copyfile(work/'story.mp4',dest)
    print(dest,flush=True)


if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('part',type=int,choices=(1,2))
    parser.add_argument('--work',type=Path,required=True)
    parser.add_argument('--reuse',action='store_true')
    parser.add_argument('--redo',nargs='*',default=[])
    opt=parser.parse_args()
    main(opt.part,opt.work,opt.redo,opt.reuse)

