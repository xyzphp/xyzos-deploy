#!/usr/bin/env python3
"""Packs what a server without Docker installs.

  pack.py PROGRAMS OUTPUT        write the packages, installer and checksums
  pack.py --installer OUTPUT     write only the self-contained install.sh

PROGRAMS holds the content of ghcr.io/xyzphp/xyzos-deploy:<version>-native:
linux-amd64/xyzos, linux-arm64/xyzos, windows-amd64/xyzos.exe and licenses/.
"""
import gzip
import hashlib
import io
import pathlib
import re
import sys
import tarfile
import zipfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
# What install.sh reads with template(); the names it uses, and where they are.
TEMPLATES = {"compose.yml": "compose.yml", "xyzosctl": "linux/xyzosctl", "xyzos.service": "linux/xyzos.service"}
PLACEHOLDER = re.compile(r"^template\(\) \{.*?^# @templates\n", re.S | re.M)
WINDOWS_TEXT = ["install.cmd", "install.ps1", "uninstall.cmd", "uninstall.ps1", "xyzos.env", "README.txt"]
# A fixed time gives the same archive for the same content.
TIME = 1767225600


def fail(message):
    sys.exit(f"pack: {message}")


def installer():
    """install.sh with the files it needs inside."""
    script = (ROOT / "linux/install.sh").read_text(encoding="utf-8")
    cases = []
    for name, path in TEMPLATES.items():
        text = (ROOT / path).read_text(encoding="utf-8")
        if "XYZOS_TEMPLATE" in text or not text.endswith("\n"):
            fail(f"{path} cannot be embedded")
        cases.append(f"  {name}) cat <<'XYZOS_TEMPLATE'\n{text}XYZOS_TEMPLATE\n  ;;\n")
    function = 'template() { case "$1" in\n' + "".join(cases) + "  *) return 1 ;;\nesac; }\n"
    script, count = PLACEHOLDER.subn(lambda _: function, script)
    if count != 1:
        fail("linux/install.sh must mark its templates once")
    return script


def version():
    return re.search(r"^VERSION=(.+)$", (ROOT / "linux/install.sh").read_text(encoding="utf-8"), re.M)[1]


def licenses(programs):
    files = sorted(path for path in (programs / "licenses").iterdir() if path.is_file())
    if not files:
        fail("licenses/ is empty")
    return [(f"licenses/{path.name}", path.read_bytes()) for path in files]


def pack_linux(programs, architecture, output):
    program = programs / f"linux-{architecture}" / "xyzos"
    files = [("xyzos", program.read_bytes()), *licenses(programs)]
    raw = io.BytesIO()
    with tarfile.open(fileobj=raw, mode="w", format=tarfile.GNU_FORMAT) as archive:
        for name in ("xyzos", "xyzos/licenses"):
            entry = tarfile.TarInfo(name)
            entry.type, entry.mode, entry.mtime = tarfile.DIRTYPE, 0o755, TIME
            archive.addfile(entry)
        for name, content in files:
            entry = tarfile.TarInfo(f"xyzos/{name}")
            entry.size, entry.mtime = len(content), TIME
            entry.mode = 0o755 if name == "xyzos" else 0o644
            archive.addfile(entry, io.BytesIO(content))
    output.write_bytes(gzip.compress(raw.getvalue(), 9, mtime=TIME))


def pack_windows(programs, output):
    files = [("xyzos.exe", (programs / "windows-amd64/xyzos.exe").read_bytes()), *licenses(programs)]
    for name in WINDOWS_TEXT:
        text = (ROOT / "windows" / name).read_text(encoding="utf-8").replace("\n", "\r\n")
        # Windows PowerShell and Notepad take a file without a mark for the local
        # code page. The command prompt and the program want none.
        encoding = "utf-8-sig" if name.endswith((".ps1", ".txt")) else "ascii"
        files.append((name, text.encode(encoding)))
    with zipfile.ZipFile(output, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for name, content in files:
            entry = zipfile.ZipInfo(f"XYZOS/{name}", (2026, 1, 1, 0, 0, 0))
            entry.compress_type = zipfile.ZIP_DEFLATED
            entry.external_attr = 0o644 << 16
            archive.writestr(entry, content)


def main():
    arguments = sys.argv[1:]
    if len(arguments) != 2:
        sys.exit(__doc__)
    output = pathlib.Path(arguments[1])
    output.mkdir(parents=True, exist_ok=True)
    (output / "install.sh").write_text(installer(), encoding="utf-8")
    if arguments[0] == "--installer":
        return
    programs = pathlib.Path(arguments[0])
    for architecture in ("amd64", "arm64"):
        pack_linux(programs, architecture, output / f"xyzos-{version()}-linux-{architecture}.tar.gz")
    pack_windows(programs, output / f"xyzos-{version()}-windows-amd64.zip")
    names = ["install.sh", *(f"xyzos-{version()}-{suffix}" for suffix in ("linux-amd64.tar.gz", "linux-arm64.tar.gz", "windows-amd64.zip"))]
    lines = [f"{hashlib.sha256((output / name).read_bytes()).hexdigest()}  {name}\n" for name in names]
    (output / "SHA256SUMS").write_text("".join(lines), encoding="utf-8")


main()
