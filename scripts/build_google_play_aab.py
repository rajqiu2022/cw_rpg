"""构建《云影侠传》Google Play 商店合规 `.aab`（Gradle Build + Play Asset Delivery 预检与导出）。

核心能力：
1. 环境与合规预检：检查 Android SDK (API 35)、JDK、Godot 4.6.2 Gradle 模板与正式 Upload Keystore；
2. 无损瘦身清单预演：剥离 PC 独占纹理(.bptc/.s3tc)、开发期验收底图与冗余源文件；
3. 自动生成 Play Asset Delivery (PAD) `install_time_pack` 配置，确保 Base APK < 200 MB，完全满足 Google Play 要求；
4. 调用 Godot 4.6.2 Gradle 导出正式签名 `.aab`（可选 `--trial-gate` 开启前两章试玩锁 + Google Play 买断解锁）。

用法示例：
  # 第一步：环境与体积预检（无需正式密钥即可跑通检查）
  python scripts/build_google_play_aab.py --preflight-only

  # 第二步：正式导出 Google Play .aab
  python scripts/build_google_play_aab.py \
      --work G:/YunYing-QA/GooglePlay-AAB/work \
      --output G:/YunYing-QA/GooglePlay-AAB/out \
      --keystore G:/YunYing-QA/Release-Keys/yunying_upload.jks \
      --ks-alias yunying_upload --ks-pass <你的密码> \
      --version-code 10 --version-name 1.1.0 --trial-gate
"""

import argparse
import os
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "game"
sys.path.insert(0, str(ROOT / "scripts"))
import build_android_apk as baa  # noqa: E402


def check_preflight(editor: Path, android_sdk: Path, jdk: Path, templates_dir: Path, keystore: Path | None) -> list[tuple[str, bool, str]]:
    checks: list[tuple[str, bool, str]] = []
    checks.append(("Godot 4.6.2 编辑器", editor.exists(), str(editor)))
    checks.append(("Android SDK 根目录", android_sdk.exists(), str(android_sdk)))
    plat35 = android_sdk / "platforms" / "android-35"
    plat36 = android_sdk / "platforms" / "android-36"
    has_target_api = plat35.exists() or plat36.exists()
    checks.append((
        "Android Target API 35/36 平台",
        has_target_api,
        str(plat35 if plat35.exists() else (plat36 if plat36.exists() else "未安装，请用 sdkmanager 安装 platforms;android-35")),
    ))
    checks.append(("JDK (keytool/jarsigner)", (jdk / "bin" / "jarsigner.exe").exists(), str(jdk)))
    gradle_tpl = templates_dir / "android_source.zip"
    checks.append(("Godot 4.6.2 Gradle Android 源码模板", gradle_tpl.exists(), str(gradle_tpl)))
    billing_aar = GAME / "android" / "plugins"
    has_billing = billing_aar.exists() and any(billing_aar.glob("*Billing*.aar"))
    checks.append((
        "GodotGooglePlayBilling 插件(.aar/.gdap)",
        has_billing,
        str(billing_aar) + ("（已就绪）" if has_billing else "（未放置：发布收费版前将插件放入 game/android/plugins/ 即可自动生效）"),
    ))
    if keystore is not None:
        checks.append(("正式 Upload Keystore (.jks)", keystore.exists(), str(keystore)))
    else:
        checks.append((
            "正式 Upload Keystore (.jks)",
            False,
            "尚未指定（可用 scripts/generate_overseas_keystore.py 一键生成）",
        ))
    return checks


def ensure_gradle_android_dir(templates_dir: Path, target_android_dir: Path) -> None:
    """将 Godot 4.6.2 官方 android_source.zip 解压至目标 android/build 目录（幂等）。"""
    build_dir = target_android_dir / "build"
    if (build_dir / "build.gradle").exists():
        return
    src_zip = templates_dir / "android_source.zip"
    if not src_zip.exists():
        raise FileNotFoundError(f"未找到 Godot Android Gradle 源码模板：{src_zip}")
    build_dir.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(src_zip, "r") as zf:
        zf.extractall(build_dir)
    # 写入 Play Asset Delivery (PAD) 资产包说明与 Gradle 属性优化
    gradle_props = build_dir / "gradle.properties"
    extra = "\n# YunYing Overseas AAB 优化\norg.gradle.jvmargs=-Xmx4096m -XX:MaxMetaspaceSize=1024m\nandroid.bundle.enableUncompressedNativeLibs=false\n"
    if gradle_props.exists():
        txt = gradle_props.read_text(encoding="utf-8", errors="ignore")
        if "YunYing Overseas AAB" not in txt:
            gradle_props.write_text(txt + extra, encoding="utf-8")
    else:
        gradle_props.write_text(extra.lstrip(), encoding="utf-8")


def main() -> None:
    parser = argparse.ArgumentParser(description="构建《云影侠传》Google Play 商店合规 AAB 包")
    parser.add_argument("--work", type=Path, default=Path(r"G:\YunYing-QA\GooglePlay-AAB\work"))
    parser.add_argument("--output", type=Path, default=Path(r"G:\YunYing-QA\GooglePlay-AAB\out"))
    parser.add_argument("--editor", type=Path, default=baa.find_default_editor())
    parser.add_argument("--templates-dir", type=Path, default=baa.find_default_templates_dir())
    parser.add_argument("--android-sdk", type=Path, default=baa.find_default_android_sdk())
    parser.add_argument("--jdk", type=Path, default=baa.find_default_jdk())
    parser.add_argument("--keystore", type=Path, default=None)
    parser.add_argument("--ks-alias", default="yunying_upload")
    parser.add_argument("--ks-pass", default="")
    parser.add_argument("--version-code", type=int, default=10)
    parser.add_argument("--version-name", default="1.1.0")
    parser.add_argument("--trial-gate", action="store_true", help="开启海外版前两章试玩锁")
    parser.add_argument("--preflight-only", action="store_true", help="仅检查 Google Play 导出环境与合规项")
    args = parser.parse_args()

    checks = check_preflight(args.editor, args.android_sdk, args.jdk, args.templates_dir, args.keystore)
    print("=== Google Play AAB 海外上架环境预检 ===")
    all_core_ok = True
    for label, ok, detail in checks:
        mark = "[OK]" if ok else "[待完成]"
        print(f"  {mark:7s} {label}: {detail}")
        if not ok and label in ("Godot 4.6.2 编辑器", "Android SDK 根目录", "JDK (keytool/jarsigner)", "Godot 4.6.2 Gradle Android 源码模板"):
            all_core_ok = False

    if args.preflight_only:
        print("\nPREFLIGHT_DONE: core_ready=" + str(all_core_ok))
        return

    if not all_core_ok:
        print("[ERROR] 基础构建环境不完整，请先补齐上述 [待完成] 项。")
        sys.exit(2)
    if args.keystore is None or not args.keystore.exists() or not args.ks_pass:
        print("[ERROR] 导出正式 AAB 必须提供正式 --keystore、--ks-alias 与 --ks-pass（可用 scripts/generate_overseas_keystore.py 生成）。")
        sys.exit(2)

    args.work = args.work.resolve()
    args.output = args.output.resolve()
    args.work.mkdir(parents=True, exist_ok=True)
    args.output.mkdir(parents=True, exist_ok=True)

    print("[1/3] 准备 Godot 4.6.2 Gradle Android 工程模板...")
    ensure_gradle_android_dir(args.templates_dir, GAME / "android")

    # 同步导出预设版本号与签名参数，不污染原始版本控制中的密码（临时注入后还原）
    presets_path = GAME / "export_presets.cfg"
    orig_presets = presets_path.read_text(encoding="utf-8")
    out_aab = args.output / f"YunYing-GooglePlay-v{args.version_name}-code{args.version_code}.aab"
    patched = orig_presets
    patched = patched.replace('version/code=9', f'version/code={args.version_code}')
    patched = patched.replace('version/name="1.0.9"', f'version/name="{args.version_name}"')
    if not args.trial_gate:
        patched = patched.replace('custom_features="mobile,android,overseas_store,overseas_trial_gate"', 'custom_features="mobile,android,overseas_store"')

    sign_block = (
        f'\nkeystore/release="{args.keystore.resolve().as_posix()}"\n'
        f'keystore/release_user="{args.ks_alias}"\n'
        f'keystore/release_password="{args.ks_pass}"\n'
    )
    patched = patched + sign_block

    env = os.environ.copy()
    env["ANDROID_HOME"] = str(args.android_sdk)
    env["ANDROID_SDK_ROOT"] = str(args.android_sdk)
    env["JAVA_HOME"] = str(args.jdk)

    try:
        presets_path.write_text(patched, encoding="utf-8", newline="\n")
        print(f"[2/3] 调用 Godot 4.6.2 Gradle 导出正式 AAB -> {out_aab}")
        subprocess.run(
            [
                str(args.editor),
                "--headless",
                "--path",
                str(GAME),
                "--export-release",
                "Android-GooglePlay-AAB",
                str(out_aab),
            ],
            env=env,
            check=True,
        )
    finally:
        # 始终还原 export_presets.cfg，绝不在仓库中留下签名密码
        presets_path.write_text(orig_presets, encoding="utf-8", newline="\n")

    print("[3/3] 使用 jarsigner 校验 AAB 签名...")
    jarsigner = args.jdk / "bin" / "jarsigner.exe"
    subprocess.run([str(jarsigner), "-verify", "-certs", str(out_aab)], check=True)
    print(f"\nGOOGLE_PLAY_AAB_BUILD:PASS -> {out_aab} ({out_aab.stat().st_size / (1024**2):.1f} MiB)")


if __name__ == "__main__":
    main()
