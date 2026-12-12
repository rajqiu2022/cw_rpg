"""Only the five stage plates/captions change vs. v5; retain map, motion and sound."""
from functools import lru_cache,partial
from pathlib import Path
import sys
from capture import D,ROOT,IDS
sys.path.insert(0,str(D.parent/'school_atlas_v5'))
import cut
OUT=ROOT/'output/anime/linxi_school_live_v6'
OUT.mkdir(parents=True,exist_ok=True)
INSERT=OUT/'门派试剪_游戏实景.mp4'
FULL=OUT/'江湖风声_游戏实景版.mp4'
names=['紫霄宫前庭','演武坪','护粮营地','内庭','山庄外院']
# Relative centre and height of 9:16 production aperture on a full-size field capture.
shots=[(.478,.447,.86),(.366,.362,.64),(.355,.414,.805),(.445,.397,.79),(.435,.446,.87)]
@lru_cache(None)
def plate(i):
    im=cut.rgb(D/'plates'/(IDS[i]+'.png'))
    x,y,h=shots[i]
    return cut.cam(im,1/h,x,y)
practice=partial(cut.drill,plate=plate,location_names=names)
def frame(n):return cut.frame(n,practice)
if __name__=='__main__':cut.main(INSERT,FULL,frame)
