extends SceneTree

var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("TEST FAILED: %s" % message)

func _run() -> void:
	print("Protect the City: running headless tests")
	_test_resource_bank()
	_test_catalog()
	await _test_game_integration()
	print("Protect the City: %d checks, %d failures" % [checks, failures])
	quit(failures)

func _test_resource_bank() -> void:
	var bank := ResourceBank.new(100, 50)
	var affordable := ResourceCost.new(75, 40)
	_check(bank.can_afford(affordable), "resource bank recognizes an affordable cost")
	_check(bank.spend(affordable), "resource bank spends an affordable cost")
	_check(bank.gold == 25 and bank.wood == 10, "spend deducts both resources")
	_check(not bank.spend(ResourceCost.new(30, 0)), "resource bank rejects overspending")
	bank.add(&"gold", 5)
	bank.refund(ResourceCost.new(10, 10), 0.5)
	_check(bank.gold == 35 and bank.wood == 15, "add and partial refund update balances")

func _test_catalog() -> void:
	var catalog := GameCatalog.new()
	_check(catalog.buildings.size() == 4, "catalog has the city and three economic buildings")
	_check(catalog.towers.size() == 3, "catalog has all three tower roles")
	_check(catalog.enemies.size() == 5, "catalog has four enemies and the boss")
	_check(catalog.waves.size() == 10, "catalog contains ten waves")
	_check(catalog.waves[9].enemies.has(&"boss"), "the final wave contains the boss")
	_check(catalog.towers[&"ballista"].armor_pierce > 0.0, "ballista has armor piercing")
	_check(catalog.towers[&"bombard"].splash_radius > 0.0, "bombard has splash damage")
	_check(catalog.towers[&"archer"].attack_range >= 400.0, "tower ranges support the wider battlefield")
	_check(catalog.towers[&"archer"].attack_interval <= 0.25, "archer attack speed supports large waves")
	_check(catalog.enemies[&"grunt"].speed >= 100.0, "baseline enemies move at swarm speed")
	_check(catalog.waves[0].enemies[&"grunt"] >= 30, "the first wave establishes a crowd immediately")
	_check(catalog.waves[9].enemies.values().reduce(func(total: int, count: int) -> int: return total + count, 0) >= 120, "the final wave is a large swarm")

func _test_game_integration() -> void:
	var scene: PackedScene = load("res://main.tscn")
	var game := scene.instantiate()
	root.add_child(game)
	await process_frame
	game.start_game()
	await process_frame
	await process_frame

	_check(game.game_active, "starting from the menu creates a game session")
	_check(game.lanes.size() == 3, "the map has three enemy lanes")
	_check(game.pad_positions.size() == 12, "the map has twelve defense pads")
	_check(game.GRID_SIZE == Vector2i(40, 24), "the first map uses the smaller forty by twenty-four grid")
	_check(game.world.mountain_cells.size() >= 8, "the path valleys are surrounded by mountain features")
	_check(get_nodes_in_group("workers").size() == 2, "a run starts with two workers")
	_check(get_nodes_in_group("resource_nodes").size() == 17, "the map has three tree clusters and two mines")
	_check(game.bank.gold == 250 and game.bank.wood == 200, "starting resources match the design")
	_check(game.camera.zoom.x > 1.0, "the first map starts with a closer camera")
	var camera_before_pan: Vector2 = game.camera.position
	var pan_event := InputEventPanGesture.new()
	pan_event.delta = Vector2(-2.0, -1.0)
	game._unhandled_input(pan_event)
	_check(game.camera.position != camera_before_pan, "two-finger pan gestures move the strategy camera")

	var path: PackedVector2Array = game.get_worker_path(Vector2(2500, 1650), Vector2(1400, 1500))
	_check(not path.is_empty(), "worker pathfinding crosses the map")

	var worker: WorkerUnit = get_nodes_in_group("workers")[0]
	var tree: HarvestResourceNode
	for node in get_nodes_in_group("resource_nodes"):
		if node.resource_kind == &"wood":
			tree = node
			break
	worker.command_gather(tree)
	_check(worker.state == WorkerUnit.State.TO_RESOURCE, "gather command enters the worker gathering state machine")
	var worker_position := worker.global_position
	worker._physics_process(1.0)
	_check(worker.global_position == worker_position, "workers hold queued orders outside active waves")
	var wood_before: int = game.bank.wood
	worker.cargo_kind = &"wood"
	worker.cargo_amount = 20
	game.deposit_worker_cargo(worker)
	_check(game.bank.wood == wood_before + 20 and game.stats[&"wood_gathered"] == 20, "worker deposits update resources and run analytics")
	var expendable_tree: HarvestResourceNode = get_nodes_in_group("resource_nodes")[1]
	expendable_tree.harvest(expendable_tree.amount)
	_check(not expendable_tree.is_available(), "resource nodes become depleted")

	game.bank.add(&"gold", 1000)
	game.bank.add(&"wood", 1000)
	game.selected_pad = 0
	game._build_tower(&"archer")
	await process_frame
	_check(get_nodes_in_group("towers").size() == 1, "building on a defense pad creates a tower")
	var tower: DefenseTower = get_nodes_in_group("towers")[0]
	game.selected_pad = 0
	game._upgrade_selected_tower()
	_check(tower.level == 2, "tower upgrades consume resources and increase level")
	game._spawn_enemy(&"grunt")
	game._spawn_enemy(&"grunt")
	var farther_enemy: EnemyUnit = get_nodes_in_group("enemies")[0]
	var closer_enemy: EnemyUnit = get_nodes_in_group("enemies")[1]
	var toward_base := tower.global_position.direction_to(game.city.global_position)
	farther_enemy.global_position = tower.global_position - toward_base * 150.0
	closer_enemy.global_position = tower.global_position + toward_base * 150.0
	var farther_health := farther_enemy.health
	var closer_health := closer_enemy.health
	tower.attack_timer = 0.0
	tower._process(0.1)
	_check(closer_enemy.health < closer_health and farther_enemy.health == farther_health, "towers focus the in-range enemy closest to the city")
	farther_enemy.global_position = closer_enemy.global_position
	var stacked_position := farther_enemy.global_position
	farther_enemy._apply_swarm_separation(0.5)
	_check(farther_enemy.global_position != stacked_position, "overlapping enemies softly push apart")

	var valid_cell := Vector2i(-1, -1)
	for y in range(2, 28):
		for x in range(2, 46):
			var candidate := Vector2i(x, y)
			if game.can_place_building(candidate, game.catalog.buildings[&"house"]):
				valid_cell = candidate
				break
		if valid_cell.x >= 0:
			break
	_check(valid_cell.x >= 0, "the map contains valid economy-building ground")
	if valid_cell.x >= 0:
		game.placement_kind = &"house"
		game.placement_cell = valid_cell
		game._try_place_building()
		await process_frame
		_check(get_nodes_in_group("economy_buildings").size() == 2, "free-grid placement creates an economic building")
		var house: EconomyBuilding = get_nodes_in_group("economy_buildings")[1]
		house.is_constructed = true
		house.take_damage(100.0)
		game.selected_building = house
		game._repair_selected_building()
		_check(house.repair_remaining > 0.0, "damaged economy buildings can begin paid automatic repairs")

	game._spawn_enemy(&"raider")
	await process_frame
	_check(get_nodes_in_group("enemies").size() == 3, "wave spawning creates enemies")
	var raider: EnemyUnit = get_nodes_in_group("enemies")[2]
	raider.global_position = get_nodes_in_group("workers")[0].global_position + Vector2(180, 0)
	var raider_target: Node = game.find_raider_target(raider.global_position)
	_check(raider_target != null, "raiders can acquire a vulnerable economy target")

	var victim: WorkerUnit = get_nodes_in_group("workers")[1]
	victim.take_damage(999.0)
	await process_frame
	_check(get_nodes_in_group("workers").size() == 1 and game.stats[&"workers_lost"] == 1, "worker death removes the unit and updates analytics")
	game._train_worker()
	game.training_remaining = 0.01
	game.state = game.SessionState.WAVE
	game._process(0.02)
	await process_frame
	_check(get_nodes_in_group("workers").size() == 2, "city hall training replaces a lost worker")
	game.state = game.SessionState.TUTORIAL

	game.toggle_tactical_pause()
	_check(paused, "tactical pause stops the simulation tree")
	game.toggle_tactical_pause()
	_check(not paused, "tactical pause resumes the simulation tree")

	game.damage_city(1000.0)
	_check(game.state == game.SessionState.DEFEAT and paused, "destroying the city produces defeat")
	game.start_game()
	await process_frame
	await process_frame
	_check(game.city_health == game.MAX_CITY_HEALTH and not paused, "restarting after defeat restores the city and simulation")

	game.current_wave = 10
	game.wave_director.queue.clear()
	game.wave_director.active_count = 0
	game.state = game.SessionState.WAVE
	game._process_wave(0.1)
	_check(game.state == game.SessionState.VICTORY, "clearing the tenth wave produces victory")
	game.start_game()
	await process_frame
	_check(game.current_wave == 0 and get_nodes_in_group("workers").size() == 2, "restarting resets wave state and workers")
	for player in game.sfx_players:
		player.stop()
		player.stream = null
	game.queue_free()
	await process_frame
	await process_frame
