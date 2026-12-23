extends Node

signal state_changed
signal notification(message: String)

const Content = preload("res://scripts/content_db.gd")
const SAVE_PATH = "user://crossroads_inn_world_v03.json"
const SEASONS = ["Весна", "Лето", "Осень", "Зима"]
const WEEKDAYS = ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]
const WEATHER = ["Ясно", "Облачно", "Дождь", "Туман"]

var day: int = 1
var weekday: int = 0
var season_index: int = 0
var year: int = 1
var time_minutes: int = 8 * 60
var time_accumulator: float = 0.0
var weather: String = "Ясно"
var coins: int = 420
var gems: int = 12
var reputation: int = 0
var tavern_level: int = 1
var tavern_xp: int = 0
var stamina: int = 100
var max_stamina: int = 100
var current_location: String = "tavern"
var day_closed: bool = false

var inventory: Dictionary = {
    "meat": 4, "potato": 8, "carrot": 7, "mushroom": 4,
    "flour": 8, "berries": 4, "herb": 3, "water": 6,
    "wood": 12, "stone": 8, "bait": 4,
    "carrot_seed": 5, "potato_seed": 4, "berry_seed": 2
}
var farm_plots: Array = []
var staff: Dictionary = {"cook": 1, "server": 1, "host": 1}
var upgrades: Dictionary = {"hearth": 0, "pantry": 0, "rooms": 0, "tables": 0, "garden": 0}
var unlocked_locations: Array = ["tavern", "town", "farm", "coast", "cave", "cellar", "rooms"]
var unlocked_recipes: Array = ["stew", "mushroom_soup", "bread"]
var quests: Dictionary = {}
var progress: Dictionary = {
    "guests_served": 0, "harvested": 0, "fish_caught": 0,
    "ore_mined": 0, "festival_points": 0, "people_met": 0,
    "crafted": 0, "orders_fulfilled": 0
}
var town_relationships: Dictionary = {"mara": 0, "oswin": 0, "elin": 0, "bram": 0}
var order_serial: int = 1
var active_order_id: int = -1
var orders: Array = []
var cooking: Dictionary = {"active": false, "recipe": "", "progress": 0.0, "quality": 1.0, "ready": false}
var last_report: Dictionary = {}
var current_event: Dictionary = {"active": false, "name": "", "remaining": 0.0, "score": 0, "completed_today": false}
var cellar_batches: Array = []
var message_log: Array = []
var tutorial_flags: Dictionary = {"first_open": false, "first_recipe": false, "first_harvest": false}

func _ready() -> void:
    _initialise_farm()
    _initialise_quests()
    if not load_game():
        save_game()

func _initialise_farm() -> void:
    if not farm_plots.is_empty():
        return
    for i in range(8):
        farm_plots.append({"crop": "", "growth": 0.0, "watered": false, "fertiliser": false})

func _initialise_quests() -> void:
    if not quests.is_empty():
        return
    for quest_id in Content.QUESTS.keys():
        quests[quest_id] = {"progress": 0, "claimed": false}

func tick(delta: float) -> void:
    if day_closed:
        return
    time_accumulator += delta * 2.4
    while time_accumulator >= 1.0:
        time_accumulator -= 1.0
        time_minutes += 1
        if time_minutes >= 24 * 60:
            close_day()
            break
        _tick_farm()
        if current_event.get("active", false):
            current_event["remaining"] = maxf(0.0, float(current_event.get("remaining", 0.0)) - 1.0 / 2.4)
            if float(current_event["remaining"]) <= 0.0:
                finish_festival()
    if int(time_minutes / 60) >= 17 and day % 7 == 0 and not current_event.get("active", false) and not current_event.get("completed_today", false):
        start_festival()
    state_changed.emit()

func _tick_farm() -> void:
    for plot in farm_plots:
        if str(plot.get("crop", "")) == "":
            continue
        if bool(plot.get("watered", false)):
            plot["growth"] = minf(100.0, float(plot.get("growth", 0.0)) + 0.10)
        if weather == "Дождь":
            plot["watered"] = true

func add_item(item_id: String, amount: int = 1) -> void:
    if amount <= 0:
        return
    inventory[item_id] = int(inventory.get(item_id, 0)) + amount
    state_changed.emit()

func remove_item(item_id: String, amount: int = 1) -> bool:
    if int(inventory.get(item_id, 0)) < amount or amount <= 0:
        return false
    inventory[item_id] = int(inventory.get(item_id, 0)) - amount
    if int(inventory[item_id]) <= 0:
        inventory.erase(item_id)
    state_changed.emit()
    return true

func has_items(requirements: Dictionary) -> bool:
    for item_id in requirements:
        if int(inventory.get(str(item_id), 0)) < int(requirements[item_id]):
            return false
    return true

func consume_items(requirements: Dictionary) -> bool:
    if not has_items(requirements):
        return false
    for item_id in requirements:
        remove_item(str(item_id), int(requirements[item_id]))
    return true

func add_coins(amount: int) -> void:
    coins = max(0, coins + amount)
    state_changed.emit()

func add_xp(amount: int) -> void:
    tavern_xp += amount
    while tavern_xp >= 100 + tavern_level * 25:
        tavern_xp -= 100 + tavern_level * 25
        tavern_level += 1
        reputation += 1
        if tavern_level == 2 and not unlocked_locations.has("rooms"):
            unlocked_locations.append("rooms")
        notify("Трактир получил новый уровень: " + str(tavern_level) + "!")
    state_changed.emit()

func update_progress(key: String, amount: int = 1) -> void:
    progress[key] = int(progress.get(key, 0)) + amount
    for quest_id in Content.QUESTS:
        var spec: Dictionary = Content.QUESTS[quest_id]
        if str(spec.get("key", "")) == key:
            quests[quest_id]["progress"] = mini(int(spec["target"]), int(progress[key]))
    state_changed.emit()

func quest_complete(quest_id: String) -> bool:
    if not Content.QUESTS.has(quest_id) or not quests.has(quest_id):
        return false
    return int(quests[quest_id]["progress"]) >= int(Content.QUESTS[quest_id]["target"])

func claim_quest(quest_id: String) -> bool:
    if not quest_complete(quest_id) or bool(quests[quest_id].get("claimed", false)):
        return false
    var spec: Dictionary = Content.QUESTS[quest_id]
    quests[quest_id]["claimed"] = true
    add_coins(int(spec.get("reward_coins", 0)))
    add_xp(int(spec.get("reward_xp", 0)))
    notify("Задание выполнено: " + str(spec["name"]))
    return true

func start_festival() -> void:
    current_event = {"active": true, "name": "Ярмарка перекрёстка", "remaining": 150.0, "score": 0, "completed_today": true}
    notify("На площади началась ярмарка! У тебя есть время показать своё лучшее блюдо.")

func add_festival_points(points: int) -> void:
    if not current_event.get("active", false):
        return
    current_event["score"] = int(current_event.get("score", 0)) + points
    update_progress("festival_points", points)
    if int(current_event["score"]) >= 30:
        current_event["active"] = false
        coins += 120
        gems += 2
        reputation += 3
        add_xp(45)
        notify("Ты выиграл ярмарку! Награда отправлена в сундук.")

func finish_festival() -> void:
    current_event["active"] = false
    if int(current_event.get("score", 0)) > 0:
        notify("Ярмарка завершилась. Очки: " + str(current_event["score"]))
    else:
        notify("Ярмарка завершилась. В следующий раз подготовь блюдо заранее.")
    state_changed.emit()

func close_day() -> void:
    if day_closed:
        return
    var wages = int(staff.get("cook", 0)) * 12 + int(staff.get("server", 0)) * 12 + int(staff.get("host", 0)) * 10
    var room_income = int(upgrades.get("rooms", 0)) * 18
    coins += room_income - wages
    last_report = {
        "day": day, "revenue": int(progress.get("revenue_today", 0)),
        "expenses": int(progress.get("expenses_today", 0)), "wages": wages,
        "rooms": room_income, "profit": int(progress.get("revenue_today", 0)) - wages - int(progress.get("expenses_today", 0)) + room_income,
        "served": int(progress.get("guests_served", 0)), "lost": int(progress.get("guests_lost", 0))
    }
    day_closed = true
    notify("День завершён. Открой журнал, чтобы увидеть финансовый отчёт.")
    save_game()
    state_changed.emit()

func next_day() -> void:
    if not day_closed:
        return
    day += 1
    weekday = (weekday + 1) % 7
    if (day - 1) % 7 == 0 and day > 1:
        season_index = (season_index + 1) % SEASONS.size()
        if season_index == 0:
            year += 1
    weather = WEATHER[randi() % WEATHER.size()]
    time_minutes = 8 * 60
    time_accumulator = 0.0
    day_closed = false
    stamina = max_stamina
    orders.clear()
    active_order_id = -1
    cooking = {"active": false, "recipe": "", "progress": 0.0, "quality": 1.0, "ready": false}
    current_event = {"active": false, "name": "", "remaining": 0.0, "score": 0, "completed_today": false}
    for key in ["guests_served", "guests_lost", "revenue_today", "expenses_today"]:
        progress[key] = 0
    for plot in farm_plots:
        if str(plot.get("crop", "")) != "":
            plot["watered"] = weather == "Дождь"
    notify("День " + str(day) + ", " + WEEKDAYS[weekday] + ". Погода: " + weather + ".")
    save_game()
    state_changed.emit()

func notify(message: String) -> void:
    message_log.push_front(message)
    while message_log.size() > 12:
        message_log.pop_back()
    notification.emit(message)

func save_game() -> void:
    var file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
    if file == null:
        return
    var data = {
        "day": day, "weekday": weekday, "season_index": season_index, "year": year,
        "time_minutes": time_minutes, "weather": weather, "coins": coins, "gems": gems,
        "reputation": reputation, "tavern_level": tavern_level, "tavern_xp": tavern_xp,
        "stamina": stamina, "inventory": inventory, "farm_plots": farm_plots,
        "staff": staff, "upgrades": upgrades, "unlocked_locations": unlocked_locations,
        "unlocked_recipes": unlocked_recipes, "quests": quests, "progress": progress,
        "town_relationships": town_relationships, "current_location": current_location,
        "orders": orders, "order_serial": order_serial, "last_report": last_report,
        "cooking": cooking, "tutorial_flags": tutorial_flags,
        "day_closed": day_closed, "current_event": current_event, "cellar_batches": cellar_batches
    }
    file.store_string(JSON.stringify(data))

func load_game() -> bool:
    if not FileAccess.file_exists(SAVE_PATH):
        return false
    var file = FileAccess.open(SAVE_PATH, FileAccess.READ)
    if file == null:
        return false
    var data = JSON.parse_string(file.get_as_text())
    if typeof(data) != TYPE_DICTIONARY:
        return false
    day = int(data.get("day", day))
    weekday = int(data.get("weekday", weekday))
    season_index = int(data.get("season_index", season_index))
    year = int(data.get("year", year))
    time_minutes = int(data.get("time_minutes", time_minutes))
    weather = str(data.get("weather", weather))
    coins = int(data.get("coins", coins))
    gems = int(data.get("gems", gems))
    reputation = int(data.get("reputation", reputation))
    tavern_level = int(data.get("tavern_level", tavern_level))
    tavern_xp = int(data.get("tavern_xp", tavern_xp))
    stamina = int(data.get("stamina", stamina))
    inventory = data.get("inventory", inventory)
    farm_plots = data.get("farm_plots", farm_plots)
    staff = data.get("staff", staff)
    upgrades = data.get("upgrades", upgrades)
    unlocked_locations = data.get("unlocked_locations", unlocked_locations)
    unlocked_recipes = data.get("unlocked_recipes", unlocked_recipes)
    quests = data.get("quests", quests)
    progress = data.get("progress", progress)
    town_relationships = data.get("town_relationships", town_relationships)
    current_location = str(data.get("current_location", current_location))
    orders = data.get("orders", orders)
    order_serial = int(data.get("order_serial", order_serial))
    last_report = data.get("last_report", last_report)
    cooking = data.get("cooking", cooking)
    tutorial_flags = data.get("tutorial_flags", tutorial_flags)
    day_closed = bool(data.get("day_closed",false))
    current_event = data.get("current_event",current_event)
    cellar_batches = data.get("cellar_batches",cellar_batches)
    _initialise_farm()
    _initialise_quests()
    state_changed.emit()
    return true
