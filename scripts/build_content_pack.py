"""资料片 DLC 与动态热更补丁 PCK 打包工具（配套 ContentPackManager 分层挂载）。

输出文件：
  - <out_dir>/<id>.pck
  - <out_dir>/<id>.manifest.json（包含真实 SHA-256、字节数、版本号、可选 steam_dlc_app_id）

示例（遵循测试包统一落盘 G:/YunYing-QA/ 规范）：
  python scripts/build_content_pack.py --kind patch --id patch_001 --version 0.4.1 ^
      --source-dir G:/YunYing-QA/patch_001_src --out-dir G:/YunYing-QA/patches
"""

import argparse
import hashlib
import json
import os
import subprocess
import tempfile

DEFAULT_GODOT = r"F:\文件下载\编程工具\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe"
GAME_ROOT = r"f:\Code\RPG_GAME\game"


def sha256_file(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--kind", choices=["dlc", "patch"], required=True)
    ap.add_argument("--id", required=True, help="包 ID，例如 dlc_east_exp 或 patch_001")
    ap.add_argument("--version", default="1.0.0")
    ap.add_argument("--steam-dlc-app-id", type=int, default=0)
    ap.add_argument("--source-dir", required=True, help="待打包目录（内部按 res:// 相对路径组织，如 scripts/... data/...）")
    ap.add_argument("--out-dir", required=True, help="输出目录（建议放在 G:/YunYing-QA/ 下）")
    ap.add_argument("--godot", default=DEFAULT_GODOT)
    args = ap.parse_args()

    src_dir = os.path.abspath(args.source_dir)
    out_dir = os.path.abspath(args.out_dir)
    os.makedirs(out_dir, exist_ok=True)

    files: list[tuple[str, str]] = []
    for root, _, fnames in os.walk(src_dir):
        for fn in sorted(fnames):
            abs_p = os.path.join(root, fn)
            rel = os.path.relpath(abs_p, src_dir).replace("\\", "/")
            files.append((f"res://{rel}", abs_p))
    if not files:
        raise SystemExit(f"ERROR: No files found in {src_dir}")

    pck_path = os.path.join(out_dir, f"{args.id}.pck")
    gd_lines = [
        "extends SceneTree",
        "func _initialize() -> void:",
        "\tvar packer := PCKPacker.new()",
        f'\tvar err := packer.pck_start("{pck_path.replace(os.sep, "/")}")',
        "\tif err != OK: push_error('pck_start failed'); quit(1); return",
    ]
    for res_p, abs_p in files:
        gd_lines.append(f'\tpacker.add_file("{res_p}", "{abs_p.replace(os.sep, "/")}")')
    gd_lines += [
        "\tpacker.flush(false)",
        '\tprint("PACK_OK")',
        "\tquit(0)",
    ]

    with tempfile.NamedTemporaryFile("w", suffix=".gd", delete=False, encoding="utf-8") as tf:
        tf.write("\n".join(gd_lines))
        gd_path = tf.name

    try:
        res = subprocess.run(
            [args.godot, "--headless", "--path", GAME_ROOT, "--script", gd_path],
            capture_output=True,
            text=True,
        )
        if res.returncode != 0 or not os.path.isfile(pck_path):
            raise SystemExit(f"Pack failed:\n{res.stdout}\n{res.stderr}")
    finally:
        if os.path.exists(gd_path):
            os.remove(gd_path)

    manifest = {
        "schema": "YUNYING_CONTENT_PACK_V1",
        "kind": args.kind,
        "id": args.id,
        "version": args.version,
        "steam_dlc_app_id": args.steam_dlc_app_id,
        "file": f"{args.id}.pck",
        "bytes": os.path.getsize(pck_path),
        "sha256": sha256_file(pck_path),
        "file_count": len(files),
        "entries": [res_p for res_p, _ in files],
    }
    manifest_path = os.path.join(out_dir, f"{args.id}.manifest.json")
    with open(manifest_path, "w", encoding="utf-8", newline="\n") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=2)
    print(f"Built {args.kind} pack: {pck_path} ({manifest['bytes']} bytes, {len(files)} files)")
    print(f"Manifest: {manifest_path} (sha256={manifest['sha256'][:16]}...)")


if __name__ == "__main__":
    main()
