"""Short selection of complete beats, outside the delivery folder."""
from pathlib import Path
import json,subprocess,sys,av
from chapter_intro import names,FF,OUT
def make(qa):
    cmd=[FF,'-loglevel','error','-y']
    filters=[]
    total=0
    for idx,(n,start,end) in enumerate([(3,62,67),(4,31,38),(5,24,30)]):
        ev=json.loads((qa/f'part0{n}/edit.json').read_text('utf8'))
        a,b=ev[start]['a']+120,ev[end]['a']+120
        d=(b-a)/24
        total+=b-a
        cmd+=['-ss',f'{a/24:.8f}','-t',f'{d:.8f}','-i',str(qa/names(n)[1].name)]
        filters.append(f'[{idx}:v]scale=720:1280:flags=lanczos,setsar=1,fade=in:d=.12,fade=out:st={d-.12:.5f}:d=.12,setpts=PTS-STARTPTS[v{idx}]'.replace('d=.12','d=0.12'))
        filters.append(f'[{idx}:a]afade=in:d=0.1,afade=out:st={d-.13:.5f}:d=0.13,asetpts=PTS-STARTPTS[a{idx}]')
    filters.append('[v0][a0][v1][a1][v2][a2]concat=n=3:v=1:a=1[v][a]')
    dest=OUT/'云影侠传_第三至五回_剧情片段连播.mp4'
    subprocess.run(cmd+['-filter_complex',';'.join(filters),'-map','[v]','-map','[a]','-c:v','libx264',
                        '-threads','6','-crf','17','-preset','veryfast','-r','24','-c:a','aac',
                        '-b:a','192k','-movflags','+faststart',str(dest)],check=True)
    with av.open(str(dest)) as c:
        print(dest,c.duration,c.streams.video[0].frames,total)
        assert abs(c.streams.video[0].frames-total)<=1
if __name__=='__main__':make(Path(sys.argv[1]))
