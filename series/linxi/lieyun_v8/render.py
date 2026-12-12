"""The opening's Lieyun chapter. Only series assets are written; v7 sound is copied."""
from pathlib import Path
from functools import lru_cache
import re, sys, subprocess
from PIL import Image, ImageDraw, ImageOps, ImageFilter, ImageEnhance
D=Path(__file__).resolve().parent
ROOT=D.parents[2]
sys.path.insert(0,str(D.parent/'school_atlas_v5'))
import cut as c
OUT=ROOT/'output/anime/linxi_lieyun_v8'
SRC=ROOT/'output/anime/linxi_school_cast_v7/江湖风声_华山凌月重绘版.mp4'
FULL=OUT/'江湖风声_烈云盟版.mp4'
SHORT=OUT/'烈云盟_讣信与风声.mp4'
START,DRILL,DOCK,REPLY,END=1026,1111,1210,1274,1379
gate=c.rgb(D/'ch7_s3_lieyun_outpost_outer_ward.png')
# The dressed release camera includes the landing stage, unlike the terrain-only
# SubViewport of this native field. Isolate the actual wharf, excluding all HUD.
raw=c.rgb(ROOT/'reports/lieyun_river_20261123/ferry-after.jpg')
w,h=raw.size
pier=raw.crop(tuple(round(v*n) for v,n in zip((.255,.255,.475,.951),(w,h,w,h))))
def fit(p,w):
    return p.resize((w,round(w*p.height/p.width)),Image.Resampling.LANCZOS)
@lru_cache(None)
def actor(who,pose,height):
    folder=c.ART/'sprites/battle/ch7_ferry_office_20261122'
    txt=(folder/who/(pose+'.tres')).read_text('utf8')
    x,y,w,h=map(int,re.search(r'Rect2\((.*?)\)',txt)[1].split(','))
    p=c.sheet(folder/(who+'.png')).crop((x,y,x+w,y+h))
    p=p.crop(p.getbbox())
    return p.resize((round(p.width*height/p.height),height),Image.Resampling.LANCZOS)
@lru_cache(None)
def portrait(name):
    cell={'elder':('river',6,8),'porter':('market',6,635)}[name]
    p=c.sheet(c.ART/'characters/dialog_busts_hd'/(cell[0]+'.png')).crop((cell[1],cell[2],cell[1]+615,cell[2]+611))
    p=p.crop(p.getbbox())
    if name=='porter': p=ImageOps.mirror(p)
    return ImageEnhance.Color(p).enhance(.83)
def floor(im,who,pose,x,y,height):
    p=actor(who,pose,height)
    sh=Image.new('RGBA',(height,30))
    ImageDraw.Draw(sh).ellipse((height*.17,10,height*.83,24),fill=(40,24,16,95))
    sh=sh.filter(ImageFilter.GaussianBlur(4)); im.paste(sh,(x-height//2,y-18),sh)
    im.paste(p,(x-p.width//2,y-p.height),p)
def title(im,place,sub):
    d=ImageDraw.Draw(im,'RGBA')
    d.rounded_rectangle((37,73,447,207),radius=9,fill=(20,24,25,198))
    d.rectangle((38,86,42,190),fill=(203,128,79,255))
    c.label(im,(61,117),place,42,'#ffe9bf','lm')
    c.label(im,(62,174),sub,26,'#efe0c8','lm')
def frame(n):
    if n<DOCK:
        practice=n>=DRILL
        p=c.ease((n-(DRILL if practice else START))/(DOCK-DRILL if practice else DRILL-START))
        im=gate.copy()
        floor(im,'trail','ready',659,781,133)
        floor(im,'patrol','draw' if practice else 'ready',815,829,151)
        im=c.cam(im,1.03+.065*p if not practice else 1.43+.065*p,.49 if not practice else .48,.48 if not practice else .67)
        title(im,'烈云盟','百年来，不为各派所容。' if not practice else '峡谷分舵　·　盟众合击')
    else:
        first=n<REPLY
        p=c.ease((n-(DOCK if first else REPLY))/(REPLY-DOCK if first else END-REPLY))
        im=c.cam(pier,1.01+.035*p,.48,.5).filter(ImageFilter.GaussianBlur(1.8))
        char=fit(portrait('elder' if first else 'porter'),int((847 if first else 810)+16*p))
        im.paste(char,((-41 if first else -18),1309-char.height),char)
        title(im,'峡谷旧渡','往来行客　·　道听途说')
    for a,b,txt in c.cues:
        if a<=n/24<b:
            lines=[txt]
            if len(txt)>16 and '，' in txt:
                a,b=txt.split('，',1);lines=[a+'，',b]
            for k,s in enumerate(reversed(lines)):
                c.label(im,(360,1098-k*54),s,38,'#fffaed','mm',3)
            break
    return im
def run(args):
    subprocess.run([c.FF,'-v','error','-y',*map(str,args)],check=True)
def main():
    OUT.mkdir(parents=True,exist_ok=True)
    roll=OUT/'烈云盟_画面轨.mp4'
    cmd=[c.FF,'-v','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s','720x1280','-r','24','-i','-','-vf','scale=1080:1920:flags=lanczos,setsar=1','-c:v','libx264','-threads','6','-crf','17','-preset','veryfast','-pix_fmt','yuv420p',str(roll)]
    with subprocess.Popen(cmd,stdin=subprocess.PIPE) as proc:
        for n in range(START,END):proc.stdin.write(frame(n).tobytes())
        proc.stdin.close()
        if proc.wait():raise RuntimeError('plate encoding failed')
    run(['-i',SRC,'-i',roll,'-filter_complex',f'[0:v]trim=end_frame={START},setpts=PTS-STARTPTS[a];[0:v]trim=start_frame={END},setpts=PTS-STARTPTS[b];[a][1:v][b]concat=n=3:v=1:a=0[v]','-map','[v]','-map','0:a','-c:a','copy','-c:v','libx264','-threads',8,'-crf',18,'-preset','veryfast','-pix_fmt','yuv420p','-movflags','+faststart',FULL])
    for start,file in [(29.375,SHORT),(0,OUT/'五派与烈云盟_审稿.mp4')]:
        run(['-ss',start,'-i',FULL,'-t',END/24-start,'-c:v','libx264','-threads',6,'-preset','veryfast','-crf',19,'-c:a','aac','-b:a','192k','-movflags','+faststart',file])
if __name__=='__main__':main()
