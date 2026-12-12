"""Blocking in original game art coordinates. A planted idle is always a single pose."""
from functools import lru_cache
from math import sin,pi
from PIL import Image,ImageDraw
from story_scenes import ART,C,M,actor,walk,paste,camera,back_lane,ease,np,cv2,font

GROUNDS={'street':'zhuwei_main_street_release_v3','dark':'ch2_forest_ambush_v1',
         'grove':'zhuwei_forest_25d_v3','track':'zhuwei_forest_release_v2',
         'ruin':'west_ruin_release_v2','cave':'ch1_cave_deep_den_v2',
         'hall':'battle_zhuwei_ruin_hall_20261116','lane':'ch2_forest_edge_v1'}
NPC={'I':'zhuwei_innkeeper_v1','S':'zhuwei_gate_guard','P':'zhuwei_escort',
     'H':'west_ruin_bound_villager','B':'west_ruin_guard','W':'zhuwei_crying_woman'}
CART=M/'luoyang_assembled_interiors_20261016g/wood_handcart_v1.png'
BOX=M/'luoyang_district_life_20261016f/stock_crate.png'
GUARD=C/'street_expansion_v2/npc_escort_guard_walk_right_8f_v1_runtime.png'
WOLF=ART/'sprites/battle/standard_v2/wild_wolf'
@lru_cache(10)
def plate(key):
    if key=='alley':
        im=back_lane()
        # The loading entrance is in the right wing. Its threshold and the
        # keeper share the same axis. The closed doors hide the main hall.
        paste(im,(M/'zhuwei_rebuild_20261109/residence.png',),0,708,651)
        paste(im,(M/'prop/prop_linxi_box_wood_a.png',),180,756,84,47)
        paste(im,(M/'prop/prop_linxi_wine_jar_stack.png',),590,715,83,50)
        return im
    with Image.open(ART/'backgrounds'/('bg_'+GROUNDS[key]+'.png')) as src:
        return src.convert('RGB').resize((1500,1000),Image.Resampling.LANCZOS)

def place(im,role,x,y,h=154,face='right'):
    if role.islower():
        actor(im,role,x,y,h,face,0)
    else:
        tail='_v2_runtime' if role in 'SHW' else ''
        paste(im,(C/('npc_'+NPC[role]+'_idle_down_25d_4f'+tail+'.png'),0,4),x,y,h,round(h*.19))

def patrol(im,p,x0,x1,y,h=159):
    dx=(x1-x0)*p
    paste(im,(GUARD,int(abs(dx)/h*8.6)%8,8,1,x1<x0),x0+dx,y,h,31)

def wolf(im,p,x0,y0,x1,y1,h=80):
    if not 0<=p<=1:return
    jump=sin(pi*p*3)**2
    j=int(abs(x1-x0)*p/h*2.4)%4+1
    paste(im,(WOLF/f'wild_wolf_move_{j:02}.png',0,1,1,x1>x0),
          x0+(x1-x0)*p,y0+(y1-y0)*p-8*jump,h,42)

def march(im,p,x0,x1,y,direction,order,tilt=-45,stop=.94,h=158):
    sign=1 if direction=='right' else -1
    for i,role in enumerate(order):
        off=sign*(125-i*125)
        dy=(i%2)*49
        walk(im,role,h-(8 if role=='q' else 0),p,-.07+.048*i,stop-.05*(2-i),
             (x0+off,y+dy),(x1+off,y+dy+tilt))

TRAVEL={
 'depart':('street',913,437,393,'left','gtq',243,.95),
 'trail':('dark',415,1070,684,'right','gtq',-152,1.06),
 'forest':('track',405,987,728,'right','tgq',-209,.98),
 'forest2':('grove',545,915,661,'right','qtg',-118,.84),
 'briar':('track',548,1013,666,'right','gtq',-134,.95),
 'mouth':('cave',392,792,640,'right','gtq',-99,.92),
 'den':('cave',753,896,550,'right','tgq',-15,.69),
 'exitcave':('cave',967,444,536,'left','qgt',109,1.04),
 'west':('ruin',552,919,644,'right','gtq',-138,.88),
 'runout':('lane',1069,449,549,'left','tg',141,1.04)}
STAGES=set(TRAVEL)|set('reveal peek sweep split light watch wolves dodge rush guard steps recede broken guardsout pursuit block dash escape hall return'.split())

@lru_cache(1)
def keeper_credit():
    label=Image.new('RGBA',(188,50))
    ImageDraw.Draw(label).text((94,24),'客栈掌柜',anchor='mm',font=font(29),
                               fill='#ffebbd',stroke_width=2,stroke_fill='#251707')
    return label

def inn_door(k,p):
    # Each person has a separate lane. Sort by ground contact, never by cue order.
    im=plate('alley').copy()
    lanes={'I':(751,329,154,'down'),'g':(970,387,165,'left'),
           't':(819,515,156,'left'),'q':(916,629,153,'left')}
    paths={'reveal':{'t':(821,515,.02,.73),'q':(936,629,.15,.86)},
           'peek':{'g':(387,190,.08,.74)},
           'sweep':{'g':(190,387,.05,.78)}}
    for who,(y,x,h,side) in sorted(lanes.items(),key=lambda row:row[1][0]):
        if who in paths[k]:
            start,stop,a,b=paths[k][who]
            if a<p<b:
                walk(im,who,h,p,a,b,(start,y),(stop,y),side)
            else:
                place(im,who,start if p<=a else stop,y,h,side)
        else:
            place(im,who,x,y,h,side)
    u=ease(p)
    cx={'reveal':531-112*u,'peek':419-26*u,'sweep':393+26*u}[k]
    width=643-39*u if k=='reveal' else 604
    if k=='reveal' and .19<p<.91:
        tag=keeper_credit()
        alpha=ease((p-.19)/.09)*ease((.91-p)/.1)
        im.paste(tag,(235,546),tag.getchannel('A').point(lambda v:v*alpha))
    return camera(im,cx,665,width)

def stage(k,p):
    u=ease(p)
    tint=None
    if k in TRAVEL:
        ground,x0,x1,y,d,order,tilt,stop=TRAVEL[k]
        im=plate(ground).copy()
        if k=='den':
            for x,y0 in [(1080,442),(1170,488),(1097,510)]:paste(im,(BOX,),x,y0,77)
        march(im,p,x0,x1,y,d,order,tilt,stop)
        if k=='depart':tint=(.95,.76,.69)
        if k=='trail':tint=(.74,.86,1.08)
        cx=x0+(x1-x0)*(.11+.82*p)
        cy=501
        width=554-41*u
        if k in ('forest','runout'):cy=510
    elif k in ('reveal','peek','sweep'):
        return inn_door(k,p)
    elif k in ('split','light','return'):
        im=plate('street').copy()
        tint=(.75,.74,.92) if k!='return' else (.99,.79,.67)
        if k=='split':
            place(im,'q',565,668,151)
            place(im,'g',668,711,162)
            walk(im,'t',157,p,.04,1.06,(764,592),(1168,223))
            cx=710+91*u
        elif k=='light':
            place(im,'P',956,363);place(im,'S',1045,437)
            place(im,'t',847,494,153)
            walk(im,'g',160,p,-.03,.81,(523,730),(779,590))
            walk(im,'q',148,p,.04,.92,(401,658),(658,514))
            cx=683+164*u
        else:
            place(im,'W',871,459,149)
            walk(im,'q',151,p,-.02,.84,(421,709),(739,559))
            cx=616+155*u
        cy,width=500,549-47*u
    elif k=='watch':
        im=plate('dark').copy()
        place(im,'P',936,554)
        walk(im,'g',163,p,0,.65,(458,684),(798,620))
        walk(im,'q',151,p,.04,.8,(373,602),(658,557))
        walk(im,'t',156,p,.08,.76,(310,713),(585,686))
        cx,cy,width=632+145*u,500,555-90*u
        tint=(.76,.85,1.08)
    elif k in ('wolves','dodge','rush'):
        im=plate('grove').copy()
        if k=='wolves':
            place(im,'q',810,553,150)
            place(im,'t',659,652,156)
            place(im,'g',786,724,166)
            wolf(im,(p-.04)/.66,1200,490,310,677,76)
            wolf(im,(p-.38)/.6,1170,578,310,800,88)
            cx=873-180*u
        elif k=='dodge':
            place(im,'q',810,553,150)
            walk(im,'t',156,p,.03,.51,(659,652),(863,581),'left')
            wolf(im,(p-.22)/.58,216,751,1188,570,84)
            walk(im,'g',166,p,.37,.87,(786,724),(961,666),'left')
            cx=643+211*u
        else:
            walk(im,'q',150,p,.08,.58,(810,553),(960,437),'left')
            walk(im,'t',156,p,.28,.79,(863,581),(1058,512),'left')
            walk(im,'g',166,p,.06,.72,(961,666),(736,579))
            for i in range(3):
                wolf(im,(p-.04-.21*i)/.57,1389,507+i*62,397,757+i*38,80+i*6)
            cx=984-139*u
        cy,width=503,550-28*u
    else:
        im=plate('hall' if k=='hall' else 'ruin').copy()
        cy,width=500,546-33*u
        if k=='hall':
            patrol(im,p,1090,718,659,168)
            for j in range(3):paste(im,(BOX,),511+j*94,536+j*39,75)
            cx=885-174*u
        elif k in ('guard','steps','recede','broken','guardsout'):
            paste(im,(CART,),610,551,118)
            if k=='broken':
                walk(im,'t',156,p,.03,.88,(999,606),(731,581))
                cx=798-148*u
            else:
                if k!='guardsout':place(im,'B',955,498,151)
                if k in ('guard','steps'):patrol(im,p,518,1073,647)
                elif k=='recede':patrol(im,p,1073,521,647)
                else:
                    patrol(im,p,1140,390,634)
                    patrol(im,p,1240,558,557)
                cx=775+127*u if k in ('guard','steps') else 935-240*u
        elif k=='escape':
            patrol(im,p,950,350,620)
            patrol(im,p,1110,449,555)
            walk(im,'t',159,p,-.07,1.12,(788,665),(195,803))
            walk(im,'g',166,p,-.03,1.1,(879,607),(271,747))
            cx,cy=917-495*p,527
            width=516
        elif k in ('pursuit','block','dash'):
            if k=='block':
                place(im,'B',622,655,166)
                walk(im,'g',165,p,.01,.66,(1100,608),(808,637))
                walk(im,'t',155,p,.03,.7,(1160,541),(954,569))
                cx=851-105*u
            elif k=='dash':
                walk(im,'t',158,p,-.02,.94,(954,569),(486,532))
                patrol(im,p,554,1025,653)
                place(im,'g',808,704,165,'left')
                cx=813-107*u
            else:
                patrol(im,p,363,1034,624)
                patrol(im,p,243,893,709)
                walk(im,'t',158,p,-.08,.91,(473,560),(923,510),'left')
                cx=504+379*u
        else:raise KeyError(k)
    result=camera(im,cx,cy,width)
    if tint:result=cv2.transform(result,np.diag(np.float32(tint)))
    return result
