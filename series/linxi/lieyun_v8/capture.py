"""Reuse the series camera; only the destination changes, never the game scenes."""
from pathlib import Path
import os, sys, subprocess, tempfile
from concurrent.futures import ThreadPoolExecutor
D=Path(__file__).resolve().parent
ROOT=D.parents[2]
sys.path.insert(0,str(D.parent/'school_live_v6'))
from capture import EXE
IDS=('ch7_s1_lieyun_valley_ferry','ch7_s3_lieyun_outpost_outer_ward')
def shoot(scene):
    with tempfile.TemporaryDirectory(prefix='lieyun-film-') as t, (D/(scene+'.log')).open('w',encoding='utf8') as log:
        subprocess.run([EXE,'--path',str(ROOT/'game'),'--rendering-method','gl_compatibility',
            '--position','-9000,-9000','--resolution','640x360','--audio-driver','Dummy','--script',
            str(D.parent/'school_live_v6/camera.gd'),'--',scene,str(D/(scene+'.png'))],
            env=dict(os.environ,APPDATA=t,LOCALAPPDATA=t),stdout=log,stderr=subprocess.STDOUT,check=True,timeout=125)
if __name__=='__main__':
    with ThreadPoolExecutor(2) as pool: list(pool.map(shoot,IDS))
