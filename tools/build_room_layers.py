#!/usr/bin/env python3
"""Build a transparent foreground layer from the Stage 2 tavern illustration.

The original illustration remains the room background. This extracted layer
contains the front edges of tables and kitchen counters so actors can be drawn
between the background and furniture, producing correct depth/occlusion.
"""
from __future__ import annotations

import argparse
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

# Coordinates are authored against the original 1672x941 Stage 2 art.
FOREGROUND_POLYGONS = [
    # Lower-left dining table: top, apron, and near benches.
    [(345, 600), (520, 535), (535, 575), (360, 650)],
    [(385, 650), (540, 585), (560, 625), (410, 700)],
    [(235, 595), (295, 605), (300, 635), (250, 625)],
    # Middle dining table: front apron and front bench.
    [(845, 660), (1025, 590), (1040, 630), (860, 710)],
    [(870, 700), (1025, 640), (1050, 680), (895, 750)],
    # Right dining table: front apron and front bench.
    [(1290, 640), (1485, 560), (1505, 600), (1310, 680)],
    [(1340, 690), (1500, 625), (1550, 670), (1385, 735)],
    # Kitchen island front fascia only.
    [(1265, 510), (1435, 445), (1450, 485), (1280, 550)],
]


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--input", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()

    source = Image.open(args.input).convert("RGBA")
    if source.size != (1672, 941):
        raise SystemExit(
            f"Unexpected tavern background dimensions {source.size}; "
            "review foreground polygon coordinates before continuing."
        )

    mask = Image.new("L", source.size, 0)
    draw = ImageDraw.Draw(mask)
    for polygon in FOREGROUND_POLYGONS:
        draw.polygon(polygon, fill=255)

    # A 1px dilation closes tiny anti-aliased gaps at the furniture edges.
    mask = mask.filter(ImageFilter.MaxFilter(3))
    foreground = Image.new("RGBA", source.size, (0, 0, 0, 0))
    foreground.paste(source, (0, 0), mask)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    foreground.save(args.output, optimize=True)

    # The output must be transparent outside furniture foreground regions.
    alpha = foreground.getchannel("A")
    if alpha.getbbox() is None or alpha.getextrema()[0] != 0:
        raise SystemExit("Foreground layer transparency validation failed.")
    print(f"ROOM_LAYERS: PASS {args.output} {source.width}x{source.height}")


if __name__ == "__main__":
    main()
