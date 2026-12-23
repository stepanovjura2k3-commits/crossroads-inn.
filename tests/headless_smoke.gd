extends SceneTree

const GameScript = preload("res://scripts/game.gd")

var failures := 0

func _initialize():
    call_deferred("_run_tests")

func _run_tests():
    var game = GameScript.new()
    root.add_child(game)
    await process_frame

    _check(game.staff_actors.size() >= 3, "opening staff is created")
    _check(game._choose_free_seat() == 0, "first table is available at start")

    var manager: Dictionary = game._make_staff_actor("host", 0)
    var manager_home: Vector2 = manager["home"]
    game.staff_actors = [manager]
    game._advance_staff_actors(0.5)
    _check(manager["position"] == manager_home, "manager remains at her overview station")

    var cook: Dictionary = game._make_staff_actor("cook", 0)
    var cook_home: Vector2 = cook["home"]
    game.staff_actors = [cook]
    game._advance_staff_actors(0.5)
    _check(cook["position"] == cook_home, "cook remains at the kitchen station")

    game.visitor_actors.clear()
    game._spawn_guest_actor(9001, "Smoke test guest", 1, true)
    _check(game._choose_free_seat() == 0, "an occupied seat is reserved")
    _check(game._find_guest_actor(9001) >= 0, "spawned guest can be found by order id")

    var server: Dictionary = game._make_staff_actor("server", 0)
    game.staff_actors = [server]
    game._dispatch_waiter(9001)
    _check(server["mode"] == "deliver", "waiter is dispatched to the selected guest")
    _check(int(server["delivery_guest_id"]) == 9001, "waiter keeps the correct guest order id")
    _check(not server["path"].is_empty(), "waiter receives a delivery route")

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
