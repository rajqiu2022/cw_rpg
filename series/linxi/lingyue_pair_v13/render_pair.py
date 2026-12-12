"""Add the second Lingyue pupil only. The v12 sequence is the editorial master."""
from pathlib import Path
import sys, tempfile,subprocess,wave
import numpy as np
from scipy import signal
D=Path(__file__).resolve().parent
sys.path.insert(0,str(D.parent/'school_combat_v12'))
import animate as v12
from make_cut import ff,ENC
from make_power import pcm,RATE
c,live=v12.c,v12.live
A,B=485,553
OUT=live.ROOT/'output/anime/linxi_lingyue_pair_v13'
FULL=OUT/'江湖风声_凌月双弟子版.mp4'
SHORT=OUT/'凌月双弟子_点星棍.mp4'
REVIEW=OUT/'五派与烈云盟_凌月双弟子.mp4'
MALE_STARTS=(16,48)

def period(f,starts):
    return f-(starts[0] if f<starts[1] else starts[1])

def practice(i,t,end):
    assert i==3
    from anchors import male
    f=round(t*24);im=live.plate(3).copy()
    male(im,period(f,MALE_STARTS),212 if f<36 else 223,614,637 if f<36 else 648)
    v12.actor(im,'lingyue',period(f,(4,40)),310 if f<36 else 351,154 if f<36 else 118,895)
    im=c.cam(im,1.075 if f<36 else 1.095,.50,.60)
    c.label(im,(48,86),c.names[i]+'　·　'+live.names[i],34,'#fff1cf','lm',2)
    return im

def mix(dest):
    pcm0=pcm(v12.FULL,2).copy()
    sample=pcm(c.ART/'audio/battle/skills/staff_single_release.wav',1).ravel()
    active=np.flatnonzero(abs(sample)>abs(sample).max()*.038)
    sample=sample[max(0,active[0]-360):active[-1]+240]
    cue=signal.resample(sample,round(.20*RATE));cue*=.092/abs(cue).max()
    cue[:300]*=np.linspace(0,1,300);cue[-1200:]*=np.linspace(1,0,1200)
    peak=np.argmax(np.convolve(abs(cue[::48]),np.ones(12),'same'))*48
    for n in MALE_STARTS:
        pos=(A+n+v12.HIT)*(RATE//24)-peak
        pcm0[pos:pos+len(cue)]+=cue[:,None]*np.sqrt([.77,1.23])
    with wave.open(str(dest),'wb') as f:
        f.setparams((2,2,RATE,0,'NONE','NONE'))
        f.writeframes((pcm0.clip(-.999,.999)*32767).astype('<i2').tobytes())

def main():
    OUT.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(dir=OUT) as tmp:
        p=Path(tmp);mix(p/'mix.wav')
        cmd=['-f','rawvideo','-s','720x1280','-pix_fmt','rgb24','-r',24,'-i','-','-vf','scale=1080:1920:flags=lanczos,setsar=1',*ENC,p/'pair.mp4']
        with subprocess.Popen([c.FF,'-v','error','-y',*map(str,cmd)],stdin=subprocess.PIPE) as enc:
            for n in range(A,B):enc.stdin.write(c.frame(n,practice).tobytes())
            enc.stdin.close()
            if enc.wait():raise RuntimeError('practice encode')
        ff(['-i',v12.FULL,'-i',p/'pair.mp4','-i',p/'mix.wav','-filter_complex',
            f'[0:v]trim=end_frame={A},setpts=PTS-STARTPTS[head];[0:v]trim=start_frame={B},setpts=PTS-STARTPTS[tail];[head][1:v][tail]concat=n=3:v=1:a=0[v]',
            '-map','[v]','-map','2:a','-c:a','aac','-b:a','224k',*ENC,FULL])
    ff(['-ss',468/24,'-i',FULL,'-t',85/24,*ENC,'-c:a','aac','-b:a','224k',SHORT])
    ff(['-i',FULL,'-t',1379/24,*ENC,'-c:a','aac','-b:a','224k',REVIEW])
if __name__=='__main__':main()
