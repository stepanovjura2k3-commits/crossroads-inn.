extends Node2D

const Content = preload("res://scripts/content_db.gd")
const TAVERN_BG = preload("res://assets/tavern_empty.png")
const NPC_ATLAS = preload("res://assets/tavern_characters.png")
const FOREGROUND_PATH = "res://assets/tavern_foreground.png"
const WORLD_PATHS = {
    "town":"res://assets/world/town.png",
    "farm":"res://assets/world/farm.png",
    "coast":"res://assets/world/coast.png",
    "cave":"res://assets/world/cave.png",
    "festival":"res://assets/world/festival.png",
    "cellar":"res://assets/world/cellar.png",
    "rooms":"res://assets/world/rooms.png"
}
const TABLE_SEATS = [Vector2(210, 390), Vector2(485, 405), Vector2(760, 395), Vector2(350, 370), Vector2(620, 365), Vector2(825, 330)]
const GUEST_ENTRY = Vector2(900, 450)
const WAITER_HOME = Vector2(555, 455)
const COOK_HOME = Vector2(785, 255)
const HOST_HOME = Vector2(300, 332)
const FARM_PLOTS = [Vector2(72,116),Vector2(124,116),Vector2(176,116),Vector2(72,166),Vector2(124,166),Vector2(176,166),Vector2(72,216),Vector2(124,216)]
const MINE_NODES = [Vector2(92,118),Vector2(187,84),Vector2(281,126),Vector2(380,90),Vector2(420,205)]
const TOWN_NPC_POS = {"mara":Vector2(395,115),"oswin":Vector2(405,205),"elin":Vector2(255,230),"bram":Vector2(180,105)}
const SHOP_PRICES = {"carrot_seed":5,"potato_seed":6,"berry_seed":9,"bait":3,"meat":8,"flour":4,"herb":5,"wood":4,"stone":4}
const COLORS = {
    "wood":Color("#53332a"),"wood_light":Color("#97613e"),"gold":Color("#dca957"),
    "gold_light":Color("#f5d58b"),"paper":Color("#ebd6ac"),"paper_light":Color("#f6e8c9"),
    "ink":Color("#3a2826"),"green":Color("#7fa35f"),"red":Color("#b94f45"),
    "muted":Color("#bba27f"),"blue":Color("#6b9db0")
}
const NAV_ITEMS = [
    ["Таверна","tavern"],["Посёлок","town"],["Ферма","farm"],
    ["Пирс","coast"],["Шахта","cave"],["Мир","map"]
]
const SIDE_ITEMS = [
    ["Задачи","quests"],["Сумка","inventory"],["Рецепты","recipes"],
    ["Команда","staff"],["Журнал","journal"]
]

var state
var ui_font: Font
var world_textures: Dictionary = {}
var foreground_texture: Texture2D
var actor_list: Array = []
var visitor_list: Array = []
var world_people: Array = []
var hitboxes: Array = []
var open_panel: String = ""
var panel_page: int = 0
var notice: String = ""
var notice_timer: float = 0.0
var spawn_timer: float = 5.0
var visitor_serial: int = 1
var fishing: Dictionary = {"mode":"idle","timer":0.0,"strength":0.0}
var mine_nodes: Array = []
var cellar_batches: Array = []
var selected_recipe: String = "stew"
var selected_seed: String = "carrot_seed"
var active_dialogue: String = ""
var active_shop: String = "mara"
var festival_dish_selected: String = "stew"
var display_scale: float = 1.0
var world_clock: float = 0.0

func _ready() -> void:
    state = get_node("/root/GameState")
    cellar_batches = state.cellar_batches
    ui_font = ThemeDB.fallback_font
    foreground_texture = load(FOREGROUND_PATH) if ResourceLoader.exists(FOREGROUND_PATH) else null
    for location in WORLD_PATHS:
        if ResourceLoader.exists(WORLD_PATHS[location]):
            world_textures[location] = load(WORLD_PATHS[location])
    _rebuild_staff()
    _rebuild_visitors()
    _reset_mine_nodes()
    _sync_world_people()
    state.notification.connect(_on_notification)
    if state.message_log.is_empty():
        _say("Добро пожаловать в трактир «Перекрёсток». Здесь начинается твоя история.")
    queue_redraw()

func _process(delta: float) -> void:
    world_clock += delta
    state.tick(delta)
    if notice_timer > 0.0:
        notice_timer = maxf(0.0, notice_timer - delta)
    _process_arrivals(delta)
    _process_cooking(delta)
    _process_visitors(delta)
    _process_staff(delta)
    _process_fishing(delta)
    _process_cellar(delta)
    if Engine.get_process_frames() % 600 == 0:
        state.save_game()
    queue_redraw()

func _draw() -> void:
    hitboxes.clear()
    _draw_location()
    _draw_world_props()
    _draw_people()
    _draw_guest_actors()
    _add_world_hitboxes()
    _draw_hud()
    _draw_location_bar()
    _draw_side_bar()
    if open_panel != "":
        _draw_panel()
    _draw_notification()

func _draw_location() -> void:
    var location = state.current_location
    var texture: Texture2D = TAVERN_BG
    if location != "tavern":
        texture = world_textures.get(location, world_textures.get("town", TAVERN_BG))
    draw_texture_rect(texture, Rect2(0,0,960,540), false)
    # Natural daylight changes with the in-game clock. The interior keeps its warm hearth glow.
    var hour = int(state.time_minutes / 60)
    if location != "tavern":
        if hour < 7 or hour >= 20:
            draw_rect(Rect2(0,0,960,540), Color(0.05,0.07,0.16,0.36))
        elif hour >= 17:
            draw_rect(Rect2(0,0,960,540), Color(0.32,0.16,0.05,0.10))
        if state.weather == "Дождь":
            for i in range(34):
                var x = posmod(i * 83 + int(world_clock * 95), 960)
                var y = posmod(i * 47 + int(world_clock * 155), 540)
                draw_line(Vector2(x,y),Vector2(x-5,y+12),Color(0.75,0.84,0.92,0.28),1.0)
    if location == "tavern" and foreground_texture != null:
        # Keep the room's physical furniture in front of seated people.
        pass

func _draw_world_props() -> void:
    var loc = state.current_location
    if loc == "farm":
        _draw_farm_plots()
        _draw_farm_controls()
    elif loc == "coast":
        _draw_fishing_spot()
    elif loc == "cave":
        _draw_mine_nodes()
    elif loc == "cellar":
        _draw_cellar_vats()
    elif loc == "festival":
        _draw_festival_stall()
    elif loc == "tavern":
        _draw_tavern_station_indicators()

func _draw_tavern_station_indicators() -> void:
    _draw_station_glow(Vector2(785,255),"КУХНЯ",Color("#e17a3d"))
    _draw_station_glow(Vector2(300,332),"ЗАЛ",Color("#d9b469"))
    _draw_station_glow(Vector2(555,455),"ОФИЦИАНТ",Color("#82a6a2"))

func _draw_station_glow(position: Vector2, label: String, tint: Color) -> void:
    draw_circle(position,15,Color(tint.r,tint.g,tint.b,0.10))
    draw_circle(position,7,Color(tint.r,tint.g,tint.b,0.16))
    _small_tag(Rect2(position.x-34,position.y-57,68,16),label,tint)

func _draw_farm_controls() -> void:
    _button(Rect2(340,78,130,38),"МОРКОВЬ","farm_seed|carrot_seed",Color("#825b3c"),Color("#f8e6bf"))
    _button(Rect2(480,78,130,38),"КАРТОФЕЛЬ","farm_seed|potato_seed",Color("#825b3c"),Color("#f8e6bf"))
    _button(Rect2(620,78,130,38),"ЯГОДЫ","farm_seed|berry_seed",Color("#825b3c"),Color("#f8e6bf"))

func _draw_farm_plots() -> void:
    for i in range(FARM_PLOTS.size()):
        var p: Vector2 = FARM_PLOTS[i]
        var plot: Dictionary = state.farm_plots[i]
        var rect = Rect2(p.x-21,p.y-12,42,25)
        draw_rect(Rect2(rect.position+Vector2(2,3),rect.size),Color(0,0,0,0.2))
        draw_rect(rect,Color("#80553a"))
        draw_rect(rect,Color("#513a2b"),false,1.0)
        for k in range(5):
            draw_line(Vector2(rect.position.x+4,rect.position.y+4+k*4),Vector2(rect.end.x-4,rect.position.y+4+k*4),Color("#68462f"),1.0)
        if str(plot.get("crop","")) == "":
            _text_center("ПОСАДИТЬ",Rect2(rect.position.x-7,rect.end.y+2,56,12),7,Color("#f1d8a9"))
        else:
            var growth = float(plot.get("growth",0.0))
            var crop_height = 4.0 + growth * 0.12
            var plant_color = Color("#6a934c") if growth < 60.0 else Color("#a4b95d")
            for leaf in range(3):
                var x = p.x - 8 + leaf*8
                draw_line(Vector2(x,p.y+5),Vector2(x-3,p.y+5-crop_height),plant_color,2.0)
                draw_line(Vector2(x,p.y+5-crop_height*0.65),Vector2(x+4,p.y+3-crop_height),Color("#a6c76b"),2.0)
            if growth >= 100.0:
                draw_circle(p+Vector2(0,-10),5,Color("#d9b458"))
            _text_center(str(int(growth))+"%",Rect2(rect.position.x-2,rect.end.y+2,46,12),7,Color("#f6e3bc"))
        _hit(rect,"farm_plot|"+str(i))

func _draw_fishing_spot() -> void:
    var bob = sin(world_clock*2.7)*3.0
    var pos = Vector2(350,205+bob)
    draw_circle(pos,13,Color(0.5,0.85,0.9,0.12))
    draw_circle(pos,7,Color(0.7,0.95,0.96,0.22))
    draw_line(pos+Vector2(-35,-45),pos+Vector2(-3,0),Color("#815c3d"),2.0)
    _small_tag(Rect2(315,153,95,20),"МЕСТО ДЛЯ ЛОВЛИ",Color("#8fcbd2"))
    _hit(Rect2(300,155,100,76),"fish_open")

func _draw_mine_nodes() -> void:
    for i in range(mine_nodes.size()):
        var node: Dictionary = mine_nodes[i]
        if bool(node.get("depleted",false)):
            continue
        var p: Vector2 = MINE_NODES[i]
        var color = Color("#a17b5d") if str(node["kind"]) == "iron" else Color("#4896ad")
        draw_polygon(PackedVector2Array([p+Vector2(-15,8),p+Vector2(-8,-9),p+Vector2(2,-14),p+Vector2(14,-4),p+Vector2(13,9)]),PackedColorArray([color,color.lightened(0.18),color,color.darkened(0.12),color]))
        draw_line(p+Vector2(-8,3),p+Vector2(2,-7),Color("#d8c59d"),2.0)
        _small_tag(Rect2(p.x-27,p.y+13,54,15),"РУДА",color)
        _hit(Rect2(p.x-26,p.y-22,52,55),"mine|"+str(i))

func _draw_cellar_vats() -> void:
    for i in range(3):
        var x = 172 + i*66
        draw_rect(Rect2(x-17,140,34,46),Color("#9a623f"))
        draw_rect(Rect2(x-17,140,34,46),Color("#3b2825"),false,2.0)
        draw_rect(Rect2(x-15,148,30,6),Color("#c39159"))
        draw_rect(Rect2(x-15,174,30,5),Color("#c39159"))
        _text_center("БРОДИТ",Rect2(x-25,190,50,12),7,Color("#f3d9aa"))
        _hit(Rect2(x-22,135,44,55),"cellar_vat|"+str(i))

func _draw_festival_stall() -> void:
    draw_rect(Rect2(372,168,216,126),Color("#6b3d30"))
    draw_rect(Rect2(372,168,216,126),Color("#2d2225"),false,3.0)
    draw_rect(Rect2(380,176,200,105),Color("#b1784d"))
    draw_rect(Rect2(380,176,200,105),Color("#e0bd79"),false,2.0)
    _text_center("СТОЛ ЖЮРИ",Rect2(382,180,196,22),13,Color("#f7e3bd"))
    draw_circle(Vector2(480,233),27,Color("#a7c388"))
    draw_circle(Vector2(480,233),17,Color("#d7ad62"))
    _text_center("ПОДАТЬ БЛЮДО",Rect2(405,265,150,22),8,Color("#f8e6bf"))
    _hit(Rect2(380,170,200,122),"festival_stall")

func _draw_people() -> void:
    for actor in world_people:
        _draw_actor(actor)

func _draw_guest_actors() -> void:
    if state.current_location != "tavern":
        return
    var combined = []
    for actor in actor_list:
        combined.append(actor)
    for actor in visitor_list:
        combined.append(actor)
    combined.sort_custom(func(a,b): return float(a["position"].y) < float(b["position"].y))
    for actor in combined:
        _draw_actor(actor)
    if state.current_location == "tavern" and foreground_texture != null:
        draw_texture_rect(foreground_texture,Rect2(0,0,960,540),false)

func _draw_actor(actor: Dictionary) -> void:
    var pos: Vector2 = actor.get("position",Vector2.ZERO)
    var role = str(actor.get("role","guest"))
    var row = int(actor.get("row",0))
    var walking = bool(actor.get("walking",false))
    var state = str(actor.get("state",""))
    var frame = int(floor(world_clock*(8.0 if walking else 1.2)+float(actor.get("phase",0.0)))) % 4
    if role == "cook":
        frame = 1 + (int(floor(world_clock*2.8)) % 3)
    if role == "host":
        frame = int(floor(world_clock*0.65)) % 2
    var src = Rect2(frame*96,row*112,96,112)
    var size = Vector2(45,53)
    if role == "guest" and state in ["waiting","waiting_food","waiting_delivery","eating"]:
        src.size.y = 82
        size = Vector2(45,40)
    var dest = Rect2(pos.x-size.x*0.5,pos.y-size.y,size.x,size.y)
    var bob = sin(world_clock*10.0+float(actor.get("phase",0.0)))*1.3 if walking else 0.0
    dest.position.y += bob
    draw_circle(pos+Vector2(0,-1),7,Color(0.02,0.01,0.01,0.28))
    draw_texture_rect_region(NPC_ATLAS,dest,src,actor.get("tint",Color.WHITE))
    if role == "guest":
        _draw_guest_state(actor)
    elif role in ["cook","host","server"]:
        var tag = "ГОТОВИТ" if role == "cook" else ("ЗАЛ" if role == "host" else "СЛУЖИТ")
        _small_tag(Rect2(pos.x-25,pos.y-61,50,13),tag,Color("#e2b765"))

func _draw_guest_state(actor: Dictionary) -> void:
    var state = str(actor.get("state",""))
    if state not in ["waiting","waiting_food","waiting_delivery"]:
        return
    var pos: Vector2 = actor["position"]
    var symbol = "?" if state == "waiting" else ("…" if state == "waiting_food" else "✓")
    draw_rect(Rect2(pos.x-10,pos.y-63,20,17),Color("#f7e4bf"))
    draw_rect(Rect2(pos.x-10,pos.y-63,20,17),Color("#493128"),false,1.0)
    _text_center(symbol,Rect2(pos.x-9,pos.y-65,18,18),10,Color("#4a2a27"))

func _draw_hud() -> void:
    _frame(Rect2(8,7,230,54),Color("#4a2c28"),Color("#d4a45f"))
    _text("ДЕНЬ "+str(state.day)+" • "+state.WEEKDAYS[state.weekday],20,27,13,Color("#ffe1a0"))
    _text(state.SEASONS[state.season_index]+" • "+state.weather,20,46,9,Color("#f0d7b1"))
    var hour = int(state.time_minutes/60)
    var minute = state.time_minutes%60
    _text("%02d:%02d" % [hour,minute],166,28,16,Color("#fff0c8"))
    _frame(Rect2(660,7,292,54),Color("#4a2c28"),Color("#d4a45f"))
    _text("◉ "+str(state.coins),675,29,15,Color("#ffe1a0"))
    _text("✦ "+str(state.gems),775,29,13,Color("#9fd7ec"))
    _text("РЕПУТАЦИЯ "+str(state.reputation),675,48,9,Color("#e6d3ad"))
    var xp_width = clampf(float(state.tavern_xp)/float(100+state.tavern_level*25),0.0,1.0)*110.0
    draw_rect(Rect2(830,39,106,7),Color("#352728"))
    draw_rect(Rect2(830,39,xp_width,7),Color("#d6a64f"))
    _frame(Rect2(250,7,395,54),Color("#3d2825"),Color("#9b7049"))
    _text_center("ТРАКТИР «ПЕРЕКРЁСТОК» • УР. "+str(state.tavern_level),Rect2(260,13,375,20),12,Color("#f4d8a0"))
    _text_center(Content.LOCATION_NAMES.get(state.current_location,""),Rect2(260,33,375,20),10,Color("#e1be86"))

func _draw_location_bar() -> void:
    _frame(Rect2(7,475,640,58),Color("#3b2724"),Color("#d2a35f"))
    var width = 102.0
    for i in range(NAV_ITEMS.size()):
        var rect = Rect2(14+i*104,482,98,44)
        var selected = state.current_location == str(NAV_ITEMS[i][1])
        _nav_button(rect,str(NAV_ITEMS[i][0]),"go|"+str(NAV_ITEMS[i][1]),selected)
    _frame(Rect2(658,475,294,58),Color("#3b2724"),Color("#d2a35f"))
    _nav_button(Rect2(665,482,88,44),"СУМКА","panel|inventory",open_panel=="inventory")
    _nav_button(Rect2(757,482,88,44),"КНИГА","panel|recipes",open_panel=="recipes")
    _nav_button(Rect2(849,482,95,44),"ЖУРНАЛ","panel|journal",open_panel=="journal")

func _draw_side_bar() -> void:
    # Compact side tabs; no large tutorial card over the room.
    var labels = [["ДЕЛА","panel|quests"],["ЛЮДИ","panel|staff"],["МАСТЕР","panel|craft"],["МАГАЗИН","panel|shop"],["КАРТА","panel|map"]]
    for i in range(labels.size()):
        var rect = Rect2(858,78+i*43,94,36)
        _button(rect,str(labels[i][0]),str(labels[i][1]),Color("#70432d"),Color("#f5dfb6"))

func _draw_panel() -> void:
    draw_rect(Rect2(0,0,960,540),Color(0.03,0.02,0.02,0.46))
    var rect = Rect2(142,72,676,382)
    _frame(rect,Color("#4a2a24"),Color("#e0b56d"))
    draw_rect(Rect2(154,108,652,330),Color("#ebd6ab"))
    draw_rect(Rect2(154,108,652,330),Color("#855638"),false,1.0)
    draw_rect(Rect2(162,116,636,314),Color("#f1dfbd"))
    draw_rect(Rect2(162,116,636,314),Color("#c2935b"),false,1.0)
    _text(_panel_title(),170,96,17,Color("#ffe1a0"))
    _button(Rect2(765,80,40,25),"×","close",Color("#9c4c42"),Color("#fff0d4"))
    match open_panel:
        "inventory": _draw_inventory_panel()
        "recipes": _draw_recipes_panel()
        "kitchen": _draw_kitchen_panel()
        "orders": _draw_orders_panel()
        "quests": _draw_quests_panel()
        "staff": _draw_staff_panel()
        "upgrades": _draw_upgrades_panel()
        "journal": _draw_journal_panel()
        "shop": _draw_shop_panel()
        "craft": _draw_craft_panel()
        "fishing": _draw_fishing_panel()
        "map": _draw_map_panel()
        "dialogue": _draw_dialogue_panel()
        "festival": _draw_festival_panel()
        "rooms": _draw_rooms_panel()
        "cellar": _draw_cellar_panel()
        "report": _draw_report_panel()
        "help": _draw_help_panel()

func _panel_title() -> String:
    var titles = {
        "inventory":"СУМКА И СКЛАД","recipes":"КНИГА РЕЦЕПТОВ","kitchen":"КУХНЯ И ЗАКАЗЫ",
        "orders":"ГОСТИ И ЗАКАЗЫ","quests":"ЗАДАНИЯ ПЕРЕКРЁСТКА","staff":"КОМАНДА ТРАКТИРА",
        "journal":"ДНЕВНИК ХОЗЯИНА","shop":"РЫНОК И ПОСТАВЩИКИ","map":"КАРТА ОКРЕСТНОСТЕЙ",
        "dialogue":"РАЗГОВОР","festival":"ЯРМАРОЧНЫЙ СТОЛ","rooms":"ГОСТЕВЫЕ КОМНАТЫ",
        "cellar":"ПОГРЕБ И НАПИТКИ","report":"ИТОГИ РАБОЧЕГО ДНЯ","help":"ПУТЕВОДИТЕЛЬ"
    }
    return str(titles.get(open_panel,"ТРАКТИР"))

func _draw_inventory_panel() -> void:
    _panel_hint("Предметы, ингредиенты, улов и материалы. Предметы используются во всех локациях.")
    var items = state.inventory.keys()
    items.sort()
    var shown = min(items.size(),18)
    for i in range(shown):
        var item_id = str(items[i])
        var item: Dictionary = Content.ITEMS.get(item_id,{"name":item_id,"kind":"material"})
        var col = i%3
        var row = int(i/3)
        var x = 174+col*205
        var y = 142+row*45
        _card(Rect2(x,y,190,38),"")
        _item_icon(Vector2(x+20,y+19),item_id)
        _text(str(item["name"]),x+39,y+16,10,Color("#4d3329"))
        _text("× "+str(state.inventory[item_id]),x+39,y+30,9,Color("#815a3d"))
    if items.is_empty():
        _text("Сумка пока пуста.",190,190,14,Color("#4d3329"))

func _draw_recipes_panel() -> void:
    _panel_hint("Рецепты открываются по мере роста уровня. Все ингредиенты берутся из общего склада.")
    var recipes = Content.RECIPES.keys()
    for i in range(recipes.size()):
        var id = str(recipes[i])
        var recipe: Dictionary = Content.RECIPES[id]
        var unlocked = state.unlocked_recipes.has(id)
        var x = 170+(i%2)*315
        var y = 140+int(i/2)*83
        _card(Rect2(x,y,295,72),"")
        _dish_icon(Vector2(x+25,y+34),i)
        _text(str(recipe["name"]),x+50,y+25,12,Color("#493129") if unlocked else Color("#81776a"))
        _text(str(recipe["description"]),x+50,y+43,8,Color("#816044"))
        _text("Цена "+str(recipe["price"])+" • ур. "+str(recipe["level"]),x+50,y+58,8,Color("#886440"))
        var action = "recipe|"+id if unlocked else "recipe_unlock|"+id
        var label = "ВЫБРАТЬ" if unlocked else "ОТКРЫТЬ"
        _button(Rect2(x+213,y+21,72,32),label,action,Color("#94613d") if unlocked else Color("#77716a"),Color("#f7e3c2"))

func _draw_kitchen_panel() -> void:
    _panel_hint("Прими заказ, проверь продукты, приготовь блюдо и отправь официанта к нужному столику.")
    var order = _get_active_order()
    if order.is_empty():
        _card(Rect2(175,145,600,90),"НЕТ АКТИВНОГО ЗАКАЗА")
        _text("Нажми на гостя в зале или открой список заказов.",195,205,13,Color("#51352a"))
        _button(Rect2(190,265,220,38),"ПОСМОТРЕТЬ ЗАКАЗЫ","panel|orders",Color("#97623e"),Color("#f7e3c2"))
    else:
        var recipe: Dictionary = Content.RECIPES.get(str(order.get("recipe","stew")),Content.RECIPES["stew"])
        _card(Rect2(175,142,595,93),"ТЕКУЩИЙ ЗАКАЗ")
        _text(str(order["guest"])+" • стол "+str(int(order["seat"])+1),194,178,13,Color("#493129"))
        _text(str(recipe["name"])+" • награда "+str(order.get("reward",recipe["price"]))+" монет",194,200,10,Color("#815a3d"))
        _text("Ожидание: "+str(int(order.get("patience",0)))+" сек.",194,220,9,Color("#9a5b43"))
        var cooking: Dictionary = state.cooking
        if bool(cooking.get("active",false)):
            var percent = clampf(float(cooking.get("progress",0.0))/float(recipe["time"]),0.0,1.0)
            _text("ГОТОВИТСЯ • "+str(int(percent*100.0))+"%",194,269,12,Color("#493129"))
            _bar(Rect2(194,278,520,14),percent)
        elif bool(cooking.get("ready",false)):
            _text("Блюдо готово. Отправь официанта к гостю.",194,269,12,Color("#4c7746"))
            _button(Rect2(194,300,520,42),"ПОДАТЬ БЛЮДО","serve_order",Color("#658b4e"),Color("#fff0d2"))
        else:
            _text("Ингредиенты:",194,265,11,Color("#493129"))
            var line = ""
            for ingredient in recipe["ingredients"]:
                line += str(Content.ITEMS[ingredient]["name"])+" "+str(recipe["ingredients"][ingredient])+"   "
            _text(line,194,284,10,Color("#815a3d"))
            var can = state.has_items(recipe["ingredients"])
            _button(Rect2(194,300,520,42),"НАЧАТЬ ГОТОВИТЬ","cook_order",Color("#a66c3f") if can else Color("#77716a"),Color("#fff0d2"))
    _button(Rect2(178,366,180,38),"КНИГА РЕЦЕПТОВ","panel|recipes",Color("#76503a"),Color("#f1dbb5"))
    _button(Rect2(370,366,180,38),"ЗАПАСЫ","panel|inventory",Color("#76503a"),Color("#f1dbb5"))
    _button(Rect2(562,366,200,38),"СПИСОК ЗАКАЗОВ","panel|orders",Color("#76503a"),Color("#f1dbb5"))

func _draw_orders_panel() -> void:
    _panel_hint("Гости ждут за столиками. Выбери один заказ — официант обслуживает именно этого посетителя.")
    if state.orders.is_empty():
        _text("В зале пока тихо. Новые посетители появятся в течение дня.",190,195,14,Color("#493129"))
        return
    for i in range(min(state.orders.size(),4)):
        var order: Dictionary = state.orders[i]
        var y = 143+i*64
        _card(Rect2(170,y,600,55),"")
        _text(str(order["guest"]),184,y+20,12,Color("#493129"))
        _text(str(Content.RECIPES.get(str(order["recipe"]),Content.RECIPES["stew"])["name"])+" • стол "+str(int(order["seat"])+1),184,y+40,9,Color("#815a3d"))
        var status = str(order.get("status","waiting"))
        _text(_status_name(status),520,y+20,10,Color("#4d7945"))
        if status == "waiting":
            _button(Rect2(654,y+8,100,35),"ПРИНЯТЬ","accept|"+str(order["id"]),Color("#a56d40"),Color("#fff0d2"))

func _draw_quests_panel() -> void:
    _panel_hint("Долгие поручения связывают таверну, город, ферму, рыбалку, шахту и ярмарки.")
    var ids = Content.QUESTS.keys()
    for i in range(ids.size()):
        var id = str(ids[i])
        var spec: Dictionary = Content.QUESTS[id]
        var status: Dictionary = state.quests.get(id,{"progress":0,"claimed":false})
        var y = 141+i*45
        _card(Rect2(168,y,610,39),"")
        var done = int(status["progress"]) >= int(spec["target"])
        var checked = "✓" if bool(status["claimed"]) else ("●" if done else "○")
        _text(checked+" "+str(spec["name"]),180,y+15,10,Color("#4d7747") if done else Color("#493129"))
        _text(str(status["progress"])+"/"+str(spec["target"])+" • "+str(spec["description"]),180,y+29,8,Color("#816044"))
        if done and not bool(status["claimed"]):
            _button(Rect2(674,y+5,91,28),"НАГРАДА","claim|"+id,Color("#a56d40"),Color("#fff0d2"))

func _draw_staff_panel() -> void:
    _panel_hint("Каждый сотрудник имеет роль и рабочую точку. Зарплата списывается при закрытии дня.")
    var roles = [["cook","Повар","Скорость приготовления",95],["server","Официант","Доставка заказов",85],["host","Управляющая","Порядок и настроение зала",110]]
    for i in range(roles.size()):
        var role = str(roles[i][0])
        var y = 150+i*76
        _card(Rect2(175,y,590,65),"")
        _person_icon(Vector2(203,y+31),i)
        _text(str(roles[i][1])+" • нанято: "+str(state.staff.get(role,0)),230,y+26,13,Color("#493129"))
        _text(str(roles[i][2]),230,y+45,9,Color("#816044"))
        var price = int(roles[i][3])*(int(state.staff.get(role,0))+1)
        _button(Rect2(622,y+13,125,38),"НАНЯТЬ • "+str(price),"hire|"+role,Color("#97623e"),Color("#f7e3c2"))
    _text("Улучшения открывают новые комнаты, места, рецепты и возможности.",182,405,9,Color("#815a3d"))
    _button(Rect2(550,390,205,36),"РАЗВИТИЕ","panel|upgrades",Color("#76503a"),Color("#f1dbb5"))

func _draw_journal_panel() -> void:
    _panel_hint("История хозяйства, знакомства с жителями и финансовые итоги смен.")
    _card(Rect2(174,142,290,245),"ПОСЛЕДНЯЯ СМЕНА")
    if state.last_report.is_empty():
        _text("Отчёт будет после закрытия первого дня.",192,200,11,Color("#493129"))
    else:
        var rep: Dictionary = state.last_report
        _stat(192,190,"День",str(rep.get("day",0)))
        _stat(192,220,"Выручка",str(rep.get("revenue",0))+" мон.")
        _stat(192,250,"Расходы",str(rep.get("expenses",0))+" мон.")
        _stat(192,280,"Зарплаты",str(rep.get("wages",0))+" мон.")
        _stat(192,310,"Ночёвки",str(rep.get("rooms",0))+" мон.")
        _stat(192,340,"Итог",str(rep.get("profit",0))+" мон.")
    _card(Rect2(482,142,285,245),"СОСЕДИ")
    var n = 0
    for npc_id in Content.TOWN_NPCS:
        var npc: Dictionary = npc_id
        _text(str(npc["name"]),500,190+n*43,11,Color("#493129"))
        _text("Доверие: "+str(state.town_relationships.get(npc["id"],0)),500,208+n*43,9,Color("#815a3d"))
        n += 1
    if state.day_closed:
        _button(Rect2(500,354,240,34),"ОТКРЫТЬ СЛЕДУЮЩИЙ ДЕНЬ","next_day",Color("#668d50"),Color("#fff0d2"))
    else:
        _button(Rect2(500,354,240,34),"ЗАКРЫТЬ СМЕНУ","close_day",Color("#9b5644"),Color("#fff0d2"))

func _draw_shop_panel() -> void:
    _panel_hint("Поставщики работают по расписанию. Покупки сразу попадают в общий склад.")
    var items = Content.SHOP.keys()
    for i in range(items.size()):
        var id = str(items[i])
        var spec: Dictionary = Content.SHOP[id]
        var col = i%2
        var row = int(i/2)
        var x = 174+col*305
        var y = 143+row*54
        _card(Rect2(x,y,285,46),"")
        _item_icon(Vector2(x+20,y+22),id)
        _text(str(Content.ITEMS[id]["name"]),x+40,y+19,10,Color("#493129"))
        _text(str(spec["price"])+" монет • запас "+str(spec["stock"]),x+40,y+34,8,Color("#815a3d"))
        _button(Rect2(x+142,y+7,62,32),"ПРОД.","sell|"+id,Color("#805543"),Color("#f7e3c2"))
        _button(Rect2(x+212,y+7,64,32),"+1","buy|"+id,Color("#98613d"),Color("#f7e3c2"))

func _draw_map_panel() -> void:
    _panel_hint("Перемещение между локациями не сбрасывает время, запасы и задания.")
    var entries = [["Таверна","tavern"],["Рыночная площадь","town"],["Ферма","farm"],["Побережье и пирс","coast"],["Старая шахта","cave"],["Погреб","cellar"],["Гостевые комнаты","rooms"],["Ярмарка","festival"]]
    for i in range(entries.size()):
        var col = i%2
        var row = int(i/2)
        var x = 175+col*300
        var y = 140+row*65
        var id = str(entries[i][1])
        var unlocked = state.unlocked_locations.has(id) or id == "festival" and state.current_event.get("active",false)
        _button(Rect2(x,y,275,50),str(entries[i][0]),"go|"+id,Color("#98613d") if unlocked else Color("#77716a"),Color("#f7e3c2"))

func _draw_dialogue_panel() -> void:
    var npc: Dictionary = _npc_data(active_dialogue)
    _panel_hint(str(npc.get("role","Житель"))+" • доверие "+str(state.town_relationships.get(active_dialogue,0)))
    _card(Rect2(174,145,592,132),"РАЗГОВОР")
    _person_icon(Vector2(220,210),0)
    _text(str(npc.get("name","Житель")),258,190,14,Color("#493129"))
    _wrap_text(str(npc.get("greeting","Хороший день для беседы.")),258,214,465,9,Color("#815a3d"))
    _button(Rect2(190,310,180,40),"ОГЛЯДЕТЬСЯ","close",Color("#79523a"),Color("#f7e3c2"))
    _button(Rect2(382,310,180,40),"ПОГОВОРИТЬ","talk|"+active_dialogue,Color("#98613d"),Color("#f7e3c2"))
    _button(Rect2(574,310,180,40),"ПОДАРОК","gift|"+active_dialogue,Color("#98613d"),Color("#f7e3c2"))

func _draw_festival_panel() -> void:
    _panel_hint("Ярмарка длится ограниченное время. Подай готовое блюдо жюри и набери очки.")
    _card(Rect2(180,145,580,105),"ЯРМАРКА ПЕРЕКРЁСТКА")
    _text("Осталось: "+str(int(state.current_event.get("remaining",0)))+" сек.",200,190,13,Color("#493129"))
    _text("Очки: "+str(state.current_event.get("score",0))+" / 30",200,218,12,Color("#80513a"))
    _bar(Rect2(430,193,290,14),clampf(float(state.current_event.get("score",0))/30.0,0.0,1.0))
    _text("Выбери блюдо из сумки. Редкое блюдо ценится выше.",195,278,10,Color("#815a3d"))
    var dishes = ["stew","roast","berry_pie","grilled_fish"]
    for i in range(dishes.size()):
        var id = dishes[i]
        _button(Rect2(190+i*142,315,132,46),str(Content.ITEMS[id]["name"]),"festival_dish|"+id,Color("#98613d"),Color("#f7e3c2"))
    _button(Rect2(350,380,260,38),"ПОДАТЬ ВЫБРАННОЕ БЛЮДО","festival_submit",Color("#678c4e"),Color("#fff0d2"))

func _draw_rooms_panel() -> void:
    _panel_hint("Гостевые комнаты приносят ежедневный доход. Улучшение повышает число мест.")
    var levels = int(state.upgrades.get("rooms",0))
    _card(Rect2(180,150,580,160),"ГОСТЕВОЙ ЭТАЖ")
    _text("Уровень комнат: "+str(levels),204,202,15,Color("#493129"))
    _text("Ночёвки за день: "+str(levels*18)+" монет",204,230,11,Color("#815a3d"))
    _text("В следующем улучшении появятся новые комнаты и постояльцы.",204,260,9,Color("#815a3d"))
    _button(Rect2(205,305,520,42),"УЛУЧШИТЬ КОМНАТЫ • 180","upgrade|rooms",Color("#98613d"),Color("#f7e3c2"))

func _draw_cellar_panel() -> void:
    _panel_hint("Напиткам нужно время. Запусти бродильный чан и займись другими делами.")
    for i in range(3):
        var x = 180+i*205
        _card(Rect2(x,150,185,180),"ЧАН "+str(i+1))
        var batch = cellar_batches[i] if i < cellar_batches.size() else {"active":false}
        if bool(batch.get("active",false)):
            var ratio = 1.0-float(batch["remaining"])/float(batch["total"])
            _text(str(Content.ITEMS[batch["item"]]["name"]),x+18,207,12,Color("#493129"))
            _bar(Rect2(x+18,226,150,13),ratio)
            _text(str(int(batch["remaining"]))+" мин. осталось",x+18,258,9,Color("#815a3d"))
        else:
            _text("Свободен",x+18,208,12,Color("#4c7746"))
            _button(Rect2(x+12,265,160,40),"ЗАПУСТИТЬ ЭЛЬ","brew|ale",Color("#98613d"),Color("#f7e3c2"))

func _draw_report_panel() -> void:
    _draw_journal_panel()

func _draw_upgrades_panel() -> void:
    _panel_hint("Улучшай рабочие станции, склад, сад и гостевые комнаты.")
    var specs = [["hearth","Очаг","Ускоряет приготовление",160],["pantry","Кладовая","Увеличивает запас хранения",130],["tables","Зал","Позволяет принимать больше гостей",210],["garden","Сад","Повышает урожай",145],["rooms","Комнаты","Приносят доход за ночёвки",180]]
    for i in range(specs.size()):
        var s = specs[i]
        var x = 170+(i%2)*310
        var y = 145+int(i/2)*83
        _card(Rect2(x,y,292,70),"")
        _text(str(s[1])+" • ур. "+str(state.upgrades.get(s[0],0)),x+12,y+25,11,Color("#493129"))
        _text(str(s[2]),x+12,y+43,8,Color("#815a3d"))
        _button(Rect2(x+196,y+16,85,36),"УЛУЧШИТЬ","upgrade|"+str(s[0]),Color("#98613d"),Color("#f7e3c2"))


func _draw_craft_panel() -> void:
    _panel_hint("Мастерская превращает материалы в полезные предметы и украшения.")
    var plans = [
        ["bait_bundle","Набор наживки","wood",1,"herb",1,14],
        ["herb_bundle","Связка трав","herb",2,"berries",1,1],
        ["sturdy_table","Крепкий стол","wood",6,"stone",2,1],
        ["lantern","Фонарь","wood",3,"iron_ore",1,1]
    ]
    for i in range(plans.size()):
        var p = plans[i]
        var x = 174+(i%2)*310
        var y = 145+int(i/2)*90
        _card(Rect2(x,y,292,78),"")
        _text(str(p[1]),x+13,y+23,12,Color("#493129"))
        _text(str(Content.ITEMS[p[2]]["name"])+" × "+str(p[3])+"  •  "+str(Content.ITEMS[p[4]]["name"])+" × "+str(p[5]),x+13,y+43,8,Color("#815a3d"))
        _button(Rect2(x+190,y+48,88,26),"СОЗДАТЬ","make|"+str(p[0]),Color("#98613d"),Color("#f7e3c2"))


func _draw_fishing_panel() -> void:
    _panel_hint("Рыбалка зависит от наживки, времени суток и погоды. Улов можно приготовить или продать.")
    _card(Rect2(180,145,580,105),"УДОЧКА")
    var mode = str(fishing["mode"])
    var status = "Готов к забросу" if mode == "ready" else ("Леска в воде…" if mode=="waiting" else ("КЛЮЁТ! ПОДСЕКАЙ!" if mode=="bite" else "Выбери место у воды"))
    _text(status,205,190,14,Color("#493129"))
    if mode == "waiting":
        _bar(Rect2(205,209,520,14),clampf(1.0-float(fishing["timer"])/7.0,0.0,1.0))
        _text("Ожидание поклёвки",205,239,9,Color("#815a3d"))
    if mode == "ready":
        _button(Rect2(205,275,520,46),"ЗАБРОСИТЬ УДОЧКУ","fish_cast",Color("#587f83"),Color("#f7e3c2"))
    elif mode == "bite":
        _button(Rect2(205,275,520,46),"ПОДСЕЧЬ!","fish_reel",Color("#b16c42"),Color("#fff0d2"))
    else:
        _button(Rect2(205,275,520,46),"ВЫБРАТЬ МЕСТО","fish_open",Color("#76503a"),Color("#f7e3c2"))
    _text("Наживка: "+str(state.inventory.get("bait",0))+" • Силы: "+str(state.stamina)+"/"+str(state.max_stamina),205,352,10,Color("#815a3d"))


func _draw_help_panel() -> void:
    _panel_hint("Большая игра о таверне, которая живёт вместе с окрестностями.")
    var lines = [
        "Таверна: принимай заказы, готовь, подавай и развивай зал.",
        "Город: покупай припасы, знакомься с жителями и получай поручения.",
        "Ферма: сажай семена, поливай грядки и собирай урожай.",
        "Побережье: забрасывай удочку и лови рыбу для кухни.",
        "Шахта: добывай камень, руду и редкие кристаллы.",
        "Погреб: запускай напитки на брожение и забирай готовые бочки.",
        "Ярмарка: подавай фирменные блюда и соревнуйся на время."
    ]
    for i in range(lines.size()):
        _text("• "+lines[i],183,154+i*34,10,Color("#493129"))

func _draw_notification() -> void:
    if notice_timer <= 0.0 or notice.is_empty():
        return
    var rect = Rect2(225,67,510,31)
    _frame(rect,Color("#e9d4ac"),Color("#bd8c54"))
    _text_center(notice,Rect2(233,70,494,24),9,Color("#493129"))

func _draw_farm_panel_placeholder() -> void:
    pass

func _draw_actor_status(actor: Dictionary) -> void:
    pass

func _add_world_hitboxes() -> void:
    var loc = state.current_location
    if open_panel != "":
        return
    if loc == "tavern":
        for actor in visitor_list:
            if str(actor.get("state","")) == "waiting":
                var p: Vector2 = actor["position"]
                _hit(Rect2(p.x-20,p.y-48,40,50),"accept|"+str(actor["id"]))
        _hit(Rect2(740,180,150,92),"panel|kitchen")
        _hit(Rect2(95,160,135,115),"panel|shop")
        _hit(Rect2(805,345,120,88),"go|cellar")
        _hit(Rect2(450,435,150,35),"panel|orders")
    elif loc == "town":
        for id in TOWN_NPC_POS:
            var p: Vector2 = TOWN_NPC_POS[id]
            _hit(Rect2(p.x-24,p.y-42,48,52),"dialogue|"+str(id))
        _hit(Rect2(350,85,110,110),"open_shop")
        _hit(Rect2(25,190,130,70),"open_shop")
        if state.current_event.get("active",false):
            _hit(Rect2(370,165,220,130),"go|festival")
    elif loc == "farm":
        for i in range(FARM_PLOTS.size()):
            var p: Vector2 = FARM_PLOTS[i]
            _hit(Rect2(p.x-22,p.y-20,44,48),"farm_plot|"+str(i))
        _hit(Rect2(340,78,130,38),"farm_seed|carrot_seed")
        _hit(Rect2(480,78,130,38),"farm_seed|potato_seed")
        _hit(Rect2(620,78,130,38),"farm_seed|berry_seed")
    elif loc == "coast":
        _hit(Rect2(280,150,130,110),"fish_open")
    elif loc == "cave":
        for i in range(MINE_NODES.size()):
            var p: Vector2 = MINE_NODES[i]
            _hit(Rect2(p.x-26,p.y-24,52,55),"mine|"+str(i))
    elif loc == "cellar":
        for i in range(3):
            _hit(Rect2(150+i*205,145,190,190),"cellar_vat|"+str(i))
    elif loc == "festival":
        _hit(Rect2(370,165,220,130),"festival_stall")
    elif loc == "rooms":
        _hit(Rect2(180,150,580,220),"panel|rooms")

func _hit(rect: Rect2, action: String) -> void:
    hitboxes.append({"rect":rect,"action":action})

func _handle_tap(pos: Vector2) -> void:
    for i in range(hitboxes.size()-1,-1,-1):
        var item: Dictionary = hitboxes[i]
        if item["rect"].has_point(pos):
            _do_action(str(item["action"]))
            get_viewport().set_input_as_handled()
            queue_redraw()
            return

func _input(event: InputEvent) -> void:
    if event is InputEventScreenTouch and event.pressed:
        _handle_tap(event.position)
    elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        _handle_tap(event.position)

func _do_action(action: String) -> void:
    var bits = action.split("|")
    var command = str(bits[0])
    var arg = str(bits[1]) if bits.size() > 1 else ""
    match command:
        "go":
            if state.unlocked_locations.has(arg) or arg == "festival" and state.current_event.get("active",false):
                state.current_location = arg
                open_panel = ""
                _sync_world_people()
                _say("Ты прибыл: "+str(Content.LOCATION_NAMES.get(arg,arg)))
            else:
                _say("Это место пока закрыто. Развивай трактир и знакомься с жителями.")
        "panel":
            open_panel = arg
        "close":
            open_panel = ""
        "recipe":
            selected_recipe = arg
            open_panel = "kitchen"
        "accept":
            accept_order(int(arg))
        "cook_order":
            begin_cooking()
        "serve_order":
            serve_order()
        "buy":
            buy_item(arg,1)
        "sell":
            sell_item(arg,1)
        "hire":
            hire_staff(arg)
        "upgrade":
            buy_upgrade(arg)
        "claim":
            if state.claim_quest(arg):
                _say("Награда получена!")
        "next_day":
            state.next_day()
            visitor_list.clear()
            actor_list.clear()
            _rebuild_staff()
            _reset_mine_nodes()
            spawn_timer = 4.0
            open_panel = ""
        "close_day":
            if not state.orders.is_empty() or not visitor_list.is_empty():
                _say("Сначала обслужи гостей и дождись, пока они уйдут.")
            else:
                state.close_day()
                open_panel = "journal"
        "farm_plot":
            interact_farm(int(arg))
        "fish_open":
            if fishing["mode"] == "idle":
                fishing["mode"] = "ready"
            open_panel = "fishing"
            _say("Место для рыбалки найдено. Подготовь наживку и забрось леску.")
        "fish_cast":
            cast_line()
            open_panel = "fishing"
        "fish_reel":
            reel_fish()
            open_panel = "fishing"
        "farm_seed":
            selected_seed = arg
            _say("Выбрано: "+str(Content.ITEMS.get(arg,{"name":arg})["name"]))
        "make":
            craft_item(arg)
        "mine":
            mine_node(int(arg))
        "open_shop":
            open_panel = "shop"
        "dialogue":
            active_dialogue = arg
            open_panel = "dialogue"
        "talk":
            talk_to_npc(arg)
        "gift":
            gift_to_npc(arg)
        "festival_stall":
            open_panel = "festival"
        "festival_dish":
            festival_dish_selected = arg
            _say("Выбрано блюдо: "+str(Content.ITEMS.get(arg,{"name":arg})["name"]))
        "festival_submit":
            submit_festival_dish()
        "brew":
            start_brew(arg)
        "cellar_vat":
            open_panel = "cellar"
        "help":
            open_panel = "help"
        "recipe_unlock":
            unlock_recipe(arg)
        "use_seed":
            selected_seed = arg
            open_panel = ""
        "save":
            state.save_game()
            _say("Прогресс сохранён.")
        "fish_ready":
            open_panel = "help"
        _:
            pass

func _draw_farm_plots_dummy() -> void:
    pass

func _process_arrivals(delta: float) -> void:
    if state.day_closed:
        return
    if state.current_location == "tavern":
        spawn_timer -= delta
        if spawn_timer <= 0.0 and visitor_list.size() < TABLE_SEATS.size() and _free_seat() >= 0:
            _spawn_guest()
            spawn_timer = randf_range(24.0,34.0)
    for order in state.orders:
        if str(order.get("status","")) == "waiting" or str(order.get("status","")) == "waiting_food":
            order["patience"] = maxf(0.0,float(order.get("patience",100.0))-delta)
    var expired: Array = []
    for order in state.orders:
        if float(order.get("patience",1.0)) <= 0.0:
            expired.append(int(order["id"]))
    for order_id in expired:
        _lose_order(order_id)

func _free_seat() -> int:
    for i in range(TABLE_SEATS.size()):
        var occupied = false
        for actor in visitor_list:
            if int(actor.get("seat",-1)) == i:
                occupied = true
                break
        if not occupied:
            return i
    return -1

func _spawn_guest() -> void:
    var seat = _free_seat()
    if seat < 0:
        return
    var guest_names = ["Эдрик, стражник","Мира, травница","Бран, наёмник","Лисса, менестрель","Торен, купец","Элла, странница","Роуэн, следопыт","Нора, швея"]
    var recipe_ids = state.unlocked_recipes
    var guest_name = guest_names[randi()%guest_names.size()]
    var recipe = str(recipe_ids[randi()%recipe_ids.size()])
    var id = state.order_serial
    state.order_serial += 1
    state.orders.append({"id":id,"guest":guest_name,"recipe":recipe,"seat":seat,"patience":150.0,"status":"arriving","reward":int(Content.RECIPES[recipe]["price"])+5})
    var path = _guest_route(seat)
    visitor_list.append({"id":id,"name":guest_name,"role":"guest","row":0,"position":GUEST_ENTRY,"seat":seat,"seat_position":TABLE_SEATS[seat],"path":path,"path_index":0,"state":"arriving","walking":true,"speed":56.0,"timer":0.0,"phase":randf()*6.0,"tint":_guest_tint(id)})
    _say(guest_name+" вошёл в трактир и ищет свободное место.")

func _guest_tint(id: int) -> Color:
    var colors = [Color.WHITE,Color("#e9ddc9"),Color("#d8e6e8"),Color("#e7d4be"),Color("#d9d4ed")]
    return colors[id%colors.size()]

func _guest_route(seat: int) -> Array:
    var x = TABLE_SEATS[seat].x
    return [Vector2(870,452),Vector2(820,460),Vector2(820,472),Vector2(x,472),Vector2(x,444),TABLE_SEATS[seat]]

func _waiter_route(seat: int) -> Array:
    var x = TABLE_SEATS[seat].x
    return [Vector2(590,452),Vector2(590,465),Vector2(x,465),Vector2(x,435)]

func _rebuild_staff() -> void:
    actor_list.clear()
    actor_list.append(_make_actor("host",HOST_HOME,3,"supervise"))
    actor_list.append(_make_actor("cook",COOK_HOME,2,"working"))
    actor_list.append(_make_actor("server",WAITER_HOME,1,"standby"))
    if int(state.staff.get("server",0)) > 1:
        actor_list.append(_make_actor("server",WAITER_HOME+Vector2(22,0),1,"standby"))
    if int(state.staff.get("cook",0)) > 1:
        actor_list.append(_make_actor("cook",COOK_HOME+Vector2(18,0),2,"working"))

func _make_actor(role: String, pos: Vector2, row: int, state: String) -> Dictionary:
    return {"id":role+str(actor_list.size()),"role":role,"position":pos,"home":pos,"row":row,"state":state,"mode":"standby" if role=="server" else state,"walking":false,"speed":62.0,"path":[],"path_index":0,"target":pos,"timer":0.0,"phase":randf()*6.0,"tint":Color.WHITE,"order_id":-1}

func _rebuild_visitors() -> void:
    visitor_list.clear()
    for order in state.orders:
        var seat = int(order.get("seat",0))
        var actor = {"id":int(order["id"]),"name":str(order.get("guest","Путник")),"role":"guest","row":0,"position":TABLE_SEATS[seat],"seat":seat,"seat_position":TABLE_SEATS[seat],"path":[],"path_index":0,"state":"waiting","walking":false,"speed":56.0,"timer":0.0,"phase":randf()*5.0,"tint":_guest_tint(int(order["id"]))}
        if str(order.get("status","")) == "eating":
            actor["state"] = "eating"
            actor["timer"] = 5.0
        visitor_list.append(actor)

func _sync_world_people() -> void:
    world_people.clear()
    match state.current_location:
        "town":
            var rows = [0,3,1,2]
            var ids = ["bram","mara","elin","oswin"]
            var names = ["Брам","Мара","Элин","Освин"]
            var positions = [Vector2(180,105),Vector2(395,115),Vector2(255,230),Vector2(405,205)]
            for i in range(ids.size()):
                world_people.append({"id":ids[i],"name":names[i],"role":"guest","row":rows[i],"position":positions[i],"walking":false,"phase":i*0.7,"tint":Color.WHITE})
        "farm":
            world_people.append({"id":"farmer","name":"Фермер","role":"guest","row":0,"position":Vector2(310,180),"walking":false,"phase":0.0,"tint":Color("#e5d7c3")})
        "coast":
            world_people.append({"id":"fisher","name":"Рыбачка","role":"guest","row":1,"position":Vector2(190,180),"walking":false,"phase":0.8,"tint":Color.WHITE})
        "cave":
            world_people.append({"id":"miner","name":"Старый шахтёр","role":"guest","row":2,"position":Vector2(340,200),"walking":false,"phase":1.3,"tint":Color("#d6dfdb")})
        "festival":
            world_people.append({"id":"judge","name":"Судья ярмарки","role":"host","row":3,"position":Vector2(480,310),"walking":false,"phase":0.0,"tint":Color.WHITE})

func _process_visitors(delta: float) -> void:
    for i in range(visitor_list.size()-1,-1,-1):
        var actor: Dictionary = visitor_list[i]
        var state = str(actor.get("state","waiting"))
        if state in ["arriving","leaving"]:
            _advance_path(actor,delta)
            if not bool(actor.get("walking",false)):
                if state == "arriving":
                    actor["state"] = "waiting"
                    var idx = _find_order(int(actor["id"]))
                    if idx >= 0:
                        state.orders[idx]["status"] = "waiting"
                    _say(str(actor["name"])+" занял место за столом.")
                else:
                    visitor_list.remove_at(i)
        elif state == "sitting_down":
            if _move_actor(actor,actor["seat_position"],delta):
                actor["state"] = "waiting"
        elif state == "eating":
            actor["timer"] = float(actor.get("timer",6.0))-delta
            if float(actor["timer"]) <= 0.0:
                _complete_guest_order(int(actor["id"]))
                actor["path"] = _guest_exit_route(actor)
                actor["path_index"] = 0
                actor["state"] = "leaving"
                actor["walking"] = true
        elif state in ["waiting","waiting_food","waiting_delivery"]:
            actor["walking"] = false

func _guest_exit_route(actor: Dictionary) -> Array:
    var p: Vector2 = actor["position"]
    return [Vector2(p.x,465),Vector2(840,465),Vector2(900,450)]

func _process_staff(delta: float) -> void:
    for actor in actor_list:
        var role = str(actor.get("role",""))
        if role in ["host","cook"]:
            actor["walking"] = false
            actor["position"] = actor["home"]
            continue
        var mode = str(actor.get("mode","standby"))
        if mode == "deliver":
            _advance_path(actor,delta)
            if not bool(actor.get("walking",false)):
                var guest_id = int(actor.get("order_id",-1))
                var gi = _find_visitor(guest_id)
                if gi >= 0:
                    visitor_list[gi]["state"] = "eating"
                    visitor_list[gi]["timer"] = 7.0
                var oi = _find_order(guest_id)
                if oi >= 0:
                    state.orders[oi]["status"] = "eating"
                actor["timer"] = 0.8
                actor["mode"] = "serving"
        elif mode == "serving":
            actor["timer"] = float(actor["timer"])-delta
            if float(actor["timer"]) <= 0.0:
                actor["path"] = actor["path"].duplicate()
                actor["path"].reverse()
                actor["path_index"] = 0
                actor["mode"] = "return"
        elif mode == "return":
            _advance_path(actor,delta)
            if not bool(actor.get("walking",false)):
                actor["position"] = actor["home"]
                actor["mode"] = "standby"
                actor["order_id"] = -1
                actor["path"] = []

func _advance_path(actor: Dictionary, delta: float) -> void:
    var path: Array = actor.get("path",[])
    var index = int(actor.get("path_index",0))
    if path.is_empty() or index >= path.size():
        actor["walking"] = false
        return
    if _move_actor(actor,path[index],delta):
        index += 1
        actor["path_index"] = index
        if index >= path.size():
            actor["walking"] = false
        else:
            actor["walking"] = true
    else:
        actor["walking"] = true

func _move_actor(actor: Dictionary, target: Vector2, delta: float) -> bool:
    var pos: Vector2 = actor["position"]
    var next = pos.move_toward(target,float(actor.get("speed",55.0))*delta)
    if next.distance_to(target) <= 1.5:
        actor["position"] = target
        actor["walking"] = false
        return true
    actor["position"] = next
    actor["walking"] = true
    return false

func accept_order(order_id: int) -> void:
    var i = _find_order(order_id)
    if i < 0:
        return
    if state.active_order_id >= 0 or bool(state.cooking.get("active",false)) or bool(state.cooking.get("ready",false)):
        _say("Сначала заверши уже принятый заказ.")
        return
    if str(state.orders[i].get("status","")) != "waiting":
        return
    state.active_order_id = order_id
    state.orders[i]["status"] = "waiting_food"
    var vi = _find_visitor(order_id)
    if vi >= 0:
        visitor_list[vi]["state"] = "waiting_food"
    selected_recipe = str(state.orders[i]["recipe"])
    open_panel = "kitchen"
    _say("Заказ принят: "+str(Content.RECIPES[selected_recipe]["name"]))

func begin_cooking() -> bool:
    if state.active_order_id < 0:
        _say("Сначала прими заказ.")
        return false
    var recipe: Dictionary = Content.RECIPES.get(selected_recipe,{})
    if recipe.is_empty():
        return false
    if not state.has_items(recipe["ingredients"]):
        _say("Не хватает ингредиентов. Проверь склад или рынок.")
        open_panel = "shop"
        return false
    if not state.consume_items(recipe["ingredients"]):
        return false
    state.cooking = {"active":true,"recipe":selected_recipe,"progress":0.0,"quality":1.0,"ready":false}
    _say("Повар начал готовить: "+str(recipe["name"]))
    return true

func _process_cooking(delta: float) -> void:
    if not bool(state.cooking.get("active",false)):
        return
    var id = str(state.cooking.get("recipe","stew"))
    var recipe: Dictionary = Content.RECIPES.get(id,Content.RECIPES["stew"])
    var speed = 1.0 + float(state.staff.get("cook",1)-1)*0.12 + float(state.upgrades.get("hearth",0))*0.15
    state.cooking["progress"] = float(state.cooking["progress"])+delta*speed
    var limit = float(recipe["time"])
    if float(state.cooking["progress"]) >= limit:
        state.cooking["active"] = false
        state.cooking["ready"] = true
        state.cooking["quality"] = 1.0 if float(state.cooking["progress"]) < limit+4.0 else 0.55
        state.add_item(id,1)
        state.tutorial_flags["first_recipe"] = true
        _say("Блюдо готово: "+str(recipe["name"]))

func serve_order() -> bool:
    var order_id = state.active_order_id
    var oi = _find_order(order_id)
    var dish_id = str(state.cooking.get("recipe",""))
    if oi < 0 or not bool(state.cooking.get("ready",false)):
        _say("Сначала приготовь блюдо.")
        return false
    if not state.remove_item(dish_id,1):
        _say("Готовое блюдо не найдено в запасах.")
        return false
    var guest_index = _find_visitor(order_id)
    if guest_index < 0:
        _say("Гость уже покинул трактир.")
        return false
    var seat = int(state.orders[oi]["seat"])
    var server = _available_server()
    if server < 0:
        _say("Все официанты заняты. Подожди немного.")
        state.add_item(dish_id,1)
        return false
    var path = _waiter_route(seat)
    actor_list[server]["mode"] = "deliver"
    actor_list[server]["order_id"] = order_id
    actor_list[server]["path"] = path
    actor_list[server]["path_index"] = 0
    actor_list[server]["walking"] = true
    actor_list[server]["target"] = path[0]
    state.orders[oi]["status"] = "in_delivery"
    state.orders[oi]["delivered_item"] = dish_id
    var base_reward = int(state.orders[oi].get("reward",int(Content.RECIPES[dish_id]["price"])+5))
    if str(state.orders[oi].get("recipe",dish_id)) != dish_id:
        base_reward = int(float(Content.RECIPES[dish_id]["price"])*0.5)
    state.orders[oi]["reward"] = int(base_reward*float(state.cooking.get("quality",1.0)))
    visitor_list[guest_index]["state"] = "waiting_delivery"
    state.cooking = {"active":false,"recipe":"","progress":0.0,"quality":1.0,"ready":false}
    state.active_order_id = -1
    state.save_game()
    _say("Официант несёт заказ к столу "+str(seat+1)+".")
    return true

func _complete_guest_order(order_id: int) -> void:
    var oi = _find_order(order_id)
    if oi < 0:
        return
    var reward = int(state.orders[oi].get("reward",20))
    state.coins += reward
    state.progress["revenue_today"] = int(state.progress.get("revenue_today",0))+reward
    state.update_progress("guests_served",1)
    state.update_progress("orders_fulfilled",1)
    state.add_xp(22)
    state.reputation += 1
    state.orders.remove_at(oi)
    state.save_game()
    _say("Гость поблагодарил за еду. Получено "+str(reward)+" монет.")

func _lose_order(order_id: int) -> void:
    var vi = _find_visitor(order_id)
    if vi >= 0:
        var actor = visitor_list[vi]
        actor["state"] = "leaving"
        actor["path"] = _guest_exit_route(actor)
        actor["path_index"] = 0
        actor["walking"] = true
    var oi = _find_order(order_id)
    if oi >= 0:
        state.orders.remove_at(oi)
    state.progress["guests_lost"] = int(state.progress.get("guests_lost",0))+1
    state.reputation = maxi(0,state.reputation-1)
    if state.active_order_id == order_id:
        state.active_order_id = -1
        state.cooking = {"active":false,"recipe":"","progress":0.0,"quality":1.0,"ready":false}
    _say("Гость не дождался и ушёл. Репутация немного снизилась.")

func _process_fishing(delta: float) -> void:
    if str(fishing["mode"]) == "waiting":
        fishing["timer"] = float(fishing["timer"])-delta
        if float(fishing["timer"]) <= 0.0:
            fishing["mode"] = "bite"
            _say("Поклёвка! Нажми «Подсечь», пока рыба не сорвалась.")
            open_panel = "fishing"

func cast_line() -> bool:
    if str(fishing["mode"]) != "ready":
        _say("Сначала выбери место у воды.")
        return false
    if int(state.inventory.get("bait",0)) > 0:
        state.remove_item("bait",1)
    elif int(state.stamina) < 15:
        _say("Ты слишком устал для рыбалки.")
        return false
    else:
        state.stamina -= 15
    fishing["mode"] = "waiting"
    fishing["timer"] = randf_range(3.0,7.0)
    _say("Леска ушла под воду. Жди поклёвки...")
    return true

func reel_fish() -> bool:
    if str(fishing["mode"]) != "bite":
        _say("Пока ничего не клюёт.")
        return false
    var roll = randi_range(0,99)
    var item_id = "fish"
    var item_name = "Рыба"
    var amount = 1
    if roll > 95 and state.season_index == 1:
        item_id = "crystal"
        item_name = "Светящийся угорь"
    state.add_item(item_id,amount)
    state.update_progress("fish_caught",1)
    fishing["mode"] = "ready"
    _say("Улов: "+item_name+"!")
    state.add_xp(8)
    return true

func interact_farm(index: int) -> void:
    if index < 0 or index >= state.farm_plots.size():
        return
    var plot: Dictionary = state.farm_plots[index]
    var crop = str(plot.get("crop",""))
    if crop == "":
        var seed_crop = {"carrot_seed":"carrot","potato_seed":"potato","berry_seed":"berries"}
        var seed_id = selected_seed
        if not state.remove_item(seed_id,1):
            _say("Нет семян. Купи их на рынке.")
            open_panel = "shop"
            return
        plot["crop"] = str(seed_crop.get(seed_id,"carrot"))
        plot["growth"] = 0.0
        plot["watered"] = true
        state.farm_plots[index] = plot
        _say("Семена посажены. Не забывай поливать грядку.")
    elif float(plot.get("growth",0.0)) >= 100.0:
        var amount = 2 if state.upgrades.get("garden",0)>0 else 1
        state.add_item(crop,amount)
        state.update_progress("harvested",1)
        state.farm_plots[index] = {"crop":"","growth":0.0,"watered":false,"fertiliser":false}
        state.tutorial_flags["first_harvest"] = true
        state.add_xp(10)
        _say("Урожай собран: "+str(Content.ITEMS.get(crop,{"name":crop})["name"])+" × "+str(amount))
    else:
        if state.stamina < 3:
            _say("Не хватает сил для полива.")
        else:
            state.stamina -= 3
            plot["watered"] = true
            state.farm_plots[index] = plot
            _say("Грядка полита. Рост: "+str(int(plot["growth"]))+"%")
    state.save_game()

func mine_node(index: int) -> void:
    if index < 0 or index >= mine_nodes.size():
        return
    if bool(mine_nodes[index].get("depleted",false)):
        _say("Здесь больше ничего не осталось.")
        return
    if state.stamina < 12:
        _say("Ты слишком устал. Отдохни в трактире.")
        return
    state.stamina -= 12
    mine_nodes[index]["hits"] = int(mine_nodes[index].get("hits",0))+1
    var kind = str(mine_nodes[index]["kind"])
    var item = "iron_ore" if kind == "iron" else "stone"
    var amount = randi_range(1,2)
    if randf() < 0.12:
        item = "crystal"
        amount = 1
    state.add_item(item,amount)
    state.update_progress("ore_mined",amount)
    if int(mine_nodes[index]["hits"]) >= 3:
        mine_nodes[index]["depleted"] = true
    state.add_xp(7)
    _say("Добыто: "+str(Content.ITEMS.get(item,{"name":item})["name"])+" × "+str(amount))

func _reset_mine_nodes() -> void:
    mine_nodes.clear()
    for i in range(MINE_NODES.size()):
        mine_nodes.append({"kind":"iron" if i%2==0 else "stone","hits":0,"depleted":false})

func buy_item(item_id: String, amount: int = 1) -> bool:
    if not Content.SHOP.has(item_id):
        return false
    var price = int(Content.SHOP[item_id]["price"])*amount
    if state.coins < price:
        _say("Не хватает монет.")
        return false
    state.coins -= price
    state.progress["expenses_today"] = int(state.progress.get("expenses_today",0))+price
    state.add_item(item_id,amount)
    _say("Куплено: "+str(Content.ITEMS[item_id]["name"])+" × "+str(amount))
    state.save_game()
    return true

func sell_item(item_id: String, amount: int = 1) -> bool:
    if not Content.ITEMS.has(item_id) or not state.remove_item(item_id,amount):
        _say("Нет такого предмета в сумке.")
        return false
    var unit_price = maxi(1,int(Content.ITEMS[item_id].get("price",1)*0.6))
    var total = unit_price*amount
    state.coins += total
    state.progress["revenue_today"] = int(state.progress.get("revenue_today",0))+total
    state.add_xp(2)
    _say("Продано: "+str(Content.ITEMS[item_id]["name"])+" × "+str(amount)+" • "+str(total)+" монет")
    state.save_game()
    return true

func hire_staff(role: String) -> bool:
    if not state.staff.has(role):
        return false
    var price = {"cook":95,"server":85,"host":110}.get(role,100)*(int(state.staff[role])+1)
    if int(state.staff[role]) >= 3 or state.coins < price:
        _say("Не хватает монет или все места этой должности заняты.")
        return false
    state.coins -= price
    state.progress["expenses_today"] = int(state.progress.get("expenses_today",0))+price
    state.staff[role] = int(state.staff[role])+1
    _rebuild_staff()
    _say("Новый сотрудник принят на работу.")
    return true

func buy_upgrade(key: String) -> bool:
    var costs = {"hearth":160,"pantry":130,"rooms":180,"tables":210,"garden":145}
    if not costs.has(key) or state.coins < int(costs[key]):
        _say("Не хватает монет для улучшения.")
        return false
    if int(state.upgrades.get(key,0)) >= 3:
        _say("Это улучшение уже достигло максимума.")
        return false
    state.coins -= int(costs[key])
    state.upgrades[key] = int(state.upgrades.get(key,0))+1
    state.progress["expenses_today"] = int(state.progress.get("expenses_today",0))+int(costs[key])
    if key == "rooms" and not state.unlocked_locations.has("rooms"):
        state.unlocked_locations.append("rooms")
    _say("Улучшение завершено: "+key)
    state.add_xp(15)
    return true

func craft_item(plan_id: String) -> bool:
    var plans = {
        "bait_bundle":{"cost":{"wood":1,"herb":1},"result":"bait","amount":3},
        "herb_bundle":{"cost":{"herb":2,"berries":1},"result":"herb","amount":4},
        "sturdy_table":{"cost":{"wood":6,"stone":2},"result":"sturdy_table","amount":1},
        "lantern":{"cost":{"wood":3,"iron_ore":1},"result":"lantern","amount":1}
    }
    if not plans.has(plan_id):
        return false
    var plan: Dictionary = plans[plan_id]
    if not state.consume_items(plan["cost"]):
        _say("Не хватает материалов.")
        return false
    state.add_item(str(plan["result"]),int(plan["amount"]))
    state.update_progress("crafted",1)
    state.add_xp(8)
    _say("Изготовлено: "+plan_id)
    return true

func start_brew(item_id: String) -> void:
    if item_id not in ["ale","mead"]:
        return
    if cellar_batches.is_empty():
        for i in range(3):
            cellar_batches.append({"active":false})
    for batch in cellar_batches:
        if not bool(batch.get("active",false)):
            var requirements = {"water":1,"wheat":2} if item_id=="ale" else {"water":1,"berries":2}
            if state.consume_items(requirements):
                batch["active"] = true
                batch["item"] = item_id
                batch["remaining"] = 40.0 if item_id=="ale" else 55.0
                batch["total"] = float(batch["remaining"])
                _say("Брожение началось. Вернись позже за напитком.")
            else:
                _say("Не хватает ингредиентов для напитка.")
            return
    _say("Все чаны заняты.")

func _process_cellar(delta: float) -> void:
    if cellar_batches.is_empty():
        return
    for batch in cellar_batches:
        if bool(batch.get("active",false)):
            batch["remaining"] = float(batch["remaining"])-delta
            if float(batch["remaining"]) <= 0.0:
                batch["active"] = false
                state.add_item(str(batch["item"]),1)
                _say("Готово! Напиток добавлен в сумку.")

func submit_festival_dish() -> void:
    if not state.current_event.get("active",false):
        _say("Сейчас ярмарка не проводится.")
        return
    if not state.remove_item(festival_dish_selected,1):
        _say("Такого готового блюда нет в сумке.")
        return
    var base = int(Content.ITEMS.get(festival_dish_selected,{"price":10})["price"])
    var points = maxi(5,int(base/2))
    state.add_festival_points(points)
    _say("Жюри приняло блюдо. Получено "+str(points)+" очков.")
    if not state.current_event.get("active",false):
        open_panel = "journal"

func unlock_recipe(recipe_id: String) -> void:
    if not Content.RECIPES.has(recipe_id) or state.unlocked_recipes.has(recipe_id):
        return
    var spec: Dictionary = Content.RECIPES[recipe_id]
    if state.tavern_level < int(spec["level"]):
        _say("Нужен уровень трактира "+str(spec["level"])+".")
        return
    state.unlocked_recipes.append(recipe_id)
    _say("Открыт новый рецепт: "+str(spec["name"]))

func talk_to_npc(npc_id: String) -> void:
    if not state.town_relationships.has(npc_id):
        return
    state.town_relationships[npc_id] = mini(100,int(state.town_relationships[npc_id])+1)
    state.update_progress("people_met",1)
    _say("Разговор укрепил знакомство.")
    open_panel = "dialogue"

func gift_to_npc(npc_id: String) -> void:
    var npc = _npc_data(npc_id)
    var gift = str(npc.get("gift","berries"))
    if not state.remove_item(gift,1):
        _say("Нет подходящего подарка. Можно купить его на рынке.")
        return
    state.town_relationships[npc_id] = mini(100,int(state.town_relationships[npc_id])+8)
    state.add_xp(7)
    _say(str(npc["name"])+" благодарит за подарок.")

func _npc_data(npc_id: String) -> Dictionary:
    for npc in Content.TOWN_NPCS:
        if str(npc["id"]) == npc_id:
            return npc
    return {"name":"Житель","role":"Путник","greeting":"Хороший день на перекрёстке.","gift":"berries"}

func _available_server() -> int:
    for i in range(actor_list.size()):
        if str(actor_list[i].get("role",""))=="server" and str(actor_list[i].get("mode",""))=="standby":
            return i
    return -1

func _find_order(order_id: int) -> int:
    for i in range(state.orders.size()):
        if int(state.orders[i].get("id",-1)) == order_id:
            return i
    return -1

func _find_visitor(order_id: int) -> int:
    for i in range(visitor_list.size()):
        if int(visitor_list[i].get("id",-1)) == order_id:
            return i
    return -1

func _get_active_order() -> Dictionary:
    return state.orders[_find_order(state.active_order_id)] if _find_order(state.active_order_id)>=0 else {}

func _status_name(status: String) -> String:
    var names = {"waiting":"ЖДЁТ ЗАКАЗ","waiting_food":"ГОТОВИМ","in_delivery":"НЕСУТ","eating":"ЕСТ","arriving":"ВХОДИТ"}
    return str(names.get(status,status.to_upper()))

func _on_notification(message: String) -> void:
    _say(message)

func _say(message: String) -> void:
    notice = message
    notice_timer = 4.5
    state.message_log.push_front(message)
    while state.message_log.size()>12:
        state.message_log.pop_back()

func _panel_hint(text: String) -> void:
    _text(text,170,126,9,Color("#78543c"))

func _frame(rect: Rect2, fill: Color, border: Color) -> void:
    draw_rect(Rect2(rect.position+Vector2(3,4),rect.size),Color(0,0,0,0.4))
    draw_rect(rect,Color("#271a1d"))
    draw_rect(rect.grow(-2),border)
    draw_rect(rect.grow(-5),fill)
    draw_rect(Rect2(rect.position.x+7,rect.position.y+7,rect.size.x-14,2),Color(1,0.85,0.58,0.20))
    draw_rect(rect.grow(-8),Color(0.15,0.1,0.09,0.10),false,1.0)

func _card(rect: Rect2, title: String) -> void:
    draw_rect(Rect2(rect.position+Vector2(2,3),rect.size),Color(0,0,0,0.12))
    draw_rect(rect,Color("#dbc29a"))
    draw_rect(rect,Color("#956342"),false,1.0)
    draw_rect(rect.grow(-3),Color("#f0ddba"))
    draw_rect(rect.grow(-3),Color("#c49a68"),false,1.0)
    if title != "":
        _text(title,rect.position.x+10,rect.position.y+17,9,Color("#795038"))

func _button(rect: Rect2, label: String, action: String, fill: Color, text_color: Color) -> void:
    draw_rect(Rect2(rect.position+Vector2(2,3),rect.size),Color(0,0,0,0.22))
    draw_rect(rect,Color("#352124"))
    draw_rect(rect,Color("#d8ad68"),false,1.0)
    draw_rect(rect.grow(-3),fill)
    draw_rect(rect.grow(-3),Color("#80513b"),false,1.0)
    draw_line(Vector2(rect.position.x+6,rect.position.y+4),Vector2(rect.end.x-6,rect.position.y+4),Color(1,0.9,0.7,0.2),1.0)
    _text_center(label,rect,9,text_color)
    _hit(rect,action)

func _nav_button(rect: Rect2, label: String, action: String, selected: bool) -> void:
    var fill = Color("#91613b") if selected else Color("#62412f")
    if selected:
        fill = Color("#b17a47")
    _button(rect,label,action,fill,Color("#f7e5c4"))

func _text(value: String, x: float, y: float, size: int, color: Color) -> void:
    draw_string(ui_font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func _text_center(value: String, rect: Rect2, size: int, color: Color) -> void:
    var width = ui_font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
    var x = rect.position.x+maxf(2.0,(rect.size.x-width)/2.0)
    var y = rect.position.y+rect.size.y/2.0+size*0.34
    draw_string(ui_font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func _wrap_text(value: String, x: float, y: float, max_width: float, size: int, color: Color) -> void:
    var words = value.split(" ")
    var line = ""
    var line_y = y
    for word in words:
        var test = word if line.is_empty() else line+" "+word
        if ui_font.get_string_size(test,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x > max_width:
            _text(line,x,line_y,size,color)
            line = word
            line_y += size+4
        else:
            line = test
    if not line.is_empty():
        _text(line,x,line_y,size,color)

func _small_tag(rect: Rect2, text: String, tint: Color) -> void:
    draw_rect(rect,Color("#382724"))
    draw_rect(rect,tint,false,1.0)
    _text_center(text,rect,7,Color("#f7e3c0"))

func _bar(rect: Rect2, value: float) -> void:
    draw_rect(rect,Color("#4e342b"))
    draw_rect(Rect2(rect.position+Vector2(2,2),Vector2((rect.size.x-4)*clampf(value,0.0,1.0),rect.size.y-4)),Color("#c9924e"))
    draw_rect(rect,Color("#8a5b3e"),false,1.0)

func _item_icon(pos: Vector2, item_id: String) -> void:
    var col = Color("#b57a46")
    var kind = str(Content.ITEMS.get(item_id,{"kind":"material"}).get("kind","material"))
    if kind == "dish": col = Color("#d6a858")
    elif kind == "seed": col = Color("#7d9a55")
    elif kind == "material": col = Color("#8c8580")
    elif kind == "rare": col = Color("#5aa7c4")
    elif kind == "drink": col = Color("#ba8a48")
    draw_circle(pos,12,Color("#52382d"))
    draw_circle(pos,9,col)
    draw_circle(pos+Vector2(-2,-3),3,Color(1,1,1,0.22))
    _text_center(str(Content.ITEMS.get(item_id,{"icon":"?"}).get("icon","?")),Rect2(pos.x-8,pos.y-8,16,16),7,Color("#fff0cf"))

func _dish_icon(pos: Vector2, index: int) -> void:
    draw_circle(pos,16,Color("#8a6040"))
    draw_circle(pos,12,Color("#ead8b4"))
    var cols = [Color("#ac6841"),Color("#9fbd77"),Color("#e1b45c"),Color("#9c6f4a"),Color("#b36b8c")]
    draw_circle(pos,7,cols[index%cols.size()])

func _person_icon(pos: Vector2, index: int) -> void:
    draw_circle(pos,15,Color("#986541"))
    draw_circle(pos+Vector2(0,-6),6,Color("#e2b58b"))
    var coat = [Color("#6f6471"),Color("#7d5651"),Color("#526f72")][index%3]
    draw_rect(Rect2(pos.x-8,pos.y,16,10),coat)

func _stat(x: float, y: float, label: String, value: String) -> void:
    _text(label,x,y,10,Color("#493129"))
    _text(value,x+160,y,10,Color("#815a3d"))

func _fish_panel_action() -> void:
    if fishing["mode"] == "ready":
        cast_line()
    elif fishing["mode"] == "bite":
        reel_fish()

func _input_action_from_panel(action: String) -> void:
    _do_action(action)

func _unused_draw_placeholder() -> void:
    pass

