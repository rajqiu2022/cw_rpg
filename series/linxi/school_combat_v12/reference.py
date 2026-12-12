"""Reference sheets, not final animation art. Source sprites come from game."""
from pathlib import Path
from PIL import Image,ImageOps
import re
D=Path(__file__).resolve().parent
ROOT=D.parents[2]
ART=ROOT/'game/art'
PACK=ART/'sprites/battle/field_sparring_20261121'
SCHOOLS={'huashan':('luoyang_patrol','thrust'),'lingyue':('lingyue_guard','point')}
STAGES=['ready1','step1','signature_01','signature_02','signature_03','signature_04']
def texture(school,stage):
    actor,skill=SCHOOLS[school]
    path=PACK/actor/(skill if stage.startswith('signature') else '')/(stage+'.tres')
    txt=path.read_text('utf8')
    x,y,w,h=map(int,re.search(r'Rect2\((.*?)\)',txt)[1].split(','))
    im=Image.open(PACK/(actor+'.png')).convert('RGBA').crop((x,y,x+w,y+h))
    return ImageOps.mirror(im)
if __name__=='__main__':
    for s in SCHOOLS:
        refs=Image.new('RGB',(1224,816),'#777c7e')
        for i,k in enumerate(STAGES):
            im=texture(s,k)
            refs.paste(im,(i%3*408,i//3*408),im)
        refs.save(D/(s+'-game-reference.jpg'),quality=96)
