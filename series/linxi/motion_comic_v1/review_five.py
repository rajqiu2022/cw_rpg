"""Short, normal-speed review reel taken directly from the exported second part."""
import subprocess
import cv2
from render_story_cut import FF, OUT, FPS

def extract(filename,windows):
    source=next((OUT/'part02').glob('*_五分钟剧情动画修订版.mp4'))
    dest=OUT/filename
    args=[]
    ops=[]
    for i,(a,b) in enumerate(windows):
        seconds=(b-a)/FPS
        args.extend(['-ss',f'{a/FPS:.9f}','-t',f'{seconds:.9f}','-i',str(source)])
        ops.append(f'[{i}:v]trim=end_frame={b-a},setpts=N/(24*TB)[v{i}]')
        ops.append(f'[{i}:a]atrim=end_sample={(b-a)*2000},asetpts=PTS-STARTPTS,'
                   f'afade=t=in:d=0.03,afade=t=out:st={seconds-.04:.9f}:d=0.04[a{i}]')
    inputs=''.join(f'[v{i}][a{i}]' for i in range(len(windows)))
    ops.append(f'{inputs}concat=n={len(windows)}:v=1:a=1[v][a]')
    subprocess.run([FF,'-y','-v','error',*args,'-filter_complex',';'.join(ops),
                    '-map','[v]','-map','[a]','-c:v','libx264','-preset','veryfast','-crf','15',
                    '-c:a','aac','-b:a','192k','-movflags','+faststart',str(dest)],check=True)
    cap=cv2.VideoCapture(str(dest))
    assert cap.get(7)==sum(b-a for a,b in windows)
    cap.release()

if __name__=='__main__':
    extract('第二段_切镜与步态复核.mp4',[(2409,2632),(2632,2829),(4267,4393)])
    extract('第二段_过桥进村与告示栏对白.mp4',[(2680,2829),(3816,4175),(5167,5746)])
    extract('第二段_后巷站定与起步.mp4',[(5876,6460)])

