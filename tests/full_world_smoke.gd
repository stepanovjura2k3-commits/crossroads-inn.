extends SceneTree

const GameRootScript = preload("res://scripts/game_root.gd")
const Content = preload("res://scripts/content_db.gd")

var failures := 0

func _initialize():
    call_deferred("_run")

func _run():
    # Keep tests deterministic and isolated from an existing user save.
    GameState.day = 1
    GameState.weekday = 0
    GameState.season_index = 0
    GameState.time_minutes = 8 * 60
    GameState.day_closed = false
    GameState.coins = 1200
    GameState.gems = 12
    GameState.stamina = 100
    GameState.inventory = {
        "meat":8,"potato":12,"carrot":12,"mushroom":8,"flour":10,
        "berries":10,"herb":8,"water":12,"wheat":8,"wood":20,
        "stone":20,"iron_ore":8,"bait":8,"carrot_seed":6,
        "potato_seed":6,"berry_seed":4
    }
    GameState.farm_plots.clear()
    GameState._initialise_farm()
    GameState.quests.clear()
    GameState._initialise_quests()
    GameState.unlocked_recipes = ["stew","mushroom_soup","bread"]
    GameState.orders.clear()
    GameState.active_order_id = -1
    GameState.cooking = {"active":false,"recipe":"","progress":0.0,"quality":1.0,"ready":false}
    GameState.current_event = {"active":false,"name":"","remaining":0.0,"score":0,"completed_today":false}
    GameState.progress = {
        "guests_served":0,"guests_lost":0,"revenue_today":0,"expenses_today":0,
        "harvested":0,"fish_caught":0,"ore_mined":0,"festival_points":0,
        "people_met":0,"crafted":0,"orders_fulfilled":0
    }

    var game = GameRootScript.new()
    game.set_process(false)
    root.add_child(game)
    await process_frame

    _check(game.actor_list.size() >= 3, "tavern opens with core staff")
    _check(game.world_textures.size() >= 7, "all seven world backdrops load")
    _check(ResourceLoader.exists("res://assets/tavern_foreground.png"), "furniture depth layer is present")
    _check(Content.RECIPES.size() >= 6, "recipe book has six original recipes")
    _check(Content.QUESTS.size() >= 6, "world quest chain is available")

    # Shop / shared inventory.
    var coins_before = GameState.coins
    _check(game.buy_item("carrot_seed",1), "market purchase succeeds")
    _check(GameState.coins == coins_before-5, "market charges the correct amount")
    _check(int(GameState.inventory.get("carrot_seed",0)) == 7, "purchased seed enters shared inventory")

    # Farm planting, growth and harvest.
    game.interact_farm(0)
    _check(str(GameState.farm_plots[0]["crop"]) == "carrot", "seed is planted in the selected plot")
    GameState.farm_plots[0]["growth"] = 100.0
    var carrots_before = int(GameState.inventory.get("carrot",0))
    game.interact_farm(0)
    _check(int(GameState.inventory.get("carrot",0)) == carrots_before+1, "mature crop is harvested into inventory")
    _check(int(GameState.progress.get("harvested",0)) == 1, "harvest advances the farm quest")

    # Fishing mini-game.
    game.fishing["mode"] = "bite"
    var fish_before = int(GameState.inventory.get("fish",0))
    _check(game.reel_fish(), "fish can be reeled in after a bite")
    _check(int(GameState.inventory.get("fish",0)) == fish_before+1 or int(GameState.inventory.get("crystal",0)) > 0, "fish catch adds a resource")
    _check(int(GameState.progress.get("fish_caught",0)) == 1, "catch advances the fishing quest")

    # Mine nodes and tools consume stamina.
    game._reset_mine_nodes()
    var stamina_before = GameState.stamina
    game.mine_node(0)
    _check(GameState.stamina == stamina_before-12, "mining consumes stamina")
    _check(int(GameState.progress.get("ore_mined",0)) > 0, "mining advances the cave quest")

    # Villager relationship / dialogue.
    var relation_before = int(GameState.town_relationships["mara"])
    game.talk_to_npc("mara")
    _check(int(GameState.town_relationships["mara"]) == relation_before+1, "conversation increases neighbour trust")
    _check(int(GameState.progress.get("people_met",0)) == 1, "conversation advances the social quest")

    # Workshop consumes ingredients and produces an item.
    var bait_before = int(GameState.inventory.get("bait",0))
    _check(game.craft_item("bait_bundle"), "workshop recipe can be crafted")
    _check(int(GameState.inventory.get("bait",0)) == bait_before+3, "crafted bait enters inventory")
    _check(int(GameState.progress.get("crafted",0)) == 1, "crafting increments progress")

    # Cellar fermentation occupies a vat and eventually produces a drink.
    game.cellar_batches.clear()
    game.start_brew("ale")
    _check(game.cellar_batches.size() == 3 and bool(game.cellar_batches[0]["active"]), "cellar starts a fermentation batch")
    game.cellar_batches[0]["remaining"] = 0.01
    game._process_cellar(0.1)
    _check(int(GameState.inventory.get("ale",0)) == 1, "finished fermentation adds a drink to inventory")

    # A complete tavern order: accept -> cook -> server delivers -> guest eats -> pays -> leaves.
    var order_id = 777
    GameState.orders = [{
        "id":order_id,"guest":"Smoke Test Guest","recipe":"stew","seat":1,
        "patience":100.0,"status":"waiting_food","reward":30
    }]
    GameState.active_order_id = order_id
    GameState.inventory["meat"] = 5
    GameState.inventory["potato"] = 5
    GameState.inventory["carrot"] = 5
    game.visitor_list = [{
        "id":order_id,"name":"Smoke Test Guest","role":"guest","row":0,
        "position":game.TABLE_SEATS[1],"seat":1,"seat_position":game.TABLE_SEATS[1],
        "path":[],"path_index":0,"state":"waiting_food","walking":false,
        "speed":56.0,"timer":0.0,"phase":0.0,"tint":Color.WHITE
    }]
    game.selected_recipe = "stew"
    _check(game.begin_cooking(), "kitchen starts an order with enough ingredients")
    _check(not GameState.has_items({"meat":1,"potato":1,"carrot":1}), "cooking consumes its ingredients")
    GameState.cooking = {"active":false,"recipe":"stew","progress":8.0,"quality":1.0,"ready":true}
    GameState.add_item("stew",1)
    var money_before = GameState.coins
    _check(game.serve_order(), "waiter accepts delivery assignment")
    _check(GameState.coins == money_before, "payment is not granted at the serve button")
    _check(str(GameState.orders[0]["status"]) == "in_delivery", "order waits for waiter arrival")
    for step in range(900):
        game._process_staff(0.1)
        if str(GameState.orders[0]["status"]) == "eating":
            break
    _check(str(GameState.orders[0]["status"]) == "eating", "waiter reaches the exact guest")
    var guest_index = game._find_visitor(order_id)
    if guest_index >= 0:
        game.visitor_list[guest_index]["timer"] = 0.01
    game._process_visitors(0.1)
    _check(GameState.coins == money_before+30, "payment is recorded after the guest finishes eating")
    _check(int(GameState.progress.get("guests_served",0)) == 1, "served guest advances quest and reputation")
    for step in range(1000):
        game._process_visitors(0.1)
        if game._find_visitor(order_id) < 0:
            break
    _check(game._find_visitor(order_id) < 0, "guest exits and frees the seat")

    # Timed fair and end-of-day finance.
    GameState.start_festival()
    _check(bool(GameState.current_event["active"]), "festival can start with a countdown")
    GameState.add_festival_points(30)
    _check(not bool(GameState.current_event["active"]), "festival ends when the score target is reached")
    _check(GameState.coins > money_before+30, "festival reward is paid")
    GameState.close_day()
    _check(GameState.day_closed, "day can be closed")
    _check(not GameState.last_report.is_empty(), "day report is generated")
    GameState.next_day()
    _check(GameState.day == 2 and not GameState.day_closed, "next day advances the calendar")

    game.queue_free()
    if failures == 0:
        print("FULL_WORLD_SMOKE: PASS")
        quit(0)
    else:
        printerr("FULL_WORLD_SMOKE: FAIL (", failures, " failures)")
        quit(1)

func _check(condition: bool, label: String) -> void:
    if condition:
        print("PASS: ",label)
    else:
        failures += 1
        printerr("FAIL: ",label)
