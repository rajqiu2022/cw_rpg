"""Tang's frontal walking cycle for the bridge, in virtual 714px character units."""
from functools import lru_cache
from math import sin, cos, pi
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SHEET=Path(__file__).parent/'part02/assets/tang-stride.png'
SPEED=72
CYCLE=20
SCALE=240/714
CONTACT=.55
CX=205
GROUND=826


def foot(phase,side):
    # World-space contact is fixed from heel strike to toe-off. A passing boot
    # stays close to the planks. Its heel rises ahead of its toe.
    u=(phase+.5*side)%1
    d=SPEED*CYCLE/(24*SCALE)
    if u<CONTACT:
        return d*(CONTACT/2-u),0.
    z=(u-CONTACT)/(1-CONTACT)
    return d*((3*z*z-2*z*z*z)-CONTACT/2-z*(1-CONTACT)),sin(pi*z)**2


@lru_cache(1)
def parts():
    with Image.open(SHEET) as sheet:
        im=sheet.convert('RGBA')
    def cut(points):
        mask=Image.new('L',im.size)
        ImageDraw.Draw(mask).polygon(points,fill=255)
        out=Image.new('RGBA',im.size)
        out.paste(im,mask=mask)
        return out
    # Preserve the hand, stick, satchel and wind-blown sash of each cel.
    tops=[]
    for x,top,edge in [
        (203,146,[(315,635),(257,516),(223,534),(220,522),(196,532),(188,524),(197,590),
                  (148,543),(142,547),(162,499),(140,503),(130,522),(85,536)]),
        (582,144,[(699,638),(637,510),(609,526),(603,518),(590,524),(574,512),(578,531),
                  (563,524),(566,578),(552,596),(526,543),(539,503),(508,524),(470,531)]),
        (964,146,[(1089,641),(1006,501),(969,530),(956,510),(958,550),(943,539),(933,609),
                   (900,573),(920,513),(902,510),(885,527),(849,540)]),
        (1340,146,[(1461,640),(1397,512),(1350,538),(1331,510),(1332,579),(1314,548),
                    (1294,525),(1302,501),(1280,527),(1220,542)])]:
        a,b=x-183,x+178
        t=cut([(a,100),(b,100),(b,642),*edge,(a,540)])
        tops.append(t.crop((a,top-8,b,646)))
    def piece(points,box):
        return cut(points).crop(box)
    # Trousers pivot between hip and cuff. The boot has three independent
    # drawings for heel contact, weight bearing and the trailing leg.
    leg=piece([(580,522),(605,524),(633,514),(648,555),(653,594),(642,670),
               (646,728),(560,730),(558,707),(571,664),(561,632),(572,592)],
               (551,506,654,731))
    boot=piece([(560,721),(626,721),(612,774),(616,860),(550,860),(564,778)],
               (549,718,619,861))
    heel=piece([(949,726),(960,718),(985,715),(1005,721),(1010,861),(944,861),(955,780)],
               (942,715,1012,861))
    back=piece([(514,693),(556,692),(562,743),(560,790),(510,790)],
               (510,690,564,788))
    return tops,leg,(heel,boot,back)


@lru_cache(CYCLE)
def pose(i):
    phase=i/CYCLE
    tops,leg,boots=parts()
    # The shoulder on the free side swings opposite the leading leg.
    sway=-10*sin(2*pi*phase)
    bob=7*cos(4*pi*(phase-.07))
    canvas=Image.new('RGBA',(410,940))
    ground=ImageDraw.Draw(canvas)
    layers=[]
    for side in (0,1):
        sign=2*side-1
        u=(phase+.5*side)%1
        travel,lift=foot(phase,side)
        x=CX+sign*29
        y=GROUND+travel
        ground.ellipse((x-35,y-10,x+35,y+8),fill=(35,17,6,round(138-79*lift)))
        toe=y-20*lift
        kind=0 if u<.08 or u>.94 else 2 if .46<u<.79 else 1
        shoe=boots[kind]
        # Turn the heel up during recovery, with the toe still close to the deck.
        height=round((139,133,108)[kind]-(12*lift if kind==2 else 0))
        w=round((70,70,66)[kind])
        shoe=shoe.resize((w,height),Image.Resampling.LANCZOS)
        cuff=round(toe-height+13)
        hip=round(470+bob)
        knee_x=x+sign*3+sway*.25
        # Offset the upper leg over its supporting boot. Let the cloth fold
        # under the tunic as the leg recedes, keeping thigh and shin connected.
        trouser=leg.resize((102,cuff-hip+5),Image.Resampling.LANCZOS)
        layers.append((travel,round(knee_x-51),hip,trouser,x-w//2,round(toe-height),shoe,side))
    canvas=canvas.filter(ImageFilter.GaussianBlur(6))
    for _,tx,ty,tr,bx,by,shoe,side in sorted(layers):
        if side==0:
            tr=tr.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            shoe=shoe.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        canvas.alpha_composite(tr,(tx,ty))
        canvas.alpha_composite(shoe,(bx,by))
    cel=((i+2)//5)%4
    canvas.alpha_composite(tops[cel],(round(CX-183+sway),round(130+bob)))
    return canvas.resize((round(410*SCALE),round(940*SCALE)),Image.Resampling.LANCZOS)


def tang(im,x,y,frame):
    body=pose(frame%CYCLE)
    im.paste(body,(round(x-CX*SCALE),round(y-GROUND*SCALE)),body)

