"""Replace only two practice shots in the current (Lieyun) prologue master."""
import subprocess
from PIL import Image,ImageDraw,ImageFilter,ImageOps
from rig import D,v7,render
c=v7.cut;live=v7.live
OUT=live.ROOT/'output/anime/linxi_school_motion_v9'
SRC=live.ROOT/'output/anime/linxi_lieyun_v8/江湖风声_烈云盟版.mp4'
FULL=OUT/'江湖风声_剑棍定稿试剪.mp4'
SELECT=OUT/'只看华山与凌月_连贯动作.mp4'
REVIEW=OUT/'五派与烈云盟_动作修订.mp4'
RANGES=[(278,358),(485,553)]
def place(im,i,t,height,x,y,mirror=False):
    p=render(i,t);scale=height/(475 if i==1 else 450)
    cx=(217 if i==1 else 232)+64;cy=(491 if i==1 else 466)+64
    feet=[(182,491),(284,471)] if i==1 else [(161,464),(331,466)]
    if mirror:p=ImageOps.mirror(p);cx=640-cx
    px,py=round(x-cx*scale),round(y-cy*scale)
    p=p.resize((round(640*scale),)*2,Image.Resampling.LANCZOS)
    sh=Image.new('RGBA',im.size);dr=ImageDraw.Draw(sh)
    for fx,fy in feet:
        sx=px+(640-fx-64 if mirror else fx+64)*scale;sy=py+(fy+64)*scale
        dr.ellipse((sx-18*scale,sy-3*scale,sx+20*scale,sy+4*scale),fill=(24,23,26,110))
    sh=sh.filter(ImageFilter.GaussianBlur(2));im.paste(sh,mask=sh.getchannel('A'));im.paste(p,(px,py),p)
def practice(i,t,end):
    u=max(0,min(1,t/end));im=live.plate(i).copy()
    if i==1:
        place(im,i,max(0,(u-.08)/.92),185,507,718,True)
        place(im,i,min(1,u*1.07),278,256,895)
    else:place(im,i,u,310,322,875)
    im=c.cam(im,1+.085*c.ease(u),.5,.55)
    c.label(im,(48,86),c.names[i]+'　·　'+live.names[i],34,'#fff1cf','lm',2)
    return im
def ff(args):subprocess.run([c.FF,'-v','error','-y',*map(str,args)],check=True)
ENC=['-c:v','libx264','-threads',6,'-crf',18,'-preset','veryfast','-pix_fmt','yuv420p','-movflags','+faststart']
def main():
    OUT.mkdir(exist_ok=True,parents=True)
    inserts=[]
    for seq,(s,e) in enumerate(RANGES):
        out=OUT/('华山_镜头.mp4' if not seq else '凌月_镜头.mp4');inserts.append(out)
        args=['-f','rawvideo','-s','720x1280','-pix_fmt','rgb24','-r',24,'-i','-','-vf','scale=1080:1920:flags=lanczos,setsar=1',*ENC,out]
        with subprocess.Popen([c.FF,'-v','error','-y',*map(str,args)],stdin=subprocess.PIPE) as p:
            for n in range(s,e):p.stdin.write(c.frame(n,practice).tobytes())
            p.stdin.close()
            if p.wait():raise RuntimeError(out)
    ff(['-i',SRC,'-i',inserts[0],'-i',inserts[1],'-filter_complex',
        '[0:v]trim=end_frame=278,setpts=PTS-STARTPTS[a];[0:v]trim=start_frame=358:end_frame=485,setpts=PTS-STARTPTS[b];[0:v]trim=start_frame=553,setpts=PTS-STARTPTS[c];[a][1:v][b][2:v][c]concat=n=5:v=1:a=0[v]',
        '-map','[v]','-map','0:a','-c:a','copy',*ENC,FULL])
    fs=[]
    for i,(s,e) in enumerate([(261,358),(468,553)]):
        fs+= [f'[0:v]trim=start_frame={s}:end_frame={e},setpts=PTS-STARTPTS[v{i}]',
              f'[0:a]atrim=start={s/24}:end={e/24},asetpts=PTS-STARTPTS[a{i}]']
    ff(['-i',FULL,'-filter_complex',';'.join(fs+['[v0][a0][v1][a1]concat=n=2:v=1:a=1[v][a]']),'-map','[v]','-map','[a]',*ENC,'-c:a','aac','-b:a','192k',SELECT])
    ff(['-i',FULL,'-t',1379/24,*ENC,'-c:a','aac','-b:a','192k',REVIEW])
if __name__=='__main__':main()
