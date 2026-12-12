"""安全批量将场景(.tres)与运行时脚本(.gd)中的 BGM `.wav` 引用切换为已生成的流式 `.ogg`。

保护规则：
  1. 仅当同路径下 `.ogg` 文件真实存在且非空时才替换；
  2. 自动跳过 `scripts/dev/` 以及任何被运行期 SHA-256 锁定的脚本文件；
  3. 仅替换 `res://art/audio/bgm/.../*.wav`，不动战斗短音效 `.wav`。
"""

import os
import re

GAME_ROOT = r"f:\Code\RPG_GAME\game"
BGM_WAV_RE = re.compile(r"res://art/audio/bgm/([A-Za-z0-9_./\-]+?)\.wav")


def collect_sha_pinned_scripts() -> set[str]:
    pinned: set[str] = set()
    sha_re = re.compile(r"[0-9a-f]{64}")
    res_re = re.compile(r"res://([^\s\"']+?\.(?:gd|tres|json))")
    scan_dirs = [
        os.path.join(GAME_ROOT, "build", "luoyang_quality_20261101b_runtime01"),
        os.path.join(GAME_ROOT, "build", "npc_gait_20261101c_candidate01"),
        os.path.join(GAME_ROOT, "build", "city_navigation_20261101d_candidate01"),
        os.path.join(GAME_ROOT, "build", "entrance_overlay_20261102b_runtime01"),
        os.path.join(GAME_ROOT, "build", "minimap_icons_20261102c_runtime01"),
        os.path.join(GAME_ROOT, "build", "pc_sprite_view_20261102c_runtime01"),
    ]
    for base in scan_dirs:
        if not os.path.isdir(base):
            continue
        for root, _, files in os.walk(base):
            for fname in files:
                if not fname.endswith((".gd", ".json")):
                    continue
                fpath = os.path.join(root, fname)
                if os.path.getsize(fpath) > 2 * 1024 * 1024:
                    continue
                text = open(fpath, encoding="utf-8", errors="ignore").read()
                if not sha_re.search(text):
                    continue
                for m in res_re.finditer(text):
                    pinned.add(m.group(1).replace("/", os.sep).lower())
    return pinned


def process_file(fpath: str) -> int:
    text = open(fpath, encoding="utf-8", errors="ignore").read()
    if "/audio/bgm/" not in text or ".wav" not in text:
        return 0
    replaced = 0

    def repl(m: re.Match) -> str:
        nonlocal replaced
        rel_no_ext = m.group(1)
        ogg_disk = os.path.join(GAME_ROOT, "art", "audio", "bgm", rel_no_ext.replace("/", os.sep) + ".ogg")
        if os.path.isfile(ogg_disk) and os.path.getsize(ogg_disk) > 1024:
            replaced += 1
            return f"res://art/audio/bgm/{rel_no_ext}.ogg"
        return m.group(0)

    new_text = BGM_WAV_RE.sub(repl, text)
    if replaced > 0 and new_text != text:
        with open(fpath, "w", encoding="utf-8", newline="\n") as f:
            f.write(new_text)
    return replaced


def main() -> None:
    pinned = collect_sha_pinned_scripts()
    files_changed = 0
    total_refs = 0
    skipped_pinned = 0

    target_roots = [
        os.path.join(GAME_ROOT, "data", "scenes"),
        os.path.join(GAME_ROOT, "data", "dialogs"),
        os.path.join(GAME_ROOT, "data", "chapters"),
        os.path.join(GAME_ROOT, "scripts"),
    ]
    for base in target_roots:
        if not os.path.isdir(base):
            continue
        for root, dirs, files in os.walk(base):
            dirs[:] = [d for d in dirs if d != "dev"]
            for fname in files:
                if not fname.endswith((".tres", ".gd", ".json")):
                    continue
                fpath = os.path.join(root, fname)
                rel = os.path.relpath(fpath, GAME_ROOT).lower()
                if rel in pinned:
                    skipped_pinned += 1
                    continue
                n = process_file(fpath)
                if n > 0:
                    files_changed += 1
                    total_refs += n

    print(
        f"BGM .wav -> .ogg switch done | files_changed={files_changed} | "
        f"refs_switched={total_refs} | skipped_pinned={skipped_pinned}"
    )


if __name__ == "__main__":
    main()
