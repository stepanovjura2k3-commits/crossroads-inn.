#!/usr/bin/env python3
from __future__ import annotations
import base64, hashlib, io, random, re
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "assets_src"
OUT = ROOT / "live_core" / "assets"
EXPECTED_SHA = "3195fb788ce18afd67620ca2a07dd506050b6aee23b2a12ad9f167fff18c7125"
CROPS = {
    "long_table": (1, 42, 258, 245),
    "round_table": (287, 36, 484, 241),
    "bar": (526, 4, 767, 257),
    "fireplace": (14, 253, 250, 510),
    "shelf": (516, 258, 768, 503),
    "prep_table": (270, 284, 500, 498),
}

def assemble_atlas():
    """Try the split and unsplit source chunks; accept only the known-good atlas."""
    fixed = [SRC / f"furniture_atlas.webp.b64.part{i:02d}" for i in range(2, 10)]

    def variants(index: int):
        split = [
            SRC / f"furniture_atlas.webp.b64.part{index:02d}a",
            SRC / f"furniture_atlas.webp.b64.part{index:02d}b",
        ]
        whole = SRC / f"furniture_atlas.webp.b64.part{index:02d}"
        result = []
        if all(path.is_file() for path in split):
            result.append(split)
        if whole.is_file():
            result.append([whole])
        return result

    first = variants(1)
    tenth = variants(10)
    eleventh = variants(11)
    if not first or not tenth or not eleventh or not all(path.is_file() for path in fixed):
        print("FURNITURE_ATLAS: source chunks are incomplete; using procedural art fallback")
        return None

    for first_parts in first:
        for tenth_parts in tenth:
            for last_parts in eleventh:
                parts = first_parts + fixed + tenth_parts + last_parts
                try:
                    encoded = "".join(
                        re.sub(r"\s+", "", path.read_text(encoding="ascii"))
                        for path in parts
                    )
                    raw = base64.b64decode(encoded)
                    atlas = Image.open(io.BytesIO(raw)).convert("RGBA")
                    if atlas.size != (768, 512):
                        continue
                    digest = hashlib.sha256(raw).hexdigest()
                    if digest == EXPECTED_SHA:
                        return atlas
                    print(f"FURNITURE_ATLAS: checksum mismatch for chunk variant ({digest})")
                except Exception as exc:
                    print(f"FURNITURE_ATLAS: chunk variant could not be decoded ({exc})")

    print("FURNITURE_ATLAS: no source chunk combination matched the validated atlas; using procedural art fallback")
    return None

def room_backdrop():
    """Build a layered, warm pixel-art tavern room with textured timber and floor."""
    w, h = 960, 540
    rng = random.Random(2026)
    im = Image.new("RGBA", (w, h), "#34231e")
    d = ImageDraw.Draw(im)

    # Back wall: deep oak panels, recessed mouldings and heavy structural beams.
    d.rectangle((0, 0, w, 178), fill="#503328")
    d.rectangle((0, 0, w, 15), fill="#261a18")
    d.rectangle((0, 15, w, 22), fill="#8a5c3c")
    for x in range(-6, w, 118):
        panel = rng.choice(["#67432f", "#704a34", "#62402e", "#765039"])
        d.rectangle((x + 7, 23, x + 110, 157), fill=panel)
        d.rectangle((x + 14, 30, x + 103, 151), fill="#56382b", outline="#38251f", width=3)
        d.rectangle((x + 19, 35, x + 98, 146), fill=panel)
        d.line((x + 19, 38, x + 98, 38), fill="#986847", width=2)
        d.line((x + 19, 143, x + 98, 143), fill="#3c2922", width=2)
        d.line((x + 23, 42, x + 23, 139), fill="#81583d", width=2)
        d.line((x + 94, 42, x + 94, 139), fill="#4a3025", width=2)
        for _ in range(15):
            gx = rng.randint(x + 25, x + 91)
            gy = rng.randint(43, 136)
            length = rng.randint(5, 28)
            tone = rng.choice(["#80583d", "#8a6042", "#4b3025", "#5a392a"])
            d.line((gx, gy, min(x + 95, gx + length), gy + rng.choice([-1, 0, 1])), fill=tone, width=1)

    # Main timber posts and crown beam.
    d.rectangle((0, 160, w, 178), fill="#37231e")
    d.rectangle((0, 165, w, 169), fill="#a16e48")
    for x in (0, 226, 438, 676, 936):
        d.rectangle((x, 14, x + 13, 177), fill="#30201c")
        d.rectangle((x + 3, 18, x + 7, 169), fill="#805237")
        d.line((x + 9, 20, x + 9, 168), fill="#4a3025", width=2)
        d.rectangle((x - 3, 17, x + 16, 25), fill="#986643")

    # Two tall leaded windows with a cool dusk view and heavy curtains.
    def draw_window(x):
        d.rectangle((x - 10, 28, x + 116, 150), fill="#291d1a", outline="#241918", width=5)
        d.rectangle((x - 3, 34, x + 109, 143), fill="#a06a43", outline="#d6a06a", width=3)
        d.rectangle((x + 4, 41, x + 102, 136), fill="#41504d")
        d.rectangle((x + 7, 44, x + 99, 133), fill="#62756b")
        d.rectangle((x + 7, 44, x + 99, 77), fill="#73857c")
        d.polygon([(x + 7, 103), (x + 29, 82), (x + 49, 99), (x + 70, 79), (x + 99, 104), (x + 99, 133), (x + 7, 133)], fill="#455b50")
        d.polygon([(x + 7, 116), (x + 28, 99), (x + 50, 114), (x + 72, 96), (x + 99, 116), (x + 99, 133), (x + 7, 133)], fill="#35473e")
        d.line((x + 7, 81, x + 99, 81), fill="#b9a17c", width=2)
        d.line((x + 53, 43, x + 53, 134), fill="#4c3023", width=7)
        d.line((x + 8, 88, x + 99, 88), fill="#4c3023", width=6)
        d.line((x + 56, 44, x + 56, 133), fill="#c18a56", width=1)
        d.line((x + 10, 91, x + 98, 91), fill="#c18a56", width=1)
        # Glints on the glass keep the window from reading as a flat yellow block.
        d.line((x + 13, 48, x + 42, 48), fill="#c3b28e", width=2)
        d.line((x + 13, 52, x + 29, 52), fill="#a4a28a", width=1)
        d.line((x + 66, 122, x + 91, 122), fill="#839084", width=1)
        # Curtains hang from a carved rod.
        d.line((x - 7, 30, x + 113, 30), fill="#c18a56", width=3)
        d.polygon([(x - 3, 35), (x + 18, 38), (x + 15, 126), (x + 6, 116)], fill="#813f36", outline="#40251f")
        d.polygon([(x + 89, 38), (x + 108, 35), (x + 104, 116), (x + 94, 126)], fill="#813f36", outline="#40251f")
        d.line((x + 7, 42, x + 11, 108), fill="#ae6550", width=2)
        d.line((x + 98, 42, x + 101, 108), fill="#a15b49", width=2)
        d.rectangle((x - 12, 143, x + 118, 153), fill="#815236", outline="#38251f", width=2)
        d.line((x - 5, 145, x + 111, 145), fill="#d2a06c", width=2)

    draw_window(245)
    draw_window(455)

    # The inn's carved sign and a little heraldic compass rose.
    d.rectangle((704, 34, 908, 121), fill="#2b1d1a", outline="#a9794f", width=5)
    d.rectangle((711, 41, 901, 114), fill="#75482f", outline="#d6a66f", width=3)
    d.rectangle((720, 49, 892, 106), fill="#503126", outline="#3a241e", width=2)
    d.line((728, 54, 884, 54), fill="#9e7048", width=1)
    d.line((728, 101, 884, 101), fill="#9e7048", width=1)
    d.ellipse((728, 63, 754, 89), fill="#b3814d", outline="#e2bb7d", width=2)
    d.polygon([(741, 66), (746, 76), (741, 86), (736, 76)], fill="#f0d39a")
    d.line((741, 60, 741, 93), fill="#e1bd82", width=1)
    d.text((762, 66), "CROSSROADS INN", fill="#f0d19a", stroke_width=1, stroke_fill="#3c271f")
    d.text((793, 88), "EST. 1427", fill="#c89a66", stroke_width=1, stroke_fill="#3c271f")

    # Stonework behind the hearth, visible around the fireplace sprite.
    d.rectangle((17, 180, 236, 367), fill="#696153", outline="#30231f", width=5)
    for row, y in enumerate(range(187, 360, 24)):
        offset = 0 if row % 2 == 0 else 21
        for x in range(24 + offset, 230, 46):
            shade = rng.choice(["#8b806c", "#948875", "#766c5c", "#a1957e"])
            d.rectangle((x, y, x + 39, y + 18), fill=shade, outline="#4c4035", width=2)
            d.line((x + 4, y + 3, x + 22, y + 3), fill="#b4a58c", width=1)
            d.point((x + 31, y + 13), fill="#55483a")
    d.rectangle((8, 354, 245, 372), fill="#3b2923", outline="#261b19", width=3)
    d.line((14, 356, 239, 356), fill="#b18a5e", width=2)

    # Side door and wall trim.
    d.rectangle((12, 181, 101, 352), fill="#2a1c19", outline="#211715", width=5)
    d.rectangle((19, 188, 94, 345), fill="#73492f", outline="#a06f45", width=3)
    d.rectangle((26, 196, 87, 337), fill="#3f2921", outline="#2d1d19", width=3)
    d.rectangle((32, 202, 81, 330), fill="#68412c")
    d.line((56, 204, 56, 329), fill="#3d281f", width=4)
    d.ellipse((75, 265, 82, 272), fill="#e6c07d", outline="#6b482e")
    d.rectangle((15, 345, 109, 356), fill="#38241f")
    d.line((20, 349, 103, 349), fill="#b07c4e", width=2)

    # Candle sconces, aligned with the dynamic PointLight2D lamps in the scene.
    for x, y in ((165, 92), (660, 92), (925, 96)):
        d.rectangle((x - 3, y + 2, x + 4, y + 24), fill="#3b2822")
        d.polygon([(x - 12, y + 12), (x + 12, y + 12), (x + 7, y + 20), (x - 7, y + 20)], fill="#795033", outline="#291b18")
        d.rectangle((x - 6, y - 10, x + 6, y + 4), fill="#b17b49", outline="#4a3023", width=2)
        d.rectangle((x - 3, y - 7, x + 3, y + 1), fill="#ffc76d")
        d.polygon([(x - 3, y - 7), (x, y - 17), (x + 3, y - 7)], fill="#ffe5a0")
        d.point((x, y - 11), fill="#fff5c8")

    # Floorboards: uneven plank lengths, grain, knots, nails and edge highlights.
    d.rectangle((0, 174, w, h), fill="#563827")
    d.rectangle((0, 174, w, 185), fill="#30211c")
    d.line((0, 184, w, 184), fill="#a4764d", width=2)
    floor_colors = ["#68452f", "#745039", "#62402d", "#80583d", "#6d4831", "#795238", "#5d3c2b"]
    for row, y in enumerate(range(188, h - 32, 35)):
        offset = 73 if row % 2 else 0
        x = -offset
        while x < w:
            board_w = rng.randint(92, 176)
            x1 = x + board_w
            color = rng.choice(floor_colors)
            d.rectangle((x + 1, y, x1 - 1, min(h, y + 32)), fill=color)
            d.line((x + 2, y + 1, x1 - 2, y + 1), fill="#9a6d48", width=1)
            d.line((x + 2, min(h - 1, y + 31), x1 - 2, min(h - 1, y + 31)), fill="#39271f", width=2)
            d.line((x1, y + 2, x1, min(h, y + 32)), fill="#3d2921", width=2)
            for _ in range(rng.randint(2, 5)):
                gy = rng.randint(y + 5, min(h - 3, y + 27))
                gx = rng.randint(x + 8, max(x + 8, x1 - 24))
                span = rng.randint(8, min(55, max(9, x1 - gx - 3)))
                grain = rng.choice(["#8e6241", "#986a46", "#503427", "#a0724c"])
                d.line((gx, gy, gx + span, gy + rng.choice([-1, 0, 0, 1])), fill=grain, width=1)
            if rng.random() < 0.32:
                kx = rng.randint(x + 18, max(x + 18, x1 - 18))
                ky = rng.randint(y + 8, min(h - 8, y + 25))
                d.ellipse((kx - 5, ky - 2, kx + 5, ky + 2), outline="#4c3024", width=1)
                d.ellipse((kx - 2, ky - 1, kx + 2, ky + 1), fill="#9a6a44")
            for nx in (x + 10, x1 - 10):
                if 0 < nx < w and rng.random() < 0.55:
                    d.ellipse((nx - 1, y + 5, nx + 1, y + 7), fill="#36231d")
            x = x1

    # Layered woven rug with a darker drop shadow and a compass-like centre motif.
    rug = [(226, 290), (655, 290), (805, 450), (650, 521), (254, 521), (111, 421)]
    rug_shadow = [(x + 7, y + 9) for x, y in rug]
    shadow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).polygon(rug_shadow, fill=(8, 5, 4, 125))
    im = Image.alpha_composite(im, shadow.filter(ImageFilter.GaussianBlur(8)))
    d = ImageDraw.Draw(im)
    d.polygon(rug, fill="#563033")
    d.line(rug + [rug[0]], fill="#291c1d", width=8)
    d.line(rug + [rug[0]], fill="#bd8958", width=5)
    inner = [(245, 307), (645, 307), (780, 447), (640, 503), (267, 503), (137, 419)]
    d.line(inner + [inner[0]], fill="#e0b678", width=3)
    inner2 = [(263, 322), (628, 322), (754, 445), (628, 486), (281, 486), (160, 418)]
    d.line(inner2 + [inner2[0]], fill="#8f5a46", width=3)
    # Repeating woven diamonds along the field and the border.
    for x in range(270, 690, 31):
        for y in (344, 374, 404, 434, 464):
            d.polygon([(x, y - 7), (x + 7, y), (x, y + 7), (x - 7, y)], fill="#c08c5b")
            d.point((x, y), fill="#4b2d2c")
    for x in range(285, 690, 42):
        d.polygon([(x, 326), (x + 5, 333), (x, 340), (x - 5, 333)], fill="#dfb578")
        d.polygon([(x, 475), (x + 5, 482), (x, 489), (x - 5, 482)], fill="#dfb578")
    d.ellipse((388, 354, 555, 465), outline="#d4a36a", width=3)
    d.ellipse((406, 366, 537, 453), outline="#8b5744", width=2)
    d.polygon([(472, 365), (509, 410), (472, 455), (435, 410)], outline="#e1b779", fill="#743d3b")
    d.polygon([(472, 379), (495, 410), (472, 441), (449, 410)], outline="#d7a66e", fill="#4a3030")
    d.ellipse((463, 401, 481, 419), fill="#d8ae75", outline="#392522", width=2)
    # Fine rug tassels add a crafted edge rather than a flat polygon.
    for x, y in ((226, 290), (655, 290), (805, 450), (650, 521), (254, 521), (111, 421)):
        d.line((x, y, x - 5, y + 8), fill="#d1a06b", width=2)
        d.line((x + 3, y + 1, x + 1, y + 10), fill="#a8754d", width=1)

    # Low, soft pools of amber light and subtle edge falloff.
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse((42, 192, 282, 440), fill=(242, 119, 48, 34))
    gd.ellipse((95, 18, 245, 190), fill=(255, 190, 105, 18))
    gd.ellipse((585, 18, 735, 190), fill=(255, 190, 105, 16))
    gd.ellipse((850, 22, 960, 205), fill=(255, 180, 90, 14))
    glow = glow.filter(ImageFilter.GaussianBlur(30))
    im = Image.alpha_composite(im, glow)

    vignette = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    vd = ImageDraw.Draw(vignette)
    for inset in range(0, 28, 2):
        alpha = max(0, 18 - inset // 2)
        vd.rectangle((inset, inset, w - inset - 1, h - inset - 1), outline=(18, 10, 8, alpha), width=2)
    vignette = vignette.filter(ImageFilter.GaussianBlur(12))
    return Image.alpha_composite(im, vignette)

def create_foreground_layers():
    folder = OUT / "furniture"
    for name, polygons in {
        "long_table": [
            [(28,82),(145,146),(145,167),(28,103)],
            [(145,146),(258,82),(258,103),(145,167)]
        ],
        "round_table": [
            [(30,77),(110,111),(190,77),(110,126)]
        ]
    }.items():
        source = Image.open(folder / f"{name}.png").convert("RGBA")
        mask = Image.new("L", source.size, 0)
        draw = ImageDraw.Draw(mask)
        for polygon in polygons:
            draw.polygon(polygon, fill=255)
        alpha = source.getchannel("A")
        from PIL import ImageChops
        mask = ImageChops.multiply(mask, alpha)
        source.putalpha(mask)
        front_dir = folder / "front_layers"
        front_dir.mkdir(parents=True, exist_ok=True)
        source.save(front_dir / f"{name}_front.png", optimize=True)

def build_fallback_furniture(folder):
    folder.mkdir(parents=True, exist_ok=True)
    ink="#241817"; dark="#3c2620"; wood="#60402c"; wood2="#825638"
    wood3="#a87548"; gold="#dfb578"; stone="#8c887c"; stone2="#b6a58b"
    def save(name, size, draw_fn):
        im=Image.new("RGBA",size,(0,0,0,0)); d=ImageDraw.Draw(im)
        draw_fn(d); im.save(folder/f"{name}.png",optimize=True)
    def poly(d, pts, fill, outline=ink, width=3):
        d.polygon(pts,fill=fill)
        if outline: d.line(pts+[pts[0]],fill=outline,width=width)
    def table(d):
        d.ellipse((18,166,260,211),fill=(0,0,0,55))
        poly(d,[(69,111),(94,123),(94,195),(68,181)],dark)
        poly(d,[(205,109),(231,94),(231,167),(205,181)],wood)
        poly(d,[(22,82),(139,20),(262,83),(145,148)],wood2)
        poly(d,[(22,82),(145,148),(145,170),(22,104)],wood)
        poly(d,[(145,148),(262,83),(262,105),(145,170)],dark)
        poly(d,[(35,80),(139,31),(249,83),(145,136)],wood3)
        for k in range(1,7):
            t=k/7
            d.line((35+(145-35)*t,80+(136-80)*t,139+(249-139)*t,31+(83-31)*t),fill=gold,width=2)
        d.line((32,111,143,170),fill="#d7a56c",width=3)
        d.line((147,170,253,111),fill="#d7a56c",width=3)
        for x,y in [(86,76),(140,51),(194,78)]:
            d.ellipse((x-5,y-5,x+5,y+5),fill="#6b422d",outline=ink)
    def round_table(d):
        d.ellipse((23,145,204,187),fill=(0,0,0,55))
        poly(d,[(99,83),(122,83),(139,161),(113,166)],dark)
        d.ellipse((28,27,198,130),fill=dark,outline=ink,width=4)
        d.ellipse((34,23,192,119),fill=wood2,outline=gold,width=3)
        d.ellipse((44,31,182,108),fill=wood3,outline=wood,width=3)
        d.ellipse((62,38,164,101),outline=gold,width=2)
        d.ellipse((92,53,133,86),fill=wood2,outline=dark,width=3)
        d.ellipse((103,60,123,78),fill="#dfb578",outline=ink,width=2)
        for x,y in [(48,50),(168,50),(110,105)]:
            d.ellipse((x-3,y-3,x+3,y+3),fill=gold)
    def bar_draw(d):
        d.rectangle((24,23,248,190),fill=dark,outline=ink,width=4)
        d.rectangle((34,34,238,180),fill=wood,outline=gold,width=3)
        for y in (90,143):
            d.rectangle((39,y,234,y+8),fill=wood3,outline=ink,width=2)
            d.line((42,y+2,231,y+2),fill=gold,width=2)
        colors=["#77946c","#a65345","#587f9a","#c19a52","#8d6a86"]
        for row,y in enumerate((47,101,154)):
            for i,x in enumerate(range(51,225,29)):
                col=colors[(row+i)%len(colors)]
                d.rectangle((x-5,y+8,x+5,y+26),fill=col,outline=ink,width=1)
                d.rectangle((x-2,y+1,x+2,y+9),fill=col,outline=ink,width=1)
                d.rectangle((x-3,y-2,x+3,y+2),fill=gold)
        poly(d,[(8,185),(135,124),(264,184),(136,242)],wood3)
        poly(d,[(8,185),(136,242),(136,260),(8,202)],wood2)
        poly(d,[(136,242),(264,184),(264,202),(136,260)],dark)
        poly(d,[(20,181),(136,133),(252,181),(136,229)],"#bd8953",ink,3)
        d.rectangle((119,169,154,188),fill=dark,outline=gold,width=2)
        d.rectangle((125,174,148,182),fill="#f0d7a3")
    def fireplace_draw(d):
        d.rectangle((16,18,240,240),fill=stone,outline=ink,width=4)
        for y in range(28,224,28):
            off=0 if (y//28)%2 else 16
            for x in range(25+off,230,43):
                d.rectangle((x,y,x+35,y+21),fill=stone2,outline=dark,width=1)
                d.line((x+4,y+4,x+21,y+4),fill="#d0bea0",width=1)
        d.rectangle((49,74,207,221),fill=dark,outline=ink,width=5)
        d.arc((49,39,207,178),180,360,fill="#c9b99d",width=10)
        d.rectangle((55,132,201,220),fill="#282226")
        d.line((75,210,182,194),fill=wood,width=9)
        d.line((79,196,175,215),fill=wood3,width=7)
        poly(d,[(82,210),(77,168),(100,137),(119,178),(137,111),(167,164),(184,210)],"#e85e28",None)
        poly(d,[(102,211),(99,178),(120,153),(136,188),(152,151),(171,210)],"#ffad43",None)
        poly(d,[(127,211),(123,183),(138,163),(152,190),(149,211)],"#fff0a0",None)
        d.rectangle((10,232,246,254),fill=wood2,outline=ink,width=3)
    def shelf_draw(d):
        d.rectangle((19,15,250,242),fill=wood,outline=ink,width=4)
        colors=["#6b8d73","#a45c4c","#617d98","#c19a52"]
        for y in (28,97,166,229):
            d.rectangle((22,y,247,y+9),fill=wood3,outline=ink,width=2)
        for row,y in enumerate((38,107,176)):
            for i,x in enumerate(range(39,229,36)):
                col=colors[(row+i)%4]
                d.rectangle((x-5,y+10,x+5,y+34),fill=col,outline=ink,width=1)
                d.rectangle((x-2,y+3,x+2,y+11),fill=col,outline=ink,width=1)
                d.rectangle((x-3,y,x+3,y+3),fill=gold)
            d.line((30,y+58,238,y+58),fill=gold,width=2)
        d.rectangle((10,241,258,254),fill=wood2,outline=ink,width=2)
    def prep_draw(d):
        d.ellipse((14,185,235,219),fill=(0,0,0,55))
        poly(d,[(43,102),(66,114),(66,194),(43,181)],dark)
        poly(d,[(189,101),(211,88),(211,169),(189,183)],wood)
        poly(d,[(15,84),(124,25),(233,82),(125,145)],wood2)
        poly(d,[(15,84),(125,145),(125,162),(15,101)],wood)
        poly(d,[(125,145),(233,82),(233,100),(125,162)],dark)
        poly(d,[(27,82),(124,36),(221,83),(125,133)],wood3)
        d.ellipse((48,68,124,111),fill=gold,outline=dark,width=2)
        d.ellipse((77,78,97,98),fill="#b9573e",outline=ink,width=2)
        d.ellipse((146,73,203,112),fill=stone,outline=ink,width=2)
        d.ellipse((153,68,196,98),fill="#ae6a3d",outline=ink,width=2)
    save("long_table",(280,220),table)
    save("round_table",(220,192),round_table)
    save("bar",(272,260),bar_draw)
    save("fireplace",(256,260),fireplace_draw)
    save("shelf",(268,256),shelf_draw)
    save("prep_table",(248,224),prep_draw)

def enrich_furniture_textures(folder):
    """Add fine material cues to the procedural fallback furniture without changing its silhouettes."""
    from PIL import ImageChops
    rng = random.Random(37)
    recipes = {
        "long_table": [[(35,80),(139,31),(249,83),(145,136)]],
        "prep_table": [[(27,82),(124,36),(221,83),(125,133)]],
        "bar": [[(20,181),(136,133),(252,181),(136,229)],[(34,34),(238,34),(238,180),(34,180)]],
        "shelf": [[(22,18),(247,18),(247,238),(22,238)]],
        "round_table": []
    }
    for name in ("long_table", "round_table", "bar", "fireplace", "shelf", "prep_table"):
        path = folder / f"{name}.png"
        if not path.exists():
            continue
        base = Image.open(path).convert("RGBA")
        overlay = Image.new("RGBA", base.size, (0,0,0,0))
        draw = ImageDraw.Draw(overlay)
        mask = Image.new("L", base.size, 0)
        md = ImageDraw.Draw(mask)
        for polygon in recipes.get(name, []):
            md.polygon(polygon, fill=255)
        if name == "round_table":
            md.ellipse((34,23,192,119), fill=255)
        if name == "fireplace":
            md.rectangle((16,18,240,240), fill=255)
        mask = ImageChops.multiply(mask, base.getchannel("A"))
        if name in ("long_table", "prep_table", "bar", "shelf"):
            count = 18 if name == "shelf" else 14
            for i in range(count):
                y = 31 + i * (base.height - 64) / max(1, count - 1)
                draw.line((8, int(y), base.width - 8, int(y + rng.choice([-2,-1,0,1,2]))),
                          fill=(38,22,15,24), width=1)
            for i in range(34):
                x = rng.randrange(12, base.width - 12)
                y = rng.randrange(18, base.height - 18)
                r = rng.choice((1,1,2))
                col = rng.choice(((239,190,126,42),(36,20,14,34),(255,220,165,32)))
                draw.ellipse((x-r,y-r,x+r,y+r), fill=col)
        elif name == "round_table":
            for inset in (12, 22, 32):
                draw.arc((34+inset,23+inset,192-inset,119-inset), 195, 345,
                         fill=(50,28,17,58), width=1)
            for i in range(20):
                x = rng.randrange(48, 183)
                y = rng.randrange(35, 108)
                draw.point((x,y), fill=(247,198,133,56))
        else:
            for i in range(95):
                x = rng.randrange(18, base.width - 18)
                y = rng.randrange(18, base.height - 18)
                col = rng.choice(((224,196,157,48),(36,26,22,42),(255,221,173,38)))
                draw.point((x,y), fill=col)
        overlay.putalpha(ImageChops.multiply(overlay.getchannel("A"), mask))
        base = Image.alpha_composite(base, overlay)
        # A restrained bevel glint gives the wood and stone edges more depth.
        bevel = Image.new("RGBA", base.size, (0,0,0,0))
        bd = ImageDraw.Draw(bevel)
        if name == "long_table":
            bd.line((35,80,139,31,249,83), fill=(255,214,158,105), width=2)
        elif name == "round_table":
            bd.arc((34,23,192,119), 190, 350, fill=(255,214,158,100), width=2)
        elif name == "fireplace":
            bd.line((18,20,238,20), fill=(236,221,194,88), width=2)
        else:
            bd.line((20,22,base.width-20,22), fill=(255,214,158,74), width=2)
        base = Image.alpha_composite(base, bevel)
        base.save(path, optimize=True)

def light_texture():
    size=128
    img=Image.new("RGBA",(size,size),(0,0,0,0))
    px=img.load(); c=(size-1)/2
    for y in range(size):
        for x in range(size):
            r=((x-c)**2+(y-c)**2)**0.5/(size*0.5)
            px[x,y]=(255,164,74,int(130*max(0.0,1.0-r)**2.4))
    return img

def flame_sheet():
    cell=48; sheet=Image.new("RGBA",(cell*4,cell),(0,0,0,0)); d=ImageDraw.Draw(sheet)
    frames=[[(22,43),(16,30),(19,20),(24,7),(29,22),(32,34)],[(22,43),(14,32),(19,18),(25,4),(32,21),(33,36)],[(22,43),(17,29),(14,19),(22,8),(28,17),(35,32)],[(22,43),(14,33),(20,21),(26,6),(31,24),(33,36)]]
    for i,pts in enumerate(frames):
        xo=i*cell
        d.polygon([(x+xo,y) for x,y in pts],fill="#e45f27")
        d.polygon([(xo+21,39),(xo+18,28),(xo+24,15),(xo+29,29),(xo+26,39)],fill="#ffb543")
        d.polygon([(xo+22,38),(xo+22,29),(xo+25,23),(xo+27,38)],fill="#fff0b1")
    return sheet

def main():
    OUT.mkdir(parents=True,exist_ok=True)
    atlas=assemble_atlas()
    fd=OUT/"furniture"; fd.mkdir(parents=True,exist_ok=True)
    if atlas is not None:
        for name,box in CROPS.items():
            atlas.crop(box).save(fd/f"{name}.png",optimize=True)
        print("FURNITURE_SOURCE: original modular atlas")
    else:
        build_fallback_furniture(fd)
        print("FURNITURE_SOURCE: procedural detailed pixel art")
    enrich_furniture_textures(fd)
    create_foreground_layers()
    room_backdrop().save(OUT/"room_backdrop.png",optimize=True)
    light_texture().save(OUT/"warm_light.png",optimize=True)
    flame_sheet().save(OUT/"flame_sheet.png",optimize=True)
    print("LIVE_TAVERN_ART: PASS")

if __name__=="__main__":
    main()
