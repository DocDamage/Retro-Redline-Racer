"""Draw the trackside props with Aseprite and copy them into assets/generated/props/.

Aseprite runs headless on tools/aseprite/trackside_props.lua. The Steam build of Aseprite only writes
files reliably inside the system temporary folder, so it renders there and this script copies the
results. Usage: python tools/make_props.py
"""
from __future__ import annotations

import json
import shutil
import subprocess
import tempfile
from pathlib import Path

from PIL import Image

from enhance_sprites import aseprite_path

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "tools" / "aseprite" / "trackside_props.lua"
OUTPUT = ROOT / "assets" / "generated" / "props"


def main() -> None:
    executable = aseprite_path()
    if executable is None:
        raise SystemExit("Aseprite is needed to draw the props (start Steam for the Steam build).")
    OUTPUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as folder:
        result = subprocess.run([str(executable), "-b", "--script-param", f"out={folder}", "--script", str(SCRIPT)],
                                capture_output=True, text=True, timeout=300)
        made = sorted(Path(folder).glob("*.png"))
        if not made:
            raise SystemExit("Aseprite produced no props:\n" + result.stdout + result.stderr)
        sizes = {}
        for path in made:
            shutil.copyfile(path, OUTPUT / path.name)
            with Image.open(path) as image:
                sizes[path.stem] = list(image.size)
    (OUTPUT / "props.json").write_text(json.dumps({"schema": 1, "sizes": sizes}, indent=1, sort_keys=True) + "\n", encoding="utf-8")
    print(f"Aseprite drew {len(sizes)} props into {OUTPUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
