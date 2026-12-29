#!/usr/bin/env python3
"""Check the source and packaged game without network access. Run from a checkout or extracted source archive."""
import configparser
import json
import os
from pathlib import Path
import re
import subprocess
import sys
from urllib.parse import unquote
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
os.chdir(ROOT)
errors = []
ASSET_HEADERS = {".png": b"\x89PNG\r\n\x1a\n", ".jpg": b"\xff\xd8\xff", ".otf": b"OTTO"}
NOTICES = ("LICENSE", "NOTICE", "LICENSE-ASSETS.md", "TRADEMARK.md",
           "THIRD_PARTY_NOTICES.md", "assets/NOTO-LICENSE.txt")
LEVELS = "data/bridge_levels.json"
PACKAGE = "org.brickisland.commander"
NAME = "积木奇想岛"


def check(condition, message):
    if not condition:
        errors.append(message)


def files():
    if Path(".git").exists():
        data = subprocess.check_output(["git", "ls-files", "--cached", "--others",
                                        "--exclude-standard", "-z"])
        return {Path(os.fsdecode(name)) for name in data.split(b"\0") if name}
    # A downloaded source archive has no Git ignore rules in effect.
    # Restored Codex examples under .agents/skills are not game scripts.
    return {p for p in Path().rglob("*") if p.is_file()
            and p.parts[:2] != (".agents", "skills")
            and {".godot", "__pycache__"}.isdisjoint(p.parts)}


def inspect_source(path):
    if path.is_symlink() or not path.is_file():
        errors.append(f"Unexpected link or missing file: {path}")
        return
    check(not re.search(r"(^|/)(?:\.env(?:\..*)?|atelier\.json.*|Brick(?:Commander|IslandCommunity)-.*\.json|password|export_credentials\.cfg)$"
                        r"|\.(?:apk|aab|pck|idsig|zip|key|pem|p12|pfx|jks|pass|keystore)$",
                        path.as_posix(), re.I), f"Private or generated file: {path}")
    if path.suffix in ASSET_HEADERS:
        signature = ASSET_HEADERS[path.suffix]
        with path.open("rb") as f:
            check(f.read(len(signature)) == signature, f"Invalid asset: {path}")
        return
    text = path.read_text(encoding="utf-8")
    # Never include matched data in CI logs.
    for pattern in (r"-----BEGIN (?:[A-Z0-9 ]+ )?PRIVATE KEY-----",
                    r"\b(?:gh[pousr]_|github_pat_)[A-Za-z0-9_]{30,}",
                    r"\b(?:AKIA|ASIA)[A-Z0-9]{16}\b",
                    r"(?i)\b[0-9a-f]{32}\.r2\.cloudflarestorage\.com\b",
                    r"(?im)\b(?:R2_SECRET_ACCESS_KEY|R2_ACCESS_KEY_ID|R2_SESSION_TOKEN|AWS_SECRET_ACCESS_KEY|"
                    r"CLOUDFLARE_ACCOUNT_ID|CLOUDFLARE_API_TOKEN)\s*=\s*(?!os\.environ\[\"[A-Z0-9_]+\"\],?\s*$)\S+"):
        check(not re.search(pattern, text), f"Possible private data or production endpoint: {path}")
    if path.as_posix() not in ("app/updates.gd", "tests/official.fixture"):
        check(not re.search(r"\bpub-[0-9a-f]{32}\.r2\.dev\b", text),
              f"Unexpected copy of the public update host: {path}")
    if path.suffix == ".md":
        for url in re.findall(r"\]\(([^)\s]+)\)", text):
            if url.startswith(("https://", "http://", "#", "mailto:")):
                continue
            target = (path.parent / unquote(url.split("#")[0])).resolve()
            check(target.is_relative_to(ROOT) and target.exists(), f"Broken relative link in {path}")


def check_scripts(paths):
    """Check static imports and navigation paths before Godot can regenerate UIDs."""
    seen = {}
    allowed = {
        "core": {"core"},
        "shared": {"core", "shared"},
        "features": {"core", "shared", "features"},
        "app": {"app", "core", "shared", "features", "locales"},
        "locales": {"locales"},
    }
    for path in sorted(paths):
        if path.name.endswith(".gd.uid"):
            check(path.with_suffix("") in paths, f"Orphaned script UID: {path}")
        if path.suffix not in {".gd", ".tscn"}:
            continue
        if path.suffix == ".gd":
            check(path.parts[0] in (*allowed, "tools", "tests"), f"Unexpected script location: {path}")
            uid_path = path.with_suffix(".gd.uid")
            check(uid_path in paths, f"Missing script UID: {path}")
            if uid_path in paths:
                uid = uid_path.read_text(encoding="utf-8").strip()
                check(uid.startswith("uid://") and uid not in seen, f"Invalid or duplicate UID: {path}, {seen.get(uid)}")
                seen[uid] = path
        for ref in re.findall(r"""["']res://([\w./-]+\.gd)["']""", path.read_text(encoding="utf-8")):
            target = Path(ref)
            check(target in paths, f"Missing script: {path} -> {ref}")
            if path.parts[0] in allowed:
                check(target.parts[0] in allowed[path.parts[0]], f"Invalid dependency: {path} -> {ref}")


def settings(path):
    cfg = configparser.ConfigParser(interpolation=None)
    cfg.read(path, encoding="utf-8")
    return cfg


paths = files()
check_scripts(paths)
for f in sorted(paths):
    inspect_source(f)
for name in (*NOTICES, LEVELS, "assets/mark.png", "assets/mark_adaptive.png", "assets/mark_mono.svg",
             "assets/launch/crossing.png", "docs/brand/logo.png", "docs/brand/mono.svg",
             "assets/mark_background.svg", "assets/sans.otf", "assets/bold.otf", "assets/armor_menu.png"):
    check(Path(name) in paths, f"Missing resource: {name}")
for title in ("wordmark-zh.svg", "wordmark-en.svg"):
    source, runtime = Path("docs/brand", title), Path("assets/launch", title)
    check(source in paths and runtime in paths and source.read_bytes() == runtime.read_bytes(),
          f"Refresh {title} with tools/launcher_icons.gd")
project = Path("project.godot").read_text(encoding="utf-8").splitlines()
check('config/use_custom_user_dir=true' in project and
      f'config/name="{NAME}"' in project and 'config/custom_user_dir_name="BrickCommander"' in project,
      "Unexpected application name or storage directory")
exports = settings("export_presets.cfg")
for profile in ("preset.0", "preset.1"):
    excluded = set(exports[profile]["exclude_filter"].strip('"').split(","))
    check({".agents/*", "AGENTS.md", "skills-lock.json"} <= excluded, f"Exclude local agent tooling in {profile}")
    check(LEVELS in exports[profile]["include_filter"].strip('"').split(","), f"Missing level data in {profile}")
android = [section for section in exports.sections() if exports[section].get("platform") == '"Android"']
check(android == ["preset.0"], "Use one Android export preset")
preset = exports["preset.0.options"]
check(preset["package/unique_name"] == f'"{PACKAGE}"' and preset["package/name"] == f'"{NAME}"',
      "Keep the Android application ID and launcher name")
check([key for key, value in preset.items() if key.startswith("permissions/") and value == "true"]
      == ["permissions/internet"] and preset["user_data_backup/allow"] == "false",
      "Only INTERNET is needed for optional updates. Keep Android system backups off.")
check('config/version=' + preset["version/name"] in project and
      'config/version_code=' + preset["version/code"] in project, "Inconsistent APK and game versions")
check(re.fullmatch("[0-9a-f]{64}", Path("tools/android_cert.sha256").read_text().strip()),
      "Missing Android certificate fingerprint")
updates = Path("app/updates.gd").read_text(encoding="utf-8")
base = re.search(r'^const BASE="(https://pub-[0-9a-f]{32}\.r2\.dev/brick-commander/)"$', updates, re.M)
historical = json.loads(Path("tests/official.fixture").read_text(encoding="utf-8"))
check(base and historical["url"].startswith(base[1]) and historical["packageName"] == PACKAGE and
      f'const PACKAGE="{PACKAGE}"' in updates, "Stable channel must match the published game")
fixture = json.loads(Path("tests/stable.fixture").read_text(encoding="utf-8"))
check(re.match(r"^https://[a-z0-9.-]+\.invalid/", fixture["url"]), "Use offline update fixtures")

if len(sys.argv) == 2:
    with ZipFile(sys.argv[1]) as apk:
        entries = set(apk.namelist())
        check("assets/app/updates.gdc" in entries and "assets/app/launch_screen.gdc" in entries,
              "Missing update client or launch scene")
        check(not any(name.lower().endswith((".p12", ".key", ".pem", ".pass", ".jks", ".keystore"))
                      or name.endswith("/password") for name in entries), "Signing file in APK")
        for name in (*NOTICES, LEVELS):
            check("assets/" + name in entries, f"Missing required file in APK: {name}")
        if "assets/" + LEVELS in entries:
            check(apk.read("assets/" + LEVELS) == Path(LEVELS).read_bytes(), "Bridge catalogue differs from source")
        for name in ("assets/mark.png", "assets/launch/crossing.png"):
            path = "assets/" + name
            check(path in entries and apk.read(path) == Path(name).read_bytes(), f"Unexpected boot artwork: {name}")
        splash, foreground = "res/drawable/splash_icon.webp", "res/mipmap-xxxhdpi-v4/icon_foreground.webp"
        check({splash, foreground} <= entries and apk.read(splash) == apk.read(foreground),
              "Android splash must use the adaptive foreground")
        for name in ("crossing.png", "wordmark-zh.svg", "wordmark-en.svg"):
            check(f"assets/assets/launch/{name}.import" in entries, f"Missing launch artwork: {name}")
        check(not any(name.startswith(("assets/tests/", "assets/tools/", "assets/docs/"))
                      for name in entries), "Test fixtures, tools or documentation bundled into APK")
        check(not {"assets/AGENTS.md", "assets/skills-lock.json"}.intersection(entries)
              and not any(name.startswith("assets/.agents/") for name in entries),
              "Development skills bundled into APK")
        check(apk.testzip() is None, "Corrupt APK archive")
if errors:
    sys.exit("\n".join(errors))
print(f"Brick Island checks passed for {len(paths)} files.")
