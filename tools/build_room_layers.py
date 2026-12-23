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
    [(220, 560), (380, 500), (520, 555), (355, 640)],
    [(350, 630), (520, 555), (545, 610), (370, 700)],
    [(225, 595), (365, 555), (400, 590), (260, 650)],
    [(385, 645), (540, 585), (560, 635), (410, 705)],
    # Middle dining table.
    [(710, 620), (875, 540), (1025, 600), (845, 690)],
    [(845, 690), (1025, 600), (1045, 650), (865, 740)],
    [(700, 650), (785, 610), (835, 650), (750, 690)],
    [(870, 690), (1015, 645), (1050, 700), (900, 760)],
    # Right dining table.
    [(1140, 605), (1335, 520), (1485, 575), (1290, 670)],
    [(1290, 670), (1485, 575), (1510, 630), (1310, 720)],
    [(1125, 640), (1225, 600), (1280, 640), (1180, 695)],
    [(1320, 690), (1480, 625), (1550, 680), (1385, 755)],
    # Kitchen preparation counter in the upper-right.
    [(1160, 450), (1320, 390), (1435, 450), (1265, 520)],
    [(1265, 520), (1435, 450), (1450, 495), (1280, 565)],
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
