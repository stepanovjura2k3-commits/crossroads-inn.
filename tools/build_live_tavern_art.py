#!/usr/bin/env python3
from __future__ import annotations
import base64, hashlib, io, re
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
    parts = []
    for i in range(1, 12):
        if i == 1:
            paths = [SRC / "furniture_atlas.webp.b64.part01a", SRC / "furniture_atlas.webp.b64.part01b"]
        elif i == 10:
            paths = [SRC / "furniture_atlas.webp.b64.part10a", SRC / "furniture_atlas.webp.b64.part10b"]
        elif i == 11:
            paths = [SRC / "furniture_atlas.webp.b64.part11a", SRC / "furniture_atlas.webp.b64.part11b"]
        else:
            paths = [SRC / f"furniture_atlas.webp.b64.part{i:02d}"]
        for path in paths:
            if not path.is_file():
                return None
            parts.append(re.sub(r"\\s+", "", path.read_text(encoding="ascii")))
    try:
        raw = base64.b64decode("".join(parts))
        atlas = Image.open(io.BytesIO(raw)).convert("RGBA")
        if atlas.size != (768, 512):
            return None
        digest = hashlib.sha256(raw).hexdigest()
        if digest != EXPECTED_SHA:
            print(f"FURNITURE_ATLAS: checksum mismatch ({digest}); using procedural art fallback")
            return None
        return atlas
    except Exception as exc:
        print(f"FURNITURE_ATLAS: could not decode ({exc}); using procedural art fallback")
        return None

def room_backdrop():
    w, h = 960, 540
    im = Image.new("RGB", (w, h), "#4a2d26")
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, w, 170), fill="#57362b")
    for x in range(0, w, 118):
        d.rectangle((x,18,x+5,160),fill="#38241f")
        d.rectangle((x+8,24,x+108,151),fill="#65402f")
        d.rectangle((x+13,30,x+103,145),fill="#704833")
        for yy in (48,82,116):
            d.line((x+17,yy,x+99,yy),fill="#7d5037",width=2)
        d.line((x+13,35,x+13,143),fill="#986342",width=2)
    d.rectangle((0,0,w,17),fill="#2c1e1b")
    d.rectangle((0,151,w,171),fill="#39251f")
    d.rectangle((0,157,w,163),fill="#9a6945")
    for x in (245,455):
        d.rectangle((x-3,37,x+111,143),fill="#2d201e",outline="#241a19",width=5)
        d.rectangle((x+5,45,x+103,135),fill="#b87642")
        d.rectangle((x+11,51,x+97,129),fill="#e2ad65")
        d.rectangle((x+15,55,x+93,125),fill="#efc982")
        d.line((x+54,53,x+54,127),fill="#6b4935",width=5)
        d.line((x+13,90,x+95,90),fill="#6b4935",width=5)
        d.rectangle((x-7,136,x+115,146),fill="#815338")
    d.rectangle((704,34,900,118),fill="#2e201d",outline="#a9794f",width=4)
    d.rectangle((711,41,893,111),fill="#815038",outline="#d3a66b",width=2)
    d.rectangle((721,50,883,102),fill="#5b392c")
    d.text((751,65),"CROSSROADS INN",fill="#efcd8d",stroke_width=1,stroke_fill="#503024")
    d.rectangle((0,0,960,5),fill="#251a19")
    d.rectangle((0,174,w,h),fill="#68442f")
    palette=["#735039","#79563b","#68442f","#805a3b","#6e4932","#775138"]
    for row,y in enumerate(range(176,h,36)):
        d.rectangle((0,y,w,min(h,y+34)),fill=palette[row%len(palette)])
        offset=0 if row%2==0 else 76
        for x in range(-offset,w,154):
            d.line((x,y+2,x,min(h,y+31)),fill="#4c3227",width=2)
            d.line((x+4,y+3,x+4,min(h,y+30)),fill="#9a6d48",width=1)
            for k in (21,65,103):
                xx=x+k
                if 4<=xx<w-4:
                    d.point((xx,y+8),fill="#b08052")
                    d.point((xx+2,y+10),fill="#3e2a24")
        for x in range((row*23)%70,w,95):
            d.line((x,y+16,x+30,y+15),fill="#8b6040",width=1)
            d.line((x+44,y+25,x+68,y+24),fill="#54372a",width=1)
        d.line((0,y+34,w,y+34),fill="#422c24",width=2)
    rug=[(226,290),(655,290),(805,450),(650,521),(254,521),(111,421)]
    d.polygon(rug,fill="#783f38",outline="#382522",width=5)
    d.line(rug+[rug[0]],fill="#c18a55",width=6)
    d.line([(245,307),(645,307),(780,447),(640,503),(267,503),(137,419),(245,307)],fill="#d2a266",width=3)
    d.line([(261,322),(632,322),(755,445),(628,487),(278,487),(163,418),(261,322)],fill="#4b3130",width=3)
    for x in range(286,704,28):
        d.line((x,350,x+10,365),fill="#bd8651",width=2)
        d.line((x,465,x+10,450),fill="#bd8651",width=2)
    for y in range(355,472,24):
        d.rectangle((466,y,476,y+10),fill="#d1a063")
        d.rectangle((450,y+8,460,y+18),fill="#d1a063")
    d.rectangle((8,172,92,322),fill="#30201d",outline="#211817",width=6)
    d.rectangle((16,180,84,314),fill="#7b4d34",outline="#ac7549",width=3)
    d.rectangle((24,188,76,306),fill="#3b2923")
    d.rectangle((44,188,49,306),fill="#986546")
    d.ellipse((63,241,69,247),fill="#e6bd77")
    d.rectangle((18,317,94,327),fill="#36231d")
    d.rectangle((26,329,104,337),fill="#775039")
    d.rectangle((36,339,114,347),fill="#69432f")
    d.rectangle((46,349,124,357),fill="#57392b")
    for x,y in ((165,92),(660,92),(925,96)):
        d.rectangle((x-4,y,x+4,y+20),fill="#3c2822")
        d.rectangle((x-9,y-10,x+9,y+3),fill="#70462e",outline="#c38a50",width=2)
        d.rectangle((x-4,y-7,x+4,y),fill="#ffc96f")
        d.point((x,y-4),fill="#fff0b4")
    glow=Image.new("RGBA",(w,h),(0,0,0,0))
    ImageDraw.Draw(glow).ellipse((35,205,275,430),fill=(235,112,40,35))
    glow=glow.filter(ImageFilter.GaussianBlur(38))
    return Image.alpha_composite(im.convert("RGBA"),glow)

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
    create_foreground_layers()
    room_backdrop().save(OUT/"room_backdrop.png",optimize=True)
    light_texture().save(OUT/"warm_light.png",optimize=True)
    flame_sheet().save(OUT/"flame_sheet.png",optimize=True)
    print("LIVE_TAVERN_ART: PASS")

if __name__=="__main__":
    main()
