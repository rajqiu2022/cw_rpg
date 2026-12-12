from power import D,c,live,practice
from make_cut import RANGES,ff,ENC
from pathlib import Path
from scipy import signal
import numpy as np, subprocess,wave,tempfile
OUT=live.ROOT/'output/anime/linxi_school_power_v10'
SRC=live.ROOT/'output/anime/linxi_school_motion_v9/江湖风声_剑棍定稿试剪.mp4'
FULL=OUT/'江湖风声_剑气棍风版.mp4';SHORT=OUT/'只看华山凌月_剑气棍风.mp4';REVIEW=OUT/'五派与烈云盟_剑气棍风.mp4'
RATE=48000
def pcm(p,ch):
    return np.frombuffer(subprocess.check_output([c.FF,'-v','error','-i',str(p),'-map','0:a:0','-ar',str(RATE),'-ac',str(ch),'-f','f32le','-']),'<f4').reshape(-1,ch)
def mix(path,custom_cues=None):
    a=pcm(SRC,2).copy();sfx=c.ART/'audio'
    # Sword leads the answering student. Two audibly different directions in
    # the staff exercise; no clang or hit, since nobody is striking a target.
    cues=[(278+80*.455/1.04,sfx/'battle/basic_sword_swing.wav',.22,.135,-.24),
          (278+80*(.12+.88*.455),sfx/'battle/skills/sword_single_release.wav',.17,.060,.22),
          (485+68*.487,sfx/'free/sfx_staff_whoosh_wuxia_v2.wav',.30,.18,-.02),
          (485+68*.78,sfx/'battle/basic_staff_swing.wav',.21,.095,.15)]
    for frame,file,length,volume,pan in cues if custom_cues is None else custom_cues:
        raw=pcm(file,1).ravel()
        active=np.flatnonzero(np.abs(raw)>np.abs(raw).max()*.038);raw=raw[max(0,active[0]-360):active[-1]+240]
        n=int(length*RATE);v=signal.resample(raw,n)
        v*=volume/max(.001,np.abs(v).max());v[:300]*=np.linspace(0,1,300);v[-1200:]*=np.linspace(1,0,1200)
        peak=np.argmax(np.convolve(np.abs(v[::48]),np.ones(12),'same'))*48
        pos=int(frame*RATE/24)-peak;a[pos:pos+n]+=v[:,None]*np.sqrt([1-pan,1+pan])
    with wave.open(str(path),'wb') as f:
        f.setparams((2,2,RATE,0,'NONE','NONE'));f.writeframes((a.clip(-.999,.999)*32767).astype('<i2').tobytes())
def export(out,full,short,review,practice_fn,sounds=None):
    out.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(dir=out) as tmp:
        p=Path(tmp);mix(p/'mix.wav',sounds)
        for j,(start,end) in enumerate(RANGES):
            cmd=['-f','rawvideo','-s','720x1280','-pix_fmt','rgb24','-r',24,'-i','-','-vf','scale=1080:1920:flags=lanczos,setsar=1',*ENC,p/f'{j}.mp4']
            with subprocess.Popen([c.FF,'-v','error','-y',*map(str,cmd)],stdin=subprocess.PIPE) as enc:
                for n in range(start,end):enc.stdin.write(c.frame(n,practice_fn).tobytes())
                enc.stdin.close()
                if enc.wait():raise RuntimeError('practice encode')
        ff(['-i',SRC,'-i',p/'0.mp4','-i',p/'1.mp4','-i',p/'mix.wav','-filter_complex',
            '[0:v]trim=end_frame=278,setpts=PTS-STARTPTS[a];[0:v]trim=start_frame=358:end_frame=485,setpts=PTS-STARTPTS[b];[0:v]trim=start_frame=553,setpts=PTS-STARTPTS[c];[a][1:v][b][2:v][c]concat=n=5:v=1:a=0[v]',
            '-map','[v]','-map','3:a','-c:a','aac','-b:a','224k',*ENC,full])
    fs=[]
    for i,(s,e) in enumerate([(261,358),(468,553)]):
        fs.extend([f'[0:v]trim=start_frame={s}:end_frame={e},setpts=PTS-STARTPTS[v{i}]',f'[0:a]atrim=start={s/24}:end={e/24},asetpts=PTS-STARTPTS[a{i}]'])
    ff(['-i',full,'-filter_complex',';'.join(fs+['[v0][a0][v1][a1]concat=n=2:v=1:a=1[v][a]']),'-map','[v]','-map','[a]',*ENC,'-c:a','aac','-b:a','224k',short])
    ff(['-i',full,'-t',1379/24,*ENC,'-c:a','aac','-b:a','224k',review])
def main():export(OUT,FULL,SHORT,REVIEW,practice)
if __name__=='__main__':main()
