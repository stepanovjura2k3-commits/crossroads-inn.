#!/usr/bin/env python3
"""Generate original pixel-art world backdrops for Crossroads Inn.

All scenes are authored from primitive pixel-art shapes so the world assets
are reproducible in CI and may be edited without external artwork.
"""
from pathlib import Path
from PIL import Image, ImageDraw
import random

W, H, SCALE = 480, 270, 2
OUT = Path("build/world_art")
OUT.mkdir(parents=True, exist_ok=True)
random.seed(41027)

P = {
    "grass": "#56794c", "grass_dark": "#3e6240", "grass_light": "#80a65d",
    "dirt": "#966744", "dirt_dark": "#6d4935", "sand": "#c7a576",
    "sand_light": "#e0c290", "water": "#397d8c", "water_dark": "#24596d",
    "water_light": "#65adac", "stone": "#777b75", "stone_dark": "#454c4b",
    "stone_light": "#a7a28d", "wood": "#865337", "wood_dark": "#4c3028",
    "wood_light": "#bc8150", "roof": "#914d3b", "roof_dark": "#60352f",
    "gold": "#f0bd63", "gold_light": "#ffe09a", "leaf": "#3e7048",
    "leaf_light": "#79a95d", "leaf_dark": "#2b5039", "flower": "#d68b9a",
    "blue": "#589fbd", "blue_light": "#93d3dc", "red": "#a94542",
    "red_light": "#d66c52", "cream": "#e9d3a8", "ink": "#30252b",
    "purple": "#66577f", "purple_light": "#a28ab5"
}

def canvas(base):
    im = Image.new("RGB", (W, H), base)
    return im, ImageDraw.Draw(im)

def poly(d, pts, fill, outline=None):
    d.polygon(pts, fill=fill)
    if outline:
        d.line(pts + [pts[0]], fill=outline, width=1)

def cobble_ground(im, d, x0, y0, x1, y1, base="#8c8877"):
    d.rectangle((x0, y0, x1, y1), fill=base)
    for y in range(y0, y1, 10):
        shift = 6 if ((y-y0)//10) % 2 else 0
        for x in range(x0+shift, x1, 18):
            c = random.choice(["#a6a18b", "#77786f", "#928d7c", "#b2a58c"])
            d.rectangle((x, y, x+15, y+7), fill=c, outline="#696d67")
            d.point((x+3, y+2), fill="#c3b79a")

def grass(d):
    d.rectangle((0, 0, W, H), fill=P["grass"])
    for _ in range(1200):
        x, y = random.randrange(W), random.randrange(H)
        c = random.choice([P["grass_dark"], P["grass_light"], "#628b52", "#486e49"])
        d.rectangle((x, y, x+random.randrange(1,3), y+1), fill=c)

def tree(d, x, y, s=1):
    d.rectangle((x-3*s,y-1*s,x+4*s,y+18*s), fill=P["wood_dark"], outline=P["ink"])
    d.ellipse((x-15*s,y-17*s,x+11*s,y+10*s), fill=P["leaf_dark"], outline=P["ink"])
    d.ellipse((x-10*s,y-23*s,x+16*s,y+5*s), fill=P["leaf"], outline=P["leaf_dark"])
    d.ellipse((x-4*s,y-21*s,x+16*s,y-3*s), fill=P["leaf_light"])
    d.rectangle((x-8*s,y-12*s,x-3*s,y-6*s), fill="#8db86a")

def bush(d, x, y):
    d.ellipse((x-9,y-5,x+10,y+7), fill=P["leaf_dark"], outline=P["ink"])
    d.ellipse((x-6,y-9,x+5,y+4), fill=P["leaf"], outline=P["leaf_dark"])
    for ox, oy in [(-4,-2),(3,-5),(7,0)]:
        d.point((x+ox,y+oy), fill=P["flower"])

def lamp(d, x, y):
    d.rectangle((x-1,y,x+1,y+13), fill=P["wood_dark"])
    d.rectangle((x-5,y-7,x+5,y+1), fill=P["wood_dark"], outline=P["gold"])
    d.rectangle((x-3,y-5,x+3,y-1), fill=P["gold_light"])
    d.point((x,y-3), fill="#fff1bc")
    d.line((x-6,y+14,x+6,y+14), fill=P["ink"], width=2)

def barrel(d, x, y, s=1):
    d.rectangle((x-5*s,y-8*s,x+5*s,y+7*s), fill=P["wood"], outline=P["wood_dark"])
    d.rectangle((x-5*s,y-4*s,x+5*s,y-2*s), fill="#c2a16b")
    d.rectangle((x-5*s,y+4*s,x+5*s,y+6*s), fill="#c2a16b")
    d.line((x,y-7*s,x,y+6*s), fill=P["wood_dark"])

def building(d, x, y, w, h, roof=P["roof"], sign=False):
    d.rectangle((x,y+18,x+w,y+h), fill="#c8b28e", outline=P["ink"], width=2)
    d.rectangle((x+5,y+24,x+w-5,y+h-5), fill="#a88a6b")
    # Roof silhouette with timber stripes.
    poly(d, [(x-7,y+22),(x+w//2,y-13),(x+w+8,y+22)], roof, P["ink"])
    for k in range(4):
        yy = y+8+k*5
        d.line((x+3+k*2, yy, x+w-3-k*2, yy), fill=P["roof_dark"], width=1)
    # Windows and door.
    for wx in (x+12, x+w-24):
        d.rectangle((wx,y+35,wx+12,y+54), fill="#594b47", outline=P["wood_dark"])
        d.rectangle((wx+3,y+38,wx+9,y+50), fill="#edb86a")
        d.line((wx+6,y+36,wx+6,y+53), fill=P["wood_dark"])
    d.rectangle((x+w//2-7,y+h-27,x+w//2+7,y+h), fill=P["wood_dark"], outline=P["ink"])
    d.ellipse((x+w//2+2,y+h-15,x+w//2+4,y+h-13), fill=P["gold"])
    if sign:
        d.rectangle((x+w//2-15,y+25,x+w//2+15,y+39), fill=P["wood_dark"], outline=P["gold"])
        d.text((x+w//2-12,y+28), "INN", fill=P["gold_light"])

def fountain(d, x, y):
    d.ellipse((x-40,y-15,x+40,y+17), fill="#777d78", outline=P["stone_dark"], width=2)
    d.ellipse((x-33,y-11,x+33,y+10), fill=P["blue"], outline="#c1b89c")
    d.ellipse((x-20,y-8,x+22,y+7), fill=P["water_light"])
    d.rectangle((x-6,y-30,x+6,y-12), fill=P["stone"], outline=P["stone_dark"])
    d.ellipse((x-13,y-35,x+13,y-26), fill=P["stone_light"], outline=P["stone_dark"])
    d.point((x,y-41), fill=P["blue_light"])

def stall(d, x, y, color=P["red"]):
    d.rectangle((x,y+9,x+49,y+36), fill=P["wood"], outline=P["wood_dark"])
    d.rectangle((x+4,y+15,x+45,y+32), fill="#bb8151")
    poly(d, [(x-3,y+10),(x+9,y-3),(x+55,y+10)], color, P["ink"])
    for i in range(5):
        d.line((x+6+i*9,y+3,x+10+i*8,y+10), fill=P["cream"], width=2)
    d.rectangle((x+5,y+19,x+45,y+21), fill=P["gold"])

def town_scene(festival=False):
    im, d = canvas(P["grass"])
    grass(d)
    # Stone plaza and paths.
    poly(d, [(120,42),(365,42),(480,135),(480,245),(265,270),(100,220),(0,150)], "#908a7c", "#5a625b")
    cobble_ground(im,d,100,68,470,260,"#8c8879")
    poly(d, [(0,155),(105,155),(155,185),(195,270),(95,270),(0,218)], "#a07b56", "#785b42")
    # buildings at perimeter
    building(d, 12, 14, 120, 110, "#89463c", True)
    building(d, 342, 5, 120, 100, "#5e7180")
    building(d, 350, 148, 105, 90, "#8f5138")
    # produce awning
    d.rectangle((355,105,458,132), fill="#8a5a36", outline=P["ink"])
    poly(d,[(350,105),(462,105),(455,120),(358,120)], "#d0a76b", P["ink"])
    for x in range(357,462,18):
        d.rectangle((x,106,x+8,119), fill=P["red"])
    # blacksmith anvils and furnace glow
    d.rectangle((376,190,420,223), fill="#51454a", outline=P["ink"])
    d.ellipse((384,195,412,216), fill="#e07b37")
    d.ellipse((389,199,407,213), fill="#ffca68")
    # fountain, shrubs, seats, barrels
    fountain(d, 235, 145)
    for x,y in [(175,125),(286,123),(165,187),(300,189)]:
        bush(d,x,y)
    for x,y in [(190,202),(278,205)]:
        d.rectangle((x-12,y-3,x+12,y+2), fill=P["wood_dark"])
        d.rectangle((x-10,y-2,x+10,y), fill=P["wood_light"])
        d.line((x-8,y+1,x-10,y+9),fill=P["wood_dark"],width=2)
        d.line((x+8,y+1,x+10,y+9),fill=P["wood_dark"],width=2)
    for x,y in [(58,184),(83,210),(430,82),(315,224)]:
        barrel(d,x,y)
    for x,y in [(25,140),(140,70),(310,70),(454,145),(45,245),(310,246)]:
        tree(d,x,y,1 if x%2 else 2)
    for x,y in [(155,98),(325,120),(105,225),(385,245)]:
        lamp(d,x,y)
    if festival:
        # Festival stage and stalls.
        d.rectangle((170,32,300,72), fill="#7a4338", outline=P["gold"], width=2)
        d.rectangle((178,39,292,64), fill="#a34c43")
        for x in range(182,294,18):
            d.rectangle((x,30,x+8,40), fill=P["gold"])
        stall(d, 20, 214, "#8b5a9a")
        stall(d, 395, 232, "#648c72")
        for x in range(45,450,42):
            d.line((x,20,x+8,27), fill=P["gold"], width=1)
            d.ellipse((x+5,23,x+9,27), fill=P["gold_light"])
        for x in range(80,440,48):
            d.line((x,35,x+25,20), fill=P["red"], width=3)
    return im

def farm_scene():
    im,d=canvas(P["grass"])
    grass(d)
    # Farmhouse and yard.
    building(d, 330, 18, 130, 105, "#a24f3f")
    d.rectangle((353,125,465,145), fill=P["dirt"], outline=P["dirt_dark"])
    # fenced plots
    d.rectangle((28,95,250,247), fill="#7d5a3f", outline=P["wood_dark"], width=3)
    for x in range(36,250,17):
        d.rectangle((x,88,x+3,101), fill=P["wood_light"], outline=P["wood_dark"])
    for y in range(104,248,17):
        d.rectangle((20,y,33,y+3), fill=P["wood_light"], outline=P["wood_dark"])
    # six tilled rows with crop seedlings
    for row in range(4):
        y=114+row*31
        d.rectangle((43,y,232,y+21), fill="#8a5e3d", outline="#604333")
        for x in range(55,225,26):
            d.line((x,y+14,x+2,y+5), fill="#547d45", width=2)
            d.line((x+2,y+8,x-2,y+4), fill="#81a95e", width=2)
            d.line((x+2,y+8,x+6,y+4), fill="#81a95e", width=2)
    # coop and chickens
    d.rectangle((277,176,327,225), fill="#b68b58", outline=P["wood_dark"], width=2)
    poly(d,[(270,178),(301,150),(334,178)],"#94543b",P["ink"])
    d.rectangle((291,192,310,224),fill="#634331",outline=P["wood_dark"])
    for x,y in [(288,236),(320,242),(355,220)]:
        d.ellipse((x-6,y-4,x+7,y+5),fill="#f3e4bf",outline=P["ink"])
        d.ellipse((x+1,y-7,x+6,y-2),fill="#f3e4bf",outline=P["ink"])
        d.polygon([(x+5,y-4),(x+11,y-2),(x+5,y)],fill="#d98b45")
    # trees, water trough, tool shed, sacks
    for x,y in [(25,35),(280,50),(475,170),(260,35),(20,250)]:
        tree(d,x,y,1 if x%2 else 2)
    d.rectangle((275,75,320,105),fill="#6b4934",outline=P["wood_dark"])
    d.rectangle((282,83,313,100),fill="#b68a56")
    d.rectangle((280,250,326,258),fill="#8b7557",outline=P["ink"])
    for x,y in [(245,210),(257,211),(270,214)]:
        bush(d,x,y)
    # path between gate and house
    poly(d,[(240,250),(275,210),(310,170),(355,145),(405,145),(390,160),(340,175),(300,220),(270,260)],"#b4956a","#7c604b")
    for x in range(24,245,30):
        d.rectangle((x,248,x+20,253),fill="#765238",outline=P["wood_dark"])
    return im

def coast_scene():
    im,d=canvas(P["water"])
    d.rectangle((0,0,W,H),fill=P["water"])
    for y in range(0,H,14):
        for x in range((y//14%2)*8,W,28):
            d.line((x,y+4,x+8,y+2),fill=random.choice([P["water_light"],P["water_dark"],"#4a9297"]),width=1)
    # sandy shore sweeping toward the sea
    poly(d,[(0,20),(70,30),(140,50),(215,80),(285,125),(330,180),(345,270),(0,270)],P["sand"],"#987c57")
    poly(d,[(0,35),(65,47),(135,67),(215,100),(275,140),(315,190),(325,270),(0,270)],P["sand_light"])
    for _ in range(150):
        x,y=random.randrange(0,320),random.randrange(20,H)
        if x < 280-(y//2):
            d.point((x,y),fill=random.choice(["#b99568","#e0c797","#8d795c"]))
    # pier
    d.rectangle((205,25,253,196),fill=P["wood"],outline=P["wood_dark"],width=3)
    for y in range(30,195,15):
        d.line((207,y,251,y),fill=P["wood_light"],width=2)
    d.rectangle((192,19,267,39),fill="#9a6844",outline=P["wood_dark"],width=2)
    for x in (202,256):
        d.rectangle((x,35,x+5,210),fill=P["wood_dark"])
    # boat and fishing marker
    poly(d,[(350,74),(430,74),(417,93),(363,93)],"#8a5239",P["ink"])
    d.line((390,75,390,20),fill=P["wood_dark"],width=3)
    poly(d,[(392,23),(426,55),(394,53)],"#e8d2a4",P["wood_dark"])
    d.ellipse((285,190,300,201),fill="#d4b77a",outline=P["ink"])
    for x,y in [(70,205),(135,224),(303,235),(28,112)]:
        d.ellipse((x-5,y-3,x+5,y+3),fill="#8e7554",outline="#594b3d")
    # rocks and seagrass
    for x,y in [(20,62),(93,88),(280,30),(318,136),(55,247),(190,226)]:
        d.ellipse((x-10,y-5,x+10,y+7),fill="#747c75",outline="#455357")
    for x,y in [(25,225),(75,240),(155,252),(300,250)]:
        d.line((x,y,x-5,y-15),fill="#47734c",width=2)
        d.line((x,y,x+4,y-13),fill="#6e9551",width=2)
    lamp(d,230,18)
    return im

def cave_scene():
    im,d=canvas("#343b42")
    d.rectangle((0,0,W,H),fill="#39434b")
    # irregular stone floor blocks
    for y in range(0,H,16):
        for x in range(0,W,22):
            c=random.choice(["#505960","#434d55","#5a5d5a","#62615a"])
            d.rectangle((x,y,x+20,y+14),fill=c,outline="#303940")
            d.point((x+3,y+3),fill="#73766e")
    # cave walls and rocky edges
    poly(d,[(0,0),(480,0),(480,44),(420,55),(360,39),(300,56),(240,40),(180,55),(120,35),(60,50),(0,40)],"#252f39","#111b25")
    poly(d,[(0,270),(0,226),(45,214),(85,235),(130,218),(195,244),(240,225),(300,244),(360,220),(420,240),(480,220),(480,270)],"#242d35","#101821")
    # ore seams and crystal pillars
    for x,y in [(83,113),(380,103),(335,190),(130,203),(430,170)]:
        d.ellipse((x-15,y-10,x+16,y+11),fill="#283640",outline="#18242c")
        for k in range(5):
            d.line((x-10+k*4,y+6,x-5+k*4,y-5),fill="#a47853",width=2)
    for x,y in [(230,120),(260,155),(405,215)]:
        poly(d,[(x,y+14),(x-8,y-5),(x-3,y-24),(x+5,y-29),(x+12,y-7),(x+9,y+14)],"#287e9b","#183c58")
        poly(d,[(x+2,y+5),(x+1,y-19),(x+6,y-12)],"#83d8e6")
        d.ellipse((x-24,y-31,x+23,y+24),fill="#4aa5bb",outline=None)
        # Re-darken center to create a restrained light pool.
        d.ellipse((x-17,y-25,x+16,y+17),fill="#2c6c84")
        poly(d,[(x,y+14),(x-8,y-5),(x-3,y-24),(x+5,y-29),(x+12,y-7),(x+9,y+14)],"#287e9b","#183c58")
    # carts, old barrels and lamps
    d.rectangle((20,170,75,201),fill="#7a5439",outline="#241f20",width=2)
    d.ellipse((25,195,40,210),fill="#2b3034",outline="#a38358")
    d.ellipse((58,195,73,210),fill="#2b3034",outline="#a38358")
    barrel(d,100,178); barrel(d,112,178)
    for x,y in [(48,80),(440,70),(170,226)]:
        lamp(d,x,y)
    return im

def cellar_scene():
    im,d=canvas("#554031")
    d.rectangle((0,0,W,H),fill="#4a372f")
    for y in range(0,H,14):
        d.line((0,y,W,y),fill="#6e4b38",width=2)
        for x in range((y//14%2)*20,W,40):
            d.line((x,y,x,y+14),fill="#3b2b29")
    # racks full of casks
    for x in (20,345):
        d.rectangle((x,34,x+105,212),fill="#65422f",outline="#2a201f",width=3)
        for shelf in (75,132,188):
            d.rectangle((x+4,shelf,x+101,shelf+5),fill="#9b7049",outline="#332522")
            for bx in range(x+14,x+94,25):
                barrel(d,bx,shelf-12)
    # fermentation tanks
    for x in (175,235,295):
        d.ellipse((x-22,80,x+22,140),fill="#9a633d",outline="#302322",width=3)
        d.rectangle((x-20,103,x+20,129),fill="#7c4c34",outline="#302322")
        d.ellipse((x-18,83,x+18,108),fill="#c08a50",outline="#3a2925")
        d.ellipse((x-5,95,x+6,108),fill="#342b27")
    # center work table
    d.rectangle((140,180,325,205),fill="#8b5b39",outline="#2a201f",width=2)
    d.rectangle((150,205,158,244),fill="#603e2e")
    d.rectangle((305,205,313,244),fill="#603e2e")
    for x in (185,250):
        d.ellipse((x-13,166,x+13,190),fill="#b78a5a",outline="#322321")
    lamp(d,236,36)
    return im

def rooms_scene():
    im,d=canvas("#79523d")
    d.rectangle((0,0,W,H),fill="#825c42")
    for y in range(0,H,18):
        d.line((0,y,W,y),fill="#573b31",width=2)
    # two guest bedrooms with walls
    d.rectangle((18,28,224,242),fill="#a77c5c",outline="#302523",width=5)
    d.rectangle((256,28,462,242),fill="#a77c5c",outline="#302523",width=5)
    for x in (34,145,272,385):
        d.rectangle((x,55,x+70,118),fill="#704b45",outline="#362725",width=3)
        d.rectangle((x+6,61,x+64,111),fill="#e1cfaa")
        d.rectangle((x+6,61,x+64,82),fill="#c36b59")
        d.rectangle((x+10,87,x+60,108),fill="#dfd0b1")
        d.rectangle((x+12,112,x+58,124),fill="#57372c")
        d.rectangle((x+13,122,x+18,136),fill="#4b3027")
        d.rectangle((x+52,122,x+57,136),fill="#4b3027")
    # chests and doors
    for x in (105,325):
        d.rectangle((x,167,x+45,197),fill="#9a683f",outline="#3b2824",width=2)
        d.rectangle((x+4,174,x+41,181),fill="#c18d52")
        d.ellipse((x+21,182,x+25,186),fill=P["gold"])
    d.rectangle((220,230,260,270),fill="#54372f",outline="#2a201f",width=3)
    # corridor carpet
    d.rectangle((225,38,255,225),fill="#8f3942")
    for y in range(45,215,17):
        d.line((230,y,250,y),fill="#dfad62",width=1)
    lamp(d,240,26)
    return im

def save(name, im):
    im.resize((W*SCALE,H*SCALE),Image.Resampling.NEAREST).save(OUT/f"{name}.png", optimize=True)

if __name__ == "__main__":
    save("town", town_scene(False))
    save("festival", town_scene(True))
    save("farm", farm_scene())
    save("coast", coast_scene())
    save("cave", cave_scene())
    save("cellar", cellar_scene())
    save("rooms", rooms_scene())
    print("WORLD_ART: PASS town festival farm coast cave cellar rooms")
