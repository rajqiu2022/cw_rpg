"""Compare identical frame numbers from the two encoded trials (not source images)."""
import cv2
from PIL import Image,ImageDraw
from render_live import cut, OUT, INSERT
images=Image.new('RGB',(5*196,2*379),'#172126')
d=ImageDraw.Draw(images)
for row,p in enumerate((cut.OUT/'序幕试剪_五派山河.mp4',INSERT)):
    v=cv2.VideoCapture(str(p))
    for i,n in enumerate([220,320,421,522,641]):
        v.set(cv2.CAP_PROP_POS_FRAMES,n);ok,im=v.read();assert ok
        images.paste(Image.fromarray(cv2.cvtColor(cv2.resize(im,(196,348),interpolation=cv2.INTER_AREA),cv2.COLOR_BGR2RGB)),(196*i,379*row+31))
    d.text((8,379*row+4),['旧版　／　单张背景','新版　／　游戏实景取景'][row],font=cut.font(18),fill='#f5eacf')
    v.release()
images.save(OUT/'五派同帧对照.jpg',quality=91)
