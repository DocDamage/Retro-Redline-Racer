"""Pick the featured ("hero") roster: the cars to hand-tune, approve and show first.

All Wheels in Pixels and Iconic Cars vehicles are in, since they have hand-drawn art and
the rivals drive them. The large generated pack adds a few representatives per tier: for
each tier, one car per family (in FAMILY_ORDER), the one rated closest to that tier's
median, so the picks are typical of their class rather than outliers.

Run after importing vehicles; writes data/hero_roster.json. The game falls back to the
whole roster when the file is missing, so this is safe to rerun or delete.
"""
import json
import statistics
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / "data" / "asset_catalog.json"
OUT = ROOT / "data" / "hero_roster.json"
HAND_DRAWN = {"wheels_in_pixels", "iconic_cars"}
TIERS = ["economy", "sport", "performance", "grand_touring", "supercar"]
FAMILY_ORDER = ["rally", "muscle", "offroad", "super"]
PER_TIER = 3


def pick(vehicles: dict) -> list:
    chosen = [v["id"] for v in vehicles.values() if v.get("source_pack", "wheels_in_pixels") in HAND_DRAWN]
    generated = [v for v in vehicles.values() if v.get("source_pack", "wheels_in_pixels") not in HAND_DRAWN]
    for tier in TIERS:
        pool = [v for v in generated if v.get("tier") == tier]
        if not pool:
            continue
        median = statistics.median(int(v["stats"]["rating"]) for v in pool)
        taken = 0
        for family in FAMILY_ORDER:
            family_pool = [v for v in pool if v.get("family") == family]
            if not family_pool or taken >= PER_TIER:
                continue
            best = min(family_pool, key=lambda v: (abs(int(v["stats"]["rating"]) - median), v["id"]))
            chosen.append(best["id"])
            taken += 1
    return sorted(set(chosen))


def main() -> None:
    vehicles = json.loads(CATALOG.read_text(encoding="utf-8"))["vehicles"]
    ids = pick(vehicles)
    OUT.write_text(json.dumps({"schema": 1, "vehicles": ids}, indent=1) + "\n", encoding="utf-8")
    print(f"{len(ids)} featured vehicles written to {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
