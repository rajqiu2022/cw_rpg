"""Boot soles and contact cap measured in the male disciple's own atlas."""
from functools import lru_cache
from PIL import Image,ImageOps
from render_pair import D,v12

FEET=[((134,463),(401,464)),((695,447),(774,464)),((1232,461),(1321,451)),
      ((106,952),(330,947)),((585,946),(912,953)),((1155,951),(1406,948))]
STANCE=(0,121,174,24,24,24)
TIP=(1017,701)
CROWN=(80,90,87,590,598,592)

@lru_cache(None)
def cels(_s,j,scale,flip):
    p,offset=v12.atlas(D/'male.png',CROWN)[j]
    p=p.resize((round(p.width*scale),round(p.height*scale)),Image.Resampling.LANCZOS)
    if flip:p=ImageOps.mirror(p)
    return p,offset

def male(im,f,h,x,y):
    v12.actor(im,'lingyue',f,h,x,y,True,cels=cels,feet=FEET,stance=STANCE,tip=TIP,reference_height=384)
