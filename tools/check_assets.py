#!/usr/bin/env python3
"""Checks the asset folder, or a mod, for mistakes that only show up in the game.

python tools/check_assets.py [FOLDER ...] [--strict] [--json FILE] [--only CHECKS] [--quiet]

Checks: names, json, xml, atlas, images, audio, duplicates, layout
"""

import argparse
import collections
import hashlib
import json
import os
import re
import struct
import sys
import xml.etree.ElementTree as ElementTree

CHECKS = ["layout", "names", "json", "xml", "atlas", "images", "audio", "duplicates"]
TOP_LEVEL = {"gameplay", "ui", "languages", "compat", "exclude"}
TOP_FILES = {"LICENSE.md", "README.md", "ENCODING-INFO.md", "SUBTITLE-INFO.md"}
KNOWN = {
    ".png", ".jpg", ".jpeg", ".webp", ".astc", ".qoi", ".gif", ".ogg", ".mp3", ".wav", ".opus", ".flac", ".mp4", ".webm", ".json", ".xml", ".txt",
    ".csv", ".md", ".hxc", ".hx", ".hxs", ".lua", ".luau", ".frag", ".vert", ".ttf", ".otf", ".fnt", ".srt", ".css", ".cur", ".ico", ".atlas",
    ".obj", ".mtl", ".glb", ".gltf", ".bin", ".fnfc",
}
KEBAB = re.compile(r"^[a-z0-9]+(?:[-.][a-z0-9]+)*$")
IDS = re.compile(r"^(gameplay/(stages|characters|songs|notestyles|notekinds|playable-characters|dialogue|events)|ui/freeplay/(albums|styles|dj)|ui/loading/stickers|compat|exclude)(/|$)")
MAX_TEXTURE = 8192
COMMENT = re.compile(r'("(?:\\.|[^"\\])*")|//[^\n]*|/\*.*?\*/', re.S)
TRAILING = re.compile(r'("(?:\\.|[^"\\])*")|,(\s*[}\]])', re.S)


class Report:
    def __init__(self):
        self.items = []

    def add(self, check, level, path, message):
        self.items.append({"check": check, "level": level, "path": path, "message": message})

    def error(self, check, path, message):
        self.add(check, "error", path, message)

    def warn(self, check, path, message):
        self.add(check, "warning", path, message)


def tolerant_json(text):
    text = text.lstrip("\ufeff")
    try:
        return json.loads(text)
    except json.JSONDecodeError as problem:
        relaxed = COMMENT.sub(lambda m: m.group(1) or " ", text)
        relaxed = TRAILING.sub(lambda m: m.group(1) or m.group(2), relaxed)
        try:
            return json.loads(relaxed)
        except json.JSONDecodeError:
            raise problem


def png_size(path):
    with open(path, "rb") as file:
        head = file.read(33)
    if head[:8] != b"\x89PNG\r\n\x1a\n" or head[12:16] != b"IHDR":
        return None
    width, height, depth, kind = struct.unpack(">IIBB", head[16:26])
    return width, height, depth, kind


def png_complete(path):
    size = os.path.getsize(path)
    with open(path, "rb") as file:
        file.seek(max(0, size - 64))
        return b"IEND" in file.read()


def check_layout(files, root, report):
    for path in files:
        parts = path.split("/")
        if len(parts) == 1:
            if path not in TOP_FILES and not path.startswith("."):
                report.warn("layout", path, "Files go inside a folder, not in the root")
        elif parts[0] not in TOP_LEVEL and not parts[0].startswith((".", "_")):
            report.warn("layout", path, "The root only has the folders " + ", ".join(sorted(TOP_LEVEL)))


def check_names(files, root, report):
    lower = collections.defaultdict(list)
    seen = set()
    for path in files:
        lower[path.lower()].append(path)
        parts = path.split("/")
        for index, part in enumerate(parts):
            prefix = "/".join(parts[: index + 1])
            if prefix in seen:
                continue
            seen.add(prefix)
            if part != part.strip() or "  " in part:
                report.error("names", prefix, "Has spaces at the end or two spaces together")
            try:
                part.encode("ascii")
            except UnicodeEncodeError:
                report.warn("names", prefix, "Has letters that are not in every system")
            if IDS.match(prefix) or part.startswith((".", "_")) or part.upper() == part:
                continue
            stem = part if index < len(parts) - 1 else part.rsplit(".", 1)[0]
            if not KEBAB.match(stem):
                report.warn("names", prefix, "Use lower case words joined with - in the name")
    for group in lower.values():
        if len(group) > 1:
            report.error("names", group[0], "Same name with other letter case: " + ", ".join(group[1:]))


def check_json(files, root, report):
    for path in files:
        if not path.lower().endswith(".json"):
            continue
        try:
            with open(os.path.join(root, path), encoding="utf-8-sig") as file:
                text = file.read()
        except UnicodeDecodeError:
            report.error("json", path, "Is not UTF-8")
            continue
        try:
            data = tolerant_json(text)
        except json.JSONDecodeError as problem:
            report.error("json", path, f"Line {problem.lineno}, column {problem.colno}: {problem.msg}")
            continue
        if data is None or data == {} or data == []:
            report.warn("json", path, "Is empty")


def check_xml(files, root, report):
    for path in files:
        if not path.lower().endswith(".xml"):
            continue
        try:
            ElementTree.parse(os.path.join(root, path))
        except (ElementTree.ParseError, UnicodeDecodeError, ValueError) as problem:
            report.error("xml", path, str(problem))


def check_atlas(files, root, report):
    known = {path.lower(): path for path in files}
    for path in files:
        if not path.lower().endswith(".xml"):
            continue
        full = os.path.join(root, path)
        try:
            tree = ElementTree.parse(full).getroot()
        except (ElementTree.ParseError, UnicodeDecodeError, ValueError):
            continue
        if tree.tag != "TextureAtlas":
            continue
        base = path[:-4]
        picture = next((known[(base + ext).lower()] for ext in (".png", ".astc", ".jpg") if (base + ext).lower() in known), None)
        if picture is None:
            report.error("atlas", path, "Has no picture with the same name")
            continue
        wanted = tree.get("imagePath")
        if wanted and os.path.splitext(os.path.basename(wanted))[0] != os.path.splitext(os.path.basename(picture))[0]:
            report.warn("atlas", path, f"imagePath is {wanted} and the picture is {os.path.basename(picture)}")
        size = png_size(os.path.join(root, picture)) if picture.lower().endswith(".png") else None
        names = collections.Counter()
        outside = []
        for frame in tree.iter("SubTexture"):
            name = frame.get("name", "")
            names[name] += 1
            try:
                x, y, w, h = (int(float(frame.get(key, "0"))) for key in ("x", "y", "width", "height"))
            except ValueError:
                report.error("atlas", path, f"{name} has a size that is not a number")
                continue
            if size and (x < 0 or y < 0 or x + w > size[0] + 1 or y + h > size[1] + 1):
                outside.append(name)
        if not names:
            report.error("atlas", path, "Has no frames")
        if outside:
            report.error("atlas", path, f"{len(outside)} frames are outside the picture ({size[0]}x{size[1]}), such as {outside[0]}")
        repeated = [name for name, count in names.items() if count > 1]
        if repeated:
            report.warn("atlas", path, f"{len(repeated)} frame names are repeated, such as {repeated[0]}")


def check_images(files, root, report):
    for path in files:
        if not path.lower().endswith(".png"):
            continue
        full = os.path.join(root, path)
        size = png_size(full)
        if size is None:
            report.error("images", path, "Is not a PNG")
            continue
        if not png_complete(full):
            report.error("images", path, "Is cut in the middle")
        if size[0] > MAX_TEXTURE or size[1] > MAX_TEXTURE:
            report.warn("images", path, f"Is {size[0]}x{size[1]}, phones stop at {MAX_TEXTURE}")
        if size[2] == 16:
            report.warn("images", path, "Has 16 bits per color, which the game can't show")


def check_audio(files, root, report):
    for path in files:
        ext = os.path.splitext(path)[1].lower()
        if ext not in (".ogg", ".opus", ".mp3", ".wav", ".flac"):
            continue
        with open(os.path.join(root, path), "rb") as file:
            head = file.read(64)
        good = {
            ".ogg": head[:4] == b"OggS",
            ".opus": head[:4] == b"OggS",
            ".wav": head[:4] == b"RIFF",
            ".flac": head[:4] == b"fLaC",
            ".mp3": head[:3] == b"ID3" or (len(head) > 1 and head[0] == 0xFF and head[1] & 0xE0 == 0xE0),
        }[ext]
        if not good:
            report.error("audio", path, f"Is not a {ext[1:]} file")


def check_duplicates(files, root, report):
    sizes = collections.defaultdict(list)
    for path in files:
        if os.path.splitext(path)[1].lower() in (".png", ".ogg", ".astc", ".mp4", ".wav"):
            size = os.path.getsize(os.path.join(root, path))
            if size > 1024:
                sizes[size].append(path)
    for size, group in sizes.items():
        if len(group) < 2:
            continue
        hashes = collections.defaultdict(list)
        for path in group:
            with open(os.path.join(root, path), "rb") as file:
                hashes[hashlib.sha1(file.read()).hexdigest()].append(path)
        for same in hashes.values():
            if len(same) > 1:
                report.warn("duplicates", same[0], f"Same file as {', '.join(same[1:])} ({size // 1024} KB each)")


def list_files(root):
    found = []
    for folder, folders, names in os.walk(root):
        folders[:] = sorted(name for name in folders if name not in (".git", ".github", "__MACOSX", "node_modules"))
        for name in sorted(names):
            if name in (".DS_Store", "Thumbs.db", "desktop.ini", ".git", ".gitignore", ".gitattributes", ".gitmodules"):
                continue
            found.append(os.path.relpath(os.path.join(folder, name), root).replace(os.sep, "/"))
    return found


def is_mod(root):
    return any(os.path.exists(os.path.join(root, name)) for name in ("mod.json", "_polymod_meta.json", "pack.json"))


def check(root, checks):
    report = Report()
    files = list_files(root)
    for name in checks:
        if name in ("layout", "names") and is_mod(root):
            continue
        globals()["check_" + name](files, root, report)
    return files, report


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("folders", nargs="*", default=["assets"])
    parser.add_argument("--only", default=",".join(CHECKS))
    parser.add_argument("--strict", action="store_true", help="warnings also make the command fail")
    parser.add_argument("--json", metavar="FILE")
    parser.add_argument("--quiet", action="store_true", help="only show errors")
    options = parser.parse_args()

    checks = [name.strip() for name in options.only.split(",") if name.strip()]
    unknown = [name for name in checks if name not in CHECKS]
    if unknown:
        parser.error("unknown check " + ", ".join(unknown))

    errors = warnings = 0
    everything = {}
    for root in options.folders:
        if not os.path.isdir(root):
            parser.error(f"{root} is not a folder")
        files, report = check(root, checks)
        everything[root] = report.items
        github = os.environ.get("GITHUB_ACTIONS") == "true"
        for item in report.items:
            errors += item["level"] == "error"
            warnings += item["level"] == "warning"
            if item["level"] == "warning" and options.quiet:
                continue
            line = f"{item['path']}: {item['message']}"
            if github and item["level"] == "error":
                print(f"::error title={item['check']}::{line}")
            else:
                print(f"{item['level']:7} {item['check']:10} {line}")
        print(f"{root}: {len(files)} files checked")
    print(f"{errors} errors, {warnings} warnings")
    if options.json:
        with open(options.json, "w", encoding="utf-8") as file:
            json.dump(everything, file, indent=2)
    return 1 if errors or (options.strict and warnings) else 0


if __name__ == "__main__":
    sys.exit(main())
