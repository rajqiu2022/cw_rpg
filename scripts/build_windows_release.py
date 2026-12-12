"""Build the desktop resource manifest from Godot runtime roots and byte-checked receipts."""

import argparse
import collections
import hashlib
import json
import os
import re
import shutil
import struct
import subprocess
from pathlib import Path

from compact_godot_pack import compact_pack

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "game"
WORLD_OVERVIEW_SCENE = "data/scenes/world_map_jianghu.tres"
LINXI_LATER_INTRO = "data/dialogs/ch6_return_intro.tres"
WORLD_LATER_INTRO = "data/dialogs/ch7_route_choice.tres"
SHARED_ROOM_PORTAL_RECEIPT = (
    "build/luoyang_city_finish_20261025i_source01/"
    "author_artisan_residential_block06_threshold_short_cross_NOTREADY.json"
)
TEXT = {
    ".gd",
    ".gdshader",
    ".gdshaderinc",
    ".tscn",
    ".tres",
    ".json",
    ".cfg",
    ".godot",
    ".import",
}
ASSET = TEXT | {
    ".png",
    ".jpg",
    ".webp",
    ".svg",
    ".ogg",
    ".mp3",
    ".wav",
    ".ttf",
    ".otf",
    ".bin",
    ".res",
    ".rf",
    ".bytes",
    ".dat",
    ".mask",
    ".exr",
    ".woff2",
    ".csv",
}
PATH = re.compile(rb"res://([a-zA-Z0-9_./%+@-]+)")
LOCAL = re.compile(rb"""["']([a-zA-Z0-9_./%+-]+\.[a-zA-Z0-9_]+)["']""")
IMAGE_SOURCES = (".png", ".jpg", ".jpeg", ".webp")
IMPORTED_ART = (
    "art/",
)


def map_capture(key):
    # Publisher comparisons on v14 and v15. Gameplay uses authored visual
    # tiles, overviews, collision masks and the legacy coordinate contracts.
    if key.endswith(".import"):
        key = key[:-7]
    if not key.endswith(".png"):
        return False
    name = key.rsplit("/", 1)[-1]
    if key.startswith("art/maps/world_map_v14/"):
        return ("_repeat" in name or "_raw_ssaa2" in name or
                name.startswith(("ecology_weights", "shadow_off", "shadow_on")))
    if key.startswith("art/maps/world_map_v15_complete_v9c/chunks/"):
        return "_repeat" in name or "_shadow_off" in name
    return False


def _strip_legacy_json_sections(key, raw):
    """Remove non-runtime historical provenance sections before scanning res:// or SHA digests."""
    low = key.lower()
    if low in (
        "art/maps/world_coast_20261031h/candidate02/runtime_contract.json",
        "art/maps/world_coast_20261031h/candidate02/runtime_contract03.json",
        "build/three_towns_world_20261029j_system01/native_sources.json",
        "build/world_coast_20261031h_system01/world_v16_layout02.tres",
        "data/maps/world_map_jianghu_layout_v15.tres",
    ):
        return b""
    if not low.endswith(".json"):
        return raw
    leaf = low.rsplit("/", 1)[-1]
    if leaf in ("resource-pack.json", "atlases.json") or leaf.endswith("_root_ready_input.json"):
        return b""
    if low.startswith((
        "art/characters/layered_actor_adoption_20261106/",
        "art/maps/luoyang_enclosure_v11/",
        "art/maps/luoyang_city_revision_v1_20261015/",
        "art/maps/luoyang_city_revision_retry2_20261015/",
        "art/maps/luoyang_gate_fortification_v3_refined/",
    )):
        return b""
    if b'"legacy_source_sha256"' not in raw and b'"source_migration"' not in raw:
        return raw
    try:
        obj = json.loads(raw.decode("utf-8-sig"))
    except Exception:
        return raw
    if isinstance(obj, dict):
        obj.pop("legacy_source_sha256", None)
        obj.pop("source_migration", None)
        return json.dumps(obj).encode("utf-8")
    return raw


def strip_imported_images(files, pinned):
    # City receipts and other published contracts may hash original PNG bytes.
    # Search binary Variant receipts as well as scripts and text manifests.
    digests = set()
    sha = re.compile(rb"[0-9a-fA-F]{64}")
    for key, path in files.items():
        if Path(key).suffix in {".gd", ".tscn", ".tres", ".json", ".bin", ".cfg",
                                ".bytes", ".dat", ".txt", ".sha256", ".rf", ".tsv"}:
            blob = _strip_legacy_json_sections(key, path.read_bytes())
            digests.update(value.lower() for value in sha.findall(blob))
    for key in list(files):
        if (key in pinned or not key.startswith(IMPORTED_ART) or
                not key.endswith(IMAGE_SOURCES) or key + ".import" not in files):
            continue
        mapping = files[key + ".import"].read_text("utf-8-sig")
        if not re.search(r'^path(?:\.[^=]+)?="res://[^"]+"', mapping, re.M):
            continue
        if hashlib.sha256(files[key].read_bytes()).hexdigest().encode() not in digests:
            del files[key]


def release_uid_cache(data):
    """Keep complete UID records and validate the Godot 4.6 cache header."""
    if len(data) < 4:
        raise ValueError("Missing UID cache header")
    declared, = struct.unpack_from("<I", data)
    offset, records = 4, 0
    while records < declared and offset < len(data):
        if len(data) - offset < 12:
            raise ValueError("Incomplete UID cache record header")
        _, length = struct.unpack_from("<QI", data, offset)
        offset += 12
        if not length or offset + length > len(data):
            raise ValueError("Incomplete UID cache path")
        offset += length
        records += 1
    if records == declared:
        return data
    if not records:
        raise ValueError("Empty UID cache with a nonempty header")
    # An editor cache can advertise more records than it actually serialized.
    # Only correct the count when EOF falls exactly between complete records.
    return struct.pack("<I", records) + data[4:]


def demo_resource_filter():
    catalog = json.loads((GAME / "config/steam_demo_scenes.json").read_text("utf-8"))
    late_story = re.compile(r"^(?:q_)?ch[3-9]\d*_")
    demo_later_story = re.compile(
        r"^(?:q_)?ch2_(?:s[4-9]_|hideout_|lingyue_|main_0[3-9]_)", re.I
    )

    def include(key):
        if key in {WORLD_OVERVIEW_SCENE, LINXI_LATER_INTRO, WORLD_LATER_INTRO, SHARED_ROOM_PORTAL_RECEIPT}:
            return True
        parts = key.lower().split("/")
        leaf = parts[-1]
        # The alliance reels load only at the Chapter 8 settlement.
        if key.startswith("art/cinematics/alliance_"):
            return False
        if key.startswith("build/luoyang_city_finish_20261025i_source01/"):
            return leaf.endswith((".gd", ".tscn", ".tres", ".gdshader", ".gdshaderinc"))
        if key.startswith("data/scenes/") and leaf.endswith(".tres"):
            scene = leaf[:-5]
            return len(parts) == 3 and (
                scene in catalog["included"] or scene.startswith(tuple(catalog["prefixes"]))
            )
        if key.startswith(("data/dialogs/", "data/quests/", "data/maps/")):
            if leaf in {qid + ".tres" for qid in catalog["luoyang_quests"]} or leaf.startswith("ch4_"):
                # The city verifies byte-identical authored dependencies. Demo
                # gameplay separately controls which quest or dialogue can start.
                return True
            return not (late_story.match(leaf) or demo_later_story.match(leaf))
        if key.startswith("art/audio/voices/") and len(parts) >= 5:
            return not (re.fullmatch(r"ch[3-9]\d*", parts[3]) or
                        (parts[3] == "ch2" and demo_later_story.match(parts[4])))
        return True

    return include


def write_demo_project(work, full_game_app_id):
    project = (GAME / "project.godot").read_text("utf-8")
    project = project.replace('[application]\n', '[application]\n\n'
                              'config/use_custom_user_dir=true\n'
                              'config/custom_user_dir_name="YunYingSteamDemo"\n', 1)
    project, count = re.subn(r'^config/name=.*$', 'config/name="云影侠传 · 试玩版"', project, count=1, flags=re.M)
    if count != 1 or 'config/custom_user_dir_name="YunYingSteamDemo"' not in project:
        raise ValueError("Demo project name or isolated data directory not set")
    for autoload, script in {
        "PlatformBridge": "platform_bridge", "SceneRouter": "scene_router",
        "SaveManager": "save_previews", "DialogPlayer": "dialog_player",
        "QuestManager": "quest_rewards_runtime", "BountyManager": "bounty_manager",
    }.items():
        project, count = re.subn(rf'^{autoload}=.*$',
                                 f'{autoload}="*res://scripts/demo/{script}.gd"', project, flags=re.M)
        if count != 1:
            raise ValueError(f"Expected exactly one {autoload} autoload")
    project = re.sub(r'^(?:GMConsole|SteamAchievements|CityNavigationRuntime)=.*\n', '', project, flags=re.M)
    project += f"\n[yunying]\n\ndemo/full_game_app_id={full_game_app_id}\n"
    path = work / "demo.project.godot"
    path.write_text(project, encoding="utf-8")
    return path


def demo_pinned_sources(work, city_paths):
    # Preserve the original native and city byte receipts. A scene being
    # required for verification does not grant travel to that scene.
    sources = set(city_paths.read_text("utf-8").splitlines())
    for receipt, section in [
        ("build/three_towns_world_20261029j_system01/native_sources.json", "sources"),
        ("build/luoyang_regions_20261027d_source01/region_runtime_manifest_BUILD.json", "runtime_modules"),
        ("data/maps/luoyang_full_city_20261022ap/execution_successor.json", "source_sha256"),
        ("data/maps/luoyang_full_city_20261022ap/quarters/revision4/manifest.json", "source_sha256"),
    ]:
        sources.update(path.removeprefix("res://") for path in json.loads((GAME / receipt).read_text("utf-8"))[section])
    result = work / "demo-pinned-sources.txt"
    result.write_text("\n".join(sorted(sources)) + "\n", encoding="utf-8")
    return result


def demo_overrides(work):
    # Portal validation checks the canonical scene bytes. Stub only the
    # late-chapter dialogue resources referenced by those scenes.
    overrides = {}
    for key in (LINXI_LATER_INTRO, WORLD_LATER_INTRO):
        intro = work / ("inactive." + Path(key).name)
        intro.write_text(
            '[gd_resource type="Resource" script_class="DialogScript" load_steps=2 format=3]\n'
            '[ext_resource type="Script" path="res://scripts/domain/dialog_script.gd" id="1"]\n'
            '[resource]\nscript = ExtResource("1")\n'
            f'dialog_id = &"{Path(key).stem}"\n',
            encoding="utf-8",
        )
        overrides[key] = intro
    return overrides


def collect(work, city_paths, include=lambda _: True, project=None, import_overlay=None, overrides=None):
    files = {}
    queue = collections.deque()
    allowed_cache = {
        ".ctex",
        ".sample",
        ".oggvorbisstr",
        ".mp3str",
        ".fontdata",
        ".translation",
        ".res",
        ".s3tc",
        ".scn",
    }

    def archived(key):
        low = key.lower()
        return (
            map_capture(low) or low.startswith(("build/world_farmland_visual_patch_candidate_v2_20261014/",
                            "build/world_map_v14_first_iteration/"))
            or any(
                x in low
                for x in [
                    "/capture/",
                    "/prototypes/",
                    "/reference/",
                    "/primary/",
                    "/before_files/",
                    "/screenshots/",
                    "/.godot/editor/",
                ]
            )
            or low.startswith(("scripts/tools/", "tests/"))
            or low in (
                "scripts/world/world_map_v15_complete_v8_candidate_contract.gd",
                "scripts/world/world_map_v15_complete_v9c_candidate_contract.gd",
            )
            or low.startswith((
                "build/luoyang_wall_tile_cap_trial/",
                "build/luoyang_city_finish_20261025i_source01/outputs/",
                "build/luoyang_city_finish_20261025i_system01/qa_role_new/",
                "build/luoyang_city_full_rollout_20261022ap_source_finalize01/outputs/",
                "build/luoyang_city_revision_20261025g_source01/outputs/",
                "build/luoyang_city_revision_20261025h_source01/outputs/",
                "build/luoyang_hall_portal_fix_20261024a_source01/outputs/",
                "art/maps/world_map_v14/",
                "art/external/polyhaven/tree_small_02/",
                "art/external/polyhaven/boulder_01/",
                "art/maps/luoyang_modular_v3_wall_street_proposal/root_wall_v4/",
            ))
            or low in (
                "art/maps/world_coast_20261031h/candidate02/terrain_patch.res",
                "art/maps/world_coast_20261031h/candidate02/terrain_height.rf",
                "art/modules/luoyang_gate_fortification_v1/luoyang_gate_wall_crenellated_straight_v1.res",
                "art/modules/luoyang_gate_fortification_v1/luoyang_gate_corner_tower_v1.res",
                "build/luoyang_city_finish_20261025i_source01/overview_eight_fields05_root_ready_input.json",
            )
            or re.search(r"data/maps/world_map_v15_complete_v[789][a-z0-9_]*_source\.json$", low)
            or (
                low.startswith("art/maps/world_map_v15_complete_v9c/")
                and (
                    low.endswith((".res", ".rf", ".json"))
                    or "/prototypes/" in low
                )
            )
            or (
                any(
                    p in low
                    for p in (
                        "/luoyang_modular_v3_wall_street_proposal/",
                        "/luoyang_modular_v3_street_detail_proposal/",
                        "/luoyang_enclosure_v11/",
                    )
                )
                and (
                    low.endswith((".res", ".rf", ".json"))
                    or "ground_on_raw" in low
                    or "ground_off_raw" in low
                    or "_raw.png" in low
                    or "_raw_repeat.png" in low
                )
            )
            or (
                low.startswith("build/")
                and low.endswith(".json")
                and any(
                    x in low.rsplit("/", 1)[-1]
                    for x in (
                        "_root_actual",
                        "_preparation",
                        "_not_stage",
                        "_authorization_",
                        "source_plan",
                        "_visual_review",
                    )
                )
                and low != SHARED_ROOM_PORTAL_RECEIPT.lower()
            )
            or re.search(r"art/background_chunks/world_map_jianghu_v(?:[1-9]|1[0-2])/", low)
            or re.search(r"world_map_v15_complete_v[5-8]/", low)
            or (
                low.startswith("build/")
                and any(
                    x in low.split("/")[1]
                    for x in [
                        "_regional",
                        "_qa",
                        "_proposal",
                        "_preview",
                        "before_grey",
                        "before_roof",
                        "trial_preview",
                        "material_candidate",
                    ]
                )
            )
            or low == "data/i18n/extracted_catalog.csv"
            or (
                low.startswith("art/audio/bgm/")
                and (low.endswith(".wav") or low.endswith(".wav.import"))
                and (GAME / (key[:-11] + ".ogg" if low.endswith(".wav.import") else key[:-4] + ".ogg")).is_file()
            )
        )

    def add(key, src=None):
        key = key.replace("\\", "/").strip("/")
        if not key or key in files or ".." in key.split("/"):
            return
        if not include(key):
            return
        extension = Path(key).suffix.lower()
        if not src and (
            archived(key)
            or extension
            not in ASSET | allowed_cache | {".sha256", ".tsv", ".txt", ".rgf"}
        ):
            return
        path = src or (overrides or {}).get(key) or GAME / key
        if import_overlay and key.startswith(".godot/imported/") and not path.is_file():
            path = import_overlay / key
        if not path.is_file():
            return
        files[key] = path
        suffix = path.suffix.lower()
        if (suffix in TEXT or suffix == ".bin" or (suffix == ".res" and key.startswith("data/maps/"))) and not re.search(
            r"/(?:[^/]*backup[^/]*|snapshots?|old_sources?)/", key, re.I
        ):
            queue.append((key, path))
        if suffix in ASSET and suffix != ".csv" and (GAME / (key + ".import")).is_file():
            add(key + ".import")

    def seed(folder, skip):
        for base, dirs, names in os.walk(GAME / folder):
            dirs[:] = [d for d in dirs if d not in skip]
            for name in names:
                p = Path(base) / name
                if p.suffix.lower() in ASSET and p.suffix != ".import":
                    add(p.relative_to(GAME).as_posix())

    for directory, skip in [
        ("scripts", {"dev", "tools", "drafts"}),
        ("data", {"maps"}),
        ("scenes", {"drafts"}),
        ("config", set()),
        ("art", {"maps", "backgrounds", "background_chunks", "candidates", "_backup", "external"}),
        ("shaders", set()),
    ]:
        seed(directory, skip)
    for path in [
        "icon.svg",
        "default_bus_layout.tres",
        ".godot/scene_groups_cache.cfg",
    ]:
        add(path)
    add("project.godot", project)
    uid_cache = work / "uid_cache.bin"
    uid_cache.write_bytes(release_uid_cache((GAME / ".godot/uid_cache.bin").read_bytes()))
    add(".godot/uid_cache.bin", uid_cache)
    original = (GAME / ".godot/global_script_class_cache.cfg").read_text(
        encoding="utf-8"
    )

    def canonical(m):
        key = m[1]
        if "/scripts/" in key and key.startswith("build/"):
            p = "scripts/" + key.rsplit("/scripts/", 1)[1]
            if (GAME / p).is_file():
                key = p
        if not key.startswith(("scripts/dev/", "scripts/tools/", "scripts/drafts/", "tests/")):
            add(key)
        return '"path": "res://' + key + '"'

    cache = work / "global_script_class_cache.cfg"
    cache.write_text(
        re.sub(r'"path": "res://([^"]+)"', canonical, original), encoding="utf-8"
    )
    add(".godot/global_script_class_cache.cfg", cache)
    while queue:
        key, p = queue.popleft()
        if key == ".godot/uid_cache.bin" or (
            p.suffix == ".json"
            and any(
                x in p.name.lower()
                for x in [
                    "proof",
                    "receipt",
                    "read_only",
                    "readonly",
                    "art_contract",
                    "source_contract",
                    "executed_builder",
                    "terminal_qa",
                    "audit",
                    "rollout_report",
                    "handoff",
                    "capture_manifest",
                    "_root_actual",
                    "_preparation",
                    "_not_stage",
                    "_authorization_",
                    "source_plan",
                ]
            )
        ):
            continue
        raw = _strip_legacy_json_sections(key, p.read_bytes()) if p.suffix == ".json" else p.read_bytes()
        if p.suffix == ".import":
            # Quoted remap paths may contain spaces and CJK filenames.
            for dest in re.findall(
                r'^path(?:\.[^=]+)?="res://([^"]+)"', raw.decode("utf-8-sig"), re.M
            ):
                add(dest)
                if dest not in files:
                    raise FileNotFoundError(f"{key} -> {dest}")
            continue
        refs = {m.decode() for m in PATH.findall(raw)}
        parents = {key.rpartition("/")[0]}
        for target in refs:
            if target.endswith("/"):
                parents.add(target.rstrip("/"))
            elif not target.startswith(".godot/imported/"):
                add(target)
        # Builders frequently form filenames with ROOT + "name.bin" (including pinned metadata).
        if p.suffix in {".gd", ".json"}:
            for m in set(LOCAL.findall(raw)):
                rel = m.decode()
                if rel.startswith((".", "/")) or ":" in rel:
                    continue
                if Path(rel).suffix.lower() not in ASSET:
                    continue
                for parent in parents:
                    target = (parent + "/" + rel).strip("/")
                    if "%" in target:
                        glob = re.sub(r"%[-0-9.]*[ds]", "*", target)
                        if "*" in glob:
                            for match in GAME.glob(re.sub(r"\*+", "*", glob)):
                                add(match.relative_to(GAME).as_posix())
                    else:
                        add(target)
    # These byte-checked inputs include historic snapshots and native meshes.
    # Preserve their exact content, without treating evidence files as new entry points.
    pinned = set(city_paths.read_text("utf-8").splitlines()) if city_paths else set()
    for key in pinned:
        if key.startswith(("/", "\\")) or ":" in key or ".." in key.split("/"):
            raise ValueError(f"Invalid city identity path: {key}")
        path = GAME / key
        if not path.is_file():
            raise FileNotFoundError(path)
        files.setdefault(key, path)
    # Validate import remaps after merging the independently enumerated city leaves.
    for key, source in list(files.items()):
        if not key.endswith(".import"):
            continue
        for dest in re.findall(
            r'^path(?:\.[^=]+)?="res://([^"]+)"', source.read_text("utf-8-sig"), re.M
        ):
            compiled = GAME / dest
            if import_overlay and dest.startswith(".godot/imported/") and not compiled.is_file():
                compiled = import_overlay / dest
            if not compiled.is_file():
                raise FileNotFoundError(f"{key} -> {dest}")
            files.setdefault(dest, compiled)
    # Music and dialogue use ResourceLoader, including dynamically named voice
    # takes. Ship every import mapping and stream, plus any byte-checked source.
    for key in list(files):
        if (key.startswith(("art/audio/bgm/", "art/audio/voices/"))
                and key.lower().endswith((".wav", ".mp3", ".ogg"))
                and key not in pinned and key + ".import" in files):
            mapping = files[key + ".import"].read_text("utf-8-sig")
            if "valid=false" in mapping.splitlines():
                if files[key].stat().st_size or key + ".import" in pinned:
                    raise ValueError(f"Audio needs a valid Godot import: {key}")
                # Empty legacy takes must fall through to the dialogue fallback.
                del files[key + ".import"]
            del files[key]
    strip_imported_images(files, pinned)
    return files


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--work", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--editor", type=Path, required=True)
    parser.add_argument("--template", type=Path, required=True)
    parser.add_argument("--list-only", action="store_true")
    parser.add_argument("--demo", action="store_true")
    parser.add_argument("--full-game-app-id", type=int, default=0)
    parser.add_argument("--import-overlay", type=Path,
                        help="Optional isolated Godot project supplying missing imported files")
    a = parser.parse_args()
    a.work = a.work.resolve()
    a.output = a.output.resolve()
    if a.full_game_app_id < 0 or (a.full_game_app_id and not a.demo):
        parser.error("--full-game-app-id must be a nonnegative base game App ID used with --demo")
    packer_project = a.work / "project.godot"
    settings = "config_version=5\n"
    if a.work == a.output or (
        packer_project.exists() and packer_project.read_text("utf8") != settings
    ):
        parser.error("Select a separate scratch directory for --work.")
    with a.template.open("rb") as template:
        template.seek(0x3C)
        header = template.read(4)
        if len(header) != 4:
            parser.error("Invalid Windows template.")
        template.seek(struct.unpack("<I", header)[0])
        if template.read(6) != b"PE\0\0\x64\x86":
            parser.error("The Windows template must be an AMD64 executable.")
    a.work.mkdir(parents=True, exist_ok=True)
    a.output.mkdir(parents=True, exist_ok=True)
    city_paths = a.work / "city-paths.txt"
    # Running the source enumerator uses its own profile, separate from the player's slots.
    env = dict(
        os.environ,
        APPDATA=str(a.work / "profile/roaming"),
        LOCALAPPDATA=str(a.work / "profile/local"),
    )
    basename = "YunYingDemo" if a.demo else "YunYing"
    subprocess.run(
        [
            str(a.editor), "--headless", "--path", str(GAME),
            "--script", str(ROOT / "scripts/windows_city_resources.gd"),
            "--", str(city_paths), *(["demo"] if a.demo else []),
        ],
        check=True, env=env,
    )
    if not a.demo:
        files = collect(a.work, city_paths,
                        include=lambda key: not key.startswith("scripts/demo/")
                        and key != "config/steam_demo_scenes.json",
                        import_overlay=a.import_overlay)
    else:
        files = collect(a.work, demo_pinned_sources(a.work, city_paths), demo_resource_filter(),
                        write_demo_project(a.work, a.full_game_app_id), a.import_overlay,
                        demo_overrides(a.work))
    manifest = a.work / "files.tsv"
    with manifest.open("w", encoding="utf-8", newline="\n") as f:
        for k, p in sorted(files.items()):
            f.write(k + "\t" + p.as_posix() + "\n")
    sizes = collections.Counter()
    for k, p in files.items():
        sizes[k.partition("/")[0]] += p.stat().st_size
    print(len(files), dict(sizes), flush=True)
    if a.list_only:
        return
    packer_project.write_text(settings, encoding="utf-8")
    temp = a.work / "YunYing.pck"
    subprocess.run(
        [
            str(a.editor),
            "--headless",
            "--path",
            str(a.work),
            "--script",
            str(ROOT / "scripts" / "pack_windows_runtime.gd"),
            "--",
            str(manifest),
            str(temp),
        ],
        check=True,
    )
    compact = a.work / "YunYing.compact.pck"
    checksums = a.work / "checksums.tsv"
    compact_pack(temp, compact, checksums)
    total = compact.stat().st_size + a.template.stat().st_size + (a.work / "ENGINE-NOTICES.txt").stat().st_size
    if total > 10_000_000_000:
        raise ValueError(f"Windows install exceeds the 10 GB budget: {total:,} bytes")
    if total > 7_000_000_000:
        print(f"Windows install above the 7 GB target: {total:,} bytes", flush=True)
    subprocess.run(
        [str(a.editor), "--headless", "--main-pack", str(compact),
         "--script", str(ROOT / "scripts/verify_windows_pack.gd"), "--", str(checksums)],
        env=env, cwd=a.work, check=True,
    )
    shutil.move(str(compact), str(a.output / (basename + ".pck")))
    temp.unlink()
    shutil.copyfile(a.template, a.output / (basename + ".exe"))
    shutil.copyfile(a.work / "ENGINE-NOTICES.txt", a.output / "ENGINE-NOTICES.txt")


if __name__ == "__main__":
    main()
