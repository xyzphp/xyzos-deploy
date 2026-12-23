#!/usr/bin/env python3
"""Keeps the version of every template in step.

  release.py check                          all templates name the same version
  release.py prepare 1.0.0 --notes FILE     switch them to a version and write
                                            its release notes to FILE

A stable version also gets its own section in CHANGELOG.md, and the notes in the
README that only hold before the first release disappear. A preview such as
1.0.0-rc.1 leaves both alone: its commit is tagged but never reaches main.
"""
import argparse
import datetime
import json
import pathlib
import re
import sys
import time

ROOT = pathlib.Path(__file__).resolve().parent.parent
IMAGE = "ghcr.io/xyzphp/xyzos-deploy"
VERSION = r"[0-9]+\.[0-9]+\.[0-9]+(?:-[0-9a-z.]+)?"
UNRELEASED = "## 未发布"
# What the README promises for the first release has to exist by then.
OPEN_PROMISES = ["使用条款随首个公开版本发布"]
FIRST_RELEASE_NOTE = re.compile(r"<!-- before-first-release -->.*?<!-- /before-first-release -->\n*", re.S)

ONEPANEL = ROOT / "packages/1panel/xyzos"
BAOTA = ROOT / "packages/baota/xyzos/app.json"
# File and pattern; the group is the version.
LINES = [
    (ROOT / ".env.example", rf"^XYZOS_VERSION=({VERSION})$"),
    (ROOT / "packages/baota/xyzos/xyzos/.env", rf"^VERSION=({VERSION})$"),
    (ROOT / "packages/fnos/app/docker/docker-compose.yaml", rf"^    image: {re.escape(IMAGE)}:({VERSION})$"),
    (ROOT / "packages/fnos/manifest", rf"^version=({VERSION})$"),
]


def fail(message):
    sys.exit(f"release: {message}")


def read(path):
    return path.read_text(encoding="utf-8")


def onepanel_directory():
    found = [path for path in ONEPANEL.iterdir() if path.is_dir()]
    if len(found) != 1:
        fail(f"{ONEPANEL.relative_to(ROOT)} must hold exactly one version directory")
    return found[0]


def patterns():
    compose = onepanel_directory() / "docker-compose.yml"
    return LINES + [(compose, rf"^    image: {re.escape(IMAGE)}:({VERSION})$")]


def versions():
    """Every place that names the version, with the version it names."""
    found = {}
    for path, pattern in patterns():
        matches = re.findall(pattern, read(path), re.M)
        if len(matches) != 1:
            fail(f"{path.relative_to(ROOT)} must name the version exactly once")
        found[str(path.relative_to(ROOT))] = matches[0]
    found[str(onepanel_directory().relative_to(ROOT)) + "/"] = onepanel_directory().name
    listed = json.loads(read(BAOTA))["appversion"]
    if len(listed) != 1 or listed[0]["s_version"]:
        fail(f"{BAOTA.relative_to(ROOT)} must list one version")
    found[str(BAOTA.relative_to(ROOT))] = listed[0]["m_version"]
    return found


def check():
    found = versions()
    if len(set(found.values())) != 1:
        fail("the templates name different versions:\n" + "\n".join(f"  {name}: {version}" for name, version in found.items()))
    return next(iter(found.values()))


def unreleased_notes(changelog):
    head, marker, rest = changelog.partition(UNRELEASED + "\n")
    if not marker:
        fail(f"CHANGELOG.md has no section “{UNRELEASED}”")
    notes, following, older = rest.partition("\n## ")
    if not re.search(r"^- ", notes, re.M):
        fail(f"write what is new under “{UNRELEASED}” in CHANGELOG.md first")
    return head, notes.strip(), following + older


def prepare(version, notes_file, today):
    if not re.fullmatch(VERSION, version):
        fail("the version must look like 1.0.0 or 1.0.0-rc.1")
    check()
    preview = "-" in version
    changelog = ROOT / "CHANGELOG.md"
    head, notes, older = unreleased_notes(read(changelog))
    readme = ROOT / "README.md"
    if not preview:
        for promise in OPEN_PROMISES:
            if promise in read(readme):
                fail(f"the README still says “{promise}”; publish it and update the README first")

    for path, pattern in patterns():
        text = re.sub(pattern, lambda match: match[0].replace(match[1], version), read(path), flags=re.M)
        path.write_text(text, encoding="utf-8")
    directory = onepanel_directory()
    if directory.name != version:
        directory.rename(ONEPANEL / version)
    app = json.loads(read(BAOTA))
    app["appversion"] = [{"m_version": version, "s_version": []}]
    app["updateat"] = int(time.time())
    BAOTA.write_text(json.dumps(app, ensure_ascii=False, indent=4) + "\n", encoding="utf-8")
    # fnOS shows one line.
    points = " ".join(line[2:].strip() for line in notes.splitlines() if line.startswith("- "))
    manifest = ROOT / "packages/fnos/manifest"
    text, count = re.subn(r"^changelog=.*$", lambda _: f"changelog={points}", read(manifest), flags=re.M)
    if count != 1:
        fail("packages/fnos/manifest must have one changelog line")
    manifest.write_text(text, encoding="utf-8")

    if not preview:
        changelog.write_text(f"{head}{UNRELEASED}\n\n## {version}（{today}）\n\n{notes}\n{older}", encoding="utf-8")
        readme.write_text(FIRST_RELEASE_NOTE.sub("", read(readme)), encoding="utf-8")
    if notes_file:
        intro = "> 预发布版本，用于试装，不建议用于正式环境。\n\n" if preview else ""
        usage = f"\n\n镜像：`{IMAGE}:{version}`（`linux/amd64`、`linux/arm64`）。升级前先备份，见[备份与升级](https://github.com/xyzphp/xyzos-deploy/blob/v{version}/docs/backup-upgrade.md)。\n"
        pathlib.Path(notes_file).write_text(intro + notes + usage, encoding="utf-8")
    if check() != version:
        fail("the version was not applied everywhere")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("check")
    preparing = commands.add_parser("prepare")
    preparing.add_argument("version")
    preparing.add_argument("--notes")
    arguments = parser.parse_args()
    if arguments.command == "check":
        print(check())
    else:
        prepare(arguments.version, arguments.notes, datetime.date.today().isoformat())
        print(arguments.version)


if __name__ == "__main__":
    main()
