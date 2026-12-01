#!/usr/bin/env python3
"""Task-local Ubuntu noble Octave 8.4 packages on a compatible Debian host.

No system installation or maintainer scripts. Trust starts with the existing
Debian archive keyring, authenticates Debian's ubuntu-keyring package, and then
verifies Ubuntu InRelease, package indexes, and all extracted package bytes.
This prepares local compatibility checks; it is not GitHub CI or an OS image.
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

ROOT = Path(__file__).resolve().parent / 'runtime84'
DOWNLOADS = ROOT / 'downloads'
DEBIAN = 'https://deb.debian.org/debian/'
UBUNTU = 'https://archive.ubuntu.com/ubuntu/'
UBUNTU_PACKAGES = 'https://mirrors.mit.edu/ubuntu/'
DEBIAN_KEYRING = '/usr/share/keyrings/debian-archive-keyring.gpg'

def fetch(url, path):
    if not path.exists():
        with urllib.request.urlopen(url, timeout=60) as response:
            content = response.read()
        temporary = path.with_suffix(path.suffix + '.part')
        temporary.write_bytes(content)
        temporary.replace(path)
    return path.read_bytes()

def verify_release(path, keyring, name):
    home = ROOT / 'trust'
    home.mkdir(exist_ok=True, mode=0o700)
    result = subprocess.run(['/usr/bin/gpg', '--no-options', '--homedir', str(home),
        '--no-default-keyring', '--keyring', str(keyring), '--status-fd', '1',
        '--verify', str(path)], capture_output=True, text=True)
    (ROOT / (name + '-signature.txt')).write_text(result.stdout + result.stderr)
    if result.returncode:
        raise RuntimeError(name + ' signature verification failed: ' + result.stderr)

def index(base, suite, release, relative, name):
    match = re.search(r'^ ([0-9a-f]{64}) +(\d+) +' + re.escape(relative) + r'$',
                      release.read_text(), re.M)
    if not match:
        raise RuntimeError('Signed release lacks index: ' + relative)
    path = DOWNLOADS / name
    content = fetch(base + 'dists/' + suite + '/' + relative, path)
    if len(content) != int(match[2]) or hashlib.sha256(content).hexdigest() != match[1]:
        raise RuntimeError('Index differs from signed release: ' + name)
    records = {}
    for paragraph in lzma.decompress(content).decode().split('\n\n'):
        record = {}
        for line in paragraph.splitlines():
            if line and not line.startswith(' ') and ': ' in line:
                key, value = line.split(': ', 1)
                record[key] = value
        if 'Package' in record and 'Filename' in record:
            records[record['Package']] = record
    return records

def package(record, base):
    path = DOWNLOADS / Path(record['Filename']).name
    content = fetch(base + record['Filename'], path)
    if len(content) != int(record['Size']) or hashlib.sha256(content).hexdigest() != record['SHA256']:
        raise RuntimeError('Package hash/size disagrees: ' + record['Package'])
    return record, path

def extract(records, names, base, manifest_name='packages.json'):
    with ThreadPoolExecutor(max_workers=6) as pool:
        downloaded = list(pool.map(lambda name: package(records[name], base), names))
    path = ROOT / manifest_name
    manifest = json.loads(path.read_text()) if path.exists() else {}
    for record, source in downloaded:
        subprocess.run(['dpkg-deb', '-x', str(source), str(ROOT)], check=True)
        manifest[record['Package']] = {key: record[key] for key in
            ['Package', 'Version', 'Architecture', 'Filename', 'Size', 'SHA256']}
        print(record['Package'], record['Version'], flush=True)
    path.write_text(json.dumps(manifest, indent=2, sort_keys=True) + '\n')

def metadata():
    DOWNLOADS.mkdir(parents=True, exist_ok=True)
    release = DOWNLOADS / 'Debian-InRelease'
    fetch(DEBIAN + 'dists/trixie/InRelease', release)
    verify_release(release, DEBIAN_KEYRING, 'debian-release')
    records = index(DEBIAN, 'trixie', release, 'main/binary-amd64/Packages.xz', 'Debian-Packages.xz')
    extract(records, ['ubuntu-keyring'], DEBIAN, 'trust-packages.json')
    ubuntu_keyring = ROOT / 'usr/share/keyrings/ubuntu-archive-keyring.gpg'
    if not ubuntu_keyring.exists():
        raise RuntimeError('Authenticated Ubuntu archive keyring is missing')
    release = DOWNLOADS / 'Ubuntu-InRelease'
    fetch(UBUNTU + 'dists/noble/InRelease', release)
    verify_release(release, ubuntu_keyring, 'ubuntu-release')
    records = {}
    for component in ('main', 'universe'):
        records.update(index(UBUNTU, 'noble', release,
            component + '/binary-amd64/Packages.xz', 'Ubuntu-' + component + '-Packages.xz'))
    (ROOT / 'package-index-summary.json').write_text(json.dumps({
        name: {key: record.get(key, '') for key in
               ['Version', 'Depends', 'Pre-Depends', 'Provides', 'Filename']}
        for name, record in records.items()}, separators=(',', ':')))
    return records

def wrapper():
    (ROOT / 'bin').mkdir(exist_ok=True)
    path = ROOT / 'bin/octave'
    path.write_text('''#!/bin/sh
set -eu
task_octave_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
export OCTAVE_HOME="$task_octave_root/usr"
export OCTAVE_EXEC_HOME="$task_octave_root/usr"
export LD_LIBRARY_PATH="$task_octave_root/usr/lib:$task_octave_root/usr/lib/x86_64-linux-gnu:$task_octave_root/usr/lib/x86_64-linux-gnu/octave/8.4.0${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export OCTAVE_SITE_INITFILE="$task_octave_root/octaverc"
export OCTAVE_HISTFILE="$task_octave_root/octave-history"
exec "$task_octave_root/usr/bin/octave-cli" "$@"
''')
    path.chmod(0o755)
    (ROOT / 'octaverc').write_text('''task_runtime_root = fileparts (getenv ("OCTAVE_HOME"));
pkg ("local_list", fullfile (task_runtime_root, "local-packages"));
pkg ("global_list", fullfile (task_runtime_root, "global-packages"));
clear task_runtime_root;
''')

def main():
    records = metadata()
    names = sys.argv[1:] or [
        'octave', 'octave-common', 'octave-image', 'octave-statistics',
        'octave-statistics-common', 'libhdf5-103-1t64',
        'libgraphicsmagick++-q16-12t64', 'libgraphicsmagick-q16-3t64',
        'libcxsparse4', 'libspqr4', 'libqrupdate1', 'libjpeg-turbo8', 'libjxl0.7']
    extract(records, names, UBUNTU_PACKAGES)
    wrapper()
    if not sys.argv[1:]:
        prefix = ROOT / 'usr/share/octave/packages'
        arch = ROOT / 'usr/lib/x86_64-linux-gnu/octave/packages'
        expression = (f"pkg ('prefix','{prefix}','{arch}'); pkg rebuild; pkg list; "
            "assert(strcmp(version,'8.4.0')); pkg load image; pkg load statistics; "
            "a=uint8([1 2;3 4]); assert(isequal(imresize(a,1),a)); "
            "assert(normcdf(0)==0.5); disp('PASS: Octave 8.4 runtime/package smoke');")
        result = subprocess.run([str(ROOT / 'bin/octave'), '--no-gui', '--quiet',
            '--eval', expression], capture_output=True, text=True)
        (ROOT / 'smoke.stdout.txt').write_text(result.stdout)
        (ROOT / 'smoke.stderr.txt').write_text(result.stderr)
        (ROOT / 'smoke.json').write_text(json.dumps({
            'scope': 'local_runtime_readiness_only', 'exit_code': result.returncode,
            'argv': result.args, 'host': 'Debian 13 amd64',
            'octave_version': '8.4.0', 'github_ci_execution': False}, indent=2) + '\n')
        if result.returncode:
            raise RuntimeError('Runtime smoke failed: ' + result.stderr)
        print(result.stdout, end='')

if __name__ == '__main__':
    main()
