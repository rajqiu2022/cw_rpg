"""Project playable west-map resources into the compact M-key atlas catalog."""

import json
import re
from pathlib import Path

GAME = Path(__file__).resolve().parents[1] / "game"
SCENES = (
    "data/scenes/world_map_jianghu.tres",
    "data/scenes/world_map_jianghu_v13_staging.tres",
    "data/scenes/world_map_jianghu_v14.tres",
    "data/scenes/world_map_jianghu_v15.tres",
    "build/world_coast_20261031h_system01/world_v16_scene03.tres",
)
QUOTED = r'"(?:[^"\\]|\\.)*"'


def required(pattern, text):
    hit = re.search(pattern, text, re.MULTILINE)
    if hit is None:
        raise ValueError(f"Missing atlas source field: {pattern}")
    return hit.group(1)


def resource(text, field):
    ref = required(rf'^{field} = ExtResource\(("[^"]+")\)', text)
    path = required(rf'^\[ext_resource [^\n]*path="res://([^"]+)" id={ref}\]', text)
    return (GAME / path).read_text(encoding="utf-8-sig")


def catalog_entry(path):
    scene = (GAME / path).read_text(encoding="utf-8-sig")
    world_id = required(r'^scene_id = &"([^"]+)"', scene)
    preview = required(r'^background_path = "([^"]+)"', scene)
    if re.search(r"^streamed_background = ExtResource", scene, re.MULTILINE):
        stream = resource(scene, "streamed_background")
        match = re.search(r'^mobile_preview_path = "([^"]+)"', stream, re.MULTILINE)
        if match:
            preview = match.group(1)
    layout = resource(scene, "map_layout")
    width, height = required(r"^design_size = Vector2i\((\d+, \d+)\)", layout).split(", ")
    start = layout.index("portals = ")
    match = re.search(r"^\w+ = ", layout[start + len("portals = "):], re.MULTILINE)
    stop = start + len("portals = ") + match.start() if match else len(layout)
    rows = []
    for block in re.findall(r"\{([^{}]*)\}", layout[start:stop], re.DOTALL):
        if re.search(r'"staging_pending_asset"\s*:\s*true', block):
            continue
        fields = {}
        for key in ("id", "target_scene", "label", "require_flag", "travel_mode"):
            value = re.search(rf'"{key}"\s*:\s*&?({QUOTED})', block)
            if value:
                fields[key] = json.loads(value[1])
        uv = re.search(r'"pos"\s*:\s*Vector2\(([^,]+),\s*([^)]+)\)', block)
        if fields.get("target_scene") and uv:
            fields["pos"] = [float(uv[1]), float(uv[2])]
            rows.append(fields)
    if not rows:
        raise ValueError(f"No travel landmarks in {path}")
    version = re.search(r"^metadata/coordinate_space_version = (\d+)", scene, re.MULTILINE)
    return world_id, {"size": [int(width), int(height)], "preview": preview, "version": int(version[1]) if version else 0, "portals": rows}


if __name__ == "__main__":
    catalog = dict(catalog_entry(path) for path in SCENES)
    (GAME / "config/world_atlas_catalog.json").write_text(
        json.dumps(catalog, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
