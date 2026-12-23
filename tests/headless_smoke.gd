extends SceneTree

const GameScript = preload("res://scripts/game.gd")

var failures := 0

func _initialize():
    call_deferred("_run_tests")

func _run_tests():
    var game = GameScript.new()
    game.set_process(false)
    root.add_child(game)
    await process_frame

    _check(game.staff_actors.size() >= 3, "opening team is created")
    _check(game._choose_free_seat() == 0, "first table is available")
    _check(ResourceLoader.exists("res://assets/tavern_foreground.png"), "separate table foreground layer is present")

    # Every visitor approaches from the open aisle. The final short sit-down
    # motion is separate from pathfinding so guests never path through a table.
    for seat_index in range(3):
        var guest_path: Array = game._guest_path_for_seat(seat_index)
        var waiter_path: Array = game._waiter_path_for_seat(seat_index)
        _check(not guest_path.is_empty(), "guest approach route exists for seat " + str(seat_index))
        _check(game._path_points_are_walkable(guest_path), "guest approach route avoids furniture for seat " + str(seat_index))
        _check(not waiter_path.is_empty(), "waiter service route exists for seat " + str(seat_index))
        _check(game._path_points_are_walkable(waiter_path), "waiter service route avoids furniture for seat " + str(seat_index))

    _check(not game._is_world_position_walkable(Vector2(500, 370)), "table footprint blocks navigation")

    var manager: Dictionary = game._make_staff_actor("host", 0)
    var manager_home: Vector2 = manager["home"]
    game.staff_actors = [manager]
    game._advance_staff_actors(0.5)
    _check(manager["position"] == manager_home, "manager stays at overview station")

    var cook: Dictionary = game._make_staff_actor("cook", 0)
    var cook_home: Vector2 = cook["home"]
    game.staff_actors = [cook]
    game._advance_staff_actors(0.5)
    _check(cook["position"] == cook_home, "cook stays at kitchen station")

    # One full guest and order lifecycle.
    game.visitor_actors.clear()
    game.orders.clear()
    game._spawn_guest_actor(9001, "Smoke test guest", 1, false)
    game.orders.append({
        "id": 9001,
        "guest": "Smoke test guest",
        "recipe": "stew",
        "seat_index": 1,
        "patience": 100.0,
        "status": "waiting_food",
        "delivery_reward": 0,
        "reputation_reward": 0
    })

    for step in range(1600):
        game._advance_guest_actors(0.1)
        var arrival_index = game._find_guest_actor(9001)
        if arrival_index >= 0 and str(game.visitor_actors[arrival_index]["state"]) == "waiting":
            break
    var seated_index = game._find_guest_actor(9001)
    _check(seated_index >= 0, "guest arrives at the tavern")
    if seated_index >= 0:
        _check(str(game.visitor_actors[seated_index]["state"]) == "waiting", "guest finishes sit-down animation")
        _check(game.visitor_actors[seated_index]["position"] == game._table_position(1), "guest occupies the reserved visual seat")

    game.active_order_id = 9001
    game.selected_recipe = "stew"
    game.dish_ready = true
    game.dish_quality = 1.0
    var server: Dictionary = game._make_staff_actor("server", 0)
    game.staff_actors = [server]
    var money_before = game.money
    game._serve_dish()
    _check(server["mode"] == "deliver", "waiter is dispatched to the chosen guest")
    _check(int(server["delivery_guest_id"]) == 9001, "waiter keeps the correct guest id")
    _check(game._path_points_are_walkable(server["path"]), "delivery route stays on walkable floor")
    _check(game.money == money_before, "money is not paid before the guest receives the dish")
    _check(str(game.orders[0]["status"]) == "in_delivery", "order enters delivery state")

    for step in range(800):
        game._advance_staff_actors(0.1)
        if str(game.orders[0]["status"]) == "eating":
            break
    _check(str(game.orders[0]["status"]) == "eating", "waiter reaches guest and starts meal")

    var guest_index = game._find_guest_actor(9001)
    if guest_index >= 0:
        game.visitor_actors[guest_index]["timer"] = 0.01
    game._advance_guest_actors(0.1)
    _check(game.money == money_before + 29, "payment is recorded after the guest finishes eating")
    _check(game.guests_served == 1, "served guest is counted once")

    for step in range(1600):
        game._advance_guest_actors(0.1)
        if game._find_guest_actor(9001) < 0:
            break
    _check(game._find_guest_actor(9001) < 0, "guest exits along the aisle")
    _check(game._choose_free_seat() == 0, "seat is released after guest exits")

    game._end_day()
    _check(not game.is_tavern_open, "day closes after the hall becomes empty")
    _check(int(game.last_day_report.get("served", -1)) == 1, "daily report contains served guests")
    game._start_new_day()
    _check(game.is_tavern_open and game.day == 2, "next day opens and advances the calendar")

    game.queue_free()
    if failures == 0:
        print("HEADLESS_SMOKE: PASS")
        quit(0)
    else:
        printerr("HEADLESS_SMOKE: FAIL (", failures, " failures)")
        quit(1)

func _check(condition: bool, label: String):
    if condition:
        print("PASS: ", label)
    else:
        failures += 1
        printerr("FAIL: ", label)
