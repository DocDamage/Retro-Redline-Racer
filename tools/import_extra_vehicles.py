"""Build deterministic 16-direction atlases from the supplied single-pose vehicle packs."""

import argparse
import hashlib
import io
import json
import math
import re
from pathlib import Path
from zipfile import ZipFile

from PIL import Image

from import_assets import ROOT, direction_index, dump


TOP_DOWN = "top_down_500"
ICONIC = "iconic_cars"
PACKS = {TOP_DOWN, ICONIC}
ICONIC_CELLS = [
    ((0, 0, 128, 291), "super", False),
    ((128, 0, 246, 269), "muscle", False),
    ((246, 0, 355, 268), "rally", False),
    ((355, 0, 475, 265), "super", False),
    ((0, 291, 125, 525), "muscle", False),
    ((130, 279, 200, 525), "bike", True),
    ((200, 279, 263, 525), "bike", True),
    ((263, 279, 328, 525), "bike", True),
    ((355, 266, 475, 525), "super", False),
]
# Authored game presets for unlabelled art. Values are not real vehicle specifications.
TUNES = {
    "rally": (980, 38, 6.2, 8.1, 1.04, .56, .65, 38, 0, 10500, 505),
    "muscle": (1450, 45, 7.4, 8.4, 1.02, .52, 0, 34, 0, 21000, 585),
    "offroad": (1900, 35, 5.8, 8.0, .99, .56, .5, 35, 0, 19500, 520),
    "super": (1120, 50, 8.6, 9.8, 1.14, .48, 0, 32, .0003, 32000, 690),
    "bike": (220, 38, 7.4, 8.2, 1.02, .48, 0, 34, 0, 9500, 490),
}


def png_bytes(image: Image.Image) -> bytes:
    stream = io.BytesIO()
    image.save(stream, format="PNG")
    return stream.getvalue()


def source_art(archive: ZipFile, name: str) -> Image.Image:
    entry = archive.getinfo(name)
    if entry.is_dir() or entry.file_size > 4_000_000:
        raise ValueError(f"Invalid source sprite: {name}")
    with Image.open(io.BytesIO(archive.read(entry))) as image:
        if image.width * image.height > 2_000_000:
            raise ValueError(f"Source sprite is too large: {name}")
        return image.convert("RGBA")


def crop_body(image: Image.Image) -> Image.Image:
    bounds = image.getchannel("A").getbbox()
    if bounds is None:
        raise ValueError("An expected vehicle sprite is empty")
    return image.crop(bounds)


def infer_family(body: Image.Image) -> str:
    ratio = body.width / body.height
    if ratio < .33:
        return "bike"
    if ratio > .57 or body.height >= 45:
        return "offroad"
    if body.height >= 38:
        return "muscle"
    return "rally"


def vehicle_geometry(length: int, width: int, override: dict) -> dict:
    anchors = {
        "front_axle": [round(length * .31, 2), 0], "rear_axle": [round(-length * .31, 2), 0],
        "headlights": [round(length * .45, 2), 0], "exhaust": [round(-length * .47, 2), 0],
    }
    anchors.update(override.get("anchors", {}))
    zero = float(override.get("zero_deg", -90))
    step = override.get("step_sign", -1)
    size = override.get("size_px", [min(27, round(length * .86, 2)), min(13.5, round(width * .79, 2))])
    if step not in (-1, 1) or not math.isfinite(zero):
        raise ValueError("Invalid sprite orientation")
    if zero.is_integer():
        zero = int(zero)
    if not isinstance(size, list) or len(size) != 2 or not (4 <= size[0] <= 64 and 2 <= size[1] <= 64):
        raise ValueError("Invalid collision dimensions")
    if any(not isinstance(point, list) or len(point) != 2 or not all(map(math.isfinite, point))
           for point in anchors.values()) or anchors["rear_axle"][0] >= anchors["front_axle"][0]:
        raise ValueError("Invalid vehicle anchors")
    wheelbase = length * .62 / 5
    if "anchors" in override:
        wheelbase = (anchors["front_axle"][0] - anchors["rear_axle"][0]) / 5
    return {"anchors": anchors, "size_px": size, "zero_deg": zero, "step_sign": int(step),
            "wheelbase": round(max(1.0, wheelbase), 3)}


def build_vehicle(catalog, root, body, vehicle_id, pack, member, family, override=None):
    length = max(15, min(30, round(body.height * .71))) if pack == TOP_DOWN else (25 if family == "bike" else 29)
    # Keep additions inside the tightest stock grid's existing design footprint.
    width = max(5, min(17, round(length * body.width / body.height)))
    geometry = vehicle_geometry(length, width, override or {})
    resampling = Image.Resampling.NEAREST if pack == TOP_DOWN else Image.Resampling.LANCZOS
    body = body.resize((width, length), resampling)
    cell = math.ceil(math.hypot(width, length)) + 4
    upright = Image.new("RGBA", (cell, cell))
    upright.alpha_composite(body, ((cell - width) // 2, (cell - length) // 2))
    atlas = Image.new("RGBA", (cell * 16, cell))
    bounds = []
    for index in range(16):
        frame = upright.rotate(index * 22.5, resample=Image.Resampling.NEAREST)
        atlas.alpha_composite(frame, (index * cell, 0))
        bounds.append(list(frame.getchannel("A").getbbox()))

    relative = f"ExtendedVehicles/{pack}/{vehicle_id}.png"
    destination = root / "assets" / relative
    destination.parent.mkdir(parents=True, exist_ok=True)
    atlas_bytes = png_bytes(atlas)
    destination.write_bytes(atlas_bytes)
    thumbnail = root / "assets/generated" / f"{vehicle_id}.png"
    thumbnail.parent.mkdir(parents=True, exist_ok=True)
    right_frame = direction_index(0, geometry["zero_deg"], geometry["step_sign"])
    atlas.crop((right_frame * cell, 0, (right_frame + 1) * cell, cell)).save(thumbnail)
    path = "res://assets/" + relative
    catalog["textures"][relative] = {
        "path": path, "size": [cell * 16, cell], "sha256": hashlib.sha256(atlas_bytes).hexdigest(),
        "source_pack": pack,
    }
    mass, top, accel, brake, mu, weight, drive, steer, downforce, price, rating = TUNES[family]
    catalog["vehicles"][vehicle_id] = {
        "id": vehicle_id, "family": family, "source_pack": pack, "source_member": member,
        "size_px": geometry["size_px"],
        "anchors": geometry["anchors"],
        "stats": {
            "mass": mass, "top": top, "accel": accel, "brake": brake, "mu": mu,
            "front_weight": weight, "front_drive": drive, "steer_deg": steer,
            "downforce": downforce, "price": price, "rating": rating, "electric": False,
            "bike": family == "bike", "loose_grip": 1.25 if family in {"rally", "offroad"} else 1.0,
            "wheelbase": geometry["wheelbase"],
        },
        "thumbnail": f"res://assets/generated/{vehicle_id}.png",
        "liveries": {"default": {"path": path, "frame_size": [cell, cell],
                                  "zero_deg": geometry["zero_deg"], "step_sign": geometry["step_sign"],
                                  "right_frame": right_frame, "alpha_bounds": bounds}},
    }


def import_vehicles(top_down: Path, iconic: Path, root: Path) -> dict:
    path = root / "data/asset_catalog.json"
    catalog = json.loads(path.read_text(encoding="utf-8"))
    overrides_path = root / "data/asset_overrides.json"
    overrides = json.loads(overrides_path.read_text(encoding="utf-8")) if overrides_path.exists() else {}
    for kind in ("vehicles", "textures"):
        catalog[kind] = {key: entry for key, entry in catalog[kind].items()
                         if entry.get("source_pack") not in PACKS}
    with ZipFile(top_down) as archive:
        members = [entry.filename for entry in archive.infolist() if not entry.is_dir()]
        expected = {f"Car ({number}).png" for number in range(1, 523)}
        if len(members) != len(expected) or set(members) != expected:
            raise ValueError("The numbered pack must contain the 522 expected vehicle sprites")
        for number in range(1, 523):
            member = f"Car ({number}).png"
            body = crop_body(source_art(archive, member))
            vehicle_id = f"TopDown_{number:03d}"
            build_vehicle(catalog, root, body, vehicle_id, TOP_DOWN, member, infer_family(body), overrides.get(vehicle_id))
    with ZipFile(iconic) as archive:
        member = "free_iconic_cars_sprites.png"
        sheet = source_art(archive, member)
        if sheet.size != (475, 525):
            raise ValueError("Unexpected Iconic Cars sprite sheet size")
        for index, (box, family, turn) in enumerate(ICONIC_CELLS, 1):
            body = crop_body(sheet.crop(box))
            if turn:
                body = body.transpose(Image.Transpose.ROTATE_180)
            vehicle_id = f"Iconic_{index:02d}"
            build_vehicle(catalog, root, body, vehicle_id, ICONIC, member, family, overrides.get(vehicle_id))
    catalog["counts"] = {
        "vehicles": len(catalog["vehicles"]),
        "liveries": sum(len(v["liveries"]) for v in catalog["vehicles"].values()),
        "textures": len(catalog["textures"]),
    }
    staging = path.with_suffix(".json.tmp")
    dump(staging, catalog)
    staging.replace(path)
    return catalog["counts"]


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("top_down", type=Path)
    parser.add_argument("iconic", type=Path)
    parser.add_argument("--root", type=Path, default=ROOT)
    args = parser.parse_args()
    print(json.dumps(import_vehicles(args.top_down, args.iconic, args.root), indent=2))
