"""Composite the current in-game Du Qingshan hammer cycle over the existing
iron shop shot. Track the anvil against the camera push; leave the captions intact."""
from pathlib import Path
from functools import lru_cache
import sys,subprocess,tempfile,wave
import numpy as np,cv2
from PIL import Image,ImageDraw,ImageFilter
from scipy import signal
D=Path(__file__).resolve().parent
sys.path.insert(0,str(D.parent/'lingyue_pair_v13'))
import render_pair as prev
from render_pair import c,ff,ENC,pcm,RATE
OUT=c.ROOT/'output/anime/linxi_du_forge_v14'
FULL=OUT/'江湖风声_杜家铁铺版.mp4'
SHORT=OUT/'杜师傅打铁_有声.mp4'
REVIEW=OUT/'实景序幕_含杜家铁铺.mp4'
A,B=1547,1657
HITS=(19,53,88)
W,H=1080,1920
WORK=np.array([623.,1138.],np.float32)
ATLAS=c.ART/'modules/linxi_du_smithy_20261109/du_hammer_atlas.png'
SFX=c.ART/'audio/free/sfx_hit_metal_wuxia_v2.wav'
FOOT_X=[268,225,248,236]
FOOT_Y=[582,582,583,583]
RATIO=.56
# Pixel measured at the bottom edge of the hammer in the contact cell.
CONTACT=(442,365)
def stage(n):
    for hit in HITS:
        if hit-3<=n<hit:return 1
        if hit<=n<hit+3:return 2
        if hit+3<=n<hit+14:return 3
    return 0
@lru_cache(None)
def sprite(i,w):
    a=Image.open(ATLAS).convert('RGBA');x,y=i%2*627,i//2*627
    return a.crop((x,y,x+627,y+627)).resize((w,w),Image.Resampling.LANCZOS)
class PlateTrack:
    def __init__(self,first):
        self.first=cv2.cvtColor(first,cv2.COLOR_BGR2GRAY)
        mask=np.zeros_like(self.first)
        mask[760:1290,375:870]=255
        self.points=cv2.goodFeaturesToTrack(self.first,100,.02,14,mask=mask)
        assert len(self.points)>20
        self.error=0
    def at(self,frame):
        target=cv2.cvtColor(frame,cv2.COLOR_BGR2GRAY)
        p,status,_=cv2.calcOpticalFlowPyrLK(self.first,target,self.points,None,winSize=(31,31),maxLevel=3)
        ok=status.ravel().astype(bool)
        M,inlier=cv2.estimateAffinePartial2D(self.points[ok],p[ok],ransacReprojThreshold=2)
        assert M is not None and inlier.sum()>20
        indexes=inlier.ravel().astype(bool)
        pred=self.points[ok][indexes,0]@M[:,:2].T+M[:,2]
        self.error=max(self.error,float(np.linalg.norm(pred-p[ok][indexes,0],axis=1).mean()))
        return WORK@M[:,:2].T+M[:,2],float(np.linalg.norm(M[:,0]))
def spark(im,xy,age,seed):
    rng=np.random.default_rng(seed+9844)
    x,y=xy
    box=(round(x)-100,round(y)-120)
    fx=Image.new('RGBA',(220,168));d=ImageDraw.Draw(fx)
    x-=box[0];y-=box[1]
    if age<=2:
        r=12+age*6
        d.ellipse((x-r,y-r*.38,x+r,y+r*.38),fill=(255,128,34,125//(age+1)))
        im.paste(fx,box,fx.filter(ImageFilter.GaussianBlur(4)).getchannel('A'))
        fx=Image.new('RGBA',fx.size);d=ImageDraw.Draw(fx)
    for j in range(21):
        sx=rng.uniform(-10.3,13.5);sy=rng.uniform(-17.8,-3.7);life=rng.integers(3,8);w=max(1,round(rng.uniform(1.1,2.9)))
        if age>=life:continue
        a=age+.6
        U=x+sx*a;V=y+sy*a+1.55*a*a
        alpha=round(240*(1-age/life))
        d.line((U-sx*.55,V-sy*.41,U,V),fill=(255,186 if j%4 else 225,93,alpha),width=w)
    if age==0:
        d.ellipse((x-8,y-2,x+6,y+2),fill=(255,229,175,241))
    im.paste(fx,box,fx)
def frame(raw,xy,sc,n):
    im=Image.fromarray(cv2.cvtColor(raw,cv2.COLOR_BGR2RGB))
    i=stage(n);s=RATIO*sc
    foot=xy+(np.array([FOOT_X[2],FOOT_Y[2]])-CONTACT)*s
    x,y=foot-np.array([FOOT_X[i],FOOT_Y[i]])*s
    shadow=Image.new('RGBA',(174,70));d=ImageDraw.Draw(shadow)
    d.ellipse((18,25,150,46),fill=(27,20,15,105));shadow=shadow.filter(ImageFilter.GaussianBlur(7))
    im.paste(shadow,(round(foot[0]-87),round(foot[1]-36)),shadow)
    p=sprite(i,round(627*s));im.paste(p,(round(x),round(y)),p)
    for hit in HITS:
        if hit<=n<hit+7:spark(im,xy,n-hit,hit)
    return im
def mix(dest):
    raw=pcm(prev.FULL,2).copy()
    metal=pcm(SFX,1).ravel()
    # The metal file's transient may not be the first nonzero sample. Place the
    # peak on contact and leave the natural ringing decay under the voice.
    peak=int(np.argmax(np.convolve(metal[::24]**2,np.ones(11),'same')))*24
    metal=metal[max(0,peak-100):peak+int(.37*RATE)].copy()
    for k,(hit,gain) in enumerate(zip(HITS,(.22,.15,.19))):
        cue=signal.resample(metal,round(len(metal)*(1+.037*k)))
        cue*=gain/abs(cue).max()
        fade=min(1000,len(cue)//4);cue[-fade:]*=np.linspace(1,0,fade)
        cue[:64]*=np.linspace(0,1,64)
        pos=(A+hit)*(RATE//24)-round(min(100,peak)*(1+.037*k))
        raw[pos:pos+len(cue)]+=cue[:,None]*[.94,1.]
    with wave.open(str(dest),'wb') as f:
        f.setparams((2,2,RATE,0,'NONE','NONE'))
        f.writeframes((raw.clip(-.999,.999)*32767).astype('<i2').tobytes())
def main():
    OUT.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(dir=OUT) as tmp:
        p=Path(tmp);mix(p/'mix.wav')
        v=cv2.VideoCapture(str(prev.FULL));v.set(1,A);ok,raw=v.read()
        assert ok
        track=PlateTrack(raw)
        cmd=['-f','rawvideo','-s',f'{W}x{H}','-pix_fmt','rgb24','-r','24','-i','-',*ENC,str(p/'forge.mp4')]
        with subprocess.Popen([c.FF,'-v','error','-y',*map(str,cmd)],stdin=subprocess.PIPE) as out:
            for f in range(A,B):
                assert ok
                xy,sc=track.at(raw);out.stdin.write(frame(raw,xy,sc,f-A).tobytes())
                if f+1<B:ok,raw=v.read()
            out.stdin.close()
            if out.wait():raise RuntimeError('forge encode failed')
        v.release()
        assert track.error<1.5,track.error
        ff(['-i',prev.FULL,'-i',p/'forge.mp4','-i',p/'mix.wav','-filter_complex',
            f'[0:v]trim=end_frame={A},setpts=PTS-STARTPTS[h];[0:v]trim=start_frame={B},setpts=PTS-STARTPTS[t];[h][1:v][t]concat=n=3:v=1:a=0[v]',
            '-map','[v]','-map','2:a','-c:a','aac','-b:a','224k',*ENC,FULL])
    ff(['-ss',A/24,'-i',FULL,'-t',(B-A)/24,*ENC,'-c:a','aac','-b:a','224k',SHORT])
    ff(['-i',FULL,'-t',B/24,*ENC,'-c:a','aac','-b:a','224k',REVIEW])
    print('Anvil tracking maximum mean residual:',round(track.error,3))
if __name__=='__main__':main()
