"""Generate the winter terrain atlases from the supplied tile shapes.

Each output keeps the 12x4 layout and alpha mask of a supplied 192x64 atlas, so road edges, corners
and the fill tile line up exactly as the originals do. Only the colours are new:

  snow.png        ground snow (from grass.png's ragged shapes)
  ice.png         sheet ice (from sand_clean.png)
  snow_road.png   packed-snow stage road with plowed banks (from race_track_3.png)
  winter_road.png asphalt dusted with snow and salt near the edges (from race_track_2.png)

The supplied atlases are not modified. Output goes to assets/generated/tilesets/.
Usage: python tools/terrain_textures.py
"""
from __future__ import annotations

import hashlib
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "assets" / "Wheels_in_pixels" / "Tilesets"
OUTPUT = ROOT / "assets" / "generated" / "tilesets"


def noise(x: int, y: int, salt: int) -> float:
    """Deterministic per-pixel value in [0, 1)."""
    digest = hashlib.blake2b(f"{x},{y},{salt}".encode(), digest_size=4).digest()
    return int.from_bytes(digest, "little") / 2**32


def luminance(pixel: tuple[int, int, int, int]) -> float:
    r, g, b, _ = pixel
    return 0.299 * r + 0.587 * g + 0.114 * b


def edge_distance(alpha: Image.Image, limit: int = 3) -> list[list[int]]:
    """Distance in pixels (capped) from each opaque pixel to the nearest transparent one."""
    w, h = alpha.size
    a = alpha.load()
    far = [[limit if a[x, y] > 0 else 0 for y in range(h)] for x in range(w)]
    for _ in range(limit):
        changed = False
        for x in range(w):
            for y in range(h):
                if far[x][y] == 0:
                    continue
                near = min(far[nx][ny] if 0 <= nx < w and 0 <= ny < h else 0
                           for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)))
                if near + 1 < far[x][y]:
                    far[x][y] = near + 1
                    changed = True
        if not changed:
            break
    return far


def ranked(image: Image.Image) -> dict[tuple[int, int], float]:
    """Luminance rank of every opaque pixel, 0 darkest to 1 brightest."""
    px = image.load()
    cells = [(luminance(px[x, y]), x, y) for x in range(image.width) for y in range(image.height) if px[x, y][3] > 0]
    cells.sort()
    count = max(1, len(cells) - 1)
    return {(x, y): index / count for index, (_, x, y) in enumerate(cells)}


def snow(source: Image.Image) -> Image.Image:
    out = Image.new("RGBA", source.size)
    src, dst = source.load(), out.load()
    rank = ranked(source)
    rim = edge_distance(source.getchannel("A"))
    for (x, y), r in rank.items():
        n = noise(x, y, 11)
        if r < 0.12:
            colour = (172, 188, 212)
        elif r < 0.38:
            colour = (204, 216, 232)
        else:
            colour = (234, 240, 248)
        if n > 0.985:
            colour = (255, 255, 255)
        if rim[x][y] == 1:
            colour = (190, 204, 226)
        dst[x, y] = (*colour, src[x, y][3])
    return out


def ice(source: Image.Image) -> Image.Image:
    out = Image.new("RGBA", source.size)
    src, dst = source.load(), out.load()
    rim = edge_distance(source.getchannel("A"))
    for x in range(source.width):
        for y in range(source.height):
            alpha = src[x, y][3]
            if alpha == 0:
                continue
            u, v = x % 16, y % 16
            streak = (u + v * 2) % 11 == 0 and noise(x // 3, y // 3, 5) > 0.35
            crack = (u * 3 - v) % 13 == 0 and noise(x // 4, y // 4, 7) > 0.72
            colour = (156, 204, 226)
            if noise(x // 2, y // 2, 9) > 0.6:
                colour = (166, 212, 232)
            if streak:
                colour = (208, 238, 248)
            if crack:
                colour = (112, 160, 190)
            if rim[x][y] == 1:
                colour = (226, 242, 250)
            dst[x, y] = (*colour, alpha)
    return out


def snow_road(source: Image.Image) -> Image.Image:
    out = Image.new("RGBA", source.size)
    src, dst = source.load(), out.load()
    rank = ranked(source)
    rim = edge_distance(source.getchannel("A"))
    for (x, y), r in rank.items():
        n = noise(x, y, 13)
        colour = (198, 206, 218) if r < 0.45 else (212, 220, 230)
        if n > 0.93:
            colour = (184, 192, 206)
        # The supplied road's darker rim becomes plowed snowbanks.
        if rim[x][y] <= 2:
            colour = (246, 249, 253) if rim[x][y] == 2 else (222, 230, 242)
        dst[x, y] = (*colour, src[x, y][3])
    return out


def winter_road(source: Image.Image) -> Image.Image:
    out = source.copy()
    src, dst = source.load(), out.load()
    rim = edge_distance(source.getchannel("A"), 4)
    body = luminance(src[16 * 10 + 8, 16 * 1 + 8]) if src[16 * 10 + 8, 16 * 1 + 8][3] else 60.0
    for x in range(source.width):
        for y in range(source.height):
            r, g, b, a = src[x, y]
            if a == 0:
                continue
            asphalt = abs(luminance(src[x, y]) - body) < 25 and max(r, g, b) - min(r, g, b) < 40
            if not asphalt:
                continue
            n = noise(x, y, 17)
            # Cooler asphalt with salt speckle, drifted snow along the edges.
            colour = (max(0, r - 6), max(0, g - 2), min(255, b + 8))
            if n > 0.985:
                colour = (118, 122, 136)
            if rim[x][y] <= 2 and n > 0.35:
                colour = (226, 232, 242) if rim[x][y] == 1 else (184, 192, 206)
            dst[x, y] = (*colour, a)
    return out


RECIPES = {
    "snow": ("grass", snow),
    "ice": ("sand_clean", ice),
    "snow_road": ("race_track_3", snow_road),
    "winter_road": ("race_track_2", winter_road),
}


def main() -> None:
    OUTPUT.mkdir(parents=True, exist_ok=True)
    for name, (base, recipe) in RECIPES.items():
        with Image.open(SOURCE / f"{base}.png") as handle:
            source = handle.convert("RGBA")
        if source.size != (192, 64):
            raise SystemExit(f"{base}.png must be 192x64")
        result = recipe(source)
        result.save(OUTPUT / f"{name}.png")
        print(f"{name}.png from {base}.png")


if __name__ == "__main__":
    main()
