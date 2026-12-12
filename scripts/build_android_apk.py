"""构建《云影侠传》精简版 Android APK（复用 Windows 发行资源清单与 Godot 4.6.2 SparsePCK 架构）。"""

import argparse
import collections
import hashlib
import os
import shutil
import struct
import subprocess
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "game"
sys.path.insert(0, str(ROOT / "scripts"))
import build_windows_release as bwr  # noqa: E402

from compact_godot_pack import compact_pack  # noqa: E402

# 已经过压缩或需要 AssetManager 直接流式寻址读取的后缀，按 ZIP_STORED 存储
STORED_SUFFIXES = {
    ".ctex",
    ".oggvorbisstr",
    ".mp3str",
    ".ogg",
    ".mp3",
    ".png",
    ".jpg",
    ".jpeg",
    ".webp",
    ".woff2",
    ".sparsepck",
}

GODOT_PACK_FORMAT_VERSION = 3
GODOT_VER_MAJOR = 4
GODOT_VER_MINOR = 6
GODOT_VER_PATCH = 2
PACK_REL_FILEBASE = 1 << 1
PACK_SPARSE_BUNDLE = 1 << 2
SPARSE_PACK_FLAGS = PACK_REL_FILEBASE | PACK_SPARSE_BUNDLE


def find_default_editor() -> Path:
    candidates = [
        Path(r"C:\Program Files\Godot\Godot.exe"),
        Path(r"C:\Program Files\Godot\Godot_v4.6.2-stable_win64.exe"),
    ]
    for p in candidates:
        if p.exists():
            return p
    return candidates[0]


def find_default_templates_dir() -> Path:
    appdata = Path(os.environ.get("APPDATA", Path.home() / "AppData" / "Roaming"))
    return appdata / "Godot" / "export_templates" / "4.6.2.stable"


def find_default_android_sdk() -> Path:
    env_sdk = os.environ.get("ANDROID_HOME") or os.environ.get("ANDROID_SDK_ROOT")
    if env_sdk and Path(env_sdk).exists():
        return Path(env_sdk)
    local = Path(os.environ.get("LOCALAPPDATA", Path.home() / "AppData" / "Local"))
    return local / "Android" / "Sdk"


def find_default_jdk() -> Path:
    env_java = os.environ.get("JAVA_HOME")
    if env_java and (Path(env_java) / "bin" / "java.exe").exists():
        return Path(env_java)
    jdks_dir = Path.home() / ".jdks"
    if jdks_dir.exists():
        for child in sorted(jdks_dir.iterdir(), reverse=True):
            if (child / "bin" / "java.exe").exists():
                return child
    return jdks_dir / "openjdk-26"


def find_build_tools_dir(android_sdk: Path) -> Path:
    bt_root = android_sdk / "build-tools"
    if not bt_root.exists():
        raise FileNotFoundError(f"未找到 Android SDK build-tools 目录：{bt_root}")
    versions = sorted([p for p in bt_root.iterdir() if p.is_dir()], reverse=True)
    for v in versions:
        if (v / "zipalign.exe").exists() and (v / "apksigner.bat").exists():
            return v
    raise FileNotFoundError(f"在 {bt_root} 下未找到可用的 zipalign.exe 与 apksigner.bat")


def build_sparse_pck_bytes(entries: list[tuple[str, int, bytes]]) -> bytes:
    """按 Godot 4.6.2 GDPC v3 Sparse Bundle 格式生成 assets/assets.sparsepck 字节流。"""
    dir_offset = 4 + 5 * 4 + 2 * 8 + 16 * 4  # 104 bytes
    header = bytearray()
    header += b"GDPC"
    header += struct.pack(
        "<IIIIIQQ",
        GODOT_PACK_FORMAT_VERSION,
        GODOT_VER_MAJOR,
        GODOT_VER_MINOR,
        GODOT_VER_PATCH,
        SPARSE_PACK_FLAGS,
        0,  # file_base
        dir_offset,
    )
    header += b"\x00" * (16 * 4)  # 64 bytes reserved
    assert len(header) == dir_offset

    body = bytearray()
    body += struct.pack("<I", len(entries))
    for rel_path, file_size, md5_bytes in entries:
        raw_path = rel_path.encode("utf-8")
        padded_len = (len(raw_path) + 3) & ~3
        if padded_len == 0:
            padded_len = 4
        body += struct.pack("<I", padded_len)
        body += raw_path + (b"\x00" * (padded_len - len(raw_path)))
        body += struct.pack("<QQ", 0, file_size)
        body += md5_bytes
        body += struct.pack("<I", 0)  # file flags
    return bytes(header + body)


def collect_runtime_files(
    work: Path,
    editor: Path,
    demo: bool,
    reuse_manifest: Path | None,
    import_overlay: Path | None,
) -> dict[str, Path]:
    """复用 Windows 发行版资源收集器，获取经校验的精简运行时文件清单。"""
    if reuse_manifest:
        if not reuse_manifest.exists():
            raise FileNotFoundError(f"指定的资源清单不存在：{reuse_manifest}")
        files: dict[str, Path] = {}
        for line in reuse_manifest.read_text(encoding="utf-8").splitlines():
            if not line.strip():
                continue
            key, src = line.split("\t", 1)
            src_path = Path(src)
            if not src_path.exists():
                raise FileNotFoundError(f"复用清单中的源文件缺失：{key} -> {src_path}")
            files[key] = src_path
        # 始终从当前工程刷新 project.godot，确保最新移动端配置（横屏/触控/ETC2）生效
        if not demo and (GAME / "project.godot").exists():
            files["project.godot"] = GAME / "project.godot"
        return files

    city_paths = work / "city-paths.txt"
    env = dict(
        os.environ,
        APPDATA=str(work / "profile/roaming"),
        LOCALAPPDATA=str(work / "profile/local"),
    )
    subprocess.run(
        [
            str(editor),
            "--headless",
            "--path",
            str(GAME),
            "--script",
            str(ROOT / "scripts/windows_city_resources.gd"),
            "--",
            str(city_paths),
            *(["demo"] if demo else []),
        ],
        check=True,
        env=env,
    )
    if not demo:
        files = bwr.collect(
            work,
            city_paths,
            include=lambda key: not key.startswith("scripts/demo/")
            and key != "config/steam_demo_scenes.json",
            import_overlay=import_overlay,
        )
    else:
        files = bwr.collect(
            work,
            bwr.demo_pinned_sources(work, city_paths),
            bwr.demo_resource_filter(),
            bwr.write_demo_project(work, 0),
            import_overlay,
            bwr.demo_overrides(work),
        )

    manifest = work / "files.tsv"
    with manifest.open("w", encoding="utf-8", newline="\n") as f:
        for k, p in sorted(files.items()):
            f.write(k + "\t" + p.as_posix() + "\n")
    return files


def build_shell_apk(
    work: Path,
    editor: Path,
    templates_dir: Path,
    android_sdk: Path,
    jdk: Path,
    keystore: Path,
    ks_alias: str,
    ks_pass: str,
    mode: str,
    arch: str,
    package_name: str,
    app_name: str,
    version_code: int,
    version_name: str,
    extra_args: str = "",
) -> Path:
    """用 Godot 4.6.2 官方导出管线生成最小 Android 壳 APK（含 Manifest、DEX、SO 与命令行参数）。"""
    stub = work / "android_stub"
    roaming = work / "stub_roaming"
    if stub.exists():
        shutil.rmtree(stub)
    stub.mkdir(parents=True, exist_ok=True)
    (roaming / "Godot").mkdir(parents=True, exist_ok=True)

    (stub / "project.godot").write_text(
        f'''config_version=5

[application]
config/name="{app_name}"
run/main_scene="res://main.tscn"

[display]
window/handheld/orientation=4

[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
textures/vram_compression/import_etc2_astc=true
''',
        encoding="utf-8",
    )
    (stub / "main.tscn").write_text(
        '[gd_scene format=3]\n\n[node name="Main" type="Node"]\n',
        encoding="utf-8",
    )

    debug_tpl = (templates_dir / "android_debug.apk").resolve().as_posix()
    release_tpl = (templates_dir / "android_release.apk").resolve().as_posix()
    arm64 = "true" if arch in ("arm64", "both") else "false"
    x86_64 = "true" if arch in ("x86_64", "both") else "false"

    (stub / "export_presets.cfg").write_text(
        f'''[preset.0]

name="Android"
platform="Android"
runnable=true
advanced_options=false
dedicated_server=false
custom_features="mobile,android"
export_filter="all_resources"
include_filter=""
exclude_filter=""
export_path="shell.apk"
patches=PackedStringArray()
encryption_include_filters=""
encryption_exclude_filters=""
encrypt_pck=false
encrypt_directory=false
script_export_mode=2

[preset.0.options]

custom_template/debug="{debug_tpl}"
custom_template/release="{release_tpl}"
keystore/release="{keystore.resolve().as_posix()}"
keystore/release_user="{ks_alias}"
keystore/release_password="{ks_pass}"
gradle_build/use_gradle_build=false
gradle_build/gradle_build_directory=""
gradle_build/android_source_template=""
gradle_build/compress_native_libraries=false
gradle_build/export_format=0
gradle_build/min_sdk=""
gradle_build/target_sdk=""
architectures/armeabi-v7a=false
architectures/arm64-v8a={arm64}
architectures/x86=false
architectures/x86_64={x86_64}
version/code={version_code}
version/name="{version_name}"
package/unique_name="{package_name}"
package/name="{app_name}"
package/signed=true
package/app_category=2
package/retain_data_on_uninstall=false
package/exclude_from_recents=false
package/show_in_android_tv=false
package/show_in_app_library=true
package/show_as_launcher_app=false
launcher_icons/main_192x192=""
launcher_icons/adaptive_foreground_432x432=""
launcher_icons/adaptive_background_432x432=""
launcher_icons/adaptive_monochrome_432x432=""
graphics/opengl_debug=false
xr_features/xr_mode=0
gesture/swipe_to_dismiss=false
screen/immersive_mode=true
screen/edge_to_edge=true
screen/support_small=true
screen/support_normal=true
screen/support_large=true
screen/support_xlarge=true
screen/background_color=Color(0, 0, 0, 1)
user_data_backup/allow=false
command_line/extra_args="{extra_args}"
apk_expansion/enable=false
apk_expansion/SALT=""
apk_expansion/public_key=""
permissions/custom_permissions=PackedStringArray()
''',
        encoding="utf-8",
    )

    ks_posix = keystore.resolve().as_posix()
    sdk_posix = android_sdk.resolve().as_posix()
    jdk_posix = jdk.resolve().as_posix()
    (roaming / "Godot" / "editor_settings-4.6.tres").write_text(
        f'''[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "{jdk_posix}"
export/android/android_sdk_path = "{sdk_posix}"
export/android/debug_keystore = "{ks_posix}"
export/android/debug_keystore_user = "{ks_alias}"
export/android/debug_keystore_pass = "{ks_pass}"
''',
        encoding="utf-8",
    )

    env = dict(
        os.environ,
        APPDATA=str(roaming),
        JAVA_HOME=str(jdk),
        ANDROID_HOME=str(android_sdk),
        PATH=str(jdk / "bin") + os.pathsep + os.environ.get("PATH", ""),
    )
    shell_apk = work / "shell.apk"
    if shell_apk.exists():
        shell_apk.unlink()
    export_flag = "--export-release" if mode == "release" else "--export-debug"
    log_path = work / "shell-export.log"
    res = subprocess.run(
        [
            str(editor),
            "--headless",
            "--log-file",
            str(log_path),
            "--path",
            str(stub),
            export_flag,
            "Android",
            str(shell_apk),
        ],
        env=env,
        timeout=180,
    )
    if res.returncode != 0 or not shell_apk.exists():
        tail = log_path.read_text(encoding="utf-8", errors="replace")[-2500:] if log_path.exists() else ""
        raise RuntimeError(f"Godot Android 壳 APK 导出失败（rc={res.returncode}）：\n{tail}")
    return shell_apk


def _write_aligned_zip_entry(
    zout: zipfile.ZipFile,
    name: str,
    data: bytes,
    compress_type: int,
    external_attr: int = 0,
) -> None:
    """写入 ZIP 条目；对 ZIP_STORED 条目按 Android 规范自动补齐 4 字节（.so 补齐 16KB）对齐。"""
    zi = zipfile.ZipInfo(name, date_time=(2026, 1, 1, 0, 0, 0))
    zi.compress_type = compress_type
    zi.external_attr = external_attr
    if compress_type == zipfile.ZIP_STORED:
        align = 16384 if name.endswith(".so") else 4
        # 必须在 writestr 写入本地文件头前根据当前文件指针计算精确数据偏移
        cur_pos = zout.fp.tell()
        header_len = 30 + len(name.encode("utf-8"))
        pad = (align - ((cur_pos + header_len) % align)) % align
        if pad:
            zi.extra = b"\x00" * pad
    zout.writestr(zi, data)


def verify_apk_alignment(apk_path: Path) -> tuple[int, int]:
    """校验 APK 内所有未压缩条目的 4 字节与 .so 16KB 页对齐情况。"""
    checked = 0
    so_checked = 0
    with apk_path.open("rb") as fp, zipfile.ZipFile(fp, "r") as zf:
        for info in zf.infolist():
            if info.compress_type != zipfile.ZIP_STORED:
                continue
            fp.seek(info.header_offset)
            lfh = fp.read(30)
            if lfh[:4] != b"PK\x03\x04":
                raise RuntimeError(f"无效本地文件头：{info.filename}")
            fname_len, extra_len = struct.unpack("<HH", lfh[26:30])
            data_offset = info.header_offset + 30 + fname_len + extra_len
            align = 16384 if info.filename.endswith(".so") else 4
            if data_offset % align != 0:
                raise RuntimeError(
                    f"条目未对齐（要求 {align}B）：{info.filename} data_offset={data_offset}"
                )
            checked += 1
            if info.filename.endswith(".so"):
                so_checked += 1
    return checked, so_checked


def assemble_apk(shell_apk: Path, files: dict[str, Path], unsigned_apk: Path) -> dict[str, int]:
    """将壳 APK 与精简资源清单合成未签名 APK（纯 ZIP32 + 原生 4B/16KB 对齐），并生成 SparsePCK 索引。"""
    if unsigned_apk.exists():
        unsigned_apk.unlink()
    sparse_entries: list[tuple[str, int, bytes]] = []
    stored_count = 0
    deflated_count = 0
    raw_asset_bytes = 0

    # Android APK / apksigner 支持纯 ZIP32 直至 4 GiB（无符号 32 位偏移），
    # 避免 Python 默认 2 GiB ZIP64_LIMIT 提前写入 ZIP64 头导致老工具拒载。
    orig_zip64_limit = zipfile.ZIP64_LIMIT
    zipfile.ZIP64_LIMIT = 0xFFFFFFFE
    try:
        with zipfile.ZipFile(shell_apk, "r") as zin, zipfile.ZipFile(
            unsigned_apk, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6, allowZip64=False
        ) as zout:
            # 1. 复制壳 APK 中的系统结构（跳过旧签名与占位 assets，仅保留 assets/_cl_）
            for info in zin.infolist():
                name = info.filename
                if name.startswith("META-INF/"):
                    continue
                if name.startswith("assets/") and name != "assets/_cl_":
                    continue
                data = zin.read(name)
                _write_aligned_zip_entry(zout, name, data, info.compress_type, info.external_attr)

            # 2. 写入全部精简游戏资源并计算 MD5
            for rel_path, src_path in sorted(files.items()):
                data = src_path.read_bytes()
                raw_asset_bytes += len(data)
                md5_digest = hashlib.md5(data).digest()
                sparse_entries.append((rel_path, len(data), md5_digest))

                suffix = Path(rel_path).suffix.lower()
                comp = zipfile.ZIP_STORED if suffix in STORED_SUFFIXES else zipfile.ZIP_DEFLATED
                if comp == zipfile.ZIP_STORED:
                    stored_count += 1
                else:
                    deflated_count += 1
                _write_aligned_zip_entry(zout, "assets/" + rel_path, data, comp)

            # 3. 写入 assets/assets.sparsepck（必须 ZIP_STORED 且 4 字节对齐）
            sparse_bytes = build_sparse_pck_bytes(sparse_entries)
            _write_aligned_zip_entry(zout, "assets/assets.sparsepck", sparse_bytes, zipfile.ZIP_STORED)
    finally:
        zipfile.ZIP64_LIMIT = orig_zip64_limit

    return {
        "assets": len(sparse_entries),
        "stored": stored_count,
        "deflated": deflated_count,
        "raw_asset_bytes": raw_asset_bytes,
        "sparsepck_bytes": len(sparse_bytes),
    }


def align_and_sign_apk(
    unsigned_apk: Path,
    aligned_apk: Path,
    final_apk: Path,
    build_tools: Path,
    jdk: Path,
    keystore: Path,
    ks_alias: str,
    ks_pass: str,
) -> str:
    """执行页对齐校验（<2GiB 额外运行 zipalign）与 apksigner v2/v3 签名及验签。"""
    zipalign = build_tools / "zipalign.exe"
    apksigner = build_tools / "apksigner.bat"
    env = dict(
        os.environ,
        JAVA_HOME=str(jdk),
        PATH=str(jdk / "bin") + os.pathsep + os.environ.get("PATH", ""),
    )

    checked, so_checked = verify_apk_alignment(unsigned_apk)
    print(f"      原生对齐校验通过：{checked} 个未压缩条目（含 {so_checked} 个 16KB 对齐 .so）", flush=True)

    sign_input = unsigned_apk
    if unsigned_apk.stat().st_size < (1 << 31) - 1024 * 1024:
        if aligned_apk.exists():
            aligned_apk.unlink()
        r_align = subprocess.run(
            [str(zipalign), "-f", "-p", "-P", "16", "4", str(unsigned_apk), str(aligned_apk)],
            capture_output=True,
            text=True,
        )
        if r_align.returncode != 0:
            subprocess.run(
                [str(zipalign), "-f", "-p", "4", str(unsigned_apk), str(aligned_apk)],
                check=True,
            )
        sign_input = aligned_apk

    if final_apk.exists():
        final_apk.unlink()
    subprocess.run(
        [
            str(apksigner),
            "sign",
            "--ks",
            str(keystore),
            "--ks-key-alias",
            ks_alias,
            "--ks-pass",
            f"pass:{ks_pass}",
            "--key-pass",
            f"pass:{ks_pass}",
            "--v1-signing-enabled",
            "false",
            "--v2-signing-enabled",
            "true",
            "--v3-signing-enabled",
            "true",
            "--out",
            str(final_apk),
            str(sign_input),
        ],
        env=env,
        check=True,
    )

    verify = subprocess.run(
        [str(apksigner), "verify", "--verbose", str(final_apk)],
        env=env,
        capture_output=True,
        text=True,
        check=True,
    )
    final_checked, final_so = verify_apk_alignment(final_apk)
    print(f"      签后对齐复核通过：{final_checked} 个未压缩条目（含 {final_so} 个 16KB 对齐 .so）", flush=True)
    if final_apk.stat().st_size < (1 << 31) - 1024 * 1024:
        subprocess.run([str(zipalign), "-c", "-p", "4", str(final_apk)], check=True)
    return verify.stdout.strip()


def build_compact_pck(work: Path, editor: Path, files: dict[str, Path], target_pck: Path) -> Path:
    """复用 Windows 发行版紧凑去重压缩管线生成移动端外置 YunYing.pck（含 GDDL zstd 压缩与校验）。"""
    pck_work = work / "pck_packer"
    pck_work.mkdir(parents=True, exist_ok=True)
    (pck_work / "project.godot").write_text("config_version=5\n", encoding="utf-8")
    manifest = pck_work / "files.tsv"
    with manifest.open("w", encoding="utf-8", newline="\n") as f:
        for k, p in sorted(files.items()):
            f.write(k + "\t" + p.as_posix() + "\n")
    raw_pck = pck_work / "raw.pck"
    if raw_pck.exists():
        raw_pck.unlink()
    subprocess.run(
        [
            str(editor),
            "--headless",
            "--path",
            str(pck_work),
            "--script",
            str(ROOT / "scripts" / "pack_windows_runtime.gd"),
            "--",
            str(manifest),
            str(raw_pck),
        ],
        check=True,
    )
    checksums = pck_work / "checksums.tsv"
    if target_pck.exists():
        target_pck.unlink()
    compact_pack(raw_pck, target_pck, checksums)
    raw_pck.unlink()
    return target_pck


def build_split_loader_files(
    work: Path,
    device_pck_path: str,
    stem: str,
    files: dict[str, Path],
) -> dict[str, Path]:
    """生成 --split-pck 轻量 APK 所需的极简启动文件（总计 < 400 KiB），首位 Autoload 挂载外置 PCK。"""
    loader_dir = work / "split_loader"
    if loader_dir.exists():
        shutil.rmtree(loader_dir)
    loader_dir.mkdir(parents=True, exist_ok=True)

    proj_src = (GAME / "project.godot").read_text(encoding="utf-8")
    marker = "[autoload]\n"
    if marker not in proj_src:
        raise RuntimeError("game/project.godot 缺少 [autoload] 段，无法注入 AndroidPackLoader")
    patched_proj = proj_src.replace(
        marker,
        '[autoload]\n\nAndroidPackLoader="*res://android_pack_loader.gd"\n',
        1,
    )
    patched_proj_path = loader_dir / "project.godot"
    patched_proj_path.write_text(patched_proj, encoding="utf-8")

    loader_gd = loader_dir / "android_pack_loader.gd"
    loader_gd.write_text(
        f'''extends Node

const PRIMARY_PCK := "{device_pck_path}"
const FALLBACK_NAME := "{stem}.pck"


func _init() -> void:
\tvar candidates := PackedStringArray([
\t\tOS.get_user_data_dir().path_join(FALLBACK_NAME),
\t\tPRIMARY_PCK,
\t])
\tfor p in candidates:
\t\tif FileAccess.file_exists(p):
\t\t\t# replace_files=false 允许轻量启动器内嵌的热修脚本优先于外置 PCK 生效
\t\t\tvar ok := ProjectSettings.load_resource_pack(p, false)
\t\t\tprint("[AndroidPackLoader] mount=", p, " ok=", ok)
\t\t\tif ok:
\t\t\t\treturn
\tpush_error("[AndroidPackLoader] 未找到外置资源包：" + FALLBACK_NAME)
''',
        encoding="utf-8",
    )

    # 必须复用经 build_windows_release 过滤后的干净 global_script_class_cache.cfg，
    # 严禁直接使用未过滤的开发态 cache（其中可能指向已剔除的 backup 备份脚本导致解析黑屏）。
    clean_class_cache = files.get(".godot/global_script_class_cache.cfg", GAME / ".godot" / "global_script_class_cache.cfg")
    clean_uid_cache = files.get(".godot/uid_cache.bin", GAME / ".godot" / "uid_cache.bin")

    hotfix_scripts = [
        "build/world_coast_20261031h_system02/world_contract_dispatch03.gd",
        "build/sect_completion_20261030a_system01/sect_field.gd",
        "scripts/autoload/sect_game_state.gd",
        "scripts/field/field_walkable_controller.gd",
        "scripts/field/altar_confrontation.gd",
        "scripts/life_skills/crafting_panel.gd",
        "scripts/ui/mobile_wuxia_icons.gd",
        "scripts/ui/mobile_virtual_joystick.gd",
        "scripts/ui/field_primary_hud.gd",
        "scripts/ui/field_menu_runtime.gd",
        "scripts/ui/linxi_controls_guide.gd",
        "scripts/ui/character_panel.gd",
        "scripts/ui/equipment_tooltip_button.gd",
        "scripts/ui/inventory_panel.gd",
        "scripts/ui/life_skills_journal.gd",
        "scripts/ui/quest_panel.gd",
        "scripts/ui/world_map_panel.gd",
        "scripts/ui/alliance_ending_reel.gd",
        "scripts/drafts/desert_town_20261029d/town_controller.gd",
        "scripts/drafts/huashan_map_20261029m/controller.gd",
        "scripts/drafts/miao_building_variety_20261029h/town_controller.gd",
        "scripts/drafts/miao_terrain_20261029i/town_controller.gd",
        "scripts/drafts/redrock_luoyang_standard_20261028b/town_controller.gd",
        "scripts/drafts/sect_maps_20261029k/controller.gd",
        "scripts/drafts/town_layout_20261029r/redrock_controller.gd",
    ]
    loader_files: dict[str, Path] = {
        "project.godot": patched_proj_path,
        "android_pack_loader.gd": loader_gd,
        ".godot/global_script_class_cache.cfg": clean_class_cache,
        ".godot/uid_cache.bin": clean_uid_cache,
        "default_bus_layout.tres": GAME / "default_bus_layout.tres",
    }
    for rel in hotfix_scripts:
        loader_files[rel] = GAME / rel
    return loader_files


def main() -> None:
    parser = argparse.ArgumentParser(description="构建《云影侠传》精简版 Android APK")
    parser.add_argument("--work", required=True, type=Path, help="独立临时工作目录（须位于 G:/YunYing-QA/ 下）")
    parser.add_argument("--output", required=True, type=Path, help="APK 输出目录（须位于 G:/YunYing-QA/ 下）")
    parser.add_argument("--editor", type=Path, default=find_default_editor())
    parser.add_argument("--templates-dir", type=Path, default=find_default_templates_dir())
    parser.add_argument("--android-sdk", type=Path, default=find_default_android_sdk())
    parser.add_argument("--jdk", type=Path, default=find_default_jdk())
    parser.add_argument("--keystore", type=Path, default=Path.home() / ".android" / "debug.keystore")
    parser.add_argument("--ks-alias", default="androiddebugkey")
    parser.add_argument("--ks-pass", default="android")
    parser.add_argument("--mode", choices=["debug", "release"], default="debug")
    parser.add_argument("--arch", choices=["arm64", "x86_64", "both"], default="arm64")
    parser.add_argument("--demo", action="store_true", help="仅打包前两章试玩版精简资源")
    parser.add_argument(
        "--split-pck",
        action="store_true",
        help="拆分为轻量 APK（~25 MiB）+ 外置紧凑 YunYing.pck（用于 ADB 私有目录快速迭代）",
    )
    parser.add_argument(
        "--single-slim",
        action="store_true",
        help="单文件完整版模式：剥离 PC 独占纹理(.bptc/.s3tc)、开发预览图与已有 .ctex 的冗余原始 PNG/JPG/WAV",
    )
    parser.add_argument(
        "--trial-gate",
        action="store_true",
        help="启用海外商店前两章免费试玩锁（通关第2章弹出 Google Play 买断解锁页；开发包默认关闭）",
    )
    parser.add_argument("--package-name", default="")
    parser.add_argument("--app-name", default="")
    parser.add_argument("--version-code", type=int, default=1)
    parser.add_argument("--version-name", default="0.4.0")
    parser.add_argument("--reuse-manifest", type=Path, default=None, help="复用已有 files.tsv 跳过资源扫描")
    parser.add_argument("--import-overlay", type=Path, default=None)
    parser.add_argument("--list-only", action="store_true")
    a = parser.parse_args()

    a.work = a.work.resolve()
    a.output = a.output.resolve()
    if a.work == a.output:
        parser.error("--work 与 --output 必须为不同目录。")
    a.work.mkdir(parents=True, exist_ok=True)
    a.output.mkdir(parents=True, exist_ok=True)

    pkg = a.package_name or (
        "com.yunyingstudio.yunyingxiazhuan.demo" if a.demo else "com.yunyingstudio.yunyingxiazhuan"
    )
    app_name = a.app_name or ("云影侠传 试玩版" if a.demo else "云影侠传")

    print(f"[1/4] 收集精简运行时资源（demo={a.demo}, split_pck={a.split_pck}, single_slim={a.single_slim}）...", flush=True)
    files = collect_runtime_files(a.work, a.editor, a.demo, a.reuse_manifest, a.import_overlay)
    # Android 设备仅使用 .astc.ctex / .etc2.ctex 与通用 .ctex；始终剔除桌面专属 .bptc.ctex / .s3tc.ctex
    pc_tex_stripped = 0
    pc_tex_bytes = 0
    for k in list(files.keys()):
        low = k.lower()
        if low.endswith(".bptc.ctex") or low.endswith(".s3tc.ctex"):
            pc_tex_bytes += files[k].stat().st_size
            del files[k]
            pc_tex_stripped += 1
    if pc_tex_stripped:
        print(
            f"      [Android 瘦身] 剔除 {pc_tex_stripped} 个桌面独占纹理(.bptc/.s3tc)（无损节省 {pc_tex_bytes / (1024**2):.1f} MiB）",
            flush=True,
        )

    # 始终补齐最新海外版与移动端热修脚本，避免复用旧 files.tsv 时漏掉新文件
    for rel in [
        "data/i18n/zh_s2t_map.json",
        "data/i18n/overseas_additions.csv",
        "scripts/platform/overseas_unlock_manager.gd",
        "scripts/ui/full_game_unlock_dialog.gd",
        "scripts/autoload/platform_bridge.gd",
        "scripts/autoload/scene_router.gd",
        "scripts/autoload/gm_console.gd",
        "scripts/autoload/localization_manager.gd",
        "scripts/autoload/settings_manager.gd",
        "build/world_coast_20261031h_system02/world_contract_dispatch03.gd",
        "build/sect_completion_20261030a_system01/sect_field.gd",
        "scripts/autoload/sect_game_state.gd",
        "scripts/field/field_walkable_controller.gd",
        "scripts/field/altar_confrontation.gd",
        "scripts/life_skills/crafting_panel.gd",
        "scripts/ui/mobile_wuxia_icons.gd",
        "scripts/ui/mobile_virtual_joystick.gd",
        "scripts/ui/field_primary_hud.gd",
        "scripts/ui/field_menu_runtime.gd",
        "scripts/ui/linxi_controls_guide.gd",
        "scripts/ui/character_panel.gd",
        "scripts/ui/equipment_tooltip_button.gd",
        "scripts/ui/inventory_panel.gd",
        "scripts/ui/life_skills_journal.gd",
        "scripts/ui/quest_panel.gd",
        "scripts/ui/world_map_panel.gd",
        "scripts/ui/alliance_ending_reel.gd",
        "scripts/drafts/desert_town_20261029d/town_controller.gd",
        "scripts/drafts/huashan_map_20261029m/controller.gd",
        "scripts/drafts/miao_building_variety_20261029h/town_controller.gd",
        "scripts/drafts/miao_terrain_20261029i/town_controller.gd",
        "scripts/drafts/redrock_luoyang_standard_20261028b/town_controller.gd",
        "scripts/drafts/sect_maps_20261029k/controller.gd",
        "scripts/drafts/town_layout_20261029r/redrock_controller.gd",
    ]:
        src_p = GAME / rel
        if src_p.exists():
            files[rel] = src_p

    if a.single_slim:
        stripped = 0
        stripped_bytes = 0
        # 纯开发期验收/对比大图，运行期绝不渲染，安全剔除
        dev_only_tokens = (
            "ground_off_raw.png",
            "ground_on_raw.png",
            "_original_camera.png",
            "_camera_ground_plate.png",
            "_halfscale.png",
            "ordinary_docks_spacing_",
            "luoyang_modular_v1/",
            "luoyang_modular_v2/",
            "world_farmland_patch_v2_20261015/overview.png",
        )
        for k in list(files.keys()):
            low = k.lower()
            # 1) 剔除开发期对比/预览原图及对应的 .ctex
            if any(tok in low for tok in dev_only_tokens):
                stripped_bytes += files[k].stat().st_size
                del files[k]
                stripped += 1
                continue
            # 2) 剔除已有 .import/.ctex/.sample 的冗余源文件 (.png/.jpg/.jpeg/.wav)
            if (k + ".import") not in files:
                continue
            if low.endswith(".png"):
                if ("moat" in low) or ("bridge_stone_northsouth" in low) or low.endswith("/overview.png"):
                    continue
                if ("luoyang" in low) and ("proposal" not in low) and ("/source/" not in low):
                    continue
                stripped_bytes += files[k].stat().st_size
                del files[k]
                stripped += 1
            elif low.endswith((".jpg", ".jpeg", ".wav")):
                stripped_bytes += files[k].stat().st_size
                del files[k]
                stripped += 1
        print(
            f"      [--single-slim] 剥离 {stripped} 个开发冗余图与已导入源文件（无损节省 {stripped_bytes / (1024**2):.1f} MiB）",
            flush=True,
        )

    # 若指定 --trial-gate，生成开启海外前两章免费试玩锁的临时 project.godot（不污染源码目录）
    if a.trial_gate and "project.godot" in files:
        pg_text = files["project.godot"].read_text(encoding="utf-8")
        if "[yunying]" in pg_text:
            pg_text = pg_text.replace(
                "overseas/trial_gate_enabled=false",
                "overseas/trial_gate_enabled=true",
            )
            if "overseas/trial_gate_enabled=" not in pg_text:
                pg_text += "\noverseas/trial_gate_enabled=true\n"
        else:
            pg_text += "\n[yunying]\n\noverseas/trial_gate_enabled=true\n"
        patched_pg = a.work / "project_overseas_trial.godot"
        patched_pg.write_text(pg_text, encoding="utf-8", newline="\n")
        files["project.godot"] = patched_pg
        print("      [--trial-gate] 已开启海外商店前两章试玩锁 + Google Play 买断解锁门控", flush=True)
    sizes = collections.Counter()
    for k, p in files.items():
        sizes[k.partition("/")[0]] += p.stat().st_size
    total_raw = sum(sizes.values())
    print(
        f"      共 {len(files)} 个文件，原始体积 {total_raw / (1024**2):.1f} MiB：{dict(sizes)}",
        flush=True,
    )
    if a.list_only:
        return

    stem = "YunYingDemo" if a.demo else "YunYing"
    device_pck_path = f"/storage/emulated/0/Android/data/{pkg}/files/{stem}.pck"

    print(f"[2/4] 生成 Godot 4.6.2 Android 壳 APK（mode={a.mode}, arch={a.arch}, pkg={pkg}）...", flush=True)
    shell_apk = build_shell_apk(
        a.work,
        a.editor,
        a.templates_dir,
        a.android_sdk,
        a.jdk,
        a.keystore,
        a.ks_alias,
        a.ks_pass,
        a.mode,
        a.arch,
        pkg,
        app_name,
        a.version_code,
        a.version_name,
        extra_args="",
    )
    print(f"      壳 APK 就绪：{shell_apk}（{shell_apk.stat().st_size / (1024**2):.1f} MiB）", flush=True)

    build_tools = find_build_tools_dir(a.android_sdk)
    if a.split_pck:
        final_pck = a.output / f"{stem}.pck"
        if a.reuse_manifest and final_pck.exists() and final_pck.stat().st_size > 100 * 1024 * 1024:
            print(
                f"[3/4] 复用已有紧凑外置资源包：{final_pck}（{final_pck.stat().st_size / (1024**2):.1f} MiB）",
                flush=True,
            )
        else:
            print(f"[3/4] 打包紧凑去重外置资源包 {stem}.pck ...", flush=True)
            build_compact_pck(a.work, a.editor, files, final_pck)
            print(
                f"      外置资源包就绪：{final_pck}（{final_pck.stat().st_size / (1024**2):.1f} MiB）",
                flush=True,
            )
        print("[4/4] 合成轻量启动器 APK（含首位 Autoload 挂载脚本）并执行 zipalign + v2/v3 签名...", flush=True)
        loader_files = build_split_loader_files(a.work, device_pck_path, stem, files)
        unsigned_apk = a.work / "unsigned-split.apk"
        aligned_apk = a.work / "aligned-split.apk"
        assemble_apk(shell_apk, loader_files, unsigned_apk)
        final_apk = a.output / f"{stem}-Android-{a.arch}-split-{a.mode}.apk"
        verify_out = align_and_sign_apk(
            unsigned_apk,
            aligned_apk,
            final_apk,
            build_tools,
            a.jdk,
            a.keystore,
            a.ks_alias,
            a.ks_pass,
        )
        for tmp in (unsigned_apk, aligned_apk):
            if tmp.exists():
                tmp.unlink()
        print("\nANDROID_APK_BUILD:PASS", flush=True)
        print(f"APK: {final_apk} ({final_apk.stat().st_size / (1024**2):.1f} MiB)", flush=True)
        print(f"PCK: {final_pck} ({final_pck.stat().st_size / (1024**2):.1f} MiB)", flush=True)
        print(f"DEVICE_PCK_TARGET: {device_pck_path}", flush=True)
        print(f"PACKAGE: {pkg} ({app_name} v{a.version_name} code={a.version_code})", flush=True)
        print("APKSIGNER_VERIFY:\n" + verify_out, flush=True)
        return

    print("[3/4] 合成精简资源与 assets.sparsepck 索引...", flush=True)
    unsigned_apk = a.work / "unsigned.apk"
    aligned_apk = a.work / "aligned.apk"
    stats = assemble_apk(shell_apk, files, unsigned_apk)
    print(
        f"      已写入 {stats['assets']} 个资源（stored={stats['stored']}, deflated={stats['deflated']}, "
        f"sparsepck={stats['sparsepck_bytes'] / 1024:.1f} KiB）-> 未签名包 {unsigned_apk.stat().st_size / (1024**2):.1f} MiB",
        flush=True,
    )

    print("[4/4] 执行 16KB 页对齐（zipalign）与 APK v2/v3 签名验签...", flush=True)
    final_apk = a.output / f"{stem}-Android-{a.arch}-{a.mode}.apk"
    verify_out = align_and_sign_apk(
        unsigned_apk,
        aligned_apk,
        final_apk,
        build_tools,
        a.jdk,
        a.keystore,
        a.ks_alias,
        a.ks_pass,
    )
    # 清理大体积中间产物
    for tmp in (unsigned_apk, aligned_apk):
        if tmp.exists():
            tmp.unlink()

    print("\nANDROID_APK_BUILD:PASS", flush=True)
    print(f"APK: {final_apk}", flush=True)
    print(f"SIZE: {final_apk.stat().st_size:,} bytes ({final_apk.stat().st_size / (1024**2):.1f} MiB)", flush=True)
    print(f"PACKAGE: {pkg} ({app_name} v{a.version_name} code={a.version_code})", flush=True)
    print("APKSIGNER_VERIFY:\n" + verify_out, flush=True)


if __name__ == "__main__":
    main()
