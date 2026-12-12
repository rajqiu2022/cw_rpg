"""Offline motion-comic insert. Source masters/game assets are read-only."""
import math, re, subprocess, sys
from functools import lru_cache
from pathlib import Path
from PIL import Image, ImageOps, ImageFont, ImageDraw, ImageFilter
import imageio_ffmpeg

D=Path(__file__).resolve().parent; ROOT=D.parents[2]; ART=ROOT/'game/art'
OUT=ROOT/'output/anime/linxi_school_atlas_v5'; OUT.mkdir(exist_ok=True,parents=True)
SOURCE=ROOT/'output/anime/linxi_prologue_riders_v4/江湖风声_山道来骑.mp4'
SRT=ROOT/'output/anime/linxi_prologue_director_v2/序幕.srt'
FF=imageio_ffmpeg.get_ffmpeg_exe()
W,H=720,1280; FPS=24; CUT=705
code=['wudang','huashan','gufeng','lingyue','mingwu']
names=['武当','华山','古峰','凌月','茗雾']
places=['太极庭','山门剑台','雪岭演武院','内院棍场','山庄内庭']
marks=[183,261,358,468,553,CUT]
BG=ART/'backgrounds'; V5=BG/'sect_maps_v5'
back=[V5/'bg_wudang_taiji_court_v5_3072.png',V5/'bg_huashan_sword_terrace_v5_3072.png',D/'古峰演武院.png',V5/'bg_lingyue_inner_court_v5_1536.png',BG/'bg_ch7_mingwu_inner_court_gameplay_v1.png']
war=ART/'sprites/battle'; field=war/'field_sparring_20261121'
sets=[ART/'characters/npc_identity_20261117',field/'luoyang_patrol',field/'gufeng_trainee',field/'lingyue_guard',war/'ch6_mingwu_20261122/burner']
def sig(folder): return [f'{folder}/signature_{i:02}' for i in range(1,5)]
sequences=[
 ['wudang_disciple_'+s for s in ['ready','move','attack','move','ready']],
 ['ready1','step1',*sig('thrust'),'step2','ready2'],
 ['ready1','step1',*sig('cleave'),'ready2'],
 ['ready1','step2',*sig('point'),'step1','ready2'],
 ['ready','step',*sig('needle'),'draw','ready']]
@lru_cache(None)
def font(n):return ImageFont.truetype(str(ART/'fonts/LXGWWenKaiLite-Regular.ttf'),n)
def rgb(path):return Image.open(path).convert('RGB')
def label(im,xy,s,n,fill,anchor='mm',stroke=0):
    ImageDraw.Draw(im).text(xy,s,font=font(n),fill=fill,anchor=anchor,stroke_width=stroke,stroke_fill='#192524')
def cam(im,zoom,x=.5,y=.5):
    w,h=im.size; win=min(w/W,h/H)/zoom;dx=W*win;dy=H*win
    a=min(max(w*x-dx/2,0),w-dx);b=min(max(h*y-dy/2,0),h-dy)
    return im.resize((W,H),Image.Resampling.BICUBIC,box=(a,b,a+dx,b+dy))
def ease(t):t=max(0,min(1,t));return t*t*(3-2*t)
# Affine projection of the world foot positions preserves relative bearings. The
# engraved mountains and river are period illustrations, not navigational geometry.
layout=(ROOT/'game/data/maps/world_map_jianghu_layout_v15.tres').read_text('utf8')
def xy(key):
    m=re.search('compound_'+key+r'\.json"(?:(?!"metadata_path").)*?"world_foot_px": \[([\d.]+), ([\d.]+)\]',layout,re.S)
    return (.17+.66*float(m[1])/12000,.22+.54*float(m[2])/8000)
positions=list(map(xy,code))
@lru_cache(None)
def atlas(count):
    im=rgb(D/'山河舆图.png');w,h=im.size
    for i in range(count):
        x,y=positions[i];a,b=int(x*w),int(y*h)
        asset=ART/'maps/world_map_v15_complete_v9c/entities'/('compound_'+code[i]+'.png')
        ico=Image.open(asset).convert('RGBA');ico=ico.crop(ico.getbbox());ico.thumbnail((179,127),Image.Resampling.LANCZOS)
        im.paste(ico,(a-ico.width//2,b-ico.height),ico)
        draw=ImageDraw.Draw(im);draw.rounded_rectangle((a-42,b-1,a+42,b+34),5,fill='#f3e2bd',outline='#916544',width=2)
        label(im,(a,b+15),names[i],30,'#3e3328')
    return im
@lru_cache(None)
def scene(i):
    im=rgb(back[i])
    # Frame the courts inside the gate: crop foreground steps off the exercise floor.
    if i!=2:
        w,h=im.size
        im=im.crop((int(w*.15),int(h*.03),int(w*.85),int(h*[.73,.72,1,.78,.70][i])))
    return cam(im,1)
@lru_cache(None)
def sheet(path):return Image.open(path).convert('RGBA')
@lru_cache(None)
def tex(i,s):
    data=(sets[i]/(s+'.tres')).read_text('utf8')
    src=re.search(r'path="res://art/(.*?)"',data)[1]
    x,y,w,h=map(int,re.search(r'Rect2\((.*?)\)',data)[1].split(','))
    return sheet(ART/src).crop((x,y,x+w,y+h))
@lru_cache(None)
def sprite(i,k,height,flip):
    ref=tex(i,sequences[i][0]);b=ref.getbbox();scale=height/(b[3]-b[1])
    src=tex(i,sequences[i][k]);box=src.getbbox();im=src.crop(box)
    im=im.resize((round(im.width*scale),round(im.height*scale)),Image.Resampling.LANCZOS)
    dx=(box[0]+box[2]-src.width)/2*scale
    if flip:im=ImageOps.mirror(im);dx=-dx
    return im,dx
def drill(i,t,end,plate=scene,location_names=places):
    im=plate(i).copy()
    # Students follow a leader at different distances and slightly different cadence.
    blocking=[
        [(.33,.54,122,.60),(.68,.55,122,.31),(.51,.69,210,0)],
        [(.69,.56,148,.38),(.36,.69,207,0)],
        [(.35,.47,86,.38),(.60,.48,88,.25),(.27,.57,132,.25),(.69,.58,136,.16),(.46,.75,237,0)],
        [(.70,.49,110,.53),(.50,.59,154,.27),(.37,.73,210,0)],
        [(.53,.70,228,0)]]
    for rank,(ax,ay,size,lag) in enumerate(blocking[i]):
        phase=(max(0,t-lag)*[.57,.82,.57,.79,.69][i])%1
        k=min(len(sequences[i])-1,int(phase*len(sequences[i])))
        flip=(i==0 or (i==1 and rank==1))
        pic,dx=sprite(i,k,size,flip)
        x=int(ax*W+dx);y=int(ay*H)
        sh=Image.new('RGBA',(size,30));sd=ImageDraw.Draw(sh);sd.ellipse((size*.19,10,size*.80,23),fill=(20,22,26,98))
        sh=sh.filter(ImageFilter.GaussianBlur(3));im.paste(sh,(int(ax*W)-size//2,y-17),sh)
        im.paste(pic,(x-pic.width//2,y-pic.height),pic)
    im=cam(im,1+.085*ease(t/end),.50,.55)
    label(im,(48,86),names[i]+'　·　'+location_names[i],34,'#fff1cf','lm',2)
    return im
def sec(stamp):
    a,b,c=stamp.replace(',','.').split(':');return int(a)*3600+int(b)*60+float(c)
cues=[(sec(a),sec(b),s) for a,b,s in re.findall(r'(\d\d:\d\d:\d\d,\d+) --> (\d\d:\d\d:\d\d,\d+)\n([^\n]+)',SRT.read_text('utf-8-sig'))]
def frame(n,practice=drill):
    if n<marks[0]:
        # First resolve the complete geography; then move toward the first gate.
        p=ease((n-99)/84);x,y=positions[0]
        im=cam(atlas(min(5,1+n//14)),1+.83*p,.5+(x-.5)*p,.5+(y-.5)*p)
        if n<115:
            label(im,(44,82),'江 湖 山 河 志',44,'#fff2d3','lm',2)
            label(im,(46,134),'五派讣讯传来之前',26,'#fff2d3','lm',2)
    else:
        i=next(i for i in range(5) if n<marks[i+1]);f=n-marks[i];x,y=positions[i];d=marks[i+1]-marks[i]
        hold=0 if i==0 else 17
        if f<hold:
            im=cam(atlas(5),1.32+.48*ease(f/hold),x,y)
        else:im=practice(i,(f-hold)/FPS,(d-hold)/FPS)
    for a,b,s in cues[:7]:
        if a<=n/FPS<b:
            from textwrap import wrap
            # Break at clause punctuation where possible.
            if len(s)>17:
                j=next((j+1 for j,c in enumerate(s) if j>=7 and c in '，。？'),16);lines=[s[:j],s[j:]]
            else:lines=[s]
            for k,ss in enumerate(reversed([line for line in lines if line])):
                label(im,(W//2,1101-k*52),ss,39,'#fffaed','mm',2)
            break
    return im
def main(trial=OUT/'序幕试剪_五派山河.mp4',full=OUT/'江湖风声_山河练功版.mp4',make_frame=frame):
    cmd=[FF,'-v','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s','720x1280','-r','24','-i','-','-i',str(SOURCE),'-map','0:v','-map','1:a','-t',str(CUT/FPS),'-vf','scale=1080:1920:flags=lanczos,setsar=1','-c:v','libx264','-threads','5','-preset','veryfast','-crf','18','-pix_fmt','yuv420p','-c:a','aac','-b:a','192k','-movflags','+faststart',str(trial)]
    proc=subprocess.Popen(cmd,stdin=subprocess.PIPE)
    try:
        for n in range(CUT):proc.stdin.write(make_frame(n).tobytes())
    finally:proc.stdin.close()
    if proc.wait():raise RuntimeError('insert encode failed')
    subprocess.run([FF,'-v','error','-y','-i',str(trial),'-i',str(SOURCE),'-filter_complex',f'[1:v]trim=start_frame={CUT},setpts=PTS-STARTPTS[tail];[0:v][tail]concat=n=2:v=1:a=0[v]','-map','[v]','-map','1:a','-c:a','copy','-c:v','libx264','-threads','6','-preset','veryfast','-crf','19','-pix_fmt','yuv420p','-movflags','+faststart',str(full)],check=True)
if __name__=='__main__':main()
