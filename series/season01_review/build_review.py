"""Build a portable, private, file:// review edition. Nothing writes to game/."""
import json
from pathlib import Path
from PIL import Image,ImageOps
from build_opening import build_opening
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[1]
OUT=HERE/'dist';MEDIA=OUT/'media';MEDIA.mkdir(exist_ok=True,parents=True)
data=json.loads((HERE/'chapters.json').read_text('utf8')); text=[]
for i,ch in enumerate(data,1):
    key=f'{i:02}'; text.extend([f'第{i}章　{ch["title"]}',ch['place'],ch['hook'],'出场：'+ch['cast']])
    for title,story in ch['beats']:text.extend([f'【{title}】',story])
    text.extend(['单线取舍：'+ch['decision'],'承接：'+ch['handoff'],'原作索引：'+'、'.join(ch['sources']),''])
    for j,(src,caption) in enumerate(ch['images']):
        target=f'{key}-{j}.webp'
        with Image.open(ROOT/src) as raw:
            pic=ImageOps.exif_transpose(raw).convert('RGB');pic.thumbnail((1200,900));pic.save(MEDIA/target,quality=86)
        ch['images'][j]=[f'media/{target}',caption]
    for source in ch['sources']:
        assert any((ROOT/'game/data'/d/(source+'.tres')).exists() for d in ['quests','dialogs']),source
with Image.open(ROOT/'game/art/cutscenes/opening_intro/intro_01_five_sects.jpg') as im:
    im.thumbnail((1500,900));im.save(MEDIA/'mountains.webp',quality=83)
build_opening()
(OUT/'八章单线分场稿.txt').write_text('《云影侠传》第一季 · 独立改编审稿 v1.0\n未确认，非拍摄定稿。新增台词、人物调度和红线收尾均为漫剧拟写。\n\n'+'\n'.join(text),'utf-8-sig')
(OUT/'chapters.js').write_text('window.CHAPTERS='+json.dumps(data,ensure_ascii=False)+';','utf8')
