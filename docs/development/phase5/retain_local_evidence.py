#!/usr/bin/env python3
"""Retain completed Phase 5 local evidence without modifying original outputs.

Usage: retain_local_evidence.py SOURCE NEW_DEST --expected-commit SHA --expected-tree SHA
NEW_DEST's parent must exist. Receipt and complete source bytes are checked before
creating NEW_DEST. An unexpected later failure leaves an incomplete destination
for inspection; it never deletes or overwrites existing evidence. This packaging
check does not execute or authenticate scientific tests or semantic replay.
"""
import argparse
import datetime as dt
import hashlib
import json
import os
from pathlib import Path
import re
import stat
import sys
import zipfile

from audit_archive import (audit, check_receipt, digest, fingerprint, no_constant,
                           pairs, require, safe_path, sha)

SELECTED = ["acceptance.json", "phase5/validation/phase5-validation.json",
            "phase5/validation/phase5-acceptance.json"]
SELECTED += [f"phase5/validation/phase{n}-runner-failures.json" for n in range(1, 6)]
SELECTED += ["logs/02-python-tests.stderr.txt", "logs/01-dependencies-before.stdout.txt",
             "logs/24-dependencies-after.stdout.txt"]


def regular_path(path, directory=False):
    require(".." not in Path(path).parts, "Parent traversal is unsupported")
    absolute = Path(os.path.abspath(path))
    for parent in reversed(absolute.parents):
        require(stat.S_ISDIR(parent.lstat().st_mode), "Parent must be a regular directory: " + str(parent))
    information = absolute.lstat()
    predicate = stat.S_ISDIR if directory else stat.S_ISREG
    require(predicate(information.st_mode), "Not a regular non-symlink path: " + str(absolute))
    return absolute


def read_checked(path, output=None, expected=None):
    before = path.lstat()
    require(stat.S_ISREG(before.st_mode) and before.st_nlink == 1,
            "Source requires regular files without links: " + str(path))
    if expected is not None:
        require(fingerprint(before) == expected, "Source identity changed: " + str(path))
    checksum, size = hashlib.sha256(), 0
    with path.open("rb") as handle:
        require(fingerprint(os.fstat(handle.fileno())) == fingerprint(before), "Source changed before read")
        for block in iter(lambda: handle.read(1024 * 1024), b""):
            checksum.update(block)
            size += len(block)
            if output is not None:
                output.write(block)
        require(fingerprint(os.fstat(handle.fileno())) == fingerprint(before)
                and fingerprint(path.lstat()) == fingerprint(before), "Source changed during read")
    return {"bytes": size, "sha256": checksum.hexdigest()}, fingerprint(before)


def inventory(source):
    files, identities, total = {}, {}, 0
    for path in sorted(source.rglob("*")):
        name = safe_path(path.relative_to(source).as_posix())
        information = path.lstat()
        if stat.S_ISDIR(information.st_mode):
            continue
        total += information.st_size
        require(len(files) < 10000 and total <= 1024**3,
                "Source exceeds 10000 files or 1 GiB before hashing")
        files[name], identities[name] = read_checked(path)
    return files, identities


def load_json(path):
    require(path.stat().st_size <= 2_000_000, "Oversized JSON: " + str(path))
    return json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=pairs, parse_constant=no_constant)


def retain(source, destination, expected_commit, expected_tree):
    require(sha(expected_commit, 40) and sha(expected_tree, 40), "Expected identities require full Git SHAs")
    source = regular_path(source, directory=True)
    destination = Path(destination)
    require(".." not in destination.parts, "Destination parent traversal is unsupported")
    destination = Path(os.path.abspath(destination))
    regular_path(destination.parent, directory=True)
    require(not destination.exists() and not destination.is_symlink(), "Destination must be new")
    require(source != destination and source not in destination.parents and destination not in source.parents,
            "Source and destination must be disjoint")
    receipt_path = regular_path(source / "acceptance.json")
    receipt = load_json(receipt_path)
    require(isinstance(receipt, dict) and receipt.get("status") == "passed"
            and receipt.get("release_accepted") is True and receipt.get("development") is False,
            "Only a completed passed nondevelopment acceptance can be retained")
    require(receipt.get("source_revision") == expected_commit and receipt.get("source_tree") == expected_tree,
            "Receipt source commit/tree differs")
    files, identities = inventory(source)
    check_receipt(receipt, files, expected_commit, expected_tree)
    require(all(name in files for name in SELECTED), "Required readable selection is missing")
    numerical = load_json(source / "phase5/validation/phase5-validation.json")
    require(numerical.get("status") == "passed" and numerical.get("phase5_passed") is True,
            "Passing numerical report is missing")
    python_log = (source / "logs/02-python-tests.stderr.txt").read_text(encoding="utf-8")
    counts = re.findall(r"^Ran ([0-9]+) tests? in ([0-9.]+)s$", python_log, re.MULTILINE)
    require(len(counts) == 1 and re.search(r"^OK$", python_log, re.MULTILINE),
            "Python log lacks one unambiguous successful executed-test count")

    destination.mkdir()  # First destination mutation; exclusive and after complete preflight.
    archive_path = destination / f"phase5-local-{expected_commit[:7]}.zip"
    with zipfile.ZipFile(archive_path, "x", zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for name in files:
            info = zipfile.ZipInfo(name, (1980, 1, 1, 0, 0, 0))
            info.create_system, info.external_attr = 3, (stat.S_IFREG | 0o644) << 16
            info.compress_type = zipfile.ZIP_DEFLATED
            with archive.open(info, "w") as output:
                observed, _ = read_checked(source / name, output, identities[name])
            require(observed == files[name], "Source bytes changed during archiving: " + name)
    archive_audit = audit(archive_path, expected_commit, expected_tree)
    with zipfile.ZipFile(archive_path) as archive:
        require(set(archive.namelist()) == set(files), "ZIP file inventory differs from original source")
        for name in files:
            with archive.open(name) as handle:
                size, checksum = digest(handle)
            require({"bytes": size, "sha256": checksum} == files[name], "ZIP bytes differ: " + name)

    for name in SELECTED:
        target = destination / name
        target.parent.mkdir(parents=True, exist_ok=True)
        with target.open("xb") as output:
            observed, _ = read_checked(source / name, output, identities[name])
        require(observed == files[name], "Source bytes changed during copying: " + name)
        with target.open("rb") as handle:
            size, checksum = digest(handle)
        require({"bytes": size, "sha256": checksum} == files[name], "Readable copy differs: " + name)
    final_files, final_identities = inventory(source)
    require(final_files == files and final_identities == identities, "Source changed during retention")
    with (destination / "archive-audit.json").open("x", encoding="utf-8") as output:
        output.write(json.dumps(archive_audit, indent=2, sort_keys=True) + "\n")
    record = {"schema_version": "1.0", "status": "passed",
        "scope": "local_output_byte_retention_and_archive_integrity",
        "retained_utc": dt.datetime.now(dt.timezone.utc).isoformat(), "original_output_root": str(source),
        "source_revision": expected_commit, "source_tree": expected_tree,
        "started_utc": receipt["started_utc"], "finished_utc": receipt["finished_utc"],
        "recorded_numerical_runtime": {"name": numerical.get("runtime"), "version": numerical.get("runtime_version")},
        "python_test_count": int(counts[0][0]), "python_test_elapsed_seconds": float(counts[0][1]),
        "python_executable_recorded": receipt["commands"][1]["argv"][0],
        "retention_interpreter": sys.version, "semantic_replay_executed_by_retention": False,
        "original_execution_authenticated": False, "native_matlab_executed": False,
        "archive": {"path": archive_path.name, "bytes": archive_audit["archive_bytes"],
            "sha256": archive_audit["archive_sha256"], "member_count": archive_audit["member_count"],
            "uncompressed_file_bytes": archive_audit["uncompressed_file_bytes"], "created_from_local_files": True},
        "receipt": {"path": "acceptance.json", **files["acceptance.json"]},
        "archive_audit_path": "archive-audit.json", "inventory_entries": len(receipt["files"]),
        "readable_selection_complete": False,
        "readable_copies": [{"path": name, "original_relative_path": name, **files[name]} for name in SELECTED],
        "notes": ["The ZIP contains every original output file; empty directories are not archived.",
                  "Readable copies are a partial selection; original JSON, paths and timestamps are unchanged.",
                  "Receipt claims and byte preservation do not authenticate original execution or calibration."]}
    with (destination / "record.json").open("x", encoding="utf-8") as output:
        output.write(json.dumps(record, indent=2, sort_keys=True) + "\n")
    return record


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("destination", type=Path)
    parser.add_argument("--expected-commit", required=True)
    parser.add_argument("--expected-tree", required=True)
    args = parser.parse_args()
    try:
        record = retain(args.source, args.destination, args.expected_commit, args.expected_tree)
    except (OSError, ValueError, TypeError, KeyError, IndexError, RecursionError,
            zipfile.BadZipFile, zipfile.LargeZipFile, NotImplementedError, RuntimeError) as exc:
        print("FAIL: " + str(exc), file=sys.stderr)
        return 1
    print(json.dumps(record, indent=2, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
