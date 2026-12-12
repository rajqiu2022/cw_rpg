# 云影侠传 · 旧客栈后巷 3D 样片

成片从第三回开场敲门开始，到沈青禾发现竹叶并指出院里没有竹子为止。共 912 帧，24 fps，1080 × 1920。保留原声，另混入脚步、门轴和提示音。4 名角色、建筑、道具、树木及落叶都用三维网格制作。口型使用对白响度控制张合，表演使用程序关键帧和两段式肢体运动，服饰为简化几何体。

## 工程

- mesh.py 定义网格和物体局部坐标，render.py 用 ModernGL 绘制光照、阴影和景深。
- cast.py 定义人物造型。motion.py 控制步伐、手势、眼睑和头部。
- town.py 搭建客栈后门和街巷。film.py 编排镜头、对白和合成。

## 本机重新渲染

在 series/linxi/motion_comic_v1 下运行。使用 64 位 Python 3.12、支持 OpenGL 4.3 的显卡、NumPy、SciPy、Pillow、OpenCV、imageio-ffmpeg 和 ModernGL。当前 ModernGL 和 glcontext 仅安装在本次工作目录的 lib 中。

```powershell
$env:PYTHONPATH = 'G:/YunYing-QA/inn3d/lib;.;./inn3d'
python inn3d/film.py
```

原始音轨、字幕和时间表取自 G:/YunYing-QA/linxi-3-5/part03。若该缓存被清理，可从同级 sequel 中的原配音与脚本重建。

```powershell
python -c "from pathlib import Path; from sequel.score import build; build(3,Path('G:/YunYing-QA/linxi-3-5/part03'))"
```

渲染输出到 G:/YunYing-QA/inn3d/inn.mp4。样片单独放在 output/anime/linxi-motion-comic/3D样片，正式发布版保持原状。

## 写实人物混合样片

在上面的环境中运行 `python inn3d/hybrid.py`，结果为 `G:/YunYing-QA/inn3d/hybrid.mp4`。本版共用客栈和原声时间线，在箱底竹叶特写后接青禾低头察看、抬眼提问。用 cels 内的两张全身图集、三张对白图及原工程 hero_dialogue/easy_smile.png 驱动 2D 人物。全身角色按三维坐标和门扇深度合成，近景单独排镜。步态由腿部网格和脚步相位控制，手臂、头部、眼睑用关键帧，口型按音量张合。大幅转身、逐音素口型和连续取叶动作仍需另画。

成片和旧版同屏对比在 output/anime/linxi-motion-comic/2D人物与3D场景。对比左侧为原 3D 版，右侧为混合版。

