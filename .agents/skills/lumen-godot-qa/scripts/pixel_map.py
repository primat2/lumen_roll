#!/usr/bin/env python3
"""Turn a screenshot into a compact text colour map and brightness summary.

Developer-only helper. Requires Pillow:
    python -m pip install pillow

Usage:
    python .agents/skills/lumen-godot-qa/scripts/pixel_map.py screenshots/title.png [cols] [rows]

This is a composition/readability check, not a substitute for human eyes. Each
character is the nearest letter from COLORS for the box-averaged screenshot
color (see the printed legend). The summary also reports how many pixels are
very bright/dark, which catches blank or washed-out renders quickly.
"""

from __future__ import annotations

import sys
from collections import Counter
from pathlib import Path

from PIL import Image


COLORS = {
    "K": "#1a1438",
    "d": "#281c4d",
    "P": "#4b347d",
    "V": "#7f6ce0",
    "L": "#ad8df5",
    "l": "#d4c3ff",
    "G": "#ffd166",
    "y": "#ffe8a3",
    "C": "#fff3d9",
    "W": "#fffdf5",
    "R": "#ff9cba",
    "r": "#ff758f",
    "O": "#ffb08e",
    "M": "#7fe7c4",
    "T": "#3fa99f",
    "c": "#79e6f2",
    "N": "#78c684",
    "g": "#5aa89b",
    "n": "#80c99a",
    "Q": "#7b70bc",
    "A": "#473876",
    "E": "#4c3e76",
    "p": "#f2d6aa",
    "b": "#000000",
    "o": "#ffb36b",
    "x": "#5c354a",
}


def rgb(hex_code: str) -> tuple[int, int, int]:
    hex_code = hex_code.lstrip("#")
    return tuple(int(hex_code[i : i + 2], 16) for i in (0, 2, 4))


def nearest(color: tuple[int, int, int]) -> str:
    best_key = "?"
    best_dist = 10**9
    for key, hex_code in COLORS.items():
        r, g, b = rgb(hex_code)
        dist = (color[0] - r) ** 2 + (color[1] - g) ** 2 + (color[2] - b) ** 2
        if dist < best_dist:
            best_dist = dist
            best_key = key
    return best_key


def main() -> int:
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    path = Path(sys.argv[1])
    columns = int(sys.argv[2]) if len(sys.argv) > 2 else 96
    rows = int(sys.argv[3]) if len(sys.argv) > 3 else 32
    if not path.exists():
        print(f"Screenshot not found: {path}")
        return 1
    image = Image.open(path).convert("RGB")
    width, height = image.size
    small = image.resize((columns, rows), Image.Resampling.BOX)
    print(f"{path} | {width}x{height} | {columns}x{rows} colour cells")
    print("Legend:", " ".join(f"{key}={value}" for key, value in COLORS.items()))
    for y in range(rows):
        line = []
        for x in range(columns):
            line.append(nearest(small.getpixel((x, y))))
        print("".join(line))

    # getcolors avoids the deprecated getdata() API in recent Pillow versions.
    colour_list = image.getcolors(maxcolors=width * height) or []
    if not colour_list:
        print("(could not collect exact pixel stats)")
        return 0
    total = width * height
    buckets: Counter[tuple[int, int, int]] = Counter()
    very_bright = 0
    very_dark = 0
    for count, (r, g, b) in colour_list:
        buckets[((r // 16) * 16, (g // 16) * 16, (b // 16) * 16)] += count
        if min(r, g, b) > 220:
            very_bright += count
        if max(r, g, b) < 35:
            very_dark += count
    print()
    print(f"Near-white pixels (min RGB > 220): {very_bright / total:.1%}")
    print(f"Near-black pixels (max RGB < 35): {very_dark / total:.1%}")
    print("Top colour buckets (RGB quantised to 16):")
    for col, count in buckets.most_common(12):
        print(f"  {col}  {count / total:.1%}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
