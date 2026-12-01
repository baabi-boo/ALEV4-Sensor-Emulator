#!/usr/bin/env python3
"""Plot actual, independently verified Phase 5 P6 previews without recoloring.

Requires matplotlib and numpy. The scientific/demo verifier comes from an
explicit repository layout; its scripts/ and fixtures/phase5/ must match the
requested source commit. Demo verification is not release acceptance.
"""
import argparse
import hashlib
import importlib.util
import io
import json
from pathlib import Path
import re
import subprocess
import sys


def require(condition, message):
    if not condition:
        raise ValueError(message)


def verifier_from(repository, commit):
    require(re.fullmatch(r"[0-9a-f]{40}", commit), "Expected commit must be a full Git SHA")
    repository = Path(repository).resolve(strict=True)
    command = ["git", "-C", str(repository)]
    subprocess.run(command + ["diff", "--quiet", commit, "--", "scripts", "fixtures/phase5"], check=True)
    untracked = subprocess.check_output(command + ["ls-files", "--others", "--exclude-standard",
                                                    "--", "scripts", "fixtures/phase5"])
    require(not untracked, "Verifier scripts/fixtures have untracked inputs")
    path = repository / "scripts/verify_phase5_artifacts.py"
    spec = importlib.util.spec_from_file_location("phase5_demo_figure_verifier", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def ppm_pixels(content, image_size):
    """Decode only the exact frozen P6 header and row-major uint8 RGB payload."""
    import numpy as np
    height, width = image_size
    require(type(height) is int and type(width) is int and height > 0 and width > 0,
            "P6 dimensions must be positive integers")
    header = f"P6\n{width} {height}\n255\n".encode("ascii")
    require(content.startswith(header) and len(content) == len(header) + 3 * height * width,
            "P6 header, dimensions or payload length differs")
    return np.frombuffer(content[len(header):], dtype=np.uint8).reshape(height, width, 3)


def load_demo(directory, repository, commit):
    verifier = verifier_from(repository, commit)
    directory = verifier.directory_path(directory)
    summary_path = directory / "phase5-demo-summary.json"
    summary_bytes = verifier.bounded(summary_path, verifier.MAX_JSON)
    summary = verifier.read_json(summary_path)
    source = verifier.phase3.provenance(summary["provenance"], complete=True)
    verifier.phase3.expected_revision(source, commit)
    files, _ = verifier.verify_demo(directory, source=source)
    require(len(files) == 59 and len(summary["frames"]) == 14, "Complete frozen demo required")
    panels = []
    for frame in summary["frames"]:
        records = {entry["path"]: entry for entry in frame["files"]}
        contents = []
        for key in ("preview_file", "preview_metadata_file"):
            record = records[frame[key]]
            content = verifier.bounded(directory / frame[key], record["byte_count"])
            require(len(content) == record["byte_count"]
                    and hashlib.sha256(content).hexdigest() == record["sha256"],
                    "Preview bytes changed after independent verification")
            contents.append(content)
        panels.append((frame, ppm_pixels(contents[0], frame["image_size"]), json.loads(contents[1])))
    require(verifier.bounded(summary_path, verifier.MAX_JSON) == summary_bytes,
            "Demo summary changed during figure preparation")
    return directory, summary, summary_bytes, panels


def render(panels, summary, commit, summary_sha):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    from matplotlib.patches import Rectangle
    plt.rcParams.update({"font.family": "DejaVu Sans", "font.size": 10,
                         "text.color": "#182630", "axes.labelcolor": "#344957"})
    fig, grid = plt.subplots(5, 3, figsize=(13, 14.8), facecolor="#f6f8fa")
    fig.subplots_adjust(left=.045, right=.965, top=.895, bottom=.065, wspace=.24, hspace=.57)
    for index, ((frame, pixels, preview), axis) in enumerate(zip(panels, grid.flat), 1):
        axis.imshow(pixels, interpolation="nearest", resample=False, origin="upper")
        axis.set_title(f"{index:02d}  {frame['name']}", loc="left", fontsize=10, fontweight="bold", pad=7)
        axis.set_xticks([]); axis.set_yticks([])
        for spine in axis.spines.values():
            spine.set_color("#b9c6ce"); spine.set_linewidth(.7)
        domain = "AWG4 to sRGB" if preview["source_domain"] == "awg4_linear" else "Camera RGB as linear sRGB (assumed)"
        height, width = frame["image_size"]
        axis.set_xlabel(f"Invalid {preview['invalid_pixel_count']}  |  Unknown {preview['unknown_reconstruction_pixel_count']}"
                        f"  |  {width} × {height} pixels\n{preview['exposure_stops']:g} EV  ·  {domain}",
                        fontsize=8.3, labelpad=8, linespacing=1.5)
    legend = list(grid.flat)[-1]
    legend.axis("off")
    legend.text(0, 1, "Reading the previews", fontsize=13, fontweight="bold", va="top", transform=legend.transAxes)
    legend.add_patch(Rectangle((0, .75), .06, .07, color="#ff00ff", transform=legend.transAxes))
    legend.text(.09, .795, "Invalid-pixel replacement", fontsize=9, va="center", transform=legend.transAxes)
    legend.text(0, .64, "Magenta can also be a valid color.\n"
                "Use masks/counts to interpret validity.\n"
                "Unknown counts exclude invalid pixels.\n\n"
                "Exposure, hard clipping, sRGB transfer and\n8-bit rounding are declared preview operations.\n\n"
                "Unchanged P6 RGB; nearest-neighbor scaling.\n"
                "Synthetic fixtures and assumed camera mapping.\nNo measured or calibrated camera look.",
                fontsize=9, va="top", linespacing=1.5, transform=legend.transAxes)
    fig.text(.045, .969, "Synthetic color development", fontsize=27, fontweight="bold", va="top")
    fig.text(.045, .938, "Phase 5  ·  14 frozen fixtures  ·  Separate display previews", fontsize=13)
    fig.text(.045, .918, "Explicit normalization and mapping assumptions; scientific arrays remain in the color bundles.",
             fontsize=10, color="#526978")
    runtime = summary["runtime"]
    fig.text(.045, .027, f"Source {commit}  |  {runtime['name']} {runtime['version']}  |  59 independently verified demo files",
             fontsize=8, color="#526978")
    fig.text(.045, .014, "Demo verification and this figure do not establish release acceptance or camera calibration.",
             fontsize=8, color="#526978")
    buffer = io.BytesIO()
    try:
        fig.savefig(buffer, format="png", dpi=160, facecolor=fig.get_facecolor(),
                    metadata={"SourceCommit": commit, "DemoSummarySHA256": summary_sha,
                              "Description": "Synthetic Phase 5 previews; assumed mapping; no camera calibration."})
    finally:
        plt.close(fig)
    return buffer.getvalue()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("demo_dir", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--expected-commit", required=True)
    parser.add_argument("--verifier-repo", type=Path, default=Path(__file__).resolve().parents[3])
    args = parser.parse_args()
    try:
        require(args.output.suffix.lower() == ".png", "Output must be a new .png file")
        output = args.output.parent.resolve(strict=True) / args.output.name
        require(not output.exists() and not output.is_symlink(), "Output already exists")
        directory, summary, source_bytes, panels = load_demo(args.demo_dir, args.verifier_repo, args.expected_commit)
        require(not output.is_relative_to(directory), "Figure output must be outside the verified demo tree")
        summary_sha = hashlib.sha256(source_bytes).hexdigest()
        content = render(panels, summary, args.expected_commit, summary_sha)
        with output.open("xb") as handle:
            handle.write(content)
        print(json.dumps({"status": "created", "figure": str(output), "bytes": len(content),
            "sha256": hashlib.sha256(content).hexdigest(), "source_revision": args.expected_commit,
            "demo_summary_sha256": summary_sha, "frame_count": 14, "verified_demo_file_count": 59,
            "release_acceptance_established_by_figure": False,
            "plot_script_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest()}, indent=2))
    except (OSError, ValueError, KeyError, TypeError, subprocess.CalledProcessError, ImportError) as exc:
        print("FAIL: " + str(exc), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
