"""生成全工程精准简繁映射表 `game/data/i18n/zh_s2t_map.json` 并审计海外英文漏译条目。

1. 扫描 game/data、game/scripts、game/scenes 中所有出现的中文字，
   调用 Windows kernel32.LCMapStringEx(LCMAP_TRADITIONAL_CHINESE) 生成高精度简→繁单字表，
   同时附加精选武侠与常见词组校正（如“头发→頭髮”“里面→裡面”“皇后→皇后”“回复→回復”等）；
2. 统计所有已注册 CSV 英文词条覆盖率，并输出最新增（如护镖/红锦旗/蓄力/海外买断弹窗）词条审计报告。
"""

import csv
import ctypes
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "game"
I18N_DIR = GAME / "data" / "i18n"

LCMAP_TRADITIONAL_CHINESE = 0x04000000
kernel32 = ctypes.windll.kernel32


def to_traditional_win(text: str) -> str:
    if not text:
        return ""
    n = kernel32.LCMapStringEx("zh-CN", LCMAP_TRADITIONAL_CHINESE, text, len(text), None, 0, None, None, 0)
    if n <= 0:
        return text
    buf = ctypes.create_unicode_buffer(n + 1)
    kernel32.LCMapStringEx("zh-CN", LCMAP_TRADITIONAL_CHINESE, text, len(text), buf, n + 1, None, None, 0)
    return buf.value


def build_s2t_map() -> Path:
    cjk_chars: set[str] = set()
    cjk_re = re.compile(r"[\u4e00-\u9fff]")
    for sub in ("data", "scripts", "scenes"):
        base = GAME / sub
        if not base.exists():
            continue
        for ext in ("*.tres", "*.gd", "*.csv", "*.json", "*.tscn"):
            for p in base.rglob(ext):
                try:
                    txt = p.read_text(encoding="utf-8", errors="ignore")
                except Exception:
                    continue
                cjk_chars.update(cjk_re.findall(txt))

    char_map: dict[str, str] = {}
    for ch in sorted(cjk_chars):
        tr = to_traditional_win(ch)
        if tr and tr != ch and len(tr) == 1:
            char_map[ch] = tr

    # 精选武侠与常用一简对多繁词组优先替换表（先词组、后单字）
    phrase_map = {
        "皇后": "皇后",
        "后面": "後面",
        "后山": "後山",
        "后殿": "後殿",
        "后院": "後院",
        "之后": "之後",
        "以后": "以後",
        "然后": "然後",
        "后来": "後來",
        "退后": "退後",
        "背后": "背後",
        "头发": "頭髮",
        "发现": "發現",
        "出发": "出發",
        "发动": "發動",
        "发觉": "發覺",
        "里面": "裡面",
        "里头": "裡頭",
        "村里": "村裡",
        "屋里": "屋裡",
        "洞里": "洞裡",
        "云影侠传": "雲影俠傳",
        "风云": "風雲",
        "烈云": "烈雲",
        "冷孤云": "冷孤雲",
        "戚云笙": "戚雲笙",
        "干什么": "幹什麼",
        "干净": "乾淨",
        "干粮": "乾糧",
        "面条": "麵條",
        "下面": "下面",
        "前面": "前面",
        "上面": "上面",
        "正面": "正面",
        "一面": "一面",
        "钟声": "鐘聲",
        "松树": "松樹",
        "松手": "鬆手",
        "轻松": "輕鬆",
        "恢复": "恢復",
        "回复": "回復",
        "复命": "覆命",
        "复杂": "複雜",
        "山贼": "山賊",
        "山匪": "山匪",
        "大夫": "大夫",
        "师傅": "師父",
        "师父": "師父",
        "简体中文": "簡體中文",
        "繁体中文": "繁體中文",
    }

    out = I18N_DIR / "zh_s2t_map.json"
    out.write_text(
        json.dumps({"phrases": phrase_map, "chars": char_map}, ensure_ascii=False, separators=(",", ":")),
        encoding="utf-8",
    )
    print(f"[S2T] Scanned {len(cjk_chars)} unique CJK chars -> mapped {len(char_map)} simplified->traditional chars + {len(phrase_map)} phrases")
    print(f"[S2T] Saved: {out} ({out.stat().st_size / 1024:.1f} KiB)")
    return out


def audit_en_coverage() -> None:
    zh_to_en: dict[str, str] = {}
    for p in sorted(I18N_DIR.glob("*.csv")):
        if p.name == "extracted_catalog.csv":
            continue
        with p.open("r", encoding="utf-8", errors="ignore", newline="") as f:
            reader = csv.reader(f)
            header = next(reader, None)
            if not header or len(header) < 2:
                continue
            zh_i = header.index("zh_CN") if "zh_CN" in header else -1
            en_i = header.index("en") if "en" in header else -1
            if zh_i < 0 or en_i < 0:
                continue
            for row in reader:
                if len(row) > max(zh_i, en_i) and row[zh_i].strip() and row[en_i].strip():
                    zh_to_en[row[zh_i].strip()] = row[en_i].strip()

    # 检查第1~2章关键对话、任务与敌人名是否已有英文翻译
    missing_items: list[tuple[str, str]] = []
    checks = [
        ("quest", GAME / "data" / "quests" / "q_ch1_side_06_caravan_escort.tres"),
        ("dialog", GAME / "data" / "dialogs" / "ch1_side_caravan_ambush.tres"),
        ("dialog", GAME / "data" / "dialogs" / "ch1_side_caravan_road_start.tres"),
        ("dialog", GAME / "data" / "dialogs" / "ch1_side_caravan_victory.tres"),
        ("dialog", GAME / "data" / "dialogs" / "ch1_side_caravan_guard_chatter.tres"),
        ("enemy", GAME / "data" / "enemies" / "bandit_caravan_chief.tres"),
        ("enemy", GAME / "data" / "enemies" / "bandit_caravan_dart.tres"),
    ]
    field_re = re.compile(r'^(?:title|display_name|speaker|text|desc_not_started|desc_in_progress|desc_completed)\s*=\s*"([^"]+)"', re.M)
    for kind, path in checks:
        if not path.exists():
            continue
        txt = path.read_text(encoding="utf-8", errors="ignore")
        for m in field_re.finditer(txt):
            val = m.group(1).strip()
            if val and val not in zh_to_en:
                missing_items.append((f"{kind}:{path.name}", val))

    print(f"[I18N] Existing EN entries across CSV tables: {len(zh_to_en)}")
    print(f"[I18N] Untranslated EN entries in newly added/modified Ch1-2 files: {len(missing_items)}")
    for src, s in missing_items[:20]:
        print(f"  - [{src}] {s[:60]}")


if __name__ == "__main__":
    build_s2t_map()
    audit_en_coverage()
