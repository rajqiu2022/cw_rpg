"""安全归档工程历史冗余文件工具（默认仅 --dry-run 统计，不删除任何文件）。

扫描范围：
  1. game/art/maps/ 下已淘汰的历史整套世界地图备份（v6/v7/v8/outskirts_retry1 等）
  2. game/build/ 下不再被任何运行时脚本引用的历史快照目录
  3. 工程根目录 .tmp/ 与 game/scripts/dev/ 下可冷备的草稿目录

用法：
  python scripts/archive_workspace_bloat.py --dry-run
  python scripts/archive_workspace_bloat.py --move-to G:/YunYing-Archive/20261202
"""

import argparse
import os
import re
import shutil

REPO_ROOT = r"f:\Code\RPG_GAME"
GAME_ROOT = os.path.join(REPO_ROOT, "game")


def dir_size_bytes(path: str) -> int:
    total = 0
    for root, _, files in os.walk(path):
        for fn in files:
            try:
                total += os.path.getsize(os.path.join(root, fn))
            except OSError:
                pass
    return total


def collect_referenced_build_subdirs() -> set[str]:
    """扫描 project.godot、scripts/、scenes/、data/ 与打包脚本引用的 res://build/<subdir>/，确保绝不误移现役依赖。"""
    used: set[str] = set()
    pat = re.compile(r"res://build/([^/\"']+)/")
    scan_files = [
        os.path.join(GAME_ROOT, "project.godot"),
        os.path.join(REPO_ROOT, "scripts", "build_windows_release.py"),
        os.path.join(REPO_ROOT, "scripts", "windows_city_resources.gd"),
    ]
    for sub_dir, skip_dirs in [("scripts", {"dev"}), ("scenes", {"drafts"}), ("data", set())]:
        abs_sub = os.path.join(GAME_ROOT, sub_dir)
        if not os.path.isdir(abs_sub):
            continue
        for root, dirs, files in os.walk(abs_sub):
            dirs[:] = [d for d in dirs if d not in skip_dirs]
            for fn in files:
                if fn.endswith((".gd", ".json", ".tres", ".tscn")):
                    scan_files.append(os.path.join(root, fn))
    # 同时扫描被 town_registry 引用的 scenes/drafts 现役场景
    drafts_root = os.path.join(GAME_ROOT, "scenes", "drafts")
    if os.path.isdir(drafts_root):
        for root, _, files in os.walk(drafts_root):
            for fn in files:
                if fn.endswith((".tscn", ".gd", ".tres")):
                    scan_files.append(os.path.join(root, fn))
    # 同时递归追踪被现役 build 子目录二次引用的依赖目录
    queue_dirs: list[str] = []
    for fp in scan_files:
        try:
            txt = open(fp, encoding="utf-8", errors="ignore").read()
        except OSError:
            continue
        for m in pat.finditer(txt):
            sub = m.group(1)
            if sub not in used:
                used.add(sub)
                queue_dirs.append(sub)
    while queue_dirs:
        sub = queue_dirs.pop()
        sub_abs = os.path.join(GAME_ROOT, "build", sub)
        if not os.path.isdir(sub_abs):
            continue
        for root, _, files in os.walk(sub_abs):
            for fn in files:
                if not fn.endswith((".gd", ".json", ".tres")):
                    continue
                fp = os.path.join(root, fn)
                if os.path.getsize(fp) > 2 * 1024 * 1024:
                    continue
                txt = open(fp, encoding="utf-8", errors="ignore").read()
                for m in pat.finditer(txt):
                    dep = m.group(1)
                    if dep not in used:
                        used.add(dep)
                        queue_dirs.append(dep)
    return used


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true", default=True)
    ap.add_argument("--move-to", default="", help="目标归档目录（推荐 G:/YunYing-Archive/...）")
    args = ap.parse_args()

    used_build = collect_referenced_build_subdirs()
    candidates: list[tuple[str, str, int]] = []

    # 1. 历史旧世界地图版本目录
    obsolete_maps = [
        "world_map_v15_complete_v6",
        "world_map_v15_complete_v7",
        "world_map_v15_complete_v8",
        "world_map_v15_outskirts_complete_v5_retry1",
    ]
    for name in obsolete_maps:
        p = os.path.join(GAME_ROOT, "art", "maps", name)
        if os.path.isdir(p):
            candidates.append(("obsolete_map", p, dir_size_bytes(p)))

    # 2. 未被任何运行时脚本引用的 game/build 子目录
    build_root = os.path.join(GAME_ROOT, "build")
    unused_build_dirs = []
    if os.path.isdir(build_root):
        for name in sorted(os.listdir(build_root)):
            p = os.path.join(build_root, name)
            if os.path.isdir(p) and name not in used_build:
                unused_build_dirs.append(p)
    unused_build_bytes = sum(dir_size_bytes(p) for p in unused_build_dirs)

    # 3. 根目录 .tmp
    tmp_dir = os.path.join(REPO_ROOT, ".tmp")
    if os.path.isdir(tmp_dir):
        candidates.append(("root_tmp", tmp_dir, dir_size_bytes(tmp_dir)))

    total_bytes = sum(b for _, _, b in candidates) + unused_build_bytes
    print(f"Active referenced game/build subdirs (PROTECTED): {len(used_build)}")
    print(f"Unused game/build subdirs (archivable): {len(unused_build_dirs)} ({unused_build_bytes / (1024**3):.2f} GB)")
    for kind, p, b in candidates:
        print(f"  [{kind}] {p} -> {b / (1024**3):.2f} GB")
    print(f"TOTAL RECOVERABLE: {total_bytes / (1024**3):.2f} GB")

    if not args.move_to:
        print("Dry-run only. Re-run with --move-to G:/YunYing-Archive/20261202 to safely archive.")
        return

    dest_root = os.path.abspath(args.move_to)
    os.makedirs(dest_root, exist_ok=True)
    for kind, p, _ in candidates:
        rel = os.path.relpath(p, REPO_ROOT)
        dst = os.path.join(dest_root, rel)
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        shutil.move(p, dst)
        print("Moved:", p, "->", dst)
    for p in unused_build_dirs:
        rel = os.path.relpath(p, REPO_ROOT)
        dst = os.path.join(dest_root, rel)
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        shutil.move(p, dst)
    print(f"Archived {len(candidates)} dirs + {len(unused_build_dirs)} unused build snapshots -> {dest_root}")


if __name__ == "__main__":
    main()
