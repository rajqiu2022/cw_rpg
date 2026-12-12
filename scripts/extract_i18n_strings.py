"""自动提取 game/ 下全部可翻译中文字符串，生成海外本地化主表 game/data/i18n/extracted_catalog.csv。

扫描范围：
  - game/data/**/*.tres（对话、任务、装备、武学、敌人、场景、道具等）
  - game/scenes/**/*.tscn（界面固定中文文本）
  - game/scripts/**/*.gd（运行时脚本，自动跳过 scripts/dev）
"""

import csv
import hashlib
import os
import re

GAME_ROOT = r"f:\Code\RPG_GAME\game"
OUT_CSV = os.path.join(GAME_ROOT, "data", "i18n", "extracted_catalog.csv")
CJK_RE = re.compile(r"[\u4e00-\u9fff]")
TRES_STR_RE = re.compile(
    r'^(display_name|title|name|description|origin|text|label|locked_label|breakthrough_hint|summary|objective|speaker)\s*=\s*"((?:[^"\\]|\\.)+)"',
    re.M,
)
GD_STR_RE = re.compile(r'"((?:[^"\\]|\\.)*[\u4e00-\u9fff](?:[^"\\]|\\.)*)"')


def make_key(prefix: str, text: str) -> str:
    digest = hashlib.sha1(text.encode("utf-8")).hexdigest()[:10].upper()
    return f"{prefix}_{digest}"


def main() -> None:
    seen: dict[str, tuple[str, str]] = {}

    # 1. .tres resources
    data_dir = os.path.join(GAME_ROOT, "data")
    for root, _, files in os.walk(data_dir):
        for fname in sorted(files):
            if not fname.endswith(".tres"):
                continue
            fpath = os.path.join(root, fname)
            rel = os.path.relpath(fpath, GAME_ROOT).replace("\\", "/")
            text = open(fpath, encoding="utf-8", errors="ignore").read()
            for m in TRES_STR_RE.finditer(text):
                val = m.group(2).strip()
                if val and CJK_RE.search(val) and val not in seen:
                    seen[val] = (make_key("DATA", val), rel)

    # 2. .tscn scenes
    scenes_dir = os.path.join(GAME_ROOT, "scenes")
    for root, _, files in os.walk(scenes_dir):
        for fname in sorted(files):
            if not fname.endswith(".tscn"):
                continue
            fpath = os.path.join(root, fname)
            rel = os.path.relpath(fpath, GAME_ROOT).replace("\\", "/")
            text = open(fpath, encoding="utf-8", errors="ignore").read()
            for m in GD_STR_RE.finditer(text):
                val = m.group(1).strip()
                if val and val not in seen:
                    seen[val] = (make_key("SCN", val), rel)

    # 3. Runtime .gd scripts (skip dev/)
    scripts_dir = os.path.join(GAME_ROOT, "scripts")
    for root, dirs, files in os.walk(scripts_dir):
        dirs[:] = [d for d in dirs if d != "dev"]
        for fname in sorted(files):
            if not fname.endswith(".gd"):
                continue
            fpath = os.path.join(root, fname)
            rel = os.path.relpath(fpath, GAME_ROOT).replace("\\", "/")
            for line in open(fpath, encoding="utf-8", errors="ignore"):
                stripped = line.lstrip()
                if stripped.startswith("#"):
                    continue
                for m in GD_STR_RE.finditer(line):
                    val = m.group(1).strip()
                    if val and val not in seen:
                        seen[val] = (make_key("UI", val), rel)

    os.makedirs(os.path.dirname(OUT_CSV), exist_ok=True)
    with open(OUT_CSV, "w", encoding="utf-8-sig", newline="") as f:
        writer = csv.writer(f)
        writer.writerow(["key", "source", "zh_CN", "en"])
        for zh_text, (key, src) in seen.items():
            writer.writerow([key, src, zh_text, ""])

    print(f"Extracted {len(seen)} unique CJK strings -> {OUT_CSV}")


if __name__ == "__main__":
    main()
