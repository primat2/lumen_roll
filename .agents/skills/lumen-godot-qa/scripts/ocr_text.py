#!/usr/bin/env python3
"""Read visible text and pixel bounding boxes from a screenshot.

Developer-only helper. Requires:
    python -m pip install rapidocr_onnxruntime pillow

Usage:
    python .agents/skills/lumen-godot-qa/scripts/ocr_text.py screenshots/title.png

Notes:
    - OCR may omit symbols (✦, ·, —), and often collapses spaces. Judge wording
      together with bounding boxes and panel geometry.
    - Boxes are in screenshot pixels: (x0,y0)-(x1,y1). At 1280x720, x1 should
      stay below ~1276 and y1 below ~715 to avoid clipping.
"""

from __future__ import annotations

import sys


def main() -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    path = sys.argv[1]
    try:
        from rapidocr_onnxruntime import RapidOCR
    except ImportError:
        print("Missing dependency. Run: python -m pip install rapidocr_onnxruntime pillow")
        return 2
    try:
        result, _ = RapidOCR()(path)
    except Exception as exc:  # keep the helper friendly for a novice's terminal
        print(f"Could not read image {path!r}: {exc}")
        return 1
    rows = []
    for item in result or []:
        box, text, confidence = item
        xs = [float(point[0]) for point in box]
        ys = [float(point[1]) for point in box]
        rows.append((min(ys), min(xs), max(xs), max(ys), float(confidence), str(text)))
    for y0, x0, x1, y1, confidence, text in sorted(rows):
        print(f"({x0:4.0f},{y0:3.0f})-({x1:4.0f},{y1:3.0f}) {confidence:.2f} | {text}")
    if not rows:
        print("(no readable text found)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
