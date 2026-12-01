#!/usr/bin/env python3
"""Audit Phase 5 acceptance ZIP integrity without extracting or replaying it.

Usage: python3 audit_archive.py ARCHIVE --expected-commit SHA --expected-tree SHA
This checks retained bytes and receipt claims, not numerical semantics, original
filesystem identities, process execution, calibration or cryptographic authorship.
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

LABELS = ["dependencies-before", "python-tests", "all-numerical-gates"]
LABELS += [f"phase{n}-runner-failures" for n in range(1, 6)]
LABELS += [f"phase{n}-{kind}" for n in range(1, 6)
           for kind in ("demo", "demo-repeat", "artifact-verification")]
LABELS += ["dependencies-after"]
REPEAT_COUNTS = (31, 31, 66, 49, 59)
RECEIPT_KEYS = set("schema_version phase status release_accepted development "
    "source_revision source_tree source_clean_at_start started_utc commands "
    "repeat_identity_checks synthetic calibrated_alev4 native_matlab_executed "
    "source_clean_at_end files finished_utc".split())


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha(value, digits):
    return isinstance(value, str) and re.fullmatch("[0-9a-f]{%d}" % digits, value) is not None


def safe_path(name, directory=False):
    require(isinstance(name, str) and name, "Empty or non-text member path")
    require("\\" not in name and ":" not in name
            and all(ord(c) >= 32 and ord(c) != 127 for c in name), "Unsafe member path: " + name)
    trimmed = name[:-1] if directory and name.endswith("/") else name
    require(all(part not in ("", ".", "..") for part in trimmed.split("/")),
            "Noncanonical or traversing member path: " + name)
    return trimmed


def pairs(items):
    value = {}
    for key, item in items:
        require(key not in value, "Duplicate receipt JSON field: " + key)
        value[key] = item
    return value


def no_constant(token):
    raise ValueError("Nonfinite receipt JSON token: " + token)


def fingerprint(information):
    return (information.st_dev, information.st_ino, information.st_size,
            information.st_mtime_ns, information.st_ctime_ns)


def digest(stream):
    result, size = hashlib.sha256(), 0
    for block in iter(lambda: stream.read(1024 * 1024), b""):
        result.update(block)
        size += len(block)
    return size, result.hexdigest()


def check_receipt(receipt, actual, expected_commit, expected_tree):
    require(isinstance(receipt, dict) and set(receipt) == RECEIPT_KEYS, "Receipt schema differs")
    require(receipt["schema_version"] == "1.0" and type(receipt["phase"]) is int
            and receipt["phase"] == 5 and receipt["status"] == "passed", "Phase 5 passed receipt required")
    for key in ("release_accepted", "source_clean_at_start", "source_clean_at_end", "synthetic"):
        require(receipt[key] is True, key + " must be true")
    for key in ("development", "calibrated_alev4", "native_matlab_executed"):
        require(receipt[key] is False, key + " must be false")
    require(receipt["source_revision"] == expected_commit and receipt["source_tree"] == expected_tree,
            "Receipt source commit/tree differs from the requested candidate")
    times = [dt.datetime.fromisoformat(receipt[key]) for key in ("started_utc", "finished_utc")]
    require(all(t.utcoffset() == dt.timedelta(0) for t in times) and times[1] >= times[0],
            "Receipt requires ordered UTC timestamps")
    inventory = receipt["files"]
    require(isinstance(inventory, dict) and set(inventory) == set(actual) - {"acceptance.json"},
            "Receipt inventory does not cover exactly the archive output files")
    for name, item in inventory.items():
        safe_path(name)
        require(isinstance(item, dict) and set(item) == {"bytes", "sha256"}
                and type(item["bytes"]) is int and item["bytes"] >= 0 and sha(item["sha256"], 64),
                "Malformed file inventory entry: " + name)
        require(item == actual[name], "Archive bytes disagree with receipt inventory: " + name)
    commands = receipt["commands"]
    require(isinstance(commands, list) and len(commands) == 24, "Exactly 24 commands are required")
    for index, (entry, label) in enumerate(zip(commands, LABELS), 1):
        require(isinstance(entry, dict) and set(entry) == {"label", "argv", "exit_code", "stdout", "stderr"},
                "Malformed command entry")
        require(entry["label"] == label and type(entry["exit_code"]) is int and entry["exit_code"] == 0,
                "Missing, reordered or failed command: " + label)
        argv = entry["argv"]
        require(isinstance(argv, list) and argv and all(isinstance(x, str) and x for x in argv),
                "Malformed command argv: " + label)
        if label.startswith("dependencies-"):
            require(argv[1:] == ["scripts/verify_submodules.py", "--require-checkout"],
                    "Dependency command differs: " + label)
        elif label == "python-tests":
            require(argv[1:] == ["-m", "unittest", "discover", "-s", "scripts/tests", "-v"],
                    "Complete Python discovery command differs")
        elif label == "all-numerical-gates" or label.endswith(("-demo", "-demo-repeat")):
            require(len(argv) == 5 and argv[1:4] == ["--no-gui", "--quiet", "--eval"],
                    "Numerical command is not a separate native invocation: " + label)
            if label == "all-numerical-gates":
                require(argv[4].startswith("addpath('matlab'); r=run_phase5_tests(")
                        and argv[4].endswith(",true); assert(r.phase5_passed);"),
                        "Complete numerical prerequisite invocation differs")
            else:
                require(argv[4].startswith("addpath('matlab'); setup_project(true); "
                        + label.split("-")[0] + "_demo(")
                        and argv[4].replace("\\", "/").endswith("/" + label.split("-")[0]
                        + "/" + label.split("-", 1)[1] + "');"), "Demo invocation differs: " + label)
        stdout = f"logs/{index:02d}-{label}.stdout.txt"
        if label.endswith("runner-failures"):
            stdout = f"phase5/validation/{label}.json"
            number = int(label[5])
            script = "test_runner_failure.py" if number == 1 else f"test_phase{number}_runner_failure.py"
            require(len(argv) == 4 and argv[1:3] == ["scripts/" + script, "--octave"],
                    "Runner-failure invocation differs: " + label)
        elif label.endswith("artifact-verification"):
            phase = label.split("-")[0]
            stdout = f"{phase}/validation/{phase}-acceptance.json"
            require(len(argv) == 7 and argv[1] == f"scripts/verify_{phase}_artifacts.py"
                    and argv[3:6] == ["--expected-commit", expected_commit, "--compare-dir"]
                    and Path(argv[6]) == Path(argv[2]) / "demo-repeat",
                    "Artifact command does not identify the expected verifier/source: " + label)
        require(entry["stdout"] == stdout and entry["stderr"] == f"logs/{index:02d}-{label}.stderr.txt",
                "Command output paths differ: " + label)
        require(entry["stdout"] in inventory and entry["stderr"] in inventory,
                "Command output is absent: " + label)
    repeats = receipt["repeat_identity_checks"]
    require(isinstance(repeats, list) and len(repeats) == 5, "Exactly five repeat checks are required")
    for phase, (entry, count) in enumerate(zip(repeats, REPEAT_COUNTS), 1):
        expected = {"phase": phase, "status": "passed", "nonaliased": True,
            "primary": f"phase{phase}/demo", "repeat": f"phase{phase}/demo-repeat",
            "primary_file_count": count, "repeat_file_count": count}
        require(isinstance(entry, dict) and entry == expected and entry.get("nonaliased") is True
                and all(type(entry.get(k)) is int for k in ("phase", "primary_file_count", "repeat_file_count")),
                f"Phase {phase} repeat receipt differs")
        sets = []
        for key in ("primary", "repeat"):
            prefix = entry[key] + "/"
            sets.append({name[len(prefix):]: item for name, item in actual.items() if name.startswith(prefix)})
        require(len(sets[0]) == count and len(sets[1]) == count and sets[0] == sets[1],
                f"Phase {phase} actual repeat file inventories or bytes differ")


def audit(archive, expected_commit, expected_tree):
    require(sha(expected_commit, 40) and sha(expected_tree, 40), "Expected commit/tree must be full Git SHAs")
    archive = Path(archive)
    observed = archive.lstat()
    require(stat.S_ISREG(observed.st_mode) and observed.st_size <= 512 * 1024**2,
            "Archive must be a regular non-symlink file of at most 512 MiB")
    with archive.open("rb") as handle:
        before = os.fstat(handle.fileno())
        require(fingerprint(before) == fingerprint(observed), "Archive identity changed before opening")
        archive_bytes, archive_sha = digest(handle)
        handle.seek(0)
        with zipfile.ZipFile(handle) as bundle:
            members = bundle.infolist()
            require(1 <= len(members) <= 10000, "Archive member count exceeds bounds")
            require(sum(i.file_size for i in members) <= 1024**3, "Archive expands beyond 1 GiB")
            names, files, directories = set(), {}, set()
            for info in members:
                require(info.orig_filename == info.filename, "ZIP member spelling was truncated")
                name = safe_path(info.filename, info.is_dir())
                require(name not in names, "Duplicate or colliding ZIP member: " + name)
                names.add(name)
                kind = stat.S_IFMT(info.external_attr >> 16)
                require(not info.flag_bits & 1, "Encrypted ZIP members are unsupported")
                if info.is_dir():
                    require(kind in (0, stat.S_IFDIR) and info.file_size == 0, "Invalid directory member")
                    directories.add(name)
                else:
                    require(kind in (0, stat.S_IFREG), "Symlink or unsupported ZIP member: " + name)
                    files[name] = info
            for name in names:
                require(not any("/".join(name.split("/")[:i]) in files for i in range(1, len(name.split("/")))),
                        "A file is used as a parent directory: " + name)
            require("acceptance.json" in files and files["acceptance.json"].file_size <= 2_000_000,
                    "Missing or oversized root acceptance.json")
            data = bundle.read(files["acceptance.json"])
            receipt = json.loads(data.decode("utf-8"), object_pairs_hook=pairs, parse_constant=no_constant)
            actual = {}
            for name, info in files.items():
                with bundle.open(info) as member:
                    size, checksum = digest(member)
                require(size == info.file_size, "ZIP member size disagrees: " + name)
                actual[name] = {"bytes": size, "sha256": checksum}
            check_receipt(receipt, actual, expected_commit, expected_tree)
        require(fingerprint(os.fstat(handle.fileno())) == fingerprint(before)
                and fingerprint(archive.lstat()) == fingerprint(before), "Archive changed during audit")
    return {"status": "passed", "scope": "archive_integrity_and_receipt_consistency",
        "semantic_verification_executed": False, "original_process_execution_authenticated": False,
        "original_filesystem_identities_reestablished": False,
        "archive": str(archive), "archive_bytes": archive_bytes, "archive_sha256": archive_sha,
        "member_count": len(members), "file_count": len(files), "directory_count": len(directories),
        "uncompressed_file_bytes": sum(item["bytes"] for item in actual.values()),
        "receipt_sha256": actual["acceptance.json"]["sha256"], "inventory_entries": len(receipt["files"]),
        "command_count": 24, "repeat_check_count": 5, "repeat_files_per_tree": list(REPEAT_COUNTS),
        "source_revision": expected_commit, "source_tree": expected_tree}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("--expected-commit", required=True)
    parser.add_argument("--expected-tree", required=True)
    args = parser.parse_args()
    try:
        result = audit(args.archive, args.expected_commit, args.expected_tree)
    except (OSError, ValueError, TypeError, KeyError, IndexError, RecursionError,
            zipfile.BadZipFile, zipfile.LargeZipFile, NotImplementedError, RuntimeError) as exc:
        print("FAIL: " + str(exc), file=sys.stderr)
        return 1
    print(json.dumps(result, indent=2, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
