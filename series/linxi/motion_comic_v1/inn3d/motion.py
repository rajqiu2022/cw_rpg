from cast import *
from pathlib import Path
import wave,json
HERE=Path(__file__).resolve().parent
QA=Path('G:/YunYing-QA/inn3d')
def gestures(k,t,s):
 # offsets: lateral reach, forward reach, lift, elbow flare
 if k=='G':
  a=bell(t,7.92,11.21,.49) if s<0 else bell(t,9.23,11.35,.46)
  return v(.077,.268,.223,.074)*a
 if k=='T':
  a=bell(t,20.69,24.19,.45) if s<0 else bell(t,21.63,24.61,.43)
  return v(.193,.25,.249,.08)*a+v(-.14,.257,.468,.04)*bell(t,16.55,19.94,.56)*(s==1)
 if k=='I':
  silence=bell(t,3.61,7.16,.5) if s==1 else 0
  ask=bell(t,12.18,14.81,.48) if s==1 else 0
  shoo=bell(t,25.49,28.96,.41) if s==1 else bell(t,24.65,26.25,.36)
  return v(-.198,.282,.506,.097)*silence+v(.114,.29,.284,.048)*ask+v(.12+.182*sin(t*6),.24,.27+.09*sin(t*6),.065)*shoo
 if k=='Q':
  return v(.064,.263,.167,.032)*bell(t,34.13,37.87,.56)*(s==-1)+v(-.104,.37,.111,.025)*bell(t,29.64,33.31,.41)*(s==1)+v(-.168,.256,.315,.058)*bell(t,3.95,14.66,.98)
def walkcycle(k,t):
 # path, step count, facing at rest
 if k=='I':return v(-.417,.113,-.37),v(-.417,.113,.53),1.956,3.611,4,0.,.22
 if k=='G':return v(-.21,0,4.18),v(-.21,0,2.24),-.31,2.49,6,pi,pi+.11
 if k=='Q':
  if t>25:return v(-1.39,0,2.86),v(-1.73,0,1.56),26.59,28.64,4,pi+.256,pi+.6
  return v(-1.25,0,4.61),v(-1.39,0,2.86),-.37,2.97,7,pi,pi-.379
 if t>10:return v(1.24,0,3.29),v(.96,0,2.15),14.84,16.57,4,pi+.24,pi+.734
 return v(1.145,0,4.55),v(1.24,0,3.29),-.02,2.76,6,pi,pi+.56
def pose(k,t,sound=0):
 girl=k=='Q';old=k=='I'
 size=dict(G=1.,T=.992,Q=.94,I=.943)[k]
 phase=t*2.86+ord(k)
 start,end,a,b,count,travel,face=walkcycle(k,t)
 u=sat((t-a)/(b-a));beat=u*count
 strength=bell(t,a-.12,b+.15,.29);direction=travel+(face-travel)*ease(t,b-.17,b+.28)
 if k=='T':direction+=.32*bell(t,11.55,14.86,.53)-.3*ease(t,14.41,14.96)
 if girl and t>25:direction-=.635*(1-ease(t,26.05,26.77))
 pos=start+(end-start)*u
 stride=np.linalg.norm(end-start)/(count-1)/size
 world=trans(*pos)@ry(direction)@sc(size)
 sw=sin(pi*beat)*strength
 breath=sin(phase)*.007
 y=.672-.027*(1-abs(sw))*strength+.003*sin(phase)
 lean=.275*ease(t,28.42,30.33) if girl else .037 if old else 0.
 if girl:lean*=1.-ease(t,34.1,35.24)
 if k=='G':lean+=.107*bell(t,8.,9.25,.4)
 if k=='T':lean+=.084*bell(t,21.84,24.6,.48)
 look=.059*sin(phase*.66);pitch=.025*sin(phase*1.2)-(.085 if not old else .0);tilt=.023*cos(phase)
 emo=.18+sound*.36
 if old:
  look+=.41*bell(t,4.83,6.58,.37)-.77*bell(t,6.44,7.94,.42)+.51*bell(t,11.52,12.31,.29)-.92*bell(t,12.34,13.24,.31)+.73*bell(t,13.26,15.3,.39)+.53*bell(t,17.14,28.7,.39)-1.02*ease(t,28.81,29.74)
  pitch+=.08*bell(t,3.79,4.66)-.12*bell(t,13.35,14.7)+.07*sin(7*t)*bell(t,24.59,28.86)
  look+=.22*sin(8*t)*bell(t,24.74,25.8);emo+=.48
 elif k=='G':
  look-=.48*bell(t,8.88,9.74)+.62*bell(t,19.7,23.54,.37)
  look+=.76*ease(t,29.26,30.26)
  pitch+=.097*sin(6*t)*bell(t,7.94,10.8)+.18*ease(t,29.86,30.7)
  tilt+=.117*bell(t,9.52,11.3)
 elif girl:
  pitch+=.24*bell(t,16.16,26.82,.65)-.145*bell(t,28.68,30.74,.32)+.12*ease(t,30.94,31.35)
  look-=.65*bell(t,28.5,30.74,.47)-.06*ease(t,30.62,31.23)
  tilt+=.094*bell(t,29.56,32.41,.62)
  look-=1.037*ease(t,34.3,35.48)
  pitch-=.171*ease(t,34.36,35.54)
  emo+=.47*ease(t,34.38,35.04)
 else:
  look+=.71*bell(t,16.13,17.92,.48)-1.1*bell(t,18.05,20.16,.61)-.29*bell(t,20.84,21.64)
  tilt+=.126*bell(t,22.2,24.6)
  pitch+=.232*bell(t,17.22,18.6)+.075*sin(t*6)*bell(t,20.66,24.21)
 hip=world@trans(sw*.024,y,0)
 chest=hip@trans(0,breath,0)@rx(lean+strength*.041)@ry(.117*sw+.22*look)@rz(.019*sin(phase*.64))
 setpose(k+'body',chest)
 setpose(k+'coat',hip@rz(-.08*sw)@ry(-.16*sw)@rx(-.125*strength)@sc(1.,1.,1.035+strength*(.33 if old else .171)))
 if not old:setpose(k+'pendant',chest@trans(-.148,.149,.104)@rx(-.145+.23*sw)@rz(-.16+.17*sw+.033*sin(phase)))
 head=chest@trans(0,.812,-.005)@ry(.77*look)@rx(pitch)@rz(tilt)
 facial(k,head,t,sound,look,emo)
 for s in (-1,1):
  side=k+str(s)
  # Feet are planted in world space between successive strikes.
  i=min(int(beat),count-1);swing=(i%2==0)==(s==1);f=beat-i
  if swing:
   landing=min(count-1,i+1)
   step=max(0,i-1)+(landing-max(0,i-1))*(.5-.5*cos(pi*f))
   lift=.092*sin(pi*f);roll=.26*sin(2*pi*f)
  else:step=i;lift=roll=0
  fw=(step-u*(count-1))*stride
  foot=v(s*.103,.086+lift,fw)
  pelvis=v(s*.1+sw*.024,y,0)
  knee=(foot+pelvis)*.5
  bend=sqrt(max(.00018,.305**2-.25*np.sum((foot-pelvis)**2)))
  knee+=unit(np.cross((1.,0,0),pelvis-foot))*bend
  setpose(side+'boot',world@trans(s*.103,lift,fw)@ry(s*.096)@rx(roll))
  setpose(side+'leg',world@segment(pelvis,knee)@sc(1,np.linalg.norm(pelvis-knee)/.306,1))
  setpose(side+'shin',world@segment(knee,foot)@sc(1,np.linalg.norm(knee-foot)/.293,1))
  x,z,height,flare=gestures(k,t,s)
  sh=v(s*(.203 if not girl else .184),.422,0)
  wrist=v(s*(.296+x),-.031+height+.013*cos(phase),.102+z+(.149*s*cos(pi*beat))*strength)
  if old and s==-1 and t<3.55:
   angle=1.513*ease(t,1.79,3.095)
   target=np.linalg.inv(chest)@v(-.917+.57*cos(angle)+.127*sin(angle),1.21,.57*sin(angle)-.144*cos(angle),1)
   blend=bell(t,1.27,3.524,.426)
   wrist=wrist*(1-blend)+target[:3]*blend
  reach=wrist-sh
  if np.linalg.norm(reach)>.49:wrist=sh+unit(reach)*.49
  reach=wrist-sh;guide=v(s*(.19+flare),-.39,-.75)
  sideways=unit(guide-unit(reach)*np.dot(unit(reach),guide))
  elbow=(wrist+sh)*.5+sideways*sqrt(max(0,.251**2-np.sum(reach**2)*.25))
  setpose(side+'upper',chest@segment(sh,elbow))
  setpose(side+'lower',chest@segment(elbow,wrist))
  hand=unit(wrist-elbow)
  if old and s==1:hand=unit(hand+v(0,.68,0)*bell(t,3.69,7.16))
  setpose(side+'hand',chest@trans(*wrist)@up(hand))
 return head[:3,3]

