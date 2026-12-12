"""将《云影侠传》JSON 动态漫分镜剧本通过 Godot 离线渲染为 1080p 横屏或 9:16 竖屏高清 MP4 成片。"""

from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
import tempfile
import time
from pathlib import Path

import imageio_ffmpeg
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
GAME_DIR = ROOT / "game"
DEFAULT_GODOT = Path(
    r"F:\文件下载\编程工具\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe"
)
DEFAULT_EPISODE = "res://data/anime/ep01_linxi_opening.json"
DEFAULT_OUT_DIR = ROOT / "output" / "anime"


def run_step(cmd: list[str], label: str, *, env: dict[str, str] | None = None) -> None:
    print(f"[render] {label}: {' '.join(cmd)}", flush=True)
    t0 = time.time()
    proc = subprocess.run(cmd, cwd=str(ROOT), env=env)
    dt = time.time() - t0
    if proc.returncode != 0:
        raise RuntimeError(f"{label} 失败，退出码={proc.returncode}（耗时 {dt:.1f}s）")
    print(f"[render] {label} 完成（耗时 {dt:.1f}s）", flush=True)


def make_contact_sheet(
    mp4_path: Path,
    out_jpg: Path,
    ffmpeg_exe: str,
    timestamps: list[float],
    vertical: bool,
) -> None:
    tmp_dir = out_jpg.parent / "_thumbs"
    tmp_dir.mkdir(parents=True, exist_ok=True)
    tw, th = (270, 480) if vertical else (480, 270)
    cols = 6 if vertical else 4
    thumbs: list[Image.Image] = []
    for idx, ts in enumerate(timestamps):
        img_path = tmp_dir / f"f_{idx:02d}.png"
        subprocess.run(
            [
                ffmpeg_exe,
                "-y",
                "-ss",
                f"{ts:.2f}",
                "-i",
                str(mp4_path),
                "-frames:v",
                "1",
                "-vf",
                f"scale={tw}:{th}",
                str(img_path),
            ],
            capture_output=True,
            check=False,
        )
        if img_path.exists():
            thumbs.append(Image.open(img_path).convert("RGB"))

    if not thumbs:
        return
    rows = (len(thumbs) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * tw, rows * th), (10, 12, 18))
    for i, im in enumerate(thumbs):
        r, c = divmod(i, cols)
        sheet.paste(im, (c * tw, r * th))
    sheet.save(out_jpg, quality=92)
    for f in tmp_dir.glob("*.png"):
        f.unlink(missing_ok=True)
    try:
        tmp_dir.rmdir()
    except OSError:
        pass
    print(f"[render] 关键帧检查拼图已保存: {out_jpg}", flush=True)


def main() -> int:
    parser = argparse.ArgumentParser(description="渲染《云影侠传》动态漫剧集为高清 MP4（自动支持横/竖屏）")
    parser.add_argument("--episode", default=DEFAULT_EPISODE, help="Godot res:// 剧本 JSON 路径")
    parser.add_argument("--out", default="", help="输出 MP4 路径（默认按剧本名输出到 output/anime/）")
    parser.add_argument("--fps", type=int, default=None, help="固定帧率，默认取剧本设置")
    parser.add_argument("--crf", type=int, default=23, help="H.264 画质系数（默认 23，体积约 30-45MB；18 接近母带）")
    parser.add_argument("--godot", default=str(DEFAULT_GODOT), help="Godot 4.6 可执行文件路径")
    parser.add_argument("--keep-avi", action="store_true", help="保留中间未压缩 AVI 文件")
    parser.add_argument("--work-dir", type=Path, help="单独存放临时 AVI、渲染日志及隔离的 Godot 用户目录")
    args = parser.parse_args()

    ep_rel = args.episode.replace("res://", "")
    ep_path = GAME_DIR / ep_rel
    ep_data = json.loads(ep_path.read_text(encoding="utf-8"))
    is_vertical = ep_data.get("layout", "horizontal") == "vertical"
    total_dur = sum(float(b.get("duration", 3.0)) for b in ep_data.get("beats", []))
    episode_fps = int(ep_data.get("fps", 30))
    fps = args.fps if args.fps is not None else episode_fps
    if fps != episode_fps or fps <= 0 or total_dur <= 0:
        parser.error("帧率必须与剧本一致，且帧率与总时长均须大于零。")

    out_mp4 = (
        Path(args.out).resolve()
        if args.out
        else (DEFAULT_OUT_DIR / f"{ep_path.stem}.mp4").resolve()
    )
    out_mp4.parent.mkdir(parents=True, exist_ok=True)
    work_root = args.work_dir.resolve() if args.work_dir is not None else out_mp4.parent
    work_root.mkdir(parents=True, exist_ok=True)
    scratch = Path(tempfile.mkdtemp(prefix=f"{ep_path.stem}-render-", dir=work_root))
    temp_avi = scratch / "movie.raw.avi"
    profile_env = dict(os.environ, APPDATA=str(scratch / "roaming"), LOCALAPPDATA=str(scratch / "local"))

    godot_exe = Path(args.godot)
    if not godot_exe.exists():
        raise FileNotFoundError(f"未找到 Godot 可执行文件: {godot_exe}")

    ffmpeg_exe = imageio_ffmpeg.get_ffmpeg_exe()

    # 1. 使用 Godot Movie Maker 离线逐帧渲染
    #    竖屏模式通过 --rotate-vertical-movie 1:1 像素嵌入 1920x1080，避免 Windows 窗口高度限制
    godot_cmd = [
        str(godot_exe),
        "--path",
        str(GAME_DIR),
        "--resolution",
        "1920x1080",
        "--fixed-fps",
        str(fps),
        "--log-file",
        str(scratch / "godot.log"),
        "--write-movie",
        str(temp_avi),
        "res://scenes/anime/episode_player.tscn",
        "--",
        "--episode",
        args.episode,
    ]
    if is_vertical:
        godot_cmd.append("--rotate-vertical-movie")

    run_step(godot_cmd, "Godot 离线逐帧渲染", env=profile_env)

    if not temp_avi.exists() or temp_avi.stat().st_size < 1024:
        raise RuntimeError(f"Godot 未输出有效的 AVI 文件: {temp_avi}")

    # 2. FFmpeg 转码为高画质 H.264 + AAC MP4（竖屏无损 90° 顺时针转正至原生 1080x1920）
    ffmpeg_cmd = [
        ffmpeg_exe,
        "-y",
        "-i",
        str(temp_avi),
    ]
    if is_vertical:
        ffmpeg_cmd.extend(["-vf", "transpose=1"])
    ffmpeg_cmd.extend(
        [
            "-c:v",
            "libx264",
            "-preset",
            "medium",
            "-crf",
            str(args.crf),
            "-pix_fmt",
            "yuv420p",
            "-af",
            "alimiter=limit=0.80:attack=5:release=60:level=0",
            "-c:a",
            "aac",
            "-b:a",
            "192k",
            "-ar",
            "48000",
            "-movflags",
            "+faststart",
            str(out_mp4),
        ]
    )
    run_step(ffmpeg_cmd, "FFmpeg 转码 MP4")

    metadata = subprocess.run(
        [ffmpeg_exe, "-hide_banner", "-i", str(out_mp4), "-frames:v", "1", "-f", "null", "-"],
        capture_output=True, text=True, encoding="utf-8", errors="replace", check=True,
    ).stderr
    expected_size = "1080x1920" if is_vertical else "1920x1080"
    if not re.search(r"Video: h264[^\r\n]*\b" + expected_size + r"\b", metadata) or "Audio: aac" not in metadata:
        raise RuntimeError(f"导出校验失败：需要 {expected_size} 的 H.264 画面和 AAC 音轨。")
    match = re.search(r"Duration: (\d+):(\d+):(\d+\.\d+)", metadata)
    actual_dur = (3600 * int(match[1]) + 60 * int(match[2]) + float(match[3])) if match else 0
    if abs(actual_dur - total_dur) > max(0.15, 3.0 / fps):
        raise RuntimeError(f"导出不完整：成片 {actual_dur:.2f}s，剧本 {total_dur:.2f}s；中间文件保留在 {scratch}")

    if not args.keep_avi and temp_avi.exists():
        temp_avi.unlink()

    size_mb = out_mp4.stat().st_size / (1024 * 1024)
    print(f"[render] 成片已生成: {out_mp4} ({size_mb:.2f} MB)", flush=True)

    # 3. 自动按镜头重点抽帧拼图，方便验收
    sheet_path = out_mp4.with_name(out_mp4.stem + "_storyboard_check.jpg")
    if ep_data.get("preview_times"):
        timestamps = [float(t) for t in ep_data["preview_times"] if 0 <= float(t) < total_dur]
    elif is_vertical:
        timestamps = [
            2.2, 7.2, 9.4, 15.0, 23.5, 32.0,
            46.5, 55.5, 60.5, 74.8, 77.6, 106.0,
        ]
    else:
        count = 16
        timestamps = [max(0.5, total_dur * (i + 0.5) / count) for i in range(count)]
    make_contact_sheet(out_mp4, sheet_path, ffmpeg_exe, [t for t in timestamps if t < total_dur], vertical=is_vertical)
    return 0


if __name__ == "__main__":
    sys.exit(main())
