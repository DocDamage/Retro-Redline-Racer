"""Give every imported vehicle a distinct, deterministic tier, specialty and stat line.

The 531 imported sprites carry no real-world data, so the tuner reads what the art shows:
body length, width-to-length ratio and how much of the bounding box is painted. Those
measurements choose a performance tier (Economy to Supercar) and a specialty that trades
one strength for a weakness. A stable per-vehicle hash spreads cars inside each tier so no
two imported vehicles share a stat line. All values are authored game balance, not
manufacturer specifications. The 26 hand-tuned base vehicles are left unchanged.
"""

import argparse
import hashlib
import json
from pathlib import Path

from PIL import Image

from import_assets import ROOT, dump

PACKS = {"top_down_500", "iconic_cars"}
MAX_TRIM = 1.3
MAX_TOP = 82.0
TIERS = ["economy", "sport", "performance", "grand_touring", "supercar"]
TIER_CLASS = {"economy": "D", "sport": "C", "performance": "B", "grand_touring": "A", "supercar": "S"}
# Share of the 522 numbered cars in each tier, cheapest first. Iconic Cars are always supercars.
TIER_SHARE = [0.27, 0.33, 0.23, 0.12, 0.05]
# Per-tier ranges: top speed m/s, acceleration m/s^2, braking m/s^2, dry grip, steering degrees,
# downforce coefficient and price. The low end of the next tier overlaps the top of this one.
TIER_RANGES = {
    "economy": {"top": (27, 34), "accel": (4.2, 5.5), "brake": (6.6, 7.6), "mu": (0.90, 0.98), "steer": (36, 40), "down": (0, 0), "price": (3200, 7800)},
    "sport": {"top": (35, 42), "accel": (5.8, 7.2), "brake": (7.4, 8.5), "mu": (0.97, 1.04), "steer": (34, 39), "down": (0, 0.0001), "price": (8000, 17000)},
    "performance": {"top": (42, 50), "accel": (7.4, 9.2), "brake": (8.4, 9.8), "mu": (1.03, 1.11), "steer": (32, 37), "down": (0.0001, 0.0003), "price": (17500, 34000)},
    "grand_touring": {"top": (50, 59), "accel": (9.2, 11.6), "brake": (9.6, 11.2), "mu": (1.10, 1.19), "steer": (31, 35), "down": (0.0002, 0.0005), "price": (36000, 62000)},
    "supercar": {"top": (62, 74), "accel": (12.5, 16.0), "brake": (12.0, 15.5), "mu": (1.22, 1.40), "steer": (29, 33), "down": (0.0005, 0.0013), "price": (68000, 160000)},
}
FAMILY_MASS = {"rally": (900, 1250), "muscle": (1350, 1750), "offroad": (1700, 2600), "super": (1050, 1450), "bike": (160, 260)}
# Each specialty multiplies the tier baseline; the products stay near 1.0 so tiers hold their class.
SPECIALTIES = {
    "balanced": {"label": "Balanced", "event": "any", "mods": {}},
    "sprinter": {"label": "Sprinter", "event": "drag", "mods": {"accel": 1.16, "top": 0.93, "final_drive": 1.10, "boost_power": 1.15}},
    "speedster": {"label": "Top speed", "event": "circuit", "mods": {"top": 1.09, "accel": 0.92, "steer_deg": 0.94, "downforce": 0.8}},
    "handler": {"label": "Grip handler", "event": "circuit", "mods": {"mu": 1.07, "steer_deg": 1.06, "top": 0.95, "downforce": 1.4}},
    "drifter": {"label": "Drift", "event": "drift", "mods": {"mu": 0.93, "steer_deg": 1.12, "front_weight": 0.94, "accel": 1.04, "tire_wear": 0.8}},
    "dirt": {"label": "Loose surface", "event": "rally", "mods": {"loose_grip": 1.22, "mu": 0.96, "top": 0.96, "front_drive": 1.0}},
    "brawler": {"label": "Bruiser", "event": "elimination", "mods": {"mass": 1.28, "durability": 1.6, "accel": 0.95, "brake": 0.95}},
    "stopper": {"label": "Late braker", "event": "circuit", "mods": {"brake": 1.16, "mu": 1.03, "top": 0.97}},
    "rain": {"label": "All-weather", "event": "rain", "mods": {"wet_grip": 1.25, "mu": 0.98, "tire_wear": 0.85}},
    "nitro": {"label": "Nitro", "event": "drag", "mods": {"boost_power": 1.45, "boost_regen": 1.35, "accel": 0.96}},
}
FAMILY_SPECIALTIES = {
    "rally": ["dirt", "drifter", "balanced", "rain", "sprinter", "handler"],
    "muscle": ["sprinter", "speedster", "drifter", "nitro", "brawler", "balanced"],
    "offroad": ["dirt", "brawler", "rain", "balanced", "sprinter"],
    "super": ["speedster", "handler", "stopper", "balanced", "nitro", "sprinter"],
    "bike": ["sprinter", "handler", "dirt", "balanced", "speedster"],
}
ICONIC_SPECIALTIES = {
    "Iconic_01": "speedster", "Iconic_02": "sprinter", "Iconic_03": "dirt", "Iconic_04": "handler",
    "Iconic_05": "nitro", "Iconic_06": "sprinter", "Iconic_07": "handler", "Iconic_08": "speedster",
    "Iconic_09": "stopper",
}


def unit(vehicle_id: str, salt: str) -> float:
    digest = hashlib.sha256(f"{vehicle_id}:{salt}".encode()).digest()
    return int.from_bytes(digest[:8], "big") / 2 ** 64


def lerp(span: tuple, t: float) -> float:
    return span[0] + (span[1] - span[0]) * t


def silhouette(root: Path, entry: dict) -> dict:
    length, width = entry["size_px"]
    fill = 0.75
    thumbnail = root / entry["thumbnail"].replace("res://", "")
    if thumbnail.exists():
        with Image.open(thumbnail) as image:
            alpha = image.convert("RGBA").getchannel("A")
            box = alpha.getbbox()
            if box:
                crop = alpha.crop(box)
                painted = sum(1 for value in crop.getdata() if value > 32)
                fill = painted / max(1, crop.width * crop.height)
    aspect = width / max(1.0, length)
    # Long, narrow, tapered bodies read as faster cars; boxy, wide ones as utility vehicles.
    sport = (1.0 - min(1.0, aspect / 0.75)) * 0.55 + min(1.0, length / 27.0) * 0.25 + (1.0 - fill) * 0.20
    return {"length": length, "aspect": aspect, "fill": fill, "sport": sport}


def assign_tiers(root: Path, catalog: dict) -> dict:
    numbered = [vid for vid, entry in catalog["vehicles"].items() if entry.get("source_pack") == "top_down_500"]
    shapes = {vid: silhouette(root, catalog["vehicles"][vid]) for vid in numbered}
    # Rank by sportiness with a small deterministic jitter so similar silhouettes still spread out.
    def score(vid: str) -> float:
        vehicle = catalog["vehicles"][vid]
        penalty = 0.12 if vehicle.get("body_family", vehicle["family"]) == "offroad" else 0.0
        return shapes[vid]["sport"] + unit(vid, "rank") * 0.10 - penalty
    ranked = sorted(numbered, key=score)
    tiers = {}
    start = 0
    for index, share in enumerate(TIER_SHARE):
        count = len(ranked) - start if index == len(TIER_SHARE) - 1 else round(len(ranked) * share)
        for position, vid in enumerate(ranked[start:start + count]):
            tiers[vid] = (TIERS[index], (position + 0.5) / max(1, count))
        start += count
    for vid, entry in catalog["vehicles"].items():
        if entry.get("source_pack") == "iconic_cars":
            tiers[vid] = ("supercar", 0.35 + 0.6 * unit(vid, "iconic"))
    return tiers


def tune_vehicle(vid: str, entry: dict, tier: str, position: float) -> None:
    # The silhouette family is kept so rerunning the tuner is idempotent after promotions to "super".
    family = entry.setdefault("body_family", entry["family"])
    bike = family == "bike"
    if tier == "supercar" and family in {"muscle", "rally"} and entry.get("source_pack") == "top_down_500":
        family = "super"
    if tier == "grand_touring" and family == "offroad":
        position *= 0.8
    ranges = TIER_RANGES[tier]
    # Blend tier position with independent per-stat noise so stats are not perfectly correlated.
    def pick(key: str, weight: float = 0.6) -> float:
        return lerp(ranges[key], position * weight + unit(vid, key) * (1.0 - weight))
    if vid in ICONIC_SPECIALTIES:
        specialty = ICONIC_SPECIALTIES[vid]
    else:
        options = FAMILY_SPECIALTIES[family]
        specialty = options[int(unit(vid, "specialty") * len(options)) % len(options)]
    mass_span = FAMILY_MASS[family]
    stats = {
        "mass": lerp(mass_span, unit(vid, "mass") * 0.7 + (1.0 - position) * 0.3),
        "top": pick("top"), "accel": pick("accel"), "brake": pick("brake", 0.4), "mu": pick("mu", 0.5),
        "front_weight": lerp((0.44, 0.58), unit(vid, "balance")),
        "front_drive": {"rally": 0.65, "offroad": 0.5}.get(family, 0.0) if unit(vid, "drive") < 0.75 else (0.35 if not bike else 0.0),
        "steer_deg": pick("steer", 0.3), "downforce": pick("down", 0.5),
        "loose_grip": 1.25 if family in {"rally", "offroad"} else (1.05 if family == "muscle" else 1.0),
        "boost_power": 4.0 * lerp((0.9, 1.15), unit(vid, "boost")),
        "boost_regen": 8.0 * lerp((0.85, 1.15), unit(vid, "regen")),
        "durability": lerp((0.85, 1.2), unit(vid, "durability")) * (1.25 if family == "offroad" else 1.0) * (0.7 if bike else 1.0),
        "wet_grip": lerp((0.9, 1.08), unit(vid, "wet")),
        "tire_wear": lerp((0.85, 1.2), unit(vid, "wear")),
        "final_drive": lerp((0.94, 1.06), unit(vid, "gearing")),
    }
    if bike:
        stats["front_drive"] = 0.0
        stats["accel"] *= 1.08
        stats["steer_deg"] = min(stats["steer_deg"], 34)
    if family == "offroad":
        stats["top"] *= 0.94
        stats["mu"] *= 0.97
    for key, factor in SPECIALTIES[specialty]["mods"].items():
        if key == "front_drive":
            stats[key] = max(stats[key], 0.5) if not bike else 0.0
        else:
            stats[key] *= factor
    # Calibration trim from measured ratings keeps each car inside its tier's class.
    trim = min(MAX_TRIM, float(entry.get("tier_trim", 1.0)))
    stats["top"] *= trim
    stats["accel"] *= trim
    stats["brake"] *= trim ** 0.5
    stats["mu"] *= trim ** 0.35
    stats["mu"] = min(stats["mu"], 1.42)
    stats["top"] = min(stats["top"], MAX_TOP)
    stats["front_weight"] = min(0.62, max(0.4, stats["front_weight"]))
    wheelbase = entry["stats"]["wheelbase"]
    price = lerp(ranges["price"], position * 0.8 + unit(vid, "price") * 0.2)
    entry["family"] = family
    entry["tier"] = tier
    entry["specialty"] = specialty
    entry["stats"] = {
        "mass": round(stats["mass"]), "top": round(stats["top"], 1), "accel": round(stats["accel"], 2),
        "brake": round(stats["brake"], 2), "mu": round(stats["mu"], 3), "front_weight": round(stats["front_weight"], 3),
        "front_drive": round(stats["front_drive"], 2), "steer_deg": round(stats["steer_deg"], 1),
        "downforce": round(stats["downforce"], 5), "price": int(round(price / 250.0) * 250),
        "rating": entry["stats"].get("rating", 500), "electric": False, "bike": bike,
        "loose_grip": round(stats["loose_grip"], 3), "wheelbase": wheelbase,
        "boost_power": round(stats["boost_power"], 2), "boost_regen": round(stats["boost_regen"], 2),
        "durability": round(stats["durability"], 2), "wet_grip": round(stats["wet_grip"], 3),
        "tire_wear": round(stats["tire_wear"], 3), "final_drive": round(stats["final_drive"], 3),
    }


def base_profile(entry: dict, measured_class: str | None = None) -> tuple:
    """Specialty and tier labels for the hand-tuned base roster, derived from their authored stats."""
    stats = entry["stats"]
    family = entry["family"]
    if stats["loose_grip"] > 1.1 and family != "offroad":
        specialty = "dirt" if stats["front_drive"] > 0 else "drifter"
    elif family == "offroad":
        specialty = "brawler"
    elif stats["accel"] / max(1, stats["top"]) > 0.2:
        specialty = "sprinter"
    elif stats["mu"] >= 1.15:
        specialty = "handler"
    elif stats["top"] >= 45:
        specialty = "speedster"
    else:
        specialty = "balanced"
    if measured_class:
        return {value: key for key, value in TIER_CLASS.items()}[measured_class], specialty
    rating = stats["rating"]
    tier = "supercar" if rating >= 800 else "grand_touring" if rating >= 700 else "performance" if rating >= 580 else "sport" if rating >= 460 else "economy"
    return tier, specialty


def calibrate(catalog: dict, ratings_path: Path) -> int:
    """Nudge imported cars whose measured class (from tools/bake_ratings.gd) misses their tier."""
    measured = json.loads(ratings_path.read_text(encoding="utf-8")).get("vehicles", {})
    order = "DCBAS"
    misses = 0
    for vid, entry in catalog["vehicles"].items():
        if entry.get("source_pack") not in PACKS or vid not in measured:
            continue
        gap = order.index(TIER_CLASS[entry["tier"]]) - order.index(measured[vid]["class"])
        if gap:
            misses += 1
            current = float(entry.get("tier_trim", 1.0))
            if gap > 0 and current >= MAX_TRIM:
                # Out of headroom: list the car in the class it actually measures instead of inflating it.
                entry["tier_override"] = {value: key for key, value in TIER_CLASS.items()}[measured[vid]["class"]]
                continue
            trim = current * (1.05 if gap > 0 else 0.96)
            entry["tier_trim"] = round(min(MAX_TRIM, max(0.7, trim)), 4)
    return misses


def tune(root: Path = ROOT, calibrate_from: Path | None = None) -> dict:
    path = root / "data/asset_catalog.json"
    catalog = json.loads(path.read_text(encoding="utf-8"))
    misses = calibrate(catalog, calibrate_from) if calibrate_from else None
    tiers = assign_tiers(root, catalog)
    ratings_file = root / "data/vehicle_ratings.json"
    measured = json.loads(ratings_file.read_text(encoding="utf-8")).get("vehicles", {}) if ratings_file.exists() else {}
    for vid, entry in catalog["vehicles"].items():
        if entry.get("source_pack") in PACKS:
            tier, position = tiers[vid]
            tune_vehicle(vid, entry, entry.get("tier_override", tier), position)
        else:
            entry["tier"], entry["specialty"] = base_profile(entry, measured.get(vid, {}).get("class"))
    staging = path.with_suffix(".json.tmp")
    dump(staging, catalog)
    staging.replace(path)
    summary = {}
    for entry in catalog["vehicles"].values():
        summary[entry["tier"]] = summary.get(entry["tier"], 0) + 1
    signatures = {json.dumps({k: v for k, v in e["stats"].items() if k not in ("price", "rating")}, sort_keys=True)
                  for e in catalog["vehicles"].values()}
    return {"tiers": summary, "distinct_stat_lines": len(signatures), "vehicles": len(catalog["vehicles"]), "class_misses_before": misses}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT)
    parser.add_argument("--calibrate", action="store_true", help="adjust trims from data/vehicle_ratings.json first")
    args = parser.parse_args()
    ratings = args.root / "data/vehicle_ratings.json" if args.calibrate else None
    print(json.dumps(tune(args.root, ratings), indent=2))
