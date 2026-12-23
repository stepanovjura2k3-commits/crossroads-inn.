extends SceneTree

const GameRootScript = preload("res://scripts/game_root.gd")
const Content = preload("res://scripts/content_db.gd")

var failures := 0
var state

func _initialize():
    call_deferred("_run")

func _run():
    state = root.get_node_or_null("GameState")
    if state == null:
        printerr("FAIL: GameState autoload is missing from SceneTree")
        failures += 1
        quit(1)
        return
    print("TEST_STAGE: state-ready")
    # Keep tests deterministic and isolated from an existing user save.
    state.day = 1
    state.weekday = 0
    state.season_index = 0
    state.time_minutes = 8 * 60
    state.day_closed = false
    state.current_location = "tavern"
    state.tavern_level = 1
    state.tavern_xp = 0
    state.reputation = 0
    state.staff = {"cook":1,"server":1,"host":1}
    state.coins = 1200
    state.gems = 12
    state.stamina = 100
    state.inventory = {
        "meat":8,"potato":12,"carrot":12,"mushroom":8,"flour":10,
        "berries":10,"herb":8,"water":12,"wheat":8,"wood":20,
        "stone":20,"iron_ore":8,"bait":8,"carrot_seed":6,
        "potato_seed":6,"berry_seed":4
    }
    state.farm_plots.clear()
    state._initialise_farm()
    state.quests.clear()
    state._initialise_quests()
    state.unlocked_recipes = ["stew","mushroom_soup","bread"]
    state.orders.clear()
    state.active_order_id = -1
    state.cooking = {"active":false,"recipe":"","progress":0.0,"quality":1.0,"ready":false}
    state.current_event = {"active":false,"name":"","remaining":0.0,"score":0,"completed_today":false}
    state.progress = {
        "guests_served":0,"guests_lost":0,"revenue_today":0,"expenses_today":0,
        "harvested":0,"fish_caught":0,"ore_mined":0,"festival_points":0,
        "people_met":0,"crafted":0,"orders_fulfilled":0
    }

    var game = GameRootScript.new()
    game.set_process(false)
    root.add_child(game)
    print("TEST_STAGE: game-root-ready")

    _check(game.actor_list.size() >= 3, "tavern opens with core staff")
    _check(game.world_textures.size() >= 7, "all seven world backdrops load")
    _check(ResourceLoader.exists("res://assets/tavern_foreground.png"), "furniture depth layer is present")
    _check(Content.RECIPES.size() >= 6, "recipe book has six original recipes")
    _check(Content.QUESTS.size() >= 6, "world quest chain is available")

    print("TEST_STAGE: content-loaded")
    # Shop / shared inventory.
    var coins_before = state.coins
    _check(game.buy_item("carrot_seed",1), "market purchase succeeds")
    _check(state.coins == coins_before-5, "market charges the correct amount")
    _check(int(state.inventory.get("carrot_seed",0)) == 7, "purchased seed enters shared inventory")

    print("TEST_STAGE: economy-passed")
    # Farm planting, growth and harvest.
    game.interact_farm(0)
    _check(str(state.farm_plots[0]["crop"]) == "carrot", "seed is planted in the selected plot")
    state.farm_plots[0]["growth"] = 100.0
    var carrots_before = int(state.inventory.get("carrot",0))
    game.interact_farm(0)
    _check(int(state.inventory.get("carrot",0)) == carrots_before+1, "mature crop is harvested into inventory")
    _check(int(state.progress.get("harvested",0)) == 1, "harvest advances the farm quest")

    print("TEST_STAGE: farm-passed")
    # Fishing mini-game.
    game.fishing["mode"] = "bite"
    var fish_before = int(state.inventory.get("fish",0))
    _check(game.reel_fish(), "fish can be reeled in after a bite")
    _check(int(state.inventory.get("fish",0)) == fish_before+1 or int(state.inventory.get("crystal",0)) > 0, "fish catch adds a resource")
    _check(int(state.progress.get("fish_caught",0)) == 1, "catch advances the fishing quest")

    print("TEST_STAGE: fishing-passed")
    state.inventory["fish"] = 2
    var sale_coins_before = state.coins
    _check(game.sell_item("fish",1), "market accepts a fish for sale")
    _check(state.coins == sale_coins_before+6, "selling credits the shared wallet")
    # Mine nodes and tools consume stamina.
    game._reset_mine_nodes()
    var stamina_before = state.stamina
    game.mine_node(0)
    _check(state.stamina == stamina_before-12, "mining consumes stamina")
    _check(int(state.progress.get("ore_mined",0)) > 0, "mining advances the cave quest")

    print("TEST_STAGE: mine-passed")
    state.tavern_level = 2
    game.unlock_recipe("roast")
    _check(state.unlocked_recipes.has("roast"), "new recipe unlocks at tavern level two")
    # Villager relationship / dialogue.
    var relation_before = int(state.town_relationships["mara"])
    game.talk_to_npc("mara")
    _check(int(state.town_relationships["mara"]) == relation_before+1, "conversation increases neighbour trust")
    _check(int(state.progress.get("people_met",0)) == 1, "conversation advances the social quest")

    print("TEST_STAGE: dialogue-passed")
    # Workshop consumes ingredients and produces an item.
    var bait_before = int(state.inventory.get("bait",0))
    _check(game.craft_item("bait_bundle"), "workshop recipe can be crafted")
    _check(int(state.inventory.get("bait",0)) == bait_before+3, "crafted bait enters inventory")
    _check(int(state.progress.get("crafted",0)) == 1, "crafting increments progress")

    print("TEST_STAGE: crafting-passed")
    # Cellar fermentation occupies a vat and eventually produces a drink.
    game.cellar_batches.clear()
    game.start_brew("ale")
    _check(game.cellar_batches.size() == 3 and bool(game.cellar_batches[0]["active"]), "cellar starts a fermentation batch")
    game.cellar_batches[0]["remaining"] = 0.01
    game._process_cellar(0.1)
    _check(int(state.inventory.get("ale",0)) == 1, "finished fermentation adds a drink to inventory")

    print("TEST_STAGE: cellar-passed")
    # A complete tavern order: accept -> cook -> server delivers -> guest eats -> pays -> leaves.
    var order_id = 777
    state.orders = [{
        "id":order_id,"guest":"Smoke Test Guest","recipe":"stew","seat":1,
        "patience":100.0,"status":"waiting_food","reward":30
    }]
    state.active_order_id = order_id
    state.inventory["meat"] = 5
    state.inventory["potato"] = 5
    state.inventory["carrot"] = 5
    game.visitor_list = [{
        "id":order_id,"name":"Smoke Test Guest","role":"guest","row":0,
        "position":game.TABLE_SEATS[1],"seat":1,"seat_position":game.TABLE_SEATS[1],
        "path":[],"path_index":0,"state":"waiting_food","walking":false,
        "speed":56.0,"timer":0.0,"phase":0.0,"tint":Color.WHITE
    }]
    game.selected_recipe = "stew"
    var meat_before = int(state.inventory.get("meat",0))
    var potato_before = int(state.inventory.get("potato",0))
    var carrot_before = int(state.inventory.get("carrot",0))
    _check(game.begin_cooking(), "kitchen starts an order with enough ingredients")
    _check(int(state.inventory.get("meat",0)) == meat_before-1, "cooking consumes one meat")
    _check(int(state.inventory.get("potato",0)) == potato_before-1, "cooking consumes one potato")
    _check(int(state.inventory.get("carrot",0)) == carrot_before-1, "cooking consumes one carrot")
    state.cooking = {"active":false,"recipe":"stew","progress":8.0,"quality":1.0,"ready":true}
    state.add_item("stew",1)
    var money_before = state.coins
    _check(game.serve_order(), "waiter accepts delivery assignment")
    _check(state.coins == money_before, "payment is not granted at the serve button")
    _check(str(state.orders[0]["status"]) == "in_delivery", "order waits for waiter arrival")
    for step in range(900):
        game._process_staff(0.1)
        if str(state.orders[0]["status"]) == "eating":
            break
    _check(str(state.orders[0]["status"]) == "eating", "waiter reaches the exact guest")
    var guest_index = game._find_visitor(order_id)
    if guest_index >= 0:
        game.visitor_list[guest_index]["timer"] = 0.01
    game._process_visitors(0.1)
    _check(state.coins == money_before+30, "payment is recorded after the guest finishes eating")
    _check(int(state.progress.get("guests_served",0)) == 1, "served guest advances quest and reputation")
    for step in range(1000):
        game._process_visitors(0.1)
        if game._find_visitor(order_id) < 0:
            break
    _check(game._find_visitor(order_id) < 0, "guest exits and frees the seat")

    print("TEST_STAGE: tavern-loop-passed")
    # Timed fair and end-of-day finance.
    state.start_festival()
    _check(bool(state.current_event["active"]), "festival can start with a countdown")
    state.add_festival_points(30)
    _check(not bool(state.current_event["active"]), "festival ends when the score target is reached")
    _check(state.coins > money_before+30, "festival reward is paid")
    state.close_day()
    _check(state.day_closed, "day can be closed")
    _check(not state.last_report.is_empty(), "day report is generated")
    state.next_day()
    _check(state.day == 2 and not state.day_closed, "next day advances the calendar")

    print("TEST_STAGE: world-economy-passed")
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
