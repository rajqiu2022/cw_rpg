"""生成《云影侠传》海外发行专用正式 Upload Keystore（Google Play / TapTap International）。

用法示例：
  python scripts/generate_overseas_keystore.py --output G:/YunYing-QA/Release-Keys/yunying_upload.jks --store-pass <你的强密码>
"""

import argparse
import os
import subprocess
import sys
from pathlib import Path


def find_keytool() -> Path:
    env_java = os.environ.get("JAVA_HOME")
    if env_java:
        p = Path(env_java) / "bin" / "keytool.exe"
        if p.exists():
            return p
    jdks = Path.home() / ".jdks"
    if jdks.exists():
        for child in sorted(jdks.iterdir(), reverse=True):
            p = child / "bin" / "keytool.exe"
            if p.exists():
                return p
    return Path("keytool")


def main() -> None:
    parser = argparse.ArgumentParser(description="生成海外商店正式发布签名密钥（RSA 2048, 25年有效期）")
    parser.add_argument(
        "--output",
        type=Path,
        default=Path(r"G:\YunYing-QA\Release-Keys\yunying_upload.jks"),
        help="输出密钥文件路径（切勿提交到 Git！）",
    )
    parser.add_argument("--alias", default="yunying_upload", help="密钥别名")
    parser.add_argument("--store-pass", required=True, help="Keystore 密码（至少 6 位，务必妥善离线备份）")
    parser.add_argument("--cn", default="YunYing Studio", help="证书 Common Name / 工作室名")
    parser.add_argument("--org", default="YunYing Studio", help="组织名")
    parser.add_argument("--country", default="HK", help="国家/地区代码（如 HK / SG / US / CN）")
    args = parser.parse_args()

    out = args.output.resolve()
    if out.exists():
        print(f"[ABORT] 密钥文件已存在，避免覆盖已有正式签名：{out}")
        sys.exit(1)
    if len(args.store_pass) < 6:
        print("[ABORT] Keystore 密码长度至少需要 6 位。")
        sys.exit(1)

    out.parent.mkdir(parents=True, exist_ok=True)
    keytool = find_keytool()
    dname = f"CN={args.cn}, OU=GameDev, O={args.org}, C={args.country}"

    cmd = [
        str(keytool),
        "-genkeypair",
        "-v",
        "-keystore",
        str(out),
        "-storetype",
        "PKCS12",
        "-alias",
        args.alias,
        "-keyalg",
        "RSA",
        "-keysize",
        "2048",
        "-validity",
        "9125",
        "-storepass",
        args.store_pass,
        "-keypass",
        args.store_pass,
        "-dname",
        dname,
    ]
    print(f"[1/2] 使用 {keytool} 生成正式上传密钥：{out}")
    subprocess.run(cmd, check=True)

    print("[2/2] 读取证书 SHA-1 / SHA-256 指纹（用于 Google Play Console 与 TapTap 后台绑定）：")
    subprocess.run(
        [
            str(keytool),
            "-list",
            "-v",
            "-keystore",
            str(out),
            "-alias",
            args.alias,
            "-storepass",
            args.store_pass,
        ],
        check=True,
    )
    print("\nKEYSTORE_READY:", out)
    print("重要提醒：请立即将 .jks 文件与密码离线备份到 U 盘/加密云盘，切勿提交进 Git 仓库！")


if __name__ == "__main__":
    main()
