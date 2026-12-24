extends SceneTree

const LiveTavern = preload("res://scripts/live_tavern.gd")
var failures := 0

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var game = LiveTavern.new()
    root.add_child(game)
    await process_frame
    game.set_process(false)

    _check(game.actors.size() == 3, "the cook, waiter and manager are created")
    _check(game._find_free_seat() == 0, "the first guest seat is free")
    _check(ResourceLoader.exists("res://assets/furniture/bar.png"), "modular bar texture exists")
    _check(ResourceLoader.exists("res://assets/furniture/long_table.png"), "modular dining table texture exists")
    _check(ResourceLoader.exists("res://assets/furniture/front_layers/long_table_front.png"), "separate table apron foreground layer exists")
    _check(ResourceLoader.exists("res://assets/flame_sheet.png"), "animated hearth flame is present")
    _check(game.flame.animation == "fire", "fireplace uses its own animated sprite")
    _check(game.cook_actor["sprite"].sprite_frames.has_animation("work"), "cook has a dedicated work animation")

    for seat in range(game.SEATS.size()):
        var path: Array = game._build_path(game.GUEST_ENTRY, game.SEATS[seat])
        _check(not path.is_empty(), "guest route exists to seat " + str(seat + 1))
        _check(_path_avoids_obstacles(game, path), "guest route avoids furniture for seat " + str(seat + 1))
        var waiter_path: Array = game._build_path(game.WAITER_HOME, game.SERVICE_POINTS[seat])
        _check(not waiter_path.is_empty(), "waiter route exists to table " + str(seat + 1))
        _check(_path_avoids_obstacles(game, waiter_path), "waiter route avoids furniture for table " + str(seat + 1))

    var manager_home: Vector2 = game.manager_actor["node"].position
    var cook_home: Vector2 = game.cook_actor["node"].position

    game._spawn_guest()
    _check(game.guests.size() == 1, "a guest is spawned and reserves one seat")
    _check(game._find_free_seat() == 1, "reserved guest seat cannot be double-booked")
    for step in range(120):
        game._process_guests(0.1)
        if str(game.guests[0]["state"]) == "waiting":
            break
    _check(str(game.guests[0]["state"]) == "waiting", "guest walks into the room and sits down")

    var order_id := int(game.guests[0]["order_id"])
    game.orders[0]["recipe"] = "stew"
    game.orders[0]["reward"] = 28
    game._select_guest_order(order_id)
    _check(game.active_order_id == order_id, "tapping a guest selects the correct order")
    _check(str(game.orders[0]["status"]) == "accepted", "guest order is accepted")

    var money_before: int = game.money
    _check(game.inventory.has("meat") and game.inventory.has("potato") and game.inventory.has("carrot"), "initial cooking supplies exist")
    game._start_cooking()
    _check(game.cooking, "cook starts the recipe countdown")
    _check(int(game.inventory["meat"]) == 7, "cooking consumes meat")
    _check(int(game.inventory["potato"]) == 11, "cooking consumes potato")
    _check(int(game.inventory["carrot"]) == 11, "cooking consumes carrot")
    for step in range(100):
        game._process_cooking(0.1)
        if game.cooking_ready:
            break
    _check(game.cooking_ready, "dish finishes cooking")
    _check(str(game.orders[0]["status"]) == "ready", "order status changes to ready")

    game._serve_order()
    _check(str(game.waiter_actor["mode"]) == "deliver", "waiter is sent to the chosen table")
    _check(game.money == money_before, "money is not paid when the dish leaves the kitchen")
    _check(str(game.orders[0]["status"]) == "delivering", "order is marked as being delivered")
    for step in range(220):
        game._process_waiter(0.1)
        var guest_index = game._find_guest(order_id)
        if guest_index >= 0 and str(game.guests[guest_index]["state"]) == "eating":
            break
    var guest_index = game._find_guest(order_id)
    _check(guest_index >= 0 and str(game.guests[guest_index]["state"]) == "eating", "waiter reaches the assigned guest")
    _check(game.money == money_before, "payment still waits until the meal is finished")
    if guest_index >= 0:
        game.guests[guest_index]["timer"] = 0.01
    game._process_guests(0.1)
    _check(game.money > money_before, "payment is granted after the meal")
    _check(str(game.guests[0]["state"]) == "leaving", "guest begins leaving after eating")

    for step in range(150):
        game._process_guests(0.1)
        if game.guests.is_empty():
            break
    _check(game.guests.is_empty(), "guest exits the tavern")
    _check(game._find_free_seat() == 0, "the table is released after guest exit")
    for step in range(220):
        game._process_waiter(0.1)
        if str(game.waiter_actor["mode"]) == "idle":
            break
    _check(str(game.waiter_actor["mode"]) == "idle", "waiter returns to the service station")
    _check(game.manager_actor["node"].position == manager_home, "manager remains at the overview point")
    _check(game.cook_actor["node"].position == cook_home, "cook remains at the kitchen station")

    game.queue_free()
    if failures == 0:
        print("LIVE_TAVERN_SMOKE: PASS")
        quit(0)
    else:
        printerr("LIVE_TAVERN_SMOKE: FAIL (", failures, " failures)")
        quit(1)

func _path_avoids_obstacles(game, path: Array) -> bool:
    for point in path:
        for obstacle in game.OBSTACLES:
            if obstacle.has_point(point):
                return false
    return true

func _check(condition: bool, label: String) -> void:
    if condition:
        print("PASS: ", label)
    else:
        failures += 1
        printerr("FAIL: ", label)
