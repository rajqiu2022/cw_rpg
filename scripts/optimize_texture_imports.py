"""安全批量优化高分辨率美术贴图的 Godot .import 配置（开启 VRAM 压缩与 Mipmap）。

自动跳过被运行期 SHA-256 锁定的纹理文件与 UI 小图，避免触发任何运行期校验失败。
"""

import os
import re
from PIL import Image

GAME_ROOT = r"f:\Code\RPG_GAME\game"
TARGET_DIRS = [
    r"art\backgrounds",
    r"art\background_chunks",
    r"art\characters\dialog_busts_hd",
    r"art\modules\demo_qingxi_tea_post",
]
MIN_DIM_PX = 1024


def collect_sha_pinned_paths() -> set[str]:
    """扫描现役 build 运行时目录与 scripts 中硬编码 SHA-256 锁定的资源路径，避免误改 .ctex。"""
    pinned: set[str] = set()
    sha_re = re.compile(r"[0-9a-f]{64}")
    res_re = re.compile(r"res://([^\s\"']+?\.(?:png|webp|jpg|ctex))")
    scan_dirs = [
        os.path.join(GAME_ROOT, "scripts"),
        os.path.join(GAME_ROOT, "build", "luoyang_quality_20261101b_runtime01"),
        os.path.join(GAME_ROOT, "build", "npc_gait_20261101c_candidate01"),
        os.path.join(GAME_ROOT, "build", "city_navigation_20261101d_candidate01"),
        os.path.join(GAME_ROOT, "build", "luoyang_temple_adult_20261101d_art01"),
        os.path.join(GAME_ROOT, "build", "luoyang_quality_20261101b_decor01"),
        os.path.join(GAME_ROOT, "build", "entrance_overlay_20261102b_runtime01"),
        os.path.join(GAME_ROOT, "build", "minimap_icons_20261102c_runtime01"),
        os.path.join(GAME_ROOT, "build", "pc_sprite_view_20261102c_runtime01"),
    ]
    for base in scan_dirs:
        if not os.path.isdir(base):
            continue
        for root, dirs, files in os.walk(base):
            dirs[:] = [d for d in dirs if d != "dev"]
            for fname in files:
                if not fname.endswith((".gd", ".json")):
                    continue
                fpath = os.path.join(root, fname)
                if os.path.getsize(fpath) > 2 * 1024 * 1024:
                    continue
                try:
                    text = open(fpath, encoding="utf-8", errors="ignore").read()
                except OSError:
                    continue
                if not sha_re.search(text):
                    continue
                for m in res_re.finditer(text):
                    pinned.add(m.group(1).replace("/", os.sep).lower())
    return pinned


def patch_import_file(imp_path: str) -> bool:
    text = open(imp_path, encoding="utf-8", errors="ignore").read()
    if 'importer="texture"' not in text:
        return False
    orig = text
    text = re.sub(r"(?m)^compress/mode=\d+$", "compress/mode=2", text)
    text = re.sub(r"(?m)^compress/high_quality=\w+$", "compress/high_quality=true", text)
    text = re.sub(r"(?m)^mipmaps/generate=\w+$", "mipmaps/generate=true", text)
    if text != orig:
        with open(imp_path, "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
        return True
    return False


def main() -> None:
    pinned = collect_sha_pinned_paths()
    updated = 0
    skipped_pinned = 0
    skipped_small = 0
    for rel_dir in TARGET_DIRS:
        abs_dir = os.path.join(GAME_ROOT, rel_dir)
        if not os.path.isdir(abs_dir):
            continue
        for root, _, files in os.walk(abs_dir):
            for fname in files:
                if not fname.endswith(".import"):
                    continue
                src_name = fname[:-7]
                if not src_name.lower().endswith((".png", ".jpg", ".webp")):
                    continue
                src_path = os.path.join(root, src_name)
                if not os.path.isfile(src_path):
                    continue
                rel_src = os.path.relpath(src_path, GAME_ROOT).lower()
                if rel_src in pinned:
                    skipped_pinned += 1
                    continue
                try:
                    with Image.open(src_path) as im:
                        w, h = im.size
                except Exception:
                    continue
                if max(w, h) < MIN_DIM_PX:
                    skipped_small += 1
                    continue
                if patch_import_file(os.path.join(root, fname)):
                    updated += 1
    print(
        f"VRAM+Mipmap import update done | updated={updated} | "
        f"skipped_pinned={skipped_pinned} | skipped_small={skipped_small} | "
        f"total_sha_pinned_detected={len(pinned)}"
    )


if __name__ == "__main__":
    main()
