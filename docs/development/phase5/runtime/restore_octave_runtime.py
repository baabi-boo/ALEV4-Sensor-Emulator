#!/usr/bin/env python3
"""Restore a user-owned Octave runtime from authenticated Debian trixie packages.

Does not install packages, change system configuration, or change repository data.
The trusted system Debian keyring verifies InRelease; its SHA256 inventory binds
Packages.xz, and each extracted .deb is verified against that package index.
"""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import hashlib
import json
import lzma
import re
import subprocess
import sys
import urllib.request

ROOT = Path(__file__).resolve().parent / "runtime"
DOWNLOADS = ROOT / "downloads"
BASE = "https://deb.debian.org/debian/"
KEYRING = "/usr/share/keyrings/debian-archive-keyring.gpg"

def fetch(url, path):
    if not path.exists():
        with urllib.request.urlopen(url, timeout=60) as response:
            data = response.read()
        temporary = path.with_suffix(path.suffix + ".part")
        temporary.write_bytes(data)
        temporary.replace(path)
    return path.read_bytes()

def metadata():
    DOWNLOADS.mkdir(parents=True, exist_ok=True)
    (ROOT / "trust").mkdir(exist_ok=True, mode=0o700)
    release = DOWNLOADS / "InRelease"
    fetch(BASE + "dists/trixie/InRelease", release)
    verification = subprocess.run([
        "/usr/bin/gpg", "--no-options", "--homedir", str(ROOT / "trust"),
        "--no-default-keyring", "--keyring", KEYRING,
        "--status-fd", "1", "--verify", str(release)],
        capture_output=True, text=True)
    (ROOT / "release-signature.txt").write_text(verification.stdout + verification.stderr)
    if verification.returncode:
        raise RuntimeError("Debian release signature did not verify: " + verification.stderr)
    index_path = "main/binary-amd64/Packages.xz"
    match = re.search(r"^ ([0-9a-f]{64}) +(\d+) +" + re.escape(index_path) + r"$",
                      release.read_text(), re.M)
    if not match:
        raise RuntimeError("Signed release lacks exact package index SHA256")
    compressed = fetch(BASE + "dists/trixie/" + index_path, DOWNLOADS / "Packages.xz")
    if len(compressed) != int(match[2]) or hashlib.sha256(compressed).hexdigest() != match[1]:
        raise RuntimeError("Package index hash/length differs from signed release")
    records = {}
    for paragraph in lzma.decompress(compressed).decode().split("\n\n"):
        record = {}
        for line in paragraph.splitlines():
            if line and not line.startswith(" ") and ": " in line:
                key, value = line.split(": ", 1)
                record[key] = value
        if "Package" in record and "Filename" in record:
            records[record["Package"]] = record
    return records

def download_record(record):
    path = DOWNLOADS / Path(record["Filename"]).name
    content = fetch(BASE + record["Filename"], path)
    if len(content) != int(record["Size"]) or hashlib.sha256(content).hexdigest() != record["SHA256"]:
        raise RuntimeError("Debian package bytes differ from authenticated index: " + record["Package"])
    return record, path

def main():
    records = metadata()
    requested = sys.argv[1:] or [
        "octave", "octave-common", "octave-image", "octave-statistics", "octave-statistics-common",
        "libgraphicsmagick++-q16-12t64", "libgraphicsmagick-q16-3t64", "libcxsparse4", "libspqr4", "libqrupdate1"]
    selected = []
    for name in requested:
        if name not in records:
            raise ValueError("Unknown package: " + name)
        selected.append(records[name])
    with ThreadPoolExecutor(max_workers=6) as pool:
        downloaded = list(pool.map(download_record, selected))
    manifest_path = ROOT / "packages.json"
    manifest = json.loads(manifest_path.read_text()) if manifest_path.exists() else {}
    for record, path in downloaded:
        subprocess.run(["dpkg-deb", "-x", str(path), str(ROOT)], check=True)
        manifest[record["Package"]] = {key: record[key] for key in [
            "Package", "Version", "Architecture", "Filename", "Size", "SHA256"]}
        print(record["Package"], record["Version"], flush=True)
    manifest_path.write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n")
    (ROOT / "package-index-summary.json").write_text(json.dumps({
        name: {key: record.get(key, "") for key in ["Version", "Depends", "Pre-Depends", "Provides", "Filename"]}
        for name, record in records.items()}, separators=(",", ":")))
    if not sys.argv[1:]:
        (ROOT / "bin").mkdir(exist_ok=True)
        wrapper = ROOT / "bin" / "octave"
        wrapper.write_text('''#!/bin/sh
set -eu
task_octave_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
export OCTAVE_HOME="$task_octave_root/usr"
export OCTAVE_EXEC_HOME="$task_octave_root/usr"
export LD_LIBRARY_PATH="$task_octave_root/usr/lib:$task_octave_root/usr/lib/x86_64-linux-gnu:$task_octave_root/usr/lib/x86_64-linux-gnu/octave/9.4.0${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export OCTAVE_SITE_INITFILE="$task_octave_root/octaverc"
export OCTAVE_HISTFILE="$task_octave_root/octave-history"
exec "$task_octave_root/usr/bin/octave-cli" "$@"
''')
        wrapper.chmod(0o755)
        (ROOT / "octaverc").write_text('''task_runtime_root = fileparts (getenv ("OCTAVE_HOME"));
pkg ("local_list", fullfile (task_runtime_root, "local-packages"));
pkg ("global_list", fullfile (task_runtime_root, "global-packages"));
clear task_runtime_root;
''')
        prefix = ROOT / "usr/share/octave/packages"
        arch = ROOT / "usr/lib/x86_64-linux-gnu/octave/packages"
        expression = f"pkg ('prefix','{prefix}','{arch}'); pkg rebuild; pkg list; assert (strcmp(version,'9.4.0')); pkg load image; assert(exist('imfilter','file') == 2); disp(imfilter([1 2; 3 4],1));"
        subprocess.run([str(wrapper), "--no-gui", "--quiet", "--eval", expression], check=True)

if __name__ == "__main__":
    main()
