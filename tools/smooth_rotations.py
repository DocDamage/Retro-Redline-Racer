"""Builds 64-direction companions for every 16-direction vehicle sheet.

Each source sheet holds 16 frames, 22.5 degrees apart. This tool writes `<sheet>_dir64.png`
beside it with 64 frames, 5.625 degrees apart: every fourth frame is the original artwork
untouched, and the three frames between are the nearest original frame turned by a quarter,
half or three-quarter step with RotSprite (Scale2x three times, nearest-neighbour rotation,
centre sampling), so pixel clusters stay crisp instead of blurring or shearing.

The game uses a companion sheet when it exists (`RR_Catalog.directional`) and falls back to
the 16-frame sheet otherwise. Run again after adding or repainting vehicles; unchanged sheets
are skipped.

    python tools/smooth_rotations.py [--force] [--only NAME_SUBSTRING]
"""
from __future__ import annotations

import argparse
import json
import os
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / "data" / "asset_catalog.json"
SOURCE_FRAMES = 16
SUBDIVISION = 4
SUFFIX = "_dir64.png"


def scale2x(a: np.ndarray) -> np.ndarray:
    """EPX/Scale2x on an RGBA array: doubles size, keeps hard pixel-art edges."""
    p = np.pad(a, ((1, 1), (1, 1), (0, 0)), mode="edge")
    c = p[1:-1, 1:-1]
    up, down = p[:-2, 1:-1], p[2:, 1:-1]
    left, right = p[1:-1, :-2], p[1:-1, 2:]

    def same(x, y):
        return np.all(x == y, axis=-1)

    differ = ~same(up, down) & ~same(left, right)
    e0 = np.where((differ & same(left, up))[..., None], left, c)
    e1 = np.where((differ & same(up, right))[..., None], right, c)
    e2 = np.where((differ & same(left, down))[..., None], left, c)
    e3 = np.where((differ & same(down, right))[..., None], right, c)
    h, w = a.shape[:2]
    out = np.empty((h * 2, w * 2, a.shape[2]), dtype=a.dtype)
    out[0::2, 0::2], out[0::2, 1::2] = e0, e1
    out[1::2, 0::2], out[1::2, 1::2] = e2, e3
    return out


def rotsprite(frame: Image.Image, clockwise_degrees: float) -> Image.Image:
    """Turns one frame clockwise on screen (y down), keeping its size and centre."""
    if abs(clockwise_degrees) < 1e-6:
        return frame.copy()
    a = np.asarray(frame.convert("RGBA"))
    # Fully transparent pixels must match each other for Scale2x edge tests.
    a = np.where(a[..., 3:4] == 0, 0, a).astype(np.uint8)
    for _ in range(3):
        a = scale2x(a)
    big = Image.fromarray(a, "RGBA")
    # PIL turns counter-clockwise for positive angles.
    big = big.rotate(-clockwise_degrees, resample=Image.NEAREST, expand=False)
    b = np.asarray(big)
    # Sample the centre of each 8x8 block.
    small = b[4::8, 4::8]
    return Image.fromarray(np.ascontiguousarray(small), "RGBA")


def build(job: tuple[str, int, int, int]) -> str:
    path, width, height, step_sign = job
    source = ROOT / path.replace("res://", "")
    target = source.with_name(source.stem + SUFFIX)
    sheet = Image.open(source).convert("RGBA")
    if sheet.size != (width * SOURCE_FRAMES, height):
        return f"skip {path}: sheet is {sheet.size}, expected {(width * SOURCE_FRAMES, height)}"
    frames = [sheet.crop((i * width, 0, (i + 1) * width, height)) for i in range(SOURCE_FRAMES)]
    count = SOURCE_FRAMES * SUBDIVISION
    out = Image.new("RGBA", (width * count, height), (0, 0, 0, 0))
    step = 360.0 / count
    for k in range(count):
        base, part = divmod(k, SUBDIVISION)
        # Turn from the nearer original frame: forward from `base` for the first half,
        # back from the next frame for the rest.
        if part <= SUBDIVISION // 2:
            source_frame, offset = frames[base], part
        else:
            source_frame, offset = frames[(base + 1) % SOURCE_FRAMES], part - SUBDIVISION
        out.paste(rotsprite(source_frame, step_sign * step * offset), (k * width, 0))
    out.save(target, optimize=True)
    return f"wrote {target.relative_to(ROOT)}"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--force", action="store_true", help="rebuild sheets that are already current")
    parser.add_argument("--only", default="", help="only sheets whose path contains this text")
    args = parser.parse_args()
    catalog = json.loads(CATALOG.read_text(encoding="utf-8"))
    jobs: dict[str, tuple[str, int, int, int]] = {}
    for vehicle in catalog["vehicles"].values():
        for livery in vehicle["liveries"].values():
            path = livery["path"]
            if args.only and args.only not in path:
                continue
            source = ROOT / path.replace("res://", "")
            target = source.with_name(source.stem + SUFFIX)
            if not args.force and target.exists() and target.stat().st_mtime >= source.stat().st_mtime:
                continue
            width, height = livery["frame_size"]
            jobs[path] = (path, int(width), int(height), int(livery["step_sign"]))
    print(f"{len(jobs)} sheets to build")
    failures = 0
    with ProcessPoolExecutor(max_workers=max(1, (os.cpu_count() or 2) - 1)) as pool:
        for message in pool.map(build, jobs.values(), chunksize=4):
            if message.startswith("skip"):
                failures += 1
                print(message)
    print(f"done, {len(jobs) - failures} written, {failures} skipped")
    return 0 if failures == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
