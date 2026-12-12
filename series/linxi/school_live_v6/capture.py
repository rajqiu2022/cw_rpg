"""Five actual Godot field loads, disposable user data outside the user's saves."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from tempfile import TemporaryDirectory
import os, subprocess
D=Path(__file__).resolve().parent
ROOT=D.parents[2]
IDS=['openworld_wudang_purple_cloud_court','openworld_huashan_sword_terrace','ch5_s2_grain_convoy_camp','openworld_lingyue_inner_court','ch7_s4_mingwu_manor_outer_court']
EXE=os.environ.get('GODOT_EXE',r'F:\文件下载\编程工具\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe')
def capture(scene):
    plates=D/'plates'; plates.mkdir(exist_ok=True)
    with TemporaryDirectory(prefix='yunying-film-') as tmp:
        env=dict(os.environ,APPDATA=tmp,LOCALAPPDATA=tmp)
        with (plates/(scene+'.log')).open('w',encoding='utf8') as log:
            subprocess.run([EXE,'--path',str(ROOT/'game'),'--rendering-method','gl_compatibility','--position','-9000,-9000','--resolution','640x360','--audio-driver','Dummy','--script',str(D/'camera.gd'),'--',scene,str(plates/(scene+'.png'))],env=env,stdout=log,stderr=subprocess.STDOUT,check=True,timeout=125)
        print(scene,flush=True)
if __name__=='__main__':
    with ThreadPoolExecutor(2) as pool:list(pool.map(capture,IDS))
