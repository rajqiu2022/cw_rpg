"""Add the optional Windows x64 Steam runtime to a built YunYing package."""
import argparse
import hashlib
import zipfile
from pathlib import Path


ARCHIVE_SHA256 = "d4358888959a03f4df0c71aafbcdca8f34b8cb9d4522aa5c8454f0e9e3debbf7"
LIBRARY = "libgodotsteam.windows.template_release.x86_64.dll"
DESCRIPTOR = f'''[configuration]
entry_symbol = "godotsteam_init"
compatibility_minimum = "4.4"

[libraries]
windows.x86_64 = "{LIBRARY}"

[dependencies]
windows.x86_64 = {{ "steam_api64.dll": "" }}
'''


def stage(package, archive, app_id):
    if app_id is not None and (not 0 < app_id < 2**32 or app_id == 480):
        raise ValueError("Use this game's assigned Steam App ID")
    if not all((package / name).is_file() for name in ("YunYing.exe", "YunYing.pck")):
        raise ValueError("Select an existing Windows x64 release directory")
    if hashlib.sha256(archive.read_bytes()).hexdigest() != ARCHIVE_SHA256:
        raise ValueError("Expected the upstream GodotSteam v4.24-gde plugin archive")
    runtime = package / "steam_runtime"
    if app_id is None and (runtime / "release.cfg").exists():
        raise ValueError("This directory is already configured for Steam")
    runtime.mkdir(exist_ok=True)
    with zipfile.ZipFile(archive) as plugin:
        for name in (LIBRARY, "steam_api64.dll"):
            (runtime / name).write_bytes(plugin.read("addons/godotsteam/win64/" + name))
        (runtime / "LICENSE.md").write_bytes(plugin.read("addons/godotsteam/license.md"))
    (runtime / "godotsteam.gdextension").write_text(DESCRIPTOR, encoding="utf-8")
    if app_id is None:
        (runtime / "release.cfg.example").write_text("[steam]\napp_id=0\n", encoding="utf-8")
    else:
        (runtime / "release.cfg").write_text(f"[steam]\napp_id={app_id}\n", encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--package", type=Path, required=True)
    parser.add_argument("--godotsteam-zip", type=Path, required=True)
    parser.add_argument("--app-id", type=int, help="Omit to stage the DLLs for an offline preview")
    args = parser.parse_args()
    stage(args.package, args.godotsteam_zip, args.app_id)
