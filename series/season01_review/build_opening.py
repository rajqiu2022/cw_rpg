"""Join the latest approved-to-review prologue and the existing opening episode.

The chapter outline and game resources are inputs only; this does not produce
the scenes that have not been shot.
"""
from pathlib import Path
from tempfile import TemporaryDirectory
import subprocess

from imageio_ffmpeg import get_ffmpeg_exe

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
MEDIA = HERE / 'dist' / 'media'
PROLOGUE = ROOT / 'output/anime/linxi_du_forge_v14/江湖风声_杜家铁铺版.mp4'
EPISODE = ROOT / 'output/anime/linxi_series_ep01/云影侠传_第一集_山道无名人.mp4'
OUTPUT = MEDIA / 'opening-live-v14.mp4'
PROLOGUE_SECONDS = 2204 / 24
EPISODE_SECONDS = 4380 / 24


def build_opening() -> Path:
    MEDIA.mkdir(parents=True, exist_ok=True)
    # Both video tracks are 1080x1920 H.264 at 24 fps. Keep their encoded
    # frames; join the two audio tracks on the exact picture boundary.
    with TemporaryDirectory(prefix='opening-', dir=MEDIA) as tmp:
        folder = Path(tmp)
        timeline = folder / 'join.txt'
        timeline.write_text(
            f"file '{PROLOGUE.as_posix()}'\nduration {PROLOGUE_SECONDS:.8f}\n"
            f"file '{EPISODE.as_posix()}'\n", encoding='utf8',
        )
        movie = folder / 'opening.mp4'
        subprocess.run([
            get_ffmpeg_exe(), '-hide_banner', '-loglevel', 'error',
            '-f', 'concat', '-safe', '0', '-i', str(timeline),
            '-i', str(PROLOGUE), '-i', str(EPISODE),
            '-filter_complex',
            f'[1:a]atrim=duration={PROLOGUE_SECONDS:.8f},asetpts=PTS-STARTPTS[p];'
            f'[2:a]atrim=duration={EPISODE_SECONDS:.8f},asetpts=PTS-STARTPTS[e];'
            '[p][e]concat=n=2:v=0:a=1[audio]',
            '-map', '0:v:0', '-map', '[audio]', '-c:v', 'copy', '-c:a', 'aac',
            '-b:a', '224k', '-movflags', '+faststart', str(movie),
        ], check=True)
        movie.replace(OUTPUT)
    return OUTPUT


if __name__ == '__main__':
    print(build_opening())
