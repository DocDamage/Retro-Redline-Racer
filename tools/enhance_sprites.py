"""Re-render the imported vehicles' 16 directions with cleaner pixel art.

The importer rotated each small upright sprite with nearest-neighbour sampling, which drops and
doubles pixels at diagonal angles. This pass rebuilds every frame from the upright source:

1. Alpha is made binary and headlight/taillight pixels are added at the body corners.
2. RotSprite-style rotation: three Scale2x passes (8x), nearest rotation, centre sampling back down.
3. A 1px dark outline (4-neighbour, outside) for readability on grass, dirt and asphalt. Aseprite's
   Outline command is used when the Aseprite CLI can save files; otherwise the identical
   4-neighbour outline is drawn here.

Original atlases are kept in .sprite_sources/ (ignored by Godot) so the pass is repeatable.
Only the generated Top-Down and Iconic atlases are changed; the supplied Wheels in Pixels art is not.
"""

import argparse
import hashlib
import json
import shutil
import subprocess
import tempfile
from pathlib import Path

from PIL import Image

from import_assets import ROOT, dump

PACKS = {"top_down_500", "iconic_cars"}
VERSION = 1
OUTLINE = (18, 20, 26, 255)
HEADLIGHT = (255, 243, 196, 255)
TAILLIGHT = (214, 38, 42, 255)
ASEPRITE_CANDIDATES = [
    Path("C:/Program Files (x86)/Steam/steamapps/common/Aseprite/Aseprite.exe"),
    Path("C:/Program Files/Aseprite/Aseprite.exe"),
]
OUTLINE_LUA = """
local spr = app.open(app.params["in"])
app.command.Outline{ ui=false, color=Color{r=18,g=20,b=26,a=255}, bgColor=Color{r=0,g=0,b=0,a=0}, place="outside", matrix="circle" }
spr:saveCopyAs(app.params["out"])
"""


def binary_alpha(image: Image.Image) -> Image.Image:
    pixels = [(r, g, b, 255) if a >= 128 else (0, 0, 0, 0) for r, g, b, a in image.getdata()]
    out = Image.new("RGBA", image.size)
    out.putdata(pixels)
    return out


def add_lights(image: Image.Image, bike: bool) -> Image.Image:
    """The upright frame points up: headlights go on the top row corners, taillights on the bottom."""
    out = image.copy()
    px = out.load()
    rows = [y for y in range(out.height) if any(px[x, y][3] for x in range(out.width))]
    if len(rows) < 6:
        return out
    def corners(y: int) -> list:
        cols = [x for x in range(out.width) if px[x, y][3]]
        if not cols:
            return []
        if bike or cols[-1] - cols[0] < 4:
            return [(cols[0] + cols[-1]) // 2]
        return [cols[0] + 1, cols[-1] - 1]
    for x in corners(rows[0] + 1):
        px[x, rows[0] + 1] = HEADLIGHT
    for x in corners(rows[-1] - 1):
        px[x, rows[-1] - 1] = TAILLIGHT
    return out


def scale2x(image: Image.Image) -> Image.Image:
    w, h = image.size
    src = image.load()
    out = Image.new("RGBA", (w * 2, h * 2))
    dst = out.load()
    for y in range(h):
        for x in range(w):
            p = src[x, y]
            a = src[x, y - 1] if y > 0 else p
            b = src[x + 1, y] if x < w - 1 else p
            c = src[x - 1, y] if x > 0 else p
            d = src[x, y + 1] if y < h - 1 else p
            if c == a and c != d and a != b:
                e0 = a
            else:
                e0 = p
            e1 = b if a == b and a != c and b != d else p
            e2 = c if d == c and d != b and c != a else p
            e3 = d if b == d and b != a and d != c else p
            dst[2 * x, 2 * y] = e0
            dst[2 * x + 1, 2 * y] = e1
            dst[2 * x, 2 * y + 1] = e2
            dst[2 * x + 1, 2 * y + 1] = e3
    return out


def rotsprite(big: Image.Image, angle: float, cell: int, factor: int = 8) -> Image.Image:
    rotated = big.rotate(angle, resample=Image.Resampling.NEAREST)
    src = rotated.load()
    out = Image.new("RGBA", (cell, cell))
    dst = out.load()
    half = factor // 2
    for y in range(cell):
        for x in range(cell):
            dst[x, y] = src[x * factor + half, y * factor + half]
    return out


def outline(image: Image.Image) -> Image.Image:
    out = image.copy()
    src = image.load()
    dst = out.load()
    w, h = image.size
    for y in range(h):
        for x in range(w):
            if src[x, y][3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3]:
                    dst[x, y] = OUTLINE
                    break
    return out


def aseprite_path() -> Path | None:
    """Return an Aseprite executable that can actually write files (the Steam build needs Steam)."""
    for candidate in ASEPRITE_CANDIDATES:
        if not candidate.exists():
            continue
        with tempfile.TemporaryDirectory() as folder:
            probe_in = Path(folder) / "in.png"
            probe_out = Path(folder) / "out.png"
            Image.new("RGBA", (4, 4), (255, 0, 0, 255)).save(probe_in)
            script = Path(folder) / "outline.lua"
            script.write_text(OUTLINE_LUA, encoding="utf-8")
            subprocess.run([str(candidate), "-b", "--script-param", f"in={probe_in}", "--script-param",
                            f"out={probe_out}", "--script", str(script)], capture_output=True, timeout=60)
            if probe_out.exists():
                return candidate
    return None


def aseprite_outline(executable: Path, image: Image.Image) -> Image.Image:
    with tempfile.TemporaryDirectory() as folder:
        source = Path(folder) / "in.png"
        target = Path(folder) / "out.png"
        script = Path(folder) / "outline.lua"
        image.save(source)
        script.write_text(OUTLINE_LUA, encoding="utf-8")
        subprocess.run([str(executable), "-b", "--script-param", f"in={source}", "--script-param",
                        f"out={target}", "--script", str(script)], check=True, capture_output=True, timeout=120)
        with Image.open(target) as result:
            return result.convert("RGBA")


def enhance(root: Path = ROOT, only: list | None = None, use_aseprite: bool = True) -> dict:
    catalog_path = root / "data/asset_catalog.json"
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    executable = aseprite_path() if use_aseprite else None
    changed = 0
    for vid, entry in sorted(catalog["vehicles"].items()):
        if entry.get("source_pack") not in PACKS or (only and vid not in only):
            continue
        livery = entry["liveries"]["default"]
        relative = livery["path"].replace("res://assets/", "")
        atlas_path = root / "assets" / relative
        source_path = root / ".sprite_sources" / relative
        if not source_path.exists():
            source_path.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(atlas_path, source_path)
        with Image.open(source_path) as source:
            atlas = source.convert("RGBA")
        cell = atlas.height
        upright = add_lights(binary_alpha(atlas.crop((0, 0, cell, cell))), entry["stats"].get("bike", False))
        big = scale2x(scale2x(scale2x(upright)))
        frames = Image.new("RGBA", (cell * 16, cell))
        for index in range(16):
            frames.alpha_composite(rotsprite(big, index * 22.5, cell), (index * cell, 0))
        frames = aseprite_outline(executable, frames) if executable else outline(frames)
        bounds = []
        for index in range(16):
            box = frames.crop((index * cell, 0, (index + 1) * cell, cell)).getchannel("A").getbbox()
            bounds.append(list(box) if box else [0, 0, cell, cell])
        frames.save(atlas_path)
        right = int(livery["right_frame"])
        frames.crop((right * cell, 0, (right + 1) * cell, cell)).save(root / entry["thumbnail"].replace("res://", ""))
        livery["alpha_bounds"] = bounds
        catalog["textures"][relative]["sha256"] = hashlib.sha256(atlas_path.read_bytes()).hexdigest()
        catalog["textures"][relative]["enhanced"] = VERSION
        changed += 1
    staging = catalog_path.with_suffix(".json.tmp")
    dump(staging, catalog)
    staging.replace(catalog_path)
    return {"enhanced": changed, "outline": "aseprite" if executable else "python"}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT)
    parser.add_argument("--only", nargs="*", help="vehicle IDs to process")
    parser.add_argument("--no-aseprite", action="store_true")
    args = parser.parse_args()
    print(json.dumps(enhance(args.root, args.only, not args.no_aseprite), indent=2))
