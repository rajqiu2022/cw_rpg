"""Deterministic sprite acting for the two vertical Linxi review cuts.
Coordinates are in original plate pixels. No game resource is modified.
"""
from functools import lru_cache
from pathlib import Path
from math import sin, cos, pi, hypot
import bridge_walk
import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageOps, ImageEnhance

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
ART = ROOT/'game/art'
C = ART/'characters'
M = ART/'modules'
A = HERE/'part02/assets'
PLATES = HERE.parent/'plates'
W, H = 720, 1280
cv2.setNumThreads(1)


@lru_cache(64)
def load(p):
    with Image.open(p) as im:
        return im.convert('RGBA')


def hero_coverage(sprite):
    # White matte is baked into opaque boundary pixels as well as the alpha
    # ramp. Estimate background coverage only at the silhouette, in source
    # texels. Warm highlights inside the face and clothes must stay intact.
    rgba=np.asarray(sprite,dtype=np.float32)
    rgb=rgba[:,:,:3]
    low=rgb.min(axis=2)
    neutral=np.clip((55-(rgb.max(axis=2)-low))/32,0,1)
    edge=cv2.dilate(np.float32((rgba[:,:,3]<96)|(low>202)),np.ones((5,5),np.uint8))
    white=edge*neutral*np.clip((low-66)/151,0,1)
    rgb[:]=np.maximum(0,(rgb-255*white[:,:,None])/np.maximum(1-white[:,:,None],.01))
    rgba[:,:,3]*=1-white
    return Image.fromarray(np.clip(rgba,0,255).astype(np.uint8))


@lru_cache(160)
def cell(path, n=0, cols=1, rows=1, flip=False):
    im = load(path)
    w,h = im.width//cols, im.height//rows
    x,y = n%cols*w, n//cols*h
    s = im.crop((x,y,x+w,y+h))
    box = s.getchannel('A').point(lambda v: 255 if v>18 else 0).getbbox()
    if path.name.startswith(('hero_walk_', 'hero_idle_')):
        s=hero_coverage(s)
    s = s.crop(box)
    return ImageOps.mirror(s) if flip else s


@lru_cache(260)
def scale(im_key, h):
    im = cell(*im_key)
    return im.resize((round(im.width*h/im.height),h),Image.Resampling.LANCZOS)


@lru_cache(45)
def shadow(r):
    im = Image.new('RGBA',(r*3,r))
    ImageDraw.Draw(im).ellipse((r*.5,r*.34,r*2.5,r*.66),fill=(32,21,12,132))
    return im.filter(ImageFilter.GaussianBlur(r*.10))


def paste(im,key,x,y,h,feet=0):
    if feet:
        m=shadow(feet)
        im.paste(m,(round(x-m.width/2),round(y-3-m.height/2)),m)
    s=scale(key,h)
    im.paste(s,(round(x-s.width/2),round(y-h)),s)


def actor(im,who,x,y,h,side,t,distance=None):
    walking=distance is not None
    phase=distance/h if walking else t*.33
    if who=='q':
        root=C/'companions'
        if walking:
            i=int(phase*4.7)%4 + (4 if side=='down' else 0)
            key=(root/'shen_qinghe_village_walk.png',i,4,2,side=='right')
        else:
            key=(root/f'shen_qinghe_village_stop_{side}.png',)
    elif who=='woman':
        key=(C/'npc_zhuwei_crying_woman_idle_down_25d_4f_v2_runtime.png',int(phase*4)%4,4)
    elif who=='t' and not walking:
        # The field idle sheet includes heel lifts and steps. Hold a planted
        # drawing for the whole stop, including across cuts and camera moves.
        pose=2 if side=='left' else 0
        key=(C/'companions/tang_xingzhou_field_v2'/f'npc_tang_xingzhou_idle_{side}_25d_4f.png',pose,4)
    else:
        count=8 if walking else 4
        verb='walk' if walking else 'idle'
        if who=='g':
            p=C/f'hero_{verb}_{side}_ref_v4_{count}f.png'
            if not p.exists():
                p=C/f'hero_{verb}_{side}_ref_v1_{count}f.png'
        else:
            p=C/'companions/tang_xingzhou_field_v2'/f'npc_tang_xingzhou_{verb}_{side}_25d_{count}f.png'
        i=int(phase*count*(1.32 if who=='t' else 1.1))%count
        key=(p,i,count)
    if walking:
        y-=abs(sin(phase*2.3*pi))*h*.014
    paste(im,key,x,y,h,round(h*.19))


def ease(p):
    p=max(0,min(1,p))
    return p*p*(3-2*p)


def walk(im,who,h,t,a,b,src,dest,face=None):
    # Brief acceleration and deceleration, contact phase follows distance travelled.
    u=max(0,min(1,(t-a)/(b-a)))
    k=.13
    p=(u*u/(2*k) if u<k else 1-k-(1-u)**2/(2*k) if u>1-k else u-k/2)/(1-k)
    dx,dy=dest[0]-src[0],dest[1]-src[1]
    side='right' if dx>0 else 'left'
    dist=hypot(dx,dy)*p if 0<u<1 else None
    actor(im,who,src[0]+dx*p,src[1]+dy*p,h,face if face and u==1 else side,t,dist)


def font(n):
    return ImageFont.truetype(str(ART/'fonts/LXGWWenKaiLite-Regular.ttf'),n)


@lru_cache(12)
def plate(name):
    p=A/'zhuwei-live-plate.png' if name=='town' else PLATES/(name+'.png')
    return load(p).convert('RGB')


@lru_cache(1)
def grade():
    y,x=np.mgrid[0:H,0:W]
    v=1.07-.12*((x-W/2)/(W/2))**2-.17*((y-H/2)/(H/2))**2
    v-=.29*np.clip((y/H-.69)/.18,0,1)
    return np.float32(v[:,:,None]*[1.04,1,.95])


def camera(im,cx,cy,w):
    s=W/w
    mat=np.float32([[s,0,W/2-cx*s],[0,s,H/2-cy*s]])
    frame=cv2.warpAffine(np.asarray(im),mat,(W,H),flags=cv2.INTER_CUBIC,borderMode=cv2.BORDER_REFLECT_101)
    return cv2.multiply(frame,grade(),dtype=cv2.CV_8U)


def lesson(t,p):
    im=plate('yard').copy()
    # Master watches the first attempt, then the shorter repeat.
    paste(im,(C/'linxi_wooden_sword_practice.png',5,3,2),700,655,214,48)
    beats=[(0,0),(.75,1),(1.14,2),(1.47,3),(1.89,4),(2.6,0),
           (4.76,1),(5.02,2),(5.15,3),(5.52,4),(6.85,0)]
    pose=next(i for a,i in reversed(beats) if t>=a)
    x=[366,372,390,404,378][pose]
    paste(im,(C/'linxi_wooden_sword_practice.png',pose,3,2),x,692,
          [207,206,208,193,206][pose],61 if pose==3 else 44)
    return camera(im,526-16*ease(p),543,606-42*ease(p))


def crouch(im,x,y,h):
    paste(im,(C/'linxi_breathing_lesson.png',0,2,2),x,y,h,42)


def road(t,p):
    im=plate('road').copy()
    if t>10.5:
        actor(im,'g',393,943,172,'right',t)
    elif t<2.86:
        walk(im,'g',172,t,0,2.65,(35,1001),(388,934))
    else:
        crouch(im,396,934,125)
    if t>8.45:
        u=min(1,(t-8.45)/2.17)
        kind='move' if u<1 else 'ready'
        k=int(u*17)%4+1
        key=(ART/f'sprites/battle/linxi_spearmen/thug_lone/{kind}_{k:02}.png',)
        paste(im,key,998-289*u,1021-38*u,181,39)
    if t<3.1:
        return camera(im,326+124*ease(t/3),813,670-67*ease(t/3))
    if t<8.45:
        return camera(im,478,862,415-42*ease((t-3)/5))
    return camera(im,548+25*ease(t-8.45),820,584)


def grave(t,p):
    im=plate('bend').copy()
    paste(im,(M/'linxi_road_burial_20261113/roadside_grave.png',),767,1043,172)
    if t<2.93:
        crouch(im,505,1020,143)
    elif t<3.86:
        actor(im,'g',490,1020,196,'right',t)
    else:
        walk(im,'g',196,t,3.86,5.8,(490,1020),(252,1056))
    return camera(im,625-40*ease((t-3.7)/1.5),893,528+68*ease(p))


def breathe(t,p):
    im=plate('yard').copy()
    for ix,x in [(2,612),(0,384)]:
        sit=int(t>(.36 if ix else 1.03))
        paste(im,(C/'linxi_breathing_lesson.png',ix+sit,2,2,ix==2),x,704 if ix==0 else 673,
              round((175 if not sit else 148)+(8 if ix else 0)+2*sin(3*t)),50)
    return camera(im,500,566,522-27*ease(p))


def village(t,p):
    im=plate('village').copy()
    walk(im,'g',181,t,-.26,1.51,(350,933),(594,939),'left')
    walk(im,'q',174,t,-.1,3.37,(43,971),(434,958))
    return camera(im,365+145*ease(t/3.6),788,604-96*ease(p))


def fork(t,p):
    im=plate('bend').copy()
    paste(im,(M/'prop/prop_zhuwei_road_sign.png',),743,866,152)
    walk(im,'t',174,t,-.12,3.41,(1156,1021),(834,963))
    walk(im,'g',179,t,-.08,4.18,(164,1057),(580,1029))
    walk(im,'q',168,t,1.03,4.68,(112,1081),(444,1053))
    return camera(im,457+205*ease(t/4.1),835,676-40*ease(p))


@lru_cache(1)
def deck():
    return scale((M/'world_bridges_20261030m/bridge_03.png',),2200)


@lru_cache(1)
def water():
    return load(M/'miao_town_20261029f/water.png').convert('RGB').resize((1720,1720))


@lru_cache(20)
def bridge_guyun(i):
    # The front sheet has the same leading boot in every cel. Alternate only
    # the lower legs below the hem so the gourd never changes sides.
    phase=i/bridge_walk.CYCLE
    idx=i*8//bridge_walk.CYCLE
    sheet=C/'hero_walk_down_ref_v4_8f.png'
    source=cell(sheet,0,8)
    torso=scale((sheet,idx,8),244)
    out=Image.new('RGBA',(126,296))
    bob=round(2*cos(4*pi*(phase-.07)))
    for side in (0,1):
        delta,lift=bridge_walk.foot(phase,side)
        x=63+(side*2-1)*10
        y=round(260+delta*bridge_walk.SCALE)
        ink=shadow(12)
        out.alpha_composite(ink,(x-18,y-8))
        trailing=(phase+.5*side)%1
        back=.46<trailing<.81
        leg=source.crop((27,113,37,136) if back else (14,113,27,144))
        if (side==1)!=back:
            leg=ImageOps.mirror(leg)
        bottom=round(y-6*lift)
        top=202+bob
        w=17 if back else 21
        out.alpha_composite(leg.resize((w,bottom-top),Image.Resampling.LANCZOS),(x-w//2,top))
    out.alpha_composite(torso.crop((0,0,torso.width,194)),
                        (63-torso.width//2-round(2*sin(2*pi*phase)),11+bob))
    return out


def crossing(t,p):
    im=water().crop((int(30*t),0,int(30*t)+1050,1720))
    s=deck()
    im.paste(s,((1050-s.width)//2,-273),s)
    for who,x,base,h in [('q',465,273,231),('g',633,549,244),('t',428,814,240)]:
        dist=t*bridge_walk.SPEED
        if who=='t':
            bridge_walk.tang(im,x,base+dist,round(t*24))
        elif who=='g':
            body=bridge_guyun((round(t*24)+5)%bridge_walk.CYCLE)
            im.paste(body,(x-63,round(base+dist-260)),body)
        else:
            cycle=(t*1.2+.63)%1
            actor(im,who,x,base+dist,h,'down',t,cycle*h/1.175)
    return camera(im,516+22*ease(p),691+218*p,776)


@lru_cache(1)
def square():
    im=plate('town').copy()
    paste(im,(ART/'maps/luoyang_modular_v3/ch4_s2_canal_docks/entities/dock_notice.png',),1080,731,177)
    ImageDraw.Draw(im).text((1080,649),'寻人',anchor='mm',font=font(17),fill='#462815')
    return im


def arrive(t,p):
    im=square().copy()
    actor(im,'woman',1186,770,149,'down',t)
    walk(im,'t',154,t,-.42,4.0,(367,830),(906,840),'right')
    walk(im,'g',157,t,.12,5.15,(291,862),(1038,865))
    walk(im,'q',150,t,.42,6.25,(217,789),(991,788))
    return camera(im,650+367*ease(t/6.4),550-43*ease(p),601-42*ease(p))


def leave(t,p):
    im=square().copy()
    actor(im,'woman',1186,770,149,'down',t)
    walk(im,'t',154,t,.08,6.05,(906,840),(137,850))
    walk(im,'g',157,t,.75,6.33,(1038,865),(307,863))
    if t<1.88:
        actor(im,'q',991,788,150,'right',t)
    else:
        walk(im,'q',150,t,1.88,6.38,(991,788),(432,824))
    return camera(im,1017-481*ease(p),507+14*ease(p),559+14*ease(p))


def memory(t,p):
    # An indistinct recollection from across the street. No face identification.
    im=plate('lane').copy()
    for idx,dx in enumerate([0,126,241]):
        x=1020+dx-157*t
        if idx==1:
            # This sheet faces right despite its filename. Mirror the actual stride.
            key=(C/'street_expansion_v1/npc_street_merchant_left_walk_8f_v3_runtime.png',int(t*10)%8,8,1,True)
        else:
            key=(C/'street_expansion_v2/npc_escort_guard_walk_right_8f_v1_runtime.png',int(t*10+idx)%8,8,1,True)
        paste(im,key,x,877-12*idx,161 if idx==1 else 174,37)
    frame=camera(im,828-463*p,716,690)
    fog=cv2.GaussianBlur(frame,(9,9),1.75)
    gray=cv2.cvtColor(fog,cv2.COLOR_RGB2GRAY)
    return cv2.addWeighted(fog,.36,cv2.cvtColor(gray,cv2.COLOR_GRAY2RGB),.64,9)


def back_lane():
    im=alley().copy()
    paste(im,(M/'luoyang_shore_market_20261020ae/decal_docks_cart_ruts_horizontal_v1.png',),137,955,123)
    return im


def trace(t,p):
    im=back_lane()
    walk(im,'t',166,t,.36,3.52,(605,789),(327,791))
    walk(im,'q',162,t,1.23,4.05,(773,824),(591,821))
    actor(im,'g',460,880,169,'left' if t>.5 else 'right',t)
    return camera(im,597-211*ease(p),732+57*ease(p),520+6*ease(p))


def clue(t,p):
    im=back_lane()
    actor(im,'t',327,791,166,'left',t)
    actor(im,'q',591,821,162,'left',t)
    if t<1.24:
        walk(im,'g',169,t,0,1.15,(460,880),(397,976))
    else:
        paste(im,(C/'linxi_breathing_lesson.png',0,2,2,True),389,980,127,43)
    return camera(im,417-106*ease(p),815,512-168*ease(p))


@lru_cache(8)
def panels(index):
    src=load(A/'tang-sparring-triptych-v1.png').convert('RGB')
    ready=src.crop((8,8,1015,587))
    after=src.crop((8,983,1016,1520))
    if index<2:
        wide=ready
    elif index<5:
        wide=load(A/['spar-shift-v2.png','spar-drive.png','spar-release-v2.png'][index-2]).convert('RGB')
    else:
        wide=after
    # Keep the same eye line across the cut. The lower strip picks up the
    # motion in the wide panel. Only show contact on the actual impact.
    im=Image.new('RGB',(1080,1920),'#171e1a')
    if index in (0,1,5):
        upper=wide.crop((0,0,368,276))
        other=wide.crop((651,0,1007,276))
    else:
        upper=wide.crop((160,50,650,450))
        other=wide.crop((1020,48,1510,448))
    def panel(s,x,y,w,h):
        ImageDraw.Draw(im).rectangle((x-2,y-2,x+w+1,y+h+1),fill='#a78e63')
        im.paste(ImageOps.fit(s,(w,h),Image.Resampling.LANCZOS),(x,y))
    panel(upper,18,42,512,460)
    panel(other,550,42,512,460)
    im.paste(wide.resize((1080,round(1080*wide.height/wide.width)),Image.Resampling.LANCZOS),(0,532))
    if index==3:
        detail=wide.crop((355,140,1310,550))
    elif index==5:
        detail=load(A/'spar-talk-guyun-tang-v1.png').crop((0,830,941,1270))
    else:
        detail=wide.crop((0,int(wide.height*.555),wide.width,wide.height))
    if index in (0,1):
        focus=detail if index else wide.crop((0,146,wide.width,458))
        panel(focus.crop((0,0,390,focus.height)),18,1185,512,625)
        panel(focus.crop((focus.width-390,0,focus.width,focus.height)),550,1185,512,625)
    else:
        panel(detail,18,1185,1044,516)
    return im


def spar(t,p):
    time=t+99
    if 103.833<=time<104.25:
        src=load(A/'tang-sparring-triptych-v1.png').convert("RGB").crop((8,606,1014,963))
        im=panels(3).copy()
        im.paste(ImageOps.fit(src,(1080,627),Image.Resampling.LANCZOS),(0,532))
        im.paste(ImageOps.fit(src.crop((210,65,822,346)),(1044,516),Image.Resampling.LANCZOS),(18,1185))
        if time<103.93:
            im=ImageEnhance.Brightness(im).enhance(1.32)
    else:
        ix=sum(time>=v for v in [99,101.25,102.583,104.25,106.21])
        im=panels(ix)
    return np.asarray(im)


def paper(t,p):
    # Keep the same stained document seen in the first part.
    im=plate('lane').filter(ImageFilter.GaussianBlur(13))
    im=ImageEnhance.Brightness(im).enhance(.66)
    paste(im,(ART/'ui/inventory/icons/icon_zhuwei_map.png',),650,1000,408)
    return camera(im,650,795,610-40*ease(p))


def door(t,p):
    src=load(A/'zhuwei-inn-footprint.png').convert('RGB')
    # A small, unseen sound on the other side of the door.
    return camera(src,710,827,442-140*ease(p))


def endcard(t,p):
    im=ImageOps.fit(load(HERE.parent/'inserts/ribbon.png').convert('RGB'),(1080,1920))
    im=ImageEnhance.Brightness(im).enhance(.53)
    d=ImageDraw.Draw(im)
    for y,text,size in [(1165,'云 影 侠 传',55),(1264,'贴告示的人家',95),(1408,'第 二 段',39)]:
        d.text((540,y),text,font=font(size),anchor='mm',fill='#f7e7c6')
    d.line((358,1351,722,1351),fill='#d3b279',width=2)
    return np.asarray(im)



@lru_cache(4)
def painting(name):
    return load(A/(name+'.png')).convert('RGB')


def ask(t,p):
    # Wait for Tang's invitation before showing the pair facing off.
    qing=painting('talk-qing-tang-v2')
    pair=painting('spar-talk-guyun-tang-v1')
    at=t+59.29
    if at<63.75:
        return camera(qing,473,801,900-74*ease(t/4.45))
    if at<71.89:
        return camera(qing,668,603,524-37*ease((at-63.75)/8.14))
    if at<77.59:
        return camera(pair,470,670,738-42*ease((at-71.89)/5.7))
    if at<83.46:
        return camera(pair,283,535,538-48*ease((at-77.59)/5.87))
    return camera(pair,682,540,468+40*ease((at-83.46)/5.21))


@lru_cache(1)
def tang_ready():
    sheet=C/'companions/tang_xingzhou_field_v2/npc_tang_xingzhou_staff_dummy_practice_4f_v2.png'
    s=load(sheet).crop((0,0,153,256))
    s=s.crop(s.getchannel('A').point(lambda v:255 if v>18 else 0).getbbox())
    return ImageOps.mirror(s).resize((154,208),Image.Resampling.LANCZOS)


def ready(t,p):
    im=plate('bend').copy()
    paste(im,(M/'prop/prop_zhuwei_road_sign.png',),743,866,152)
    actor(im,'q',408,967,167,'right',t)
    if t<1:
        walk(im,'t',194,t,.06,1,(834,963),(810,1048))
    else:
        shade=shadow(54)
        im.paste(shade,(744,1019),shade)
        s=tang_ready()
        im.paste(s,(735,840),s)
    if t<.73:
        walk(im,'g',195,t,0,.73,(580,1029),(551,1051))
    else:
        pose=0 if t<1.24 else 1 if t<1.67 else 2
        paste(im,(C/'linxi_wooden_sword_practice.png',pose,3,2),551+pose*6,1051,194,47)
    return camera(im,654+37*ease(p),847,694-174*ease(p))



def invitation(t,p):
    # Hold with Tang throughout his question. No residual reaction from the
    # removed line in the previous dialogue timing.
    return camera(painting('talk-qing-tang-v2'),688,623,471-13*ease(p))


def detail(name,cx,cy,width):
    im=painting(name)
    width=min(im.width,width)
    h=width*H/W
    return camera(im,max(width/2,min(im.width-width/2,cx)),
                  max(h/2,min(im.height-h/2,cy)),width)


def wait(t,p):
    # The reverse angle picks up the halt on the deck. Save the sleeve contact
    # for Qinghe's reply, then establish both pairs of feet on the same planks.
    bridge='three-cross-bridge'
    couple='bridge-sleeve-full'
    if t<2.39:
        return detail(bridge,500,564,546-32*ease(t/2.39))
    if t<5.17:
        return detail('spar-talk-guyun-tang-v1',701,492,472-21*ease((t-2.39)/2.78))
    if t<7.05:
        return detail(bridge,516,1154,522-39*ease((t-5.17)/1.88))
    if t<9.27:
        return detail(bridge,425,710,728-48*ease((t-7.05)/2.22))
    if t<13.42:
        return detail(couple,321,386,356-22*ease((t-9.27)/4.15))
    if t<15.96:
        return detail(couple,618,372,380-17*ease((t-13.42)/2.54))
    if t<17.21:
        return detail(couple,449,582,338-16*ease((t-15.96)/1.25))
    # Feet end at y=1215. Leave clear deck below them for both caption rows.
    u=ease((t-17.21)/3.25)
    return detail(couple,476,813+22*u,842+96*u)


def notice(t,p):
    # Source 4355..4647. Cut on frame 4416 with the wife's first syllable.
    if t<61/24:
        return detail('guyun-notice',535,596,650-47*ease(t/2.54))
    if t<8.4:
        return detail('guyun-notice',937,669,570-58*ease((t-2.54)/5.86))
    return detail('qinghe-missing-notice-v1',940,591,462+37*ease((t-8.4)/3.8))


def promise(t,p):
    # Keep the answer with Qinghe until the wife takes the next line.
    frame=round(t*24)+5167
    if frame<5251:
        return detail('guyun-notice',475,536,500-41*ease(t/3.5))
    if frame<5346:
        return detail('qinghe-missing-notice-v1',272,543,535-38*ease((frame-5251)/95))
    if frame<5432:
        return detail('qinghe-missing-notice-v1',922,626,531-36*ease((frame-5346)/86))
    if frame<5493:
        return detail('guyun-notice',193,374,379-19*ease((frame-5432)/61))
    return detail('guyun-notice',925,690,531+42*ease((frame-5493)/113))


def sleeve(t,p):
    fam='qinghe-missing-notice-v1'
    if t<5.95:
        return detail(fam,252,567,560-51*ease(t/5.95))
    if t<8.57:
        return detail(fam,959,667,471-23*ease((t-5.95)/2.62))
    if t<11.68:
        return detail('blue-patch',470,820,939-122*ease((t-8.57)/3.11))
    if t<14.6:
        return detail('blue-patch',365,932,489-90*ease((t-11.68)/2.92))
    if t<17.54:
        return detail(fam,961,576,430+23*ease((t-14.6)/2.94))
    if t<22.65:
        u=ease((t-17.54)/5.11)
        return detail('blue-patch',349+232*u,967-78*u,547)
    # Back in the square. The listener steps closer as he repeats the clue.
    im=square().copy()
    actor(im,'woman',1186,770,149,'down',t)
    actor(im,'t',906,840,154,'right',t)
    actor(im,'q',991,788,150,'right',t)
    walk(im,'g',157,t,22.96,23.88,(984,888),(1038,865))
    u=ease((t-22.65)/5.85)
    return camera(im,1081-17*u,692,382+84*u)


@lru_cache(1)
def alley():
    im=plate('lane').copy()
    paste(im,(M/'zhuwei_west_ruin_20261115/wall.png',),286,682,216)
    paste(im,(M/'zhuwei_west_ruin_20261115/return_wall.png',),736,626,184)
    return im


def turn(t,p):
    # Approaching the corner from the square. Tang points the others back
    # towards the board. Only Guyun passes the corner to check the sight line.
    if 2.17<=t<3.97:
        im=square().copy()
        actor(im,'woman',1186,770,149,'down',t)
        return camera(im,1070,663,555-60*ease((t-2.17)/1.8))
    im=back_lane()
    # Turn toward Guyun while the cutaway is on the notice board.
    if t<3.97:
        walk(im,'t',166,t,-.35,.76,(801,826),(605,789),'right')
        walk(im,'g',169,t,-.31,1.15,(990,875),(842,867),'right')
        walk(im,'q',162,t,.04,1.78,(1150,819),(962,798),'right')
    else:
        actor(im,'t',605,789,166,'left',t)
        walk(im,'q',162,t,10,11.84,(962,798),(773,824))
        walk(im,'g',169,t,4.1,6.94,(842,867),(460,880),'right')
    if t<3.97:
        return camera(im,825-23*ease(t/2),693,610)
    if t<9.85:
        u=ease((t-4.1)/3.3)
        return camera(im,802-220*u,693+28*u,610-112*u)
    if t<14.45:
        return camera(im,695,685,636-56*ease((t-9.85)/4.6))
    return camera(im,539-40*ease((t-14.45)/4.46),758,360-42*ease((t-14.45)/4.46))

