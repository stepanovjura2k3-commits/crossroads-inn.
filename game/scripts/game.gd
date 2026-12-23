extends Node2D

const TAVERN_BG = preload("res://assets/tavern_empty.png")
const TAVERN_FOREGROUND = preload("res://assets/tavern_foreground.png")
const NPC_ATLAS = preload("res://assets/tavern_characters.png")

# Visual seating anchors sit behind each table. Their navigation cells are
# explicit exceptions so guests can reach the seat without crossing furniture.
const TABLE_SEATS = [Vector2(250, 380), Vector2(500, 400), Vector2(760, 390)]
const GUEST_APPROACH = [Vector2(250, 420), Vector2(500, 440), Vector2(760, 420)]
const WAITER_SERVICE_POINTS = [Vector2(280, 435), Vector2(530, 455), Vector2(790, 440)]
const GUEST_ENTRY = Vector2(870, 450)
const WAITER_STATION = Vector2(585, 440)
const COOK_STATION = Vector2(770, 262)
const MANAGER_STATION = Vector2(365, 315)
const NAV_CELL_SIZE = 24
const NAV_BOUNDS = Rect2(108, 264, 792, 210)
const NAV_BLOCKERS = [
    Rect2(250, 145, 335, 160), # bar counter and back bar access
    Rect2(350, 265, 215, 55),  # bar stools
    Rect2(650, 175, 240, 130), # kitchen work island
    Rect2(110, 300, 245, 85),  # left dining table
    Rect2(400, 315, 225, 95),  # middle dining table
    Rect2(645, 305, 250, 90)   # right dining table
]
const SAVE_PATH = "user://crossroads_inn_demo_v02.json"

const GOLD = Color("#e9ad55")
const GOLD_LIGHT = Color("#ffe0a0")
const WOOD_DARK = Color("#241619")
const WOOD = Color("#563126")
const WOOD_LIGHT = Color("#865035")
const PAPER = Color("#ead2a1")
const PAPER_LIGHT = Color("#f6e5c1")
const INK = Color("#40271f")
const GREEN = Color("#81a967")
const RED = Color("#bd594d")
const MUTED = Color("#bca181")

const RECIPES = {
    "stew": {
        "name": "Походное рагу",
        "price": 24,
        "time": 8.0,
        "items": {"Мясо": 1, "Картофель": 1, "Морковь": 1},
        "desc": "Сытное блюдо для первых путников."
    },
    "soup": {
        "name": "Грибной суп",
        "price": 18,
        "time": 6.0,
        "items": {"Грибы": 2, "Морковь": 1},
        "desc": "Ароматный суп из лесных грибов."
    },
    "bread": {
        "name": "Свежий хлеб",
        "price": 13,
        "time": 5.0,
        "items": {"Мука": 2},
        "desc": "Тёплый хлеб с хрустящей корочкой."
    },
    "roast": {
        "name": "Жаркое трактирщика",
        "price": 32,
        "time": 10.0,
        "items": {"Мясо": 2, "Картофель": 1},
        "desc": "Первое фирменное блюдо нашего дома."
    },
    "pie": {
        "name": "Ягодный пирог",
        "price": 27,
        "time": 9.0,
        "items": {"Мука": 2, "Ягоды": 2},
        "desc": "Сладкая выпечка к вечернему чаю."
    }
}

const SHOP = {
    "Мясо": 8,
    "Картофель": 3,
    "Морковь": 3,
    "Грибы": 5,
    "Мука": 4,
    "Ягоды": 6
}

const GUESTS = [
    "Эдрик, стражник",
    "Мира, травница",
    "Бран, наёмник",
    "Лисса, менестрель",
    "Торен, купец",
    "Элла, странница",
    "Роуэн, следопыт"
]

var ui_font
var hitboxes = []
var current_page = "tavern"
var active_panel = ""
var notice = "День открытия! Нажми на гостя, чтобы принять заказ."
var notice_time = 5.0
var world_time = 0.0
var autosave_time = 0.0
var arrival_time = 2.0

# Fresh start: the tavern has not served its first guest yet.
var day = 1
var money = 500
var crystals = 10
var tavern_level = 1
var tavern_xp = 0
var reputation = 0
var guests_served = 0
var guests_lost_today = 0
var coins_earned = 0
var expenses_today = 0
var stew_cooked = 0
var is_tavern_open = true
var last_day_report = {}

var inventory = {
    "Мясо": 3,
    "Картофель": 5,
    "Морковь": 4,
    "Грибы": 2,
    "Мука": 4,
    "Ягоды": 2
}

var orders = []
var order_id_next = 1
var active_order_id = -1
var selected_recipe = "stew"

var ingredients_prepared = false
var is_cooking = false
var dish_ready = false
var cook_progress = 0.0
var dish_quality = 1.0

var staff = {"cook": 1, "server": 1, "host": 1}
var upgrades = {"hearth": 0, "pantry": 0, "tables": 0}
var paused = false

# Animated people in the hall. Visitors are linked to order IDs.
var visitor_actors = []
var staff_actors = []


func _ready():
    randomize()
    ui_font = ThemeDB.fallback_font
    _load_game()
    _ensure_starting_staff()
    _rebuild_staff_actors()
    _rebuild_guest_actors()
    queue_redraw()


func _process(delta):
    world_time += delta
    if notice_time > 0.0:
        notice_time = maxf(0.0, notice_time - delta)

    if not paused and is_tavern_open:
        arrival_time -= delta
        if arrival_time <= 0.0 and orders.size() < TABLE_SEATS.size() and _choose_free_seat() >= 0:
            _create_order()
            arrival_time = randf_range(6.0, 8.5)

        for order in orders:
            if str(order.get("status", "waiting")) in ["waiting", "waiting_food"]:
                order["patience"] = maxf(0.0, float(order.get("patience", 100.0)) - delta)

        var expired: Array[int] = []
        for order in orders:
            if str(order.get("status", "waiting")) in ["waiting", "waiting_food"] and float(order["patience"]) <= 0.0:
                expired.append(int(order["id"]))
        for expired_id in expired:
            _remove_order(expired_id)
            guests_lost_today += 1
            reputation = max(0, reputation - 1)
            _say("Гость не дождался и ушёл. В следующий раз нужно быть быстрее.")

        if is_cooking:
            var speed = 1.0 + float(upgrades["hearth"]) * 0.12 + float(staff["cook"]) * 0.15
            cook_progress += delta * speed
            var max_time = float(RECIPES[selected_recipe]["time"])
            if cook_progress >= max_time + 3.2:
                is_cooking = false
                dish_ready = true
                dish_quality = 0.3
                _say("Блюдо передержано. Его ещё можно подать, но награда будет меньше.")

        _advance_staff_actors(delta)
        _advance_guest_actors(delta)

    autosave_time += delta
    if autosave_time >= 15.0:
        _save_game()
        autosave_time = 0.0
    queue_redraw()

func _draw():
    hitboxes.clear()
    draw_texture_rect(TAVERN_BG, Rect2(0, 0, 960, 540), false)

    var light_alpha = 0.025 + 0.018 * sin(world_time * 2.8)
    draw_circle(Vector2(830, 182), 66, Color(1.0, 0.53, 0.16, light_alpha))

    _draw_world_actors()
    # Table tops and front bench edges are a separate layer. Drawing them
    # after NPCs makes seated guests read as being behind the furniture.
    draw_texture_rect(TAVERN_FOREGROUND, Rect2(0, 0, 960, 540), false)
    _draw_header()
    _draw_side_navigation()

    if current_page == "tavern":
        _draw_home_tasks()
        _draw_tavern_hotspots()

    # The bottom navigation is behind modal controls. Modal buttons must win hit tests.
    _draw_bottom_navigation()
    if active_panel != "":
        _draw_modal()
    _draw_notice()

    # World actors are clickable only when the room is unobstructed by a panel.
    _add_visitor_hitboxes()

func _ensure_starting_staff():
    # The opening team is present from the first minute.
    # Players can hire a second member of each role later.
    if int(staff.get("cook", 0)) < 1:
        staff["cook"] = 1
    if int(staff.get("server", 0)) < 1:
        staff["server"] = 1
    if int(staff.get("host", 0)) < 1:
        staff["host"] = 1


func _rebuild_staff_actors():
    staff_actors.clear()

    for i in range(int(staff.get("host", 0))):
        staff_actors.append(_make_staff_actor("host", i))

    for i in range(int(staff.get("server", 0))):
        staff_actors.append(_make_staff_actor("server", i))

    for i in range(int(staff.get("cook", 0))):
        staff_actors.append(_make_staff_actor("cook", i))

func _make_staff_actor(role, index):
    var sprite_row = 3
    var speed = 0.0
    var position = MANAGER_STATION
    var mode = "supervise"

    if role == "server":
        sprite_row = 1
        speed = 52.0
        position = WAITER_STATION + Vector2(float(index) * 8.0, 0.0)
        mode = "standby"
    elif role == "cook":
        sprite_row = 2
        position = COOK_STATION + Vector2(float(index) * 15.0, 0.0)
        mode = "working"
    else:
        sprite_row = 3
        position = MANAGER_STATION + Vector2(float(index) * 15.0, 0.0)
        mode = "supervise"

    return {
        "id": str(role) + "_" + str(index),
        "role": str(role),
        "sprite_row": sprite_row,
        "position": position,
        "home": position,
        "facing": -1.0,
        "route": [],
        "route_index": 0,
        "target": position,
        "speed": speed,
        "walking": false,
        "mode": mode,
        "path": [],
        "path_index": 0,
        "mode_timer": 0.0,
        "delivery_guest_id": -1,
        "phase": float(index) * 0.73 + float(sprite_row) * 0.41,
        "tint": Color.WHITE
    }

func _rebuild_guest_actors():
    visitor_actors.clear()
    while orders.size() > TABLE_SEATS.size():
        orders.pop_back()
    for i in range(orders.size()):
        var order = orders[i]
        var seat_index = int(order.get("seat_index", i % TABLE_SEATS.size()))
        order["seat_index"] = seat_index
        order["status"] = str(order.get("status", "waiting"))
        order["delivery_reward"] = int(order.get("delivery_reward", 0))
        _spawn_guest_actor(int(order["id"]), str(order["guest"]), seat_index, true)
        var guest_index = _find_guest_actor(int(order["id"]))
        if guest_index >= 0:
            var saved_status = str(order["status"])
            if saved_status == "waiting_food":
                visitor_actors[guest_index]["state"] = "waiting_food"
            elif saved_status == "in_delivery":
                visitor_actors[guest_index]["state"] = "waiting_delivery"
                _dispatch_waiter(int(order["id"]))
            elif saved_status == "eating":
                visitor_actors[guest_index]["state"] = "eating"
                visitor_actors[guest_index]["timer"] = 3.0

func _table_position(seat_index):
    return TABLE_SEATS[posmod(int(seat_index), TABLE_SEATS.size())]


func _choose_free_seat():
    for seat_index in range(TABLE_SEATS.size()):
        var occupied = false
        for actor in visitor_actors:
            if int(actor.get("seat_index", -1)) == seat_index:
                occupied = true
                break
        if not occupied:
            return seat_index
    return -1


func _guest_path_for_seat(seat_index):
    return _build_nav_path(GUEST_ENTRY, GUEST_APPROACH[posmod(int(seat_index), GUEST_APPROACH.size())])


func _waiter_path_for_seat(seat_index):
    return _build_nav_path(WAITER_STATION, _service_position_for_seat(seat_index))


func _service_position_for_seat(seat_index):
    return WAITER_SERVICE_POINTS[posmod(int(seat_index), WAITER_SERVICE_POINTS.size())]


func _world_to_nav_cell(position: Vector2) -> Vector2i:
    return Vector2i(floori(position.x / NAV_CELL_SIZE), floori(position.y / NAV_CELL_SIZE))


func _nav_cell_to_world(cell: Vector2i) -> Vector2:
    return Vector2(float(cell.x * NAV_CELL_SIZE) + NAV_CELL_SIZE * 0.5, float(cell.y * NAV_CELL_SIZE) + NAV_CELL_SIZE * 0.5)


func _is_nav_cell_walkable(cell: Vector2i) -> bool:
    var center = _nav_cell_to_world(cell)
    if not NAV_BOUNDS.has_point(center):
        return false
    for blocker in NAV_BLOCKERS:
        if blocker.has_point(center):
            return false
    return true


func _nearest_walkable_cell(origin: Vector2) -> Vector2i:
    var start = _world_to_nav_cell(origin)
    if _is_nav_cell_walkable(start):
        return start
    for radius in range(1, 7):
        for y in range(-radius, radius + 1):
            for x in range(-radius, radius + 1):
                if abs(x) != radius and abs(y) != radius:
                    continue
                var candidate = start + Vector2i(x, y)
                if _is_nav_cell_walkable(candidate):
                    return candidate
    return Vector2i(-1, -1)


func _build_nav_path(start_position: Vector2, end_position: Vector2) -> Array:
    var start = _nearest_walkable_cell(start_position)
    var goal = _nearest_walkable_cell(end_position)
    if start.x < 0 or goal.x < 0:
        return []

    var frontier: Array[Vector2i] = [start]
    var came_from: Dictionary = {start: Vector2i(-1, -1)}
    var found = start == goal
    var directions = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

    while not frontier.is_empty() and not found:
        var current: Vector2i = frontier.pop_front()
        for direction in directions:
            var next_cell: Vector2i = current + direction
            if came_from.has(next_cell) or not _is_nav_cell_walkable(next_cell):
                continue
            came_from[next_cell] = current
            if next_cell == goal:
                found = true
                break
            frontier.append(next_cell)

    if not found:
        return []

    var cells: Array[Vector2i] = []
    var cursor = goal
    while cursor != Vector2i(-1, -1):
        cells.push_front(cursor)
        cursor = came_from[cursor]

    var path: Array = []
    var previous_direction = Vector2i.ZERO
    for i in range(cells.size()):
        if i == 0 or i == cells.size() - 1:
            path.append(_nav_cell_to_world(cells[i]))
            if i > 0:
                previous_direction = cells[i] - cells[i - 1]
        else:
            var direction = cells[i + 1] - cells[i]
            if direction != previous_direction:
                path.append(_nav_cell_to_world(cells[i]))
            previous_direction = direction

    if path.is_empty() or Vector2(path[path.size() - 1]).distance_to(end_position) > 2.0:
        path.append(end_position)
    return path


func _is_world_position_walkable(position: Vector2) -> bool:
    return _is_nav_cell_walkable(_world_to_nav_cell(position))


func _path_points_are_walkable(path: Array) -> bool:
    if path.is_empty():
        return false
    for point in path:
        if not _is_world_position_walkable(point):
            return false
    return true

func _begin_guest_exit(actor):
    # Recalculate from the actor's current position. This also handles guests
    # who leave while still walking to their table or during the sit-down motion.
    var path: Array = _build_nav_path(actor["position"], GUEST_ENTRY)
    if path.is_empty():
        path = [GUEST_ENTRY]
    actor["path"] = path
    actor["path_index"] = 0
    actor["state"] = "leaving"
    actor["walking"] = true
    if not path.is_empty():
        actor["target"] = path[0]

func _spawn_guest_actor(order_id, guest_name, seat_index, already_seated = false):
    # The current atlas contains the traveler row, waitress, cook and manager.
    # Guests use the traveler row with subtle color variations until extra guest sets are added.
    var seat = _table_position(seat_index)
    var start_position = seat if already_seated else GUEST_ENTRY
    var initial_state = "waiting" if already_seated else "arriving"
    # Keep the route even for restored seated visitors so they can walk out along the aisle.
    var path = _guest_path_for_seat(seat_index)
    if already_seated:
        path.append(seat)

    var tint = Color.WHITE
    if int(order_id) % 3 == 1:
        tint = Color(1.0, 0.97, 0.91, 1.0)
    elif int(order_id) % 3 == 2:
        tint = Color(0.91, 0.96, 1.0, 1.0)
    else:
        tint = Color(0.97, 0.91, 0.84, 1.0)

    visitor_actors.append({
        "id": int(order_id),
        "name": str(guest_name),
        "role": "guest",
        "sprite_row": 0,
        "position": start_position,
        "target": path[0] if not path.is_empty() else seat,
        "seat": seat,
        "seat_index": int(seat_index),
        "path": path,
        "path_index": 0,
        "speed": 66.0,
        "walking": not already_seated,
        "state": initial_state,
        "timer": 0.0,
        "phase": float(order_id) * 0.91,
        "tint": tint
    })

func _advance_staff_actors(delta):
    for actor in staff_actors:
        var role = str(actor["role"])
        if role == "cook" or role == "host":
            actor["walking"] = false
            actor["position"] = actor["home"]
            continue

        var mode = str(actor["mode"])
        if mode == "deliver":
            if _advance_actor_path(actor, delta):
                var guest_id = int(actor.get("delivery_guest_id", -1))
                if guest_id >= 0:
                    _set_guest_actor_state(guest_id, "eating")
                    var order_index = _find_order(guest_id)
                    if order_index >= 0:
                        orders[order_index]["status"] = "eating"
                actor["mode"] = "serving"
                actor["mode_timer"] = 0.85
                actor["walking"] = false
        elif mode == "serving":
            actor["mode_timer"] = float(actor["mode_timer"]) - delta
            actor["walking"] = false
            if float(actor["mode_timer"]) <= 0.0:
                var return_path: Array = actor["path"].duplicate()
                return_path.reverse()
                actor["path"] = return_path
                actor["path_index"] = 0
                actor["mode"] = "return"
                if not return_path.is_empty():
                    actor["target"] = return_path[0]
        elif mode == "return":
            if _advance_actor_path(actor, delta):
                actor["mode"] = "standby"
                actor["delivery_guest_id"] = -1
                actor["path"] = []
                actor["walking"] = false
                actor["position"] = actor["home"]
        else:
            actor["mode"] = "standby"
            actor["walking"] = false
            actor["position"] = actor["home"]

func _advance_actor_path(actor, delta):
    var path: Array = actor.get("path", [])
    if path.is_empty():
        actor["walking"] = false
        return true
    var path_index = int(actor.get("path_index", 0))
    if path_index >= path.size():
        actor["walking"] = false
        return true
    var waypoint: Vector2 = path[path_index]
    if _move_actor(actor, waypoint, delta):
        path_index += 1
        actor["path_index"] = path_index
        if path_index >= path.size():
            actor["walking"] = false
            return true
        actor["target"] = path[path_index]
    return false

func _move_actor(actor, target, delta):
    var position: Vector2 = actor["position"]
    var target_position: Vector2 = target
    var speed = float(actor["speed"])
    var new_position = position.move_toward(target_position, speed * delta)
    if absf(target_position.x - position.x) > 0.5:
        actor["facing"] = signf(target_position.x - position.x)

    if new_position.distance_to(target_position) <= 1.5:
        # Snap to the exact seat or station anchor instead of stopping nearby.
        actor["position"] = target_position
        actor["walking"] = false
        return true

    actor["position"] = new_position
    actor["walking"] = true
    return false


func _advance_guest_actors(delta):
    for i in range(visitor_actors.size() - 1, -1, -1):
        var actor = visitor_actors[i]
        var state = str(actor["state"])

        if state == "arriving":
            if _advance_actor_path(actor, delta):
                actor["state"] = "sitting_down"
                actor["target"] = actor["seat"]
                actor["walking"] = true
        elif state == "sitting_down":
            if _move_actor(actor, actor["seat"], delta):
                actor["path"].append(actor["seat"])
                actor["state"] = "waiting"
                actor["walking"] = false
                _say(str(actor["name"]) + " занял место за столом.")

        elif state == "eating":
            actor["timer"] = float(actor["timer"]) - delta
            actor["walking"] = false
            if float(actor["timer"]) <= 0.0:
                _complete_guest_order(int(actor["id"]))
                _say(str(actor["name"]) + " поблагодарил и направился к выходу.")
                _begin_guest_exit(actor)

        elif state == "leaving":
            if _advance_actor_path(actor, delta):
                visitor_actors.remove_at(i)

        else:
            actor["walking"] = false

func _set_guest_actor_state(order_id, new_state):
    for actor in visitor_actors:
        if int(actor["id"]) == int(order_id):
            actor["state"] = str(new_state)
            if new_state == "eating":
                actor["timer"] = 7.0
                actor["walking"] = false
            elif new_state == "leaving":
                _begin_guest_exit(actor)
            else:
                actor["walking"] = false
            return

func _find_guest_actor(order_id):
    for i in range(visitor_actors.size()):
        if int(visitor_actors[i]["id"]) == int(order_id):
            return i
    return -1


func _dispatch_waiter(order_id):
    var guest_index = _find_guest_actor(order_id)
    if guest_index < 0:
        return false

    var seat_index = int(visitor_actors[guest_index].get("seat_index", 0))
    for actor in staff_actors:
        if str(actor["role"]) != "server" or str(actor["mode"]) != "standby":
            continue
        var path = _waiter_path_for_seat(seat_index)
        if path.is_empty() or not _path_points_are_walkable(path):
            _say("Не удалось построить безопасный маршрут к столику.")
            return false
        actor["mode"] = "deliver"
        actor["delivery_guest_id"] = int(order_id)
        actor["path"] = path
        actor["path_index"] = 0
        actor["target"] = path[0]
        actor["walking"] = true
        _say("Официантка несёт блюдо к столику " + str(seat_index + 1) + ".")
        return true
    _say("Официантка ещё занята. Блюдо пока остаётся на кухне.")
    return false

func _draw_world_actors():
    var actors_to_draw = []
    for actor in staff_actors:
        actors_to_draw.append(actor)
    for actor in visitor_actors:
        actors_to_draw.append(actor)

    actors_to_draw.sort_custom(Callable(self, "_actor_depth_before"))

    for actor in actors_to_draw:
        _draw_world_actor(actor)


func _actor_depth_before(a, b):
    var position_a: Vector2 = a["position"]
    var position_b: Vector2 = b["position"]
    return position_a.y < position_b.y


func _draw_world_actor(actor):
    var position: Vector2 = actor["position"]
    var phase = float(actor["phase"])
    var role = str(actor["role"])
    var state = str(actor.get("state", ""))
    var walking = bool(actor["walking"])
    var sprite_row = int(actor["sprite_row"])
    var frame = 0
    var source_rect = Rect2()
    var destination = Rect2()

    if role == "cook":
        # The cook stays at the hearth and visibly tends the pot.
        frame = 1 + (int(floor(world_time * 3.2 + phase)) % 3)
        source_rect = Rect2(float(frame * 96), float(sprite_row * 112), 96, 112)
        destination = Rect2(position.x - 38, position.y - 92, 76, 92)
    elif role == "host":
        # The manager remains at the overview position, looking over the room.
        frame = int(floor(world_time * 1.1 + phase)) % 2
        source_rect = Rect2(float(frame * 96), float(sprite_row * 112), 96, 112)
        destination = Rect2(position.x - 38, position.y - 92, 76, 92)
    elif role == "guest" and state in ["waiting", "waiting_food", "waiting_delivery", "eating"]:
        # Seated guests use an upper-body crop. The front bench layer hides
        # the waist so the character reads as sitting at the table.
        frame = int(floor(world_time * 1.4 + phase)) % 2
        source_rect = Rect2(float(frame * 96), 0.0, 96, 82)
        destination = Rect2(position.x - 38, position.y - 72, 76, 72)
    else:
        if walking:
            frame = int(floor(world_time * 9.0 + phase)) % 4
        else:
            frame = int(floor(world_time * 1.6 + phase)) % 2
        source_rect = Rect2(float(frame * 96), float(sprite_row * 112), 96, 112)
        destination = Rect2(position.x - 38, position.y - 92, 76, 92)

    var bob = 0.0
    if walking:
        bob = sin(world_time * 12.0 + phase) * 1.8
    elif role == "guest" and state in ["waiting", "waiting_food", "waiting_delivery", "eating"]:
        bob = sin(world_time * 1.6 + phase) * 0.7
    elif role == "cook":
        bob = sin(world_time * 3.8 + phase) * 1.0

    destination.position.y += bob
    draw_circle(position + Vector2(0, -1), 11, Color(0.02, 0.01, 0.01, 0.32))
    var tint: Color = actor["tint"]
    draw_texture_rect_region(NPC_ATLAS, destination, source_rect, tint)

    if role == "guest":
        _draw_guest_bubble(actor)
    elif role == "server":
        if str(actor.get("mode", "standby")) in ["deliver", "serving"]:
            _draw_serving_tray(position)
    elif role == "cook":
        _draw_staff_status(position + Vector2(0, -103), "ГОТОВИТ", GREEN)
    elif role == "host":
        _draw_staff_status(position + Vector2(0, -103), "ЗАЛ", GOLD)


func _draw_serving_tray(position: Vector2):
    # Small readable plate/tray carried beside the waitress while delivering.
    var tray = position + Vector2(25, -43)
    draw_circle(tray + Vector2(2, 2), 10, Color(0, 0, 0, 0.30))
    draw_circle(tray, 11, Color("#70462f"))
    draw_circle(tray, 8, Color("#eee4ca"))
    draw_circle(tray, 4, Color("#b85d36"))
    draw_circle(tray + Vector2(-1, -2), 1.5, Color("#f4d36d"))


func _draw_staff_status(position: Vector2, label: String, tint: Color):
    var rect = Rect2(position.x - 34, position.y - 9, 68, 18)
    draw_rect(rect, Color("#3d241f"))
    draw_rect(rect, tint, false, 1.0)
    _text_center(label, rect, 8, PAPER_LIGHT)

func _add_visitor_hitboxes():
    if active_panel != "" or current_page != "tavern" or not is_tavern_open:
        return
    for actor in visitor_actors:
        var state = str(actor["state"])
        if state == "waiting":
            var position: Vector2 = actor["position"]
            hitboxes.append({
                "rect": Rect2(position.x - 28, position.y - 62, 56, 61),
                "action": "order:" + str(actor["id"])
            })

func _draw_guest_bubble(actor):
    var state = str(actor["state"])
    if not (state in ["waiting", "waiting_food", "waiting_delivery", "eating"]):
        return

    var position: Vector2 = actor["position"]
    var bubble = Rect2(position.x - 18, position.y - 113, 36, 25)
    draw_rect(Rect2(bubble.position + Vector2(2, 3), bubble.size), Color(0, 0, 0, 0.25))
    draw_rect(bubble, Color("#f5e5c4"))
    draw_rect(bubble, Color("#583426"), false, 2.0)
    var symbol = "?" if state == "waiting" else ("…" if state == "waiting_food" else ("✓" if state == "eating" else "•"))
    _text_center(symbol, Rect2(bubble.position.x, bubble.position.y - 1, bubble.size.x, bubble.size.y + 2), 15, Color("#4b2b21"))

func _draw_header():
    _frame(Rect2(10, 8, 262, 49), Color("#4c2b24"), GOLD)
    _text("ДЕНЬ " + str(day), 28, 29, 15, GOLD_LIGHT)
    _text("ОТКРЫТИЕ ТРАКТИРА", 28, 46, 9, PAPER)

    _frame(Rect2(665, 8, 112, 49), Color("#4c2b24"), GOLD)
    _text_center(str(money), Rect2(665, 17, 112, 25), 16, GOLD_LIGHT)
    _text_center("МОНЕТЫ", Rect2(665, 36, 112, 14), 8, PAPER)

    _frame(Rect2(784, 8, 82, 49), Color("#4c2b24"), GOLD)
    _text_center(str(crystals), Rect2(784, 17, 82, 25), 16, GOLD_LIGHT)
    _text_center("КРИСТАЛЛЫ", Rect2(784, 36, 82, 14), 7, PAPER)

    _frame(Rect2(873, 8, 40, 49), Color("#4c2b24"), GOLD)
    _text_center("УР." + str(tavern_level), Rect2(873, 17, 40, 25), 10, GOLD_LIGHT)
    _text_center("ДОМ", Rect2(873, 36, 40, 14), 7, PAPER)

    _frame(Rect2(920, 8, 34, 49), Color("#4c2b24"), GOLD)
    _text_center("SET", Rect2(920, 17, 34, 25), 10, GOLD_LIGHT)
    _text_center("⚙", Rect2(920, 35, 34, 16), 10, PAPER)
    _hotspot(Rect2(920, 8, 34, 49), "panel:settings")


func _draw_side_navigation():
    var items = [
        ["ЗАКАЗЫ", "orders", "01"],
        ["ГОСТИ", "guests", "02"],
        ["СОБЫТИЯ", "events", "03"],
        ["ДНЕВНИК", "diary", "04"]
    ]
    for i in range(items.size()):
        var rect = Rect2(8, 105 + i * 69, 92, 61)
        _small_nav_button(rect, str(items[i][0]), str(items[i][1]), str(items[i][2]))


func _draw_bottom_navigation():
    var items = [
        ["ТРАКТИР", "tavern"],
        ["КУХНЯ", "kitchen"],
        ["ЗАПАСЫ", "pantry"],
        ["РЕЦЕПТЫ", "recipes"],
        ["ПЕРСОНАЛ", "staff"],
        ["РАЗВИТИЕ", "upgrade"]
    ]
    for i in range(items.size()):
        var rect = Rect2(105 + i * 101, 479, 96, 54)
        var selected = current_page == str(items[i][1])
        _nav_button(rect, str(items[i][0]), "page:" + str(items[i][1]), selected)


func _draw_home_tasks():
    # Keep tutorial progress in the top HUD. The room remains unobstructed.
    _frame(Rect2(286, 8, 356, 49), Color("#4c2b24"), GOLD)
    _text("ПЕРВЫЕ ШАГИ", 300, 27, 9, GOLD_LIGHT)
    _text("Рагу " + str(stew_cooked) + "/1   Гости " + str(guests_served) + "/3   Доход " + str(coins_earned) + "/300", 300, 45, 9, PAPER)


func _draw_task_line(x, y, label, value, target):
    var done = int(value) >= int(target)
    var mark = "✓" if done else "□"
    var tint = Color("#547c42") if done else INK
    _text(mark + " " + str(label), x, y, 10, tint)
    _text(str(value) + "/" + str(target), 900, y, 9, INK, true)


func _draw_tavern_hotspots():
    # Tight station hitboxes; avoid broad invisible rectangles over the room.
    _hotspot(Rect2(735, 178, 145, 110), "page:kitchen")
    _hotspot(Rect2(105, 120, 115, 145), "page:pantry")
    _hotspot(Rect2(405, 240, 150, 58), "panel:orders")


func _small_nav_button(rect, label, action, number):
    _frame(rect, Color("#3d241f"), GOLD)
    _text_center(number, Rect2(rect.position.x, rect.position.y + 5, rect.size.x, 16), 8, GOLD)
    _text_center(label, Rect2(rect.position.x + 2, rect.position.y + 24, rect.size.x - 4, 22), 10, PAPER)
    _hotspot(rect, "panel:" + action)


func _nav_button(rect, label, action, selected):
    var fill = Color("#72452c")
    if selected:
        fill = Color("#96613a")
    _frame(rect, fill, GOLD)
    _draw_button_gleam(rect)
    _text_center(label, Rect2(rect.position.x + 2, rect.position.y + 9, rect.size.x - 4, 34), 10, GOLD_LIGHT)
    _hotspot(rect, action)


# ------------------------------------------------------------
# MODAL PANELS — ornamental frames, parchment content and
# carved wooden buttons. This replaces the previous flat boxes.
# ------------------------------------------------------------

func _draw_modal():
    draw_rect(Rect2(0, 0, 960, 540), Color(0.035, 0.02, 0.025, 0.78))
    var outer = Rect2(124, 54, 712, 416)
    _frame(outer, Color("#3b211e"), GOLD_LIGHT)
    _frame(Rect2(133, 63, 694, 398), Color("#8a5939"), Color("#6a3d2c"))
    draw_rect(Rect2(147, 103, 666, 341), Color("#e0c18c"))
    draw_rect(Rect2(153, 109, 654, 329), Color("#edd7a9"))
    _draw_parchment_lines(Rect2(155, 112, 650, 320))

    _text(_panel_title(), 171, 88, 19, GOLD_LIGHT)
    _button(Rect2(772, 67, 43, 29), "×", "close", RED, PAPER)
    draw_line(Vector2(166, 101), Vector2(796, 101), Color("#9c663c"), 2.0)
    _draw_corner_ornament(Vector2(139, 69))
    _draw_corner_ornament(Vector2(821, 69))
    _draw_corner_ornament(Vector2(139, 454))
    _draw_corner_ornament(Vector2(821, 454))

    if active_panel == "kitchen":
        _draw_kitchen_panel()
    elif active_panel == "pantry":
        _draw_pantry_panel()
    elif active_panel == "recipes":
        _draw_recipes_panel()
    elif active_panel == "orders":
        _draw_orders_panel()
    elif active_panel == "guests":
        _draw_guests_panel()
    elif active_panel == "staff":
        _draw_staff_panel()
    elif active_panel == "upgrade":
        _draw_upgrade_panel()
    elif active_panel == "market":
        _draw_market_panel()
    elif active_panel == "events":
        _draw_events_panel()
    elif active_panel == "diary":
        _draw_diary_panel()
    elif active_panel == "stats":
        _draw_stats_panel()
    elif active_panel == "settings":
        _draw_settings_panel()


func _panel_title():
    var titles = {
        "kitchen": "КУХНЯ • ПРИГОТОВЛЕНИЕ",
        "pantry": "КЛАДОВАЯ • ЗАПАСЫ",
        "recipes": "КНИГА РЕЦЕПТОВ",
        "orders": "ЗАКАЗЫ ПЕРВЫХ ГОСТЕЙ",
        "guests": "ГОСТИ ТРАКТИРА",
        "staff": "КОМАНДА ТРАКТИРА",
        "upgrade": "РАЗВИТИЕ ЗАВЕДЕНИЯ",
        "market": "РЫНОК И ПОСТАВЩИКИ",
        "events": "СОБЫТИЯ ОТКРЫТИЯ",
        "diary": "ДНЕВНИК ХОЗЯИНА",
        "stats": "СТАТИСТИКА ТРАКТИРА",
        "settings": "НАСТРОЙКИ"
    }
    return str(titles.get(active_panel, "ТРАКТИР"))


func _draw_parchment_lines(rect):
    for i in range(6):
        var y = rect.position.y + 40 + i * 48
        draw_line(Vector2(rect.position.x + 8, y), Vector2(rect.end.x - 8, y), Color(0.55, 0.36, 0.20, 0.10), 1.0)


func _draw_corner_ornament(pos):
    draw_circle(pos, 5, GOLD)
    draw_circle(pos, 2, Color("#5e3325"))


func _draw_kitchen_panel():
    _panel_heading("Сначала выбери рецепт, затем подготовь продукты и следи за огнём.")
    _card(Rect2(166, 132, 285, 284), "РЕЦЕПТЫ")
    var keys = RECIPES.keys()
    for i in range(keys.size()):
        var key = str(keys[i])
        var y = 164 + i * 46
        var chosen = selected_recipe == key
        var fill = Color("#9a6138")
        if chosen:
            fill = Color("#bd8147")
        _button(Rect2(179, y, 258, 37), str(RECIPES[key]["name"]), "recipe:" + key, fill, PAPER)

    _card(Rect2(466, 132, 326, 284), "РАБОЧЕЕ МЕСТО")
    var recipe = RECIPES[selected_recipe]
    _text_center(str(recipe["name"]), Rect2(480, 159, 296, 28), 16, INK)
    _text("Цена продажи: " + str(recipe["price"]) + " монет", 490, 203, 12, INK)
    _text("ПРОДУКТЫ", 490, 230, 10, Color("#87512e"))
    var row_y = 253
    for item in recipe["items"].keys():
        var need = int(recipe["items"][item])
        var have = int(inventory.get(item, 0))
        var tint = GREEN
        if have < need:
            tint = RED
        _text(str(item) + "     " + str(have) + " / " + str(need), 500, row_y, 12, tint)
        row_y += 21

    if is_cooking:
        var ratio = cook_progress / float(recipe["time"])
        ratio = clampf(ratio, 0.0, 1.0)
        _text("ГОТОВИТСЯ • " + str(int(ratio * 100.0)) + "%", 490, 347, 11, INK)
        _bar(Rect2(490, 354, 270, 13), ratio)
        _button(Rect2(490, 374, 270, 34), "СНЯТЬ С ОГНЯ", "finish", Color("#bd8147"), PAPER)
    elif dish_ready:
        _text(_quality_label(), 490, 350, 11, INK)
        _button(Rect2(490, 374, 270, 34), "ПОДАТЬ БЛЮДО", "serve", GREEN, INK)
    elif ingredients_prepared:
        _text("Продукты подготовлены. Очаг разогрет.", 490, 350, 10, INK)
        _button(Rect2(490, 374, 270, 34), "НАЧАТЬ ГОТОВИТЬ", "start", Color("#bd8147"), PAPER)
    else:
        _text("Проверь запас продуктов перед готовкой.", 490, 350, 10, INK)
        _button(Rect2(490, 374, 270, 34), "ПОДГОТОВИТЬ ПРОДУКТЫ", "prepare", Color("#bd8147"), PAPER)


func _draw_orders_panel():
    _panel_heading("Заказы привязаны к конкретным гостям и столикам.")
    if orders.is_empty():
        _card(Rect2(168, 155, 620, 150), "ПОКА ТИХО")
        _text_center("В зале пока нет заказов.", Rect2(190, 204, 575, 27), 17, INK)
        _text_center("Новые путники появятся у двери.", Rect2(190, 239, 575, 23), 12, Color("#855536"))
        return

    for i in range(orders.size()):
        var order = orders[i]
        var y = 146 + i * 66
        _card(Rect2(168, y, 620, 56), "")
        _text(str(order["guest"]), 186, y + 22, 13, INK)
        var recipe = RECIPES[str(order["recipe"])]
        _text("Заказ: " + str(recipe["name"]), 186, y + 42, 10, Color("#855536"))
        var status = str(order.get("status", "waiting"))
        if status == "waiting":
            var patience = clampf(float(order["patience"]) / 100.0, 0.0, 1.0)
            _bar(Rect2(495, y + 20, 110, 11), patience)
            _button(Rect2(640, y + 9, 130, 37), "ПРИНЯТЬ", "order:" + str(order["id"]), Color("#bd8147"), PAPER)
        else:
            var status_label = "ГОТОВИТСЯ" if status == "waiting_food" else ("НЕСУТ" if status == "in_delivery" else "ГОСТЬ ЕСТ")
            _text_center(status_label, Rect2(620, y + 13, 150, 32), 10, Color("#547c42"))

func _draw_pantry_panel():
    _panel_heading("Запасы на открытие. Пополняй полки, чтобы не подвести гостей.")
    var items = SHOP.keys()
    for i in range(items.size()):
        var item = str(items[i])
        var col = i % 2
        var row = int(i / 2)
        var x = 168 + col * 310
        var y = 146 + row * 84
        _card(Rect2(x, y, 292, 72), "")
        _draw_item_icon(Vector2(x + 25, y + 35), item)
        _text(item, x + 49, y + 28, 13, INK)
        _text("Есть: " + str(inventory.get(item, 0)) + " • " + str(SHOP[item]) + " мон.", x + 49, y + 49, 9, Color("#855536"))
        _button(Rect2(x + 205, y + 17, 75, 38), "+1", "buy:" + item, Color("#bd8147"), PAPER)


func _draw_recipes_panel():
    _panel_heading("Рецептурная книга. Выбирай блюда для меню своего дома.")
    var keys = RECIPES.keys()
    for i in range(keys.size()):
        var key = str(keys[i])
        var recipe = RECIPES[key]
        var col = i % 2
        var row = int(i / 2)
        var x = 168 + col * 310
        var y = 145 + row * 86
        _card(Rect2(x, y, 292, 73), "")
        _draw_dish_icon(Vector2(x + 31, y + 35), i)
        _text(str(recipe["name"]), x + 57, y + 27, 12, INK)
        _text(str(recipe["desc"]), x + 57, y + 47, 9, Color("#855536"))
        _button(Rect2(x + 205, y + 15, 75, 38), "ВЫБРАТЬ", "choose:" + key, Color("#bd8147"), PAPER)


func _draw_staff_panel():
    _panel_heading("Управляющая координирует зал, повар работает у очага, официантка обслуживает столики.")
    _staff_card(Rect2(168, 151, 190, 244), "ПОВАР", "Ускоряет готовку.", "cook", 85)
    _staff_card(Rect2(374, 151, 190, 244), "ОФИЦИАНТ", "Гости дольше ждут.", "server", 70)
    _staff_card(Rect2(580, 151, 190, 244), "УПРАВЛЯЮЩАЯ", "Следит за залом и координирует команду.", "host", 95)


func _staff_card(rect, title, description, role, price):
    _card(rect, title)
    _draw_person_icon(Vector2(rect.position.x + rect.size.x * 0.5, rect.position.y + 91))
    _text_center(description, Rect2(rect.position.x + 8, rect.position.y + 131, rect.size.x - 16, 25), 10, INK)
    _text_center("Нанято: " + str(staff[role]), Rect2(rect.position.x + 8, rect.position.y + 157, rect.size.x - 16, 20), 11, Color("#855536"))
    _button(Rect2(rect.position.x + 12, rect.position.y + 190, rect.size.x - 24, 38), "НАНЯТЬ • " + str(price), "hire:" + str(role), Color("#bd8147"), PAPER)


func _draw_upgrade_panel():
    _panel_heading("Сначала открой двери, затем постепенно улучшай каждый уголок.")
    _upgrade_card(Rect2(168, 151, 190, 244), "КАМИН", "Готовка быстрее.", "hearth", 55)
    _upgrade_card(Rect2(374, 151, 190, 244), "КЛАДОВАЯ", "Больше продуктов.", "pantry", 45)
    _upgrade_card(Rect2(580, 151, 190, 244), "ОБЕДЕННЫЙ ЗАЛ", "Больше гостей.", "tables", 65)


func _upgrade_card(rect, title, description, key, price):
    _card(rect, title)
    _draw_upgrade_icon(Vector2(rect.position.x + rect.size.x * 0.5, rect.position.y + 93), key)
    _text_center(description, Rect2(rect.position.x + 8, rect.position.y + 133, rect.size.x - 16, 24), 10, INK)
    _text_center("Уровень " + str(upgrades[key]), Rect2(rect.position.x + 8, rect.position.y + 157, rect.size.x - 16, 20), 11, Color("#855536"))
    _button(Rect2(rect.position.x + 12, rect.position.y + 190, rect.size.x - 24, 38), "УЛУЧШИТЬ • " + str(price), "upgrade:" + str(key), Color("#bd8147"), PAPER)


func _draw_market_panel():
    _panel_heading("Поставщики привезут свежие продукты. Покупки доступны в кладовой.")
    _card(Rect2(180, 160, 570, 190), "ТОРГОВЕЦ У СТАРОГО МОСТА")
    _text_center("Сегодня рынок работает до заката.", Rect2(200, 218, 530, 24), 15, INK)
    _text_center("Открой кладовую, чтобы купить ингредиенты для блюд.", Rect2(200, 248, 530, 22), 11, Color("#855536"))
    _button(Rect2(330, 290, 270, 42), "ПЕРЕЙТИ К ЗАПАСАМ", "panel:pantry", Color("#bd8147"), PAPER)


func _draw_guests_panel():
    _panel_heading("Посетители приходят, выбирают столик и ждут свой заказ.")
    _card(Rect2(180, 150, 565, 235), "ЗАЛ СЕЙЧАС")
    _text("В трактире: " + str(visitor_actors.size()), 204, 198, 13, INK)
    _text("Ожидают блюда: " + str(orders.size()), 204, 224, 12, Color("#855536"))
    _text("Обслужено сегодня: " + str(guests_served), 204, 250, 12, Color("#855536"))
    _text("Репутация: " + str(reputation) + " / 10", 204, 276, 12, Color("#855536"))
    var visible_count = min(orders.size(), 4)
    for i in range(visible_count):
        var order = orders[i]
        var guest_y = 310 + i * 19
        var recipe_name = str(RECIPES[str(order["recipe"])]["name"])
        _text(str(order["guest"]) + " — " + recipe_name, 204, guest_y, 10, INK)


func _draw_events_panel():
    if is_tavern_open:
        _panel_heading("Первый рабочий день. Закрой двери, когда закончишь обслуживание.")
        _card(Rect2(180, 160, 565, 185), "СЕГОДНЯ В ТРАКТИРЕ")
        _text("• Гости приходят автоматически и занимают свободные места.", 204, 218, 12, INK)
        _text("• Прими заказ, приготовь блюдо и отправь официантку.", 204, 250, 12, INK)
        _text("• Завершить день можно, когда все гости ушли.", 204, 282, 12, INK)
        _button(Rect2(320, 365, 290, 42), "ЗАКРЫТЬ ТРАКТИР И СМЕНУ", "end_day", RED, PAPER)
    else:
        _panel_heading("День закрыт. Посмотри отчёт и начни следующую смену.")
        _card(Rect2(180, 160, 565, 185), "СЛЕДУЮЩИЙ ДЕНЬ")
        _text_center("Смена завершена. Все итоги сохранены.", Rect2(200, 220, 525, 26), 14, INK)
        _button(Rect2(320, 365, 290, 42), "ОТКРЫТЬ ТРАКТИР", "new_day", GREEN, INK)

func _draw_diary_panel():
    _panel_heading("Краткая летопись хозяйства и итоги последней смены.")
    _card(Rect2(180, 155, 565, 200), "ДНЕВНИК ХОЗЯИНА")
    _text("Текущий день: " + str(day), 204, 218, 14, INK)
    _text("Гостей обслужено: " + str(guests_served), 204, 252, 12, INK)
    _text("Гостей потеряно: " + str(guests_lost_today), 204, 281, 12, INK)
    _text("Выручка: " + str(coins_earned) + " монет", 204, 310, 12, Color("#855536"))
    _button(Rect2(590, 365, 170, 42), "ОТЧЁТ", "panel:stats", Color("#bd8147"), PAPER)

func _draw_stats_panel():
    _panel_heading("Выручка и расходы рассчитываются по реальным операциям смены.")
    _card(Rect2(180, 150, 565, 250), "ОТЧЁТ ПО СМЕНЕ")
    if is_tavern_open:
        _text("ДЕНЬ " + str(day) + " • ТЕКУЩАЯ СМЕНА", 204, 190, 11, Color("#855536"))
        _stat_line(204, 230, "Выручка", str(coins_earned) + " мон.")
        _stat_line(204, 260, "Закупки и улучшения", str(expenses_today) + " мон.")
        _stat_line(204, 290, "Гостей обслужено", str(guests_served))
        _stat_line(204, 320, "Гостей потеряно", str(guests_lost_today))
        return
    var report = last_day_report
    if report.is_empty():
        _text_center("Итоговый отчёт появится после закрытия первой смены.", Rect2(195, 220, 535, 36), 13, INK)
        return
    _text("ДЕНЬ " + str(report.get("day", day - 1)), 204, 190, 11, Color("#855536"))
    _stat_line(204, 220, "Выручка", str(report.get("revenue", 0)) + " мон.")
    _stat_line(204, 247, "Закупки и улучшения", str(report.get("expenses", 0)) + " мон.")
    _stat_line(204, 274, "Зарплаты", str(report.get("wages", 0)) + " мон.")
    _stat_line(204, 301, "Чистый результат", str(report.get("profit", 0)) + " мон.")
    _stat_line(204, 328, "Гости: обслужено / потеряно", str(report.get("served", 0)) + " / " + str(report.get("lost", 0)))
    _button(Rect2(310, 365, 300, 42), "ОТКРЫТЬ СЛЕДУЮЩИЙ ДЕНЬ", "new_day", GREEN, INK)

func _stat_line(x, y, label, value):
    _text(label, x, y, 12, INK)
    _text(value, 710, y, 12, Color("#855536"), true)


func _draw_settings_panel():
    _panel_heading("Прогресс сохраняется автоматически на этом устройстве.")
    _card(Rect2(180, 166, 565, 160), "СОХРАНЕНИЕ")
    _text_center("Текущий день: " + str(day), Rect2(205, 215, 510, 25), 14, INK)
    _button(Rect2(310, 270, 300, 42), "СОХРАНИТЬ СЕЙЧАС", "save", Color("#bd8147"), PAPER)


func _panel_heading(text):
    _text(text, 169, 125, 10, Color("#70462e"))


# ------------------------------------------------------------
# PIXEL-INSPIRED UI DRAWING HELPERS.
# ------------------------------------------------------------

func _frame(rect, fill, border):
    draw_rect(Rect2(rect.position + Vector2(3, 4), rect.size), Color(0, 0, 0, 0.52))
    draw_rect(rect, Color("#211318"))
    draw_rect(rect.grow(-2), border)
    draw_rect(rect.grow(-5), fill)
    draw_rect(rect.grow(-8), Color(fill.r * 0.82, fill.g * 0.82, fill.b * 0.82, 1.0), false, 1.0)
    draw_rect(Rect2(rect.position.x + 7, rect.position.y + 7, rect.size.x - 14, 2), Color(1, 0.82, 0.50, 0.22))
    draw_circle(rect.position + Vector2(7, 7), 2.3, GOLD_LIGHT)
    draw_circle(Vector2(rect.end.x - 7, rect.position.y + 7), 2.3, GOLD_LIGHT)
    draw_circle(Vector2(rect.position.x + 7, rect.end.y - 7), 2.3, GOLD_LIGHT)
    draw_circle(rect.end - Vector2(7, 7), 2.3, GOLD_LIGHT)


func _card(rect, title):
    _frame(rect, Color("#f0d7a8"), Color("#92552f"))
    if title != "":
        _text(title, rect.position.x + 13, rect.position.y + 23, 10, Color("#80502f"))
        draw_line(Vector2(rect.position.x + 12, rect.position.y + 29), Vector2(rect.end.x - 12, rect.position.y + 29), Color("#b17b4b"), 1.0)


func _button(rect, label, action, fill, text_color):
    _frame(rect, fill, GOLD)
    _text_center(label, rect, 10, text_color)
    hitboxes.append({"rect": rect, "action": action})


func _draw_button_gleam(rect):
    draw_line(Vector2(rect.position.x + 9, rect.position.y + 5), Vector2(rect.end.x - 9, rect.position.y + 5), Color(1, 0.9, 0.65, 0.24), 1.0)


func _text(value, x, y, size, color, right_aligned = false):
    var text = str(value)
    var draw_x = float(x)
    if right_aligned:
        var measured = ui_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size)).x
        draw_x -= measured
    draw_string(ui_font, Vector2(draw_x, float(y)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size), color)


func _text_center(value, rect, size, color):
    var text = str(value)
    var measured = ui_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size)).x
    var x = rect.position.x + maxf(3.0, (rect.size.x - measured) / 2.0)
    var y = rect.position.y + rect.size.y / 2.0 + float(size) * 0.34
    draw_string(ui_font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size), color)


func _draw_item_icon(pos, item):
    var color = Color("#bd6640")
    if item == "Картофель":
        color = Color("#b99657")
    elif item == "Морковь":
        color = Color("#e78b3c")
    elif item == "Грибы":
        color = Color("#b67865")
    elif item == "Мука":
        color = Color("#ead9b5")
    elif item == "Ягоды":
        color = Color("#8f4967")
    draw_circle(pos, 13, Color("#70432d"))
    draw_circle(pos, 10, color)
    draw_circle(pos + Vector2(-3, -3), 3, Color(1, 1, 1, 0.25))


func _draw_dish_icon(pos, index):
    draw_circle(pos, 17, Color("#9e7447"))
    draw_circle(pos, 13, Color("#f1e0bb"))
    var colors = [Color("#ac643d"), Color("#85945d"), Color("#d7a44d"), Color("#9b704b"), Color("#a44f6b")]
    draw_circle(pos, 7, colors[index % colors.size()])


func _draw_person_icon(pos):
    draw_circle(pos, 15, Color("#9b6946"))
    draw_circle(pos + Vector2(0, -6), 6, Color("#e3b58a"))
    draw_rect(Rect2(pos.x - 8, pos.y + 1, 16, 10), Color("#6b5260"))


func _draw_upgrade_icon(pos, key):
    if key == "hearth":
        draw_rect(Rect2(pos.x - 18, pos.y - 13, 36, 26), Color("#7d5743"))
        draw_circle(pos, 10, Color("#e17a38"))
        draw_circle(pos + Vector2(0, 3), 5, Color("#ffd46d"))
    elif key == "pantry":
        draw_rect(Rect2(pos.x - 17, pos.y - 16, 34, 32), Color("#94633e"))
        draw_line(pos + Vector2(-17, 0), pos + Vector2(17, 0), GOLD, 3.0)
        draw_line(pos + Vector2(0, -16), pos + Vector2(0, 16), GOLD, 3.0)
    else:
        draw_rect(Rect2(pos.x - 19, pos.y - 7, 38, 14), Color("#98633c"))
        draw_rect(Rect2(pos.x - 13, pos.y - 15, 5, 28), Color("#b27a4b"))
        draw_rect(Rect2(pos.x + 8, pos.y - 15, 5, 28), Color("#b27a4b"))


func _bar(rect, ratio):
    draw_rect(rect, Color("#563a2c"))
    var width = (rect.size.x - 4.0) * clampf(ratio, 0.0, 1.0)
    draw_rect(Rect2(rect.position + Vector2(2, 2), Vector2(width, rect.size.y - 4.0)), GOLD)
    draw_rect(rect, Color("#92552f"), false, 1.0)


func _hotspot(rect, action):
    hitboxes.append({"rect": rect, "action": action})


# ------------------------------------------------------------
# INPUT AND GAMEPLAY.
# ------------------------------------------------------------

func _input(event):
    if event is InputEventScreenTouch and event.pressed:
        _handle_tap(event.position)
    elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        _handle_tap(event.position)


func _handle_tap(pos):
    for i in range(hitboxes.size() - 1, -1, -1):
        var item = hitboxes[i]
        if item["rect"].has_point(pos):
            _do_action(str(item["action"]))
            get_viewport().set_input_as_handled()
            queue_redraw()
            return


func _do_action(action):
    if action.begins_with("page:"):
        current_page = action.trim_prefix("page:")
        active_panel = "" if current_page == "tavern" else current_page
        return
    if action.begins_with("panel:"):
        active_panel = action.trim_prefix("panel:")
        return
    if action == "close":
        active_panel = ""
        current_page = "tavern"
        return
    if action == "pause":
        paused = not paused
        _say("Время остановлено." if paused else "Трактир снова работает.")
        return
    if action == "save":
        _save_game()
        _say("Прогресс сохранён.")
        return
    if action == "new_day":
        _start_new_day()
        return
    if action.begins_with("recipe:") or action.begins_with("choose:"):
        var recipe_key = action.get_slice(":", 1)
        if not RECIPES.has(recipe_key):
            return
        if active_order_id >= 0 or is_cooking or dish_ready:
            _say("Сначала заверши текущий заказ.")
            return
        selected_recipe = recipe_key
        ingredients_prepared = false
        is_cooking = false
        dish_ready = false
        cook_progress = 0.0
        current_page = "kitchen"
        active_panel = "kitchen"
        _say("Выбран рецепт: " + str(RECIPES[selected_recipe]["name"]))
        return
    if action.begins_with("order:"):
        var requested_order_id = int(action.trim_prefix("order:"))
        var order_index = _find_order(requested_order_id)
        if order_index < 0:
            return
        if not is_tavern_open or str(orders[order_index].get("status", "waiting")) != "waiting":
            return
        if active_order_id >= 0 or is_cooking or dish_ready:
            _say("Сначала закончи уже принятый заказ.")
            return
        active_order_id = requested_order_id
        selected_recipe = str(orders[order_index]["recipe"])
        orders[order_index]["status"] = "waiting_food"
        _set_guest_actor_state(active_order_id, "waiting_food")
        ingredients_prepared = false
        is_cooking = false
        dish_ready = false
        cook_progress = 0.0
        current_page = "kitchen"
        active_panel = "kitchen"
        _say("Заказ принят. Приготовь: " + str(RECIPES[selected_recipe]["name"]))
        return
    if action == "prepare":
        if _has_ingredients(selected_recipe):
            ingredients_prepared = true
            _say("Продукты подготовлены. Можно ставить блюдо на огонь.")
        else:
            _say("Не хватает продуктов. Загляни в запасы.")
        return
    if action == "start":
        if ingredients_prepared and _has_ingredients(selected_recipe) and active_order_id >= 0:
            _consume_ingredients(selected_recipe)
            is_cooking = true
            dish_ready = false
            cook_progress = 0.0
            _say("Готовка началась! Следи за огнём.")
        else:
            _say("Прими заказ и подготовь продукты перед готовкой.")
        return
    if action == "finish":
        var duration = float(RECIPES[selected_recipe]["time"])
        if cook_progress < duration * 0.70:
            dish_quality = 0.55
            _say("Блюдо немного недоготовлено.")
        elif cook_progress <= duration * 1.15:
            dish_quality = 1.0
            _say("Идеально! Золотистая корочка и прекрасный аромат.")
        else:
            dish_quality = 0.35
            _say("Блюдо передержано.")
        is_cooking = false
        dish_ready = true
        return
    if action == "serve":
        _serve_dish()
        return
    if action.begins_with("buy:"):
        _buy_item(action.trim_prefix("buy:"))
        return
    if action.begins_with("hire:"):
        _hire_staff(action.trim_prefix("hire:"))
        return
    if action.begins_with("upgrade:"):
        _buy_upgrade(action.trim_prefix("upgrade:"))
        return
    if action == "end_day":
        _end_day()

func _create_order():
    var seat_index = _choose_free_seat()
    if seat_index < 0:
        return
    var keys = RECIPES.keys()
    var recipe_key = str(keys[randi() % keys.size()])
    var guest_name = str(GUESTS[randi() % GUESTS.size()])
    var new_id = order_id_next
    orders.append({
        "id": new_id,
        "guest": guest_name,
        "recipe": recipe_key,
        "seat_index": seat_index,
        "patience": 100.0,
        "status": "waiting",
        "delivery_reward": 0
    })
    order_id_next += 1
    _spawn_guest_actor(new_id, guest_name, seat_index, false)
    _say(guest_name + " вошёл, направляется к столику и скоро сделает заказ.")

func _find_order(order_id):
    for i in range(orders.size()):
        if int(orders[i]["id"]) == order_id:
            return i
    return -1


func _remove_order(order_id):
    _set_guest_actor_state(order_id, "leaving")
    var index = _find_order(order_id)
    if index >= 0:
        orders.remove_at(index)
    if active_order_id == order_id:
        active_order_id = -1
        ingredients_prepared = false
        is_cooking = false
        dish_ready = false
        cook_progress = 0.0

func _has_ingredients(recipe_key):
    var requirements = RECIPES[recipe_key]["items"]
    for item in requirements.keys():
        if int(inventory.get(item, 0)) < int(requirements[item]):
            return false
    return true


func _consume_ingredients(recipe_key):
    var requirements = RECIPES[recipe_key]["items"]
    for item in requirements.keys():
        inventory[item] = int(inventory.get(item, 0)) - int(requirements[item])


func _serve_dish():
    if not dish_ready or active_order_id < 0:
        _say("Сначала приготовь блюдо для принятого заказа.")
        return
    var index = _find_order(active_order_id)
    if index < 0:
        _say("Заказ уже недоступен.")
        return
    if str(orders[index].get("status", "waiting_food")) != "waiting_food":
        _say("Этот заказ уже передан на обслуживание.")
        return
    if not _dispatch_waiter(active_order_id):
        return

    var order_recipe = str(orders[index]["recipe"])
    var reward = int(float(RECIPES[selected_recipe]["price"]) * dish_quality)
    if order_recipe == selected_recipe:
        reward += 5
        orders[index]["reputation_reward"] = 1
        _say("Блюдо отправлено гостю. Официантка уже в пути.")
    else:
        reward = int(float(reward) * 0.5)
        orders[index]["reputation_reward"] = -1
        _say("Блюдо не совпадает с заказом. Гость будет недоволен.")
    orders[index]["status"] = "in_delivery"
    orders[index]["delivery_reward"] = reward
    orders[index]["delivery_quality"] = dish_quality
    _set_guest_actor_state(active_order_id, "waiting_delivery")

    active_order_id = -1
    ingredients_prepared = false
    is_cooking = false
    dish_ready = false
    cook_progress = 0.0
    _save_game()


func _complete_guest_order(order_id):
    var index = _find_order(order_id)
    if index < 0:
        return
    if str(orders[index].get("status", "")) != "eating":
        return
    var reward = int(orders[index].get("delivery_reward", 0))
    money += reward
    coins_earned += reward
    guests_served += 1
    tavern_xp += 20
    reputation = clampi(reputation + int(orders[index].get("reputation_reward", 0)), 0, 10)
    if str(orders[index]["recipe"]) == "stew":
        stew_cooked += 1
    if tavern_xp >= 100:
        tavern_xp -= 100
        tavern_level += 1
        _say("Новый уровень трактира!")
    orders.remove_at(index)
    _save_game()

func _buy_item(item):
    var price = int(SHOP[item])
    var cap = 12 + int(upgrades["pantry"]) * 5
    if int(inventory.get(item, 0)) >= cap:
        _say("Полка заполнена. Улучши кладовую.")
    elif money < price:
        _say("Не хватает монет.")
    else:
        money -= price
        expenses_today += price
        inventory[item] = int(inventory.get(item, 0)) + 1
        _say("Куплено: " + item + ".")


func _hire_staff(role):
    var prices = {"cook": 85, "server": 70, "host": 95}
    var price = int(prices[role])
    if int(staff[role]) >= 2:
        _say("Для этой должности достаточно помощников.")
    elif money < price:
        _say("Не хватает монет для найма.")
    else:
        money -= price
        expenses_today += price
        staff[role] = int(staff[role]) + 1
        _rebuild_staff_actors()
        _say("Новый сотрудник приступил к работе!")


func _buy_upgrade(key):
    var prices = {"hearth": 55, "pantry": 45, "tables": 65}
    var price = int(prices[key])
    if int(upgrades[key]) >= 3:
        _say("Это улучшение достигло максимального уровня.")
    elif money < price:
        _say("Не хватает монет.")
    else:
        money -= price
        expenses_today += price
        upgrades[key] = int(upgrades[key]) + 1
        _say("Трактир стал уютнее и эффективнее.")


func _end_day():
    if not is_tavern_open:
        return
    if not orders.is_empty() or not visitor_actors.is_empty():
        _say("Сначала обслужи гостей и дождись, пока они покинут зал.")
        return

    var wages = int(staff["cook"]) * 10 + int(staff["server"]) * 10 + int(staff["host"]) * 10
    money -= wages
    last_day_report = {
        "day": day,
        "revenue": coins_earned,
        "expenses": expenses_today,
        "wages": wages,
        "profit": coins_earned - expenses_today - wages,
        "served": guests_served,
        "lost": guests_lost_today,
        "reputation": reputation
    }
    is_tavern_open = false
    paused = true
    current_page = "stats"
    active_panel = "stats"
    _say("Смена завершена. Итоги сохранены в отчёте.")
    _save_game()


func _start_new_day():
    if is_tavern_open:
        return
    day += 1
    guests_served = 0
    guests_lost_today = 0
    coins_earned = 0
    expenses_today = 0
    stew_cooked = 0
    arrival_time = 5.0
    is_tavern_open = true
    paused = false
    active_panel = ""
    current_page = "tavern"
    _say("День " + str(day) + ". Трактир снова открыт!")
    _save_game()

func _quality_label():
    if dish_quality >= 0.95:
        return "КАЧЕСТВО • ИДЕАЛЬНО"
    if dish_quality >= 0.5:
        return "КАЧЕСТВО • НЕДОГОТОВЛЕНО"
    return "КАЧЕСТВО • ПЕРЕДЕРЖАНО"


func _say(text):
    notice = str(text)
    notice_time = 4.0


func _save_game():
    var file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
    if file == null:
        return
    var data = {
        "day": day,
        "money": money,
        "crystals": crystals,
        "tavern_level": tavern_level,
        "tavern_xp": tavern_xp,
        "reputation": reputation,
        "guests_served": guests_served,
        "guests_lost_today": guests_lost_today,
        "coins_earned": coins_earned,
        "expenses_today": expenses_today,
        "stew_cooked": stew_cooked,
        "is_tavern_open": is_tavern_open,
        "last_day_report": last_day_report,
        "inventory": inventory,
        "orders": orders,
        "order_id_next": order_id_next,
        "active_order_id": active_order_id,
        "selected_recipe": selected_recipe,
        "ingredients_prepared": ingredients_prepared,
        "is_cooking": is_cooking,
        "dish_ready": dish_ready,
        "cook_progress": cook_progress,
        "dish_quality": dish_quality,
        "staff": staff,
        "upgrades": upgrades
    }
    file.store_string(JSON.stringify(data))


func _load_game():
    if not FileAccess.file_exists(SAVE_PATH):
        return
    var file = FileAccess.open(SAVE_PATH, FileAccess.READ)
    if file == null:
        return
    var data = JSON.parse_string(file.get_as_text())
    if typeof(data) != TYPE_DICTIONARY:
        return
    day = int(data.get("day", day))
    money = int(data.get("money", money))
    crystals = int(data.get("crystals", crystals))
    tavern_level = int(data.get("tavern_level", tavern_level))
    tavern_xp = int(data.get("tavern_xp", tavern_xp))
    reputation = int(data.get("reputation", reputation))
    guests_served = int(data.get("guests_served", guests_served))
    guests_lost_today = int(data.get("guests_lost_today", guests_lost_today))
    coins_earned = int(data.get("coins_earned", coins_earned))
    expenses_today = int(data.get("expenses_today", expenses_today))
    stew_cooked = int(data.get("stew_cooked", stew_cooked))
    is_tavern_open = bool(data.get("is_tavern_open", is_tavern_open))
    last_day_report = data.get("last_day_report", last_day_report)
    if not is_tavern_open:
        paused = true
    inventory = data.get("inventory", inventory)
    orders = data.get("orders", orders)
    order_id_next = int(data.get("order_id_next", order_id_next))
    active_order_id = int(data.get("active_order_id", active_order_id))
    selected_recipe = str(data.get("selected_recipe", selected_recipe))
    ingredients_prepared = bool(data.get("ingredients_prepared", ingredients_prepared))
    is_cooking = bool(data.get("is_cooking", is_cooking))
    dish_ready = bool(data.get("dish_ready", dish_ready))
    cook_progress = float(data.get("cook_progress", cook_progress))
    dish_quality = float(data.get("dish_quality", dish_quality))
    staff = data.get("staff", staff)
    upgrades = data.get("upgrades", upgrades)


func _draw_notice():
    if notice_time <= 0.0 or notice.is_empty():
        return
    var toast_rect = Rect2(158, 64, 644, 31)
    var toast_fill = Color("#ead2a1")
    _frame(toast_rect, toast_fill, Color("#c18a4d"))
    _text_center(notice, Rect2(168, 66, 624, 27), 10, Color("#40271f"))


func _notification(what):
    if what == NOTIFICATION_APPLICATION_PAUSED:
        _save_game()
