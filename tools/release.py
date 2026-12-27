#!/usr/bin/env python3
"""Build a signed stable.json locally. Only --publish writes to Cloudflare R2."""

import argparse
import base64
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
from tempfile import TemporaryDirectory
from urllib.request import Request, urlopen

from cryptography.exceptions import InvalidSignature
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import padding, rsa

ROOT = Path(__file__).resolve().parents[1]
PACKAGE = "org.brickisland.commander"
CERT = (ROOT / "tools/android_cert.sha256").read_text(encoding="ascii").strip()
# The game and publisher must agree on the public CDN. The private write
# destination is supplied only by the maintainer when explicitly publishing.
SOURCE = (ROOT / "app/updates.gd").read_text(encoding="utf-8")
BASE = re.search(r'^const BASE="(https://pub-[0-9a-f]{32}\.r2\.dev/brick-commander/)"$', SOURCE, re.M)
if not BASE:
    raise SystemExit("找不到游戏内置的稳定版更新地址")
ORIGIN = BASE[1].removesuffix("brick-commander/")
PREFIX = "brick-commander/"
STABLE = PREFIX + "updates/stable.json"
FIELDS = ("schema", "packageName", "channel", "versionCode", "versionName",
          "size", "sha256", "url", "notes")


def require(condition, message):
    if not condition:
        raise ValueError(message)


def inspect_apk(apk):
    sdk = os.getenv("ANDROID_HOME") or os.getenv("ANDROID_SDK_ROOT") or Path.home() / "Android/Sdk"
    tools = Path(sdk) / "build-tools" / os.getenv("BUILD_TOOLS_VERSION", "36.0.0")
    with TemporaryDirectory() as tmp:
        # Inspect the same bytes that will be signed into the manifest and uploaded.
        path = Path(tmp) / "BrickCommander.apk"
        path.write_bytes(apk)
        certs = subprocess.check_output([tools / "apksigner", "verify", "--print-certs", path], text=True)
        require(re.findall(r"^Signer #\d+ certificate SHA-256 digest: (\w+)$", certs, re.M) == [CERT],
                "APK 签名与已发布版本不同")
        info = subprocess.check_output([tools / "aapt", "dump", "badging", path], text=True)
    pkg = re.search(r"^package: name='([^']+)' versionCode='([0-9]+)' versionName='([^']+)'", info, re.M)
    require(pkg and pkg[1] == PACKAGE, "APK 包名错误")
    code, version = int(pkg[2]), pkg[3]
    require(1 <= code <= 2100000000 and re.fullmatch(r"[0-9]{1,5}(\.[0-9]{1,5}){2}", version),
            "APK 版本格式错误")
    settings = (ROOT / "project.godot").read_text(encoding="utf-8").splitlines()
    require(f'config/version="{version}"' in settings and f"config/version_code={code}" in settings,
            "APK 版本与 project.godot 不一致")
    require(re.findall(r"^native-code: (.+)$", info, re.M) == ["'arm64-v8a'"], "APK 架构错误")
    require(re.findall(r"^uses-permission.*$", info, re.M) == ["uses-permission: name='android.permission.INTERNET'"],
            "APK 只能声明 INTERNET 权限")
    return code, version


def payload(manifest):
    # Keep identical to updates.gd. Only notes may include LF.
    return "\n".join(str(manifest[k]) for k in FIELDS).encode("utf-8")


def create_manifest(apk, notes):
    require(1 <= len(apk) <= 512 * 1024**2, "APK 大小超出范围")
    require(1 <= len(notes) <= 180 and notes.strip() == notes and notes.count("\n") <= 2
            and not re.search(r"[\x00-\x09\x0b-\x1f\x7f-\x9f]", notes),
            "更新说明应为 1 至 180 个字符，最多三行，去掉首尾空白和控制字符")
    code, version = inspect_apk(apk)
    digest = hashlib.sha256(apk).hexdigest()
    url = f"{ORIGIN}{PREFIX}{version}/{digest}/BrickCommander.apk"
    manifest = dict(zip(FIELDS, [1, PACKAGE, "stable", code, version, len(apk), digest, url, notes]))

    match = re.search(r'const PUBLIC_KEY\s*=\s*"""(.*?)"""', SOURCE, re.S)
    require(match and ORIGIN + PREFIX in SOURCE, "检查 updates.gd 的更新地址和公钥")
    public = serialization.load_pem_public_key(match[1].encode("ascii"))
    data = Path(os.getenv("XDG_DATA_HOME") or Path.home() / ".local/share")
    keys = Path(os.getenv("BRICK_SIGNING_DIR") or data / "brick-commander/signing")
    private = serialization.load_pem_private_key((keys / "updates.pem").read_bytes(),
                                                 password=(keys / "password").read_bytes().strip())
    require(isinstance(private, rsa.RSAPrivateKey) and private.key_size == 2048
            and private.public_key() == public, "更新签名密钥与游戏公钥不匹配")
    signature = private.sign(payload(manifest), padding.PKCS1v15(), hashes.SHA256())
    public.verify(signature, payload(manifest), padding.PKCS1v15(), hashes.SHA256())
    manifest["signature"] = base64.b64encode(signature).decode("ascii")
    return manifest, public


def verify_download(url, expected):
    # Use an identifiable release client for the public R2 download check.
    headers = {"Cache-Control": "no-cache",
               "User-Agent": "BrickIsland-Release/1.0 (+https://github.com/qiangsheng-lab/brick-island)"}
    with urlopen(Request(url, headers=headers), timeout=60) as response:
        require(response.status == 200 and response.url == url, "R2 下载失败或重定向")
        for start in range(0, len(expected), 1024**2):
            chunk = expected[start:start + 1024**2]
            require(response.read(len(chunk)) == chunk, "R2 下载内容与本地不一致")
        require(not response.read(1), "R2 下载大小与本地不一致")


def publish(apk, manifest, public, body):
    import boto3
    from botocore.config import Config
    from botocore.exceptions import ClientError

    bucket = os.environ["R2_BUCKET"]
    require(re.fullmatch(r"[a-z0-9][a-z0-9-]{1,61}[a-z0-9]", bucket), "R2 桶名格式错误")
    account = os.environ["CLOUDFLARE_ACCOUNT_ID"]
    require(re.fullmatch(r"[0-9a-f]{32}", account), "Cloudflare 账户 ID 格式错误")
    r2 = boto3.client("s3", region_name="auto",
                      endpoint_url=f"https://{account}.r2.cloudflarestorage.com",
                      aws_access_key_id=os.environ["R2_ACCESS_KEY_ID"],
                      aws_secret_access_key=os.environ["R2_SECRET_ACCESS_KEY"],
                      aws_session_token=os.getenv("R2_SESSION_TOKEN"),
                      config=Config(signature_version="s3v4", request_checksum_calculation="when_required"))
    try:
        current = r2.get_object(Bucket=bucket, Key=STABLE)
    except ClientError as error:
        if error.response["Error"]["Code"] != "NoSuchKey":
            raise
        condition = {"IfNoneMatch": "*"}
    else:
        require(current["ContentLength"] <= 16384, "现有清单过大，停止发布")
        old = json.loads(current["Body"].read())
        require(set(old) == set(manifest) and old["schema"] == 1 and old["packageName"] == PACKAGE
                and old["channel"] == "stable" and type(old["versionCode"]) is int, "现有清单格式错误")
        public.verify(base64.b64decode(old["signature"], validate=True), payload(old),
                      padding.PKCS1v15(), hashes.SHA256())
        require(old == manifest or old["versionCode"] < manifest["versionCode"],
                "线上已有相同或更高的版本号，请递增 versionCode")
        condition = {"IfMatch": current["ETag"]}

    try:
        r2.put_object(Bucket=bucket, Key=manifest["url"].removeprefix(ORIGIN), Body=apk,
                      IfNoneMatch="*", ContentType="application/vnd.android.package-archive",
                      ContentDisposition='attachment; filename="BrickCommander.apk"',
                      CacheControl="public, max-age=31536000, immutable", Metadata={"sha256": manifest["sha256"]})
    except ClientError as error:
        # An interrupted publish may have already uploaded this immutable object.
        if error.response["ResponseMetadata"]["HTTPStatusCode"] != 412:
            raise
    verify_download(manifest["url"], apk)
    r2.put_object(Bucket=bucket, Key=STABLE, Body=body, ContentType="application/json; charset=utf-8",
                  CacheControl="no-store, no-cache, max-age=0, must-revalidate", **condition)
    verify_download(ORIGIN + STABLE, body)
    print("已发布并校验", ORIGIN + STABLE)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk", type=Path)
    parser.add_argument("--notes", required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--publish", action="store_true", help="Upload and verify APK, then update R2 stable.json")
    args = parser.parse_args()
    require(args.out.suffix == ".json" and args.out.resolve() != args.apk.resolve(), "请指定独立的 JSON 输出路径")
    require(not args.out.resolve().is_relative_to(ROOT), "请将更新清单保存在源码目录之外")
    apk = args.apk.read_bytes()
    manifest, public = create_manifest(apk, args.notes)
    body = (json.dumps(manifest, ensure_ascii=False, indent=2) + "\n").encode("utf-8")
    args.out.write_bytes(body)
    print("已生成", args.out)
    print("APK", manifest["url"])
    if args.publish:
        publish(apk, manifest, public, body)


if __name__ == "__main__":
    try:
        main()
    except InvalidSignature:
        raise SystemExit("更新清单签名验证失败，停止发布")
    except (ValueError, OSError, KeyError, ImportError, subprocess.CalledProcessError) as exc:
        raise SystemExit(f"发布工具出错：{exc}")
