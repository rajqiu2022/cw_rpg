"""Attribute physical PCK payload bytes once, including shared GDDL bases."""
import argparse
import json
import re
import struct
from collections import Counter, defaultdict
from pathlib import Path

from build_windows_release import map_capture
from compact_godot_pack import ENTRY, HEADER


def group(path):
    if map_capture(path):
        return "大地图验收对照图"
    if path.startswith(("art/maps/luoyang_modular_v3_wall_street_proposal/",
                        "art/maps/luoyang_modular_v3_street_detail_proposal/")):
        return "洛阳旧街区方案"
    if path.startswith(("art/maps/world_map_v", "art/modules/world_map_v",
                        "art/background_chunks/world_map_", "art/backgrounds/world_map_")):
        return "历版江湖大地图"
    if path.startswith("art/backgrounds/"):
        return "场景背景与战斗背景"
    if path.startswith(("art/characters/", "art/sprites/", "art/battle_vfx/",
                        "art/icons/", "art/ui/", "art/loading/")):
        return "角色、招式与界面"
    if path.startswith("art/audio/"):
        return "音乐、语音与音效"
    if path.startswith("art/"):
        return "其他地图、建筑与美术"
    return "脚本、场景与其他数据"


def footprint(folder):
    pack = folder / "YunYing.pck"
    files = defaultdict(list)
    imports = defaultdict(list)
    with pack.open("rb") as stream:
        header = HEADER.unpack(stream.read(HEADER.size))
        if header[:2] != (b"GDPC", 3):
            raise ValueError("Expected Godot PCK v3")
        base, directory = header[-2:]
        stream.seek(directory)
        count, = struct.unpack("<I", stream.read(4))
        for _ in range(count):
            length, = struct.unpack("<I", stream.read(4))
            path = stream.read(length).rstrip(b"\0").decode("utf8")
            offset, size, _, flags = ENTRY.unpack(stream.read(ENTRY.size))
            files[path].append((offset, size, flags))
        for path, entries in files.items():
            if path.endswith(".import"):
                if len(entries) != 1 or entries[0][2]:
                    raise ValueError(f"Unexpected compressed import mapping: {path}")
                offset, size, _ = entries[0]
                stream.seek(base + offset)
                for target in re.findall(rb'^path(?:\.[^=]+)?="res://([^"]+)"',
                                         stream.read(size), re.M):
                    imports[target.decode("utf8")].append(path[:-7])

    owners = defaultdict(list)
    unshared = 0
    textures = Counter()
    for path, entries in files.items():
        for offset, size, _ in entries:
            if size:
                unshared += size
                owners[offset, size].extend(imports.get(path, [path]))
                if path.endswith(".ctex") and len(entries) == 1:
                    textures[offset, size] += 1
    groups = Counter()
    for (_, size), paths in owners.items():
        # A block retained by a playable alias never counts as removable QA.
        path = min(paths, key=lambda name: (map_capture(name), name))
        groups[group(path)] += size
    payload_bytes = sum(groups.values())
    groups["引擎、许可与包索引"] = (pack.stat().st_size - payload_bytes +
                            (folder / "YunYing.exe").stat().st_size +
                            (folder / "ENGINE-NOTICES.txt").stat().st_size)
    return {"bytes": dict(groups), "total": sum(groups.values()), "paths": len(files),
            "shared_payload_saving": unshared - payload_bytes,
            "identical_texture_aliases": sum(n - 1 for n in textures.values()),
            "identical_texture_saving": sum(size * (n - 1)
                                            for (_, size), n in textures.items())}


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("before", type=Path)
    parser.add_argument("after", type=Path)
    args = parser.parse_args()
    print(json.dumps({"before": footprint(args.before), "after": footprint(args.after)},
                     ensure_ascii=False, indent=2))
