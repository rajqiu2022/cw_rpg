"""Decode the two delivered videos. Verify edits, sound timing and picture content."""
import argparse
import json
import subprocess
from pathlib import Path

import cv2
import numpy as np
from render_story_cut import OUT, FF, FPS, SPF


def check_tang_stop():
    from PIL import Image
    from story_scenes import actor
    # More than two complete cycles of the old four-cell idle. Exercise each
    # camera-facing direction off the moving background, including the shadow.
    for side in ('left','right'):
        boots=set()
        walking=set()
        for frame in range(120):
            for samples,distance in ((boots,None),(walking,frame*4)):
                im=Image.new('RGB',(180,200),'#665342')
                actor(im,'t',90,184,166,side,frame/FPS,distance)
                samples.add(im.crop((0,146,180,200)).tobytes())
        assert len(boots)==1 and len(walking)>1,(side,len(boots),len(walking))


def check(n,work):
    path=next((OUT/f'part0{n}').glob('*_五分钟剧情动画修订版.mp4'))
    edits=json.loads((work/'edit.json').read_text('utf8'))
    expected=300*FPS
    cap=cv2.VideoCapture(str(path))
    assert (cap.get(3),cap.get(4),cap.get(5),cap.get(7))==(1080,1920,FPS,expected)
    cap.release()
    args=[FF,'-v','error','-xerror','-i',str(path)]
    audio=np.frombuffer(subprocess.check_output(args+['-vn','-ac','2','-ar','48000','-f','f32le','-']),'<f4')
    ref=np.fromfile(work/'mix.f32','<f4')
    assert 0<=len(audio)-len(ref)<2048 and np.max(abs(audio))<1
    ref=ref.reshape(-1,SPF*2)
    test=audio[:ref.size].reshape(ref.shape)
    assert len(test)==expected
    scores=[]
    for cut in edits:
        a=cut['output_frame']
        x=ref[max(0,a-8):a+8].ravel()
        y=test[max(0,a-8):a+8].ravel()
        if x.std()>.001:
            scores.append(float(np.dot(x,y)/(np.linalg.norm(x)*np.linalg.norm(y))))
    assert min(scores)>.95,min(scores)
    print(path.name,expected,'frames / audio peak',round(float(np.max(abs(audio))),3),
          '/ min. cut audio correlation',round(min(scores),4),flush=True)
    # Every decoded frame is inspected for blank output. Compare the centre of
    # every inserted scene with its staged original away from the text area.
    raw=subprocess.check_output(args+['-an','-vf','scale=90:160:flags=area','-pix_fmt','gray','-f','rawvideo','-'])
    frames=np.frombuffer(raw,'u1').reshape(-1,160,90)
    assert len(frames)==expected
    assert frames.max(axis=(1,2)).min()>20
    if n==1:
        assert edits[0]['source_frame']==edits[0]['output_frame']==0
        assert edits[0]['shot']=='master' and edits[0]['frames']>=120*FPS
    else:
        check_tang_stop()
        from bridge_walk import foot, CYCLE, SPEED, SCALE, CONTACT
        for leg in (0,1):
            planted=[]
            for i in range(2*CYCLE):
                y,h=foot(i/CYCLE,leg)
                if .5*leg<=i/CYCLE<.5*leg+CONTACT and h==0:
                    planted.append(y*SCALE+i*SPEED/FPS)
            assert len(planted)>=10 and np.ptp(planted)<.001
        assert sum(c['frames'] for c in edits if c['shot'] in ('sleeve','wait','turn'))==1630
        cuts={c['shot']:(c['output_frame'],c['frames']) for c in edits}
        assert cuts['notice']==(3974,293) and cuts['promise']==(5307,439)
        assert cuts['crossing']==(2680,149)
    for item in edits:
        key=item['shot']
        if key=='master':
            continue
        a=item['output_frame']
        d=item['frames']
        probe=cv2.VideoCapture(str(work/(key+'.mp4')))
        errors=[]
        full=key in ('invitation','notice','promise','crossing','turn','trace','clue')
        sample=range(d) if full else [0,d//2,d-1]
        if key=='invitation':
            assert a==2480 and d==59
        for i in sample:
            if not full:
                probe.set(1,i)
            ok,img=probe.read()
            assert ok,key
            src=cv2.resize(cv2.cvtColor(img,cv2.COLOR_BGR2GRAY),(90,160),interpolation=cv2.INTER_AREA)
            errors.append(np.abs(src.astype(float)-frames[a+i]).mean())
        probe.release()
        assert max(errors)<5,(key,errors)
        print(key,round(a/FPS,2),round(d/FPS,2),round(max(errors),3),flush=True)


if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('--work',type=Path,required=True)
    opts=parser.parse_args()
    for i in (1,2):
        check(i,opts.work/f'part0{i}')

