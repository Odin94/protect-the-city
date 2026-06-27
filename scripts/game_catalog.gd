class_name GameCatalog
extends RefCounted

var buildings: Dictionary[StringName, BuildingDefinition] = {}
var towers: Dictionary[StringName, TowerDefinition] = {}
var enemies: Dictionary[StringName, EnemyDefinition] = {}
var waves: Array[WaveDefinition] = []

func _init() -> void:
	_create_buildings()
	_create_towers()
	_create_enemies()
	_create_waves()

func _building(
	id: StringName,
	name: String,
	gold: int,
	wood: int,
	time: float,
	health: float,
	texture_number: int,
	cap_bonus: int = 0,
	dropoff: StringName = &"",
	gather_bonus: float = 0.0,
	footprint: Vector2i = Vector2i(2, 2)
) -> BuildingDefinition:
	var item := BuildingDefinition.new()
	item.id = id
	item.display_name = name
	item.cost = ResourceCost.new(gold, wood)
	item.build_time = time
	item.max_health = health
	item.texture_path = "res://assets/kenney/medieval/structures/medievalStructure_%02d.png" % texture_number
	item.worker_cap_bonus = cap_bonus
	item.dropoff_kind = dropoff
	item.gather_bonus = gather_bonus
	item.footprint = footprint
	return item

func _create_buildings() -> void:
	buildings[&"city_hall"] = _building(&"city_hall", "City Hall", 0, 0, 0.0, 1000.0, 2, 0, &"", 0.0, Vector2i(3, 3))
	buildings[&"house"] = _building(&"house", "House", 30, 80, 8.0, 300.0, 17, 3)
	buildings[&"lumber_camp"] = _building(&"lumber_camp", "Lumber Camp", 50, 60, 8.0, 400.0, 20, 0, &"wood", 0.15)
	buildings[&"mining_camp"] = _building(&"mining_camp", "Mining Camp", 70, 50, 10.0, 500.0, 16, 0, &"gold", 0.15)

func _tower(
	id: StringName,
	name: String,
	gold: int,
	wood: int,
	damage: float,
	interval: float,
	range_value: float,
	texture_number: int,
	color: Color,
	pierce: float = 0.0,
	splash: float = 0.0
) -> TowerDefinition:
	var item := TowerDefinition.new()
	item.id = id
	item.display_name = name
	item.cost = ResourceCost.new(gold, wood)
	item.damage = damage
	item.attack_interval = interval
	item.attack_range = range_value
	item.texture_path = "res://assets/kenney/medieval/structures/medievalStructure_%02d.png" % texture_number
	item.projectile_color = color
	item.armor_pierce = pierce
	item.splash_radius = splash
	return item

func _create_towers() -> void:
	towers[&"archer"] = _tower(&"archer", "Archer Tower", 70, 40, 38.0, 0.24, 440.0, 1, Color("#f4d35e"))
	towers[&"ballista"] = _tower(&"ballista", "Ballista Tower", 110, 70, 150.0, 0.65, 520.0, 5, Color("#8fd3ff"), 0.75)
	towers[&"bombard"] = _tower(&"bombard", "Bombard Tower", 130, 90, 110.0, 0.80, 420.0, 12, Color("#ff8b5c"), 0.0, 120.0)

func _enemy(
	id: StringName,
	name: String,
	hp: float,
	speed: float,
	armor: float,
	bounty: int,
	damage: float,
	texture_number: int,
	raider: bool = false,
	scale_factor: float = 1.0
) -> EnemyDefinition:
	var item := EnemyDefinition.new()
	item.id = id
	item.display_name = name
	item.max_health = hp
	item.speed = speed
	item.armor = armor
	item.bounty = bounty
	item.attack_damage = damage
	item.texture_path = "res://assets/kenney/medieval/units/medievalUnit_%02d.png" % texture_number
	item.is_raider = raider
	item.scale_factor = scale_factor
	return item

func _create_enemies() -> void:
	enemies[&"grunt"] = _enemy(&"grunt", "Grunt", 95.0, 105.0, 0.0, 5, 12.0, 7)
	enemies[&"runner"] = _enemy(&"runner", "Runner", 55.0, 170.0, 0.0, 4, 8.0, 10)
	enemies[&"raider"] = _enemy(&"raider", "Raider", 130.0, 130.0, 0.05, 8, 15.0, 8, true)
	enemies[&"brute"] = _enemy(&"brute", "Armored Brute", 340.0, 75.0, 0.35, 16, 30.0, 9, false, 1.15)
	enemies[&"boss"] = _enemy(&"boss", "Warlord", 4000.0, 55.0, 0.2, 200, 70.0, 11, false, 1.65)

func _wave(number: int, contents: Dictionary[StringName, int], interval: float = 0.8) -> WaveDefinition:
	var item := WaveDefinition.new()
	item.wave_number = number
	item.enemies = contents
	item.spawn_interval = interval
	return item

func _create_waves() -> void:
	waves = [
		_wave(1, {&"grunt": 30}, 0.28),
		_wave(2, {&"grunt": 45}, 0.24),
		_wave(3, {&"runner": 35, &"grunt": 25}, 0.20),
		_wave(4, {&"raider": 20, &"grunt": 40}, 0.22),
		_wave(5, {&"brute": 15, &"grunt": 50}, 0.23),
		_wave(6, {&"runner": 50, &"brute": 20}, 0.18),
		_wave(7, {&"raider": 30, &"grunt": 55}, 0.18),
		_wave(8, {&"brute": 30, &"runner": 55}, 0.17),
		_wave(9, {&"brute": 28, &"raider": 35, &"grunt": 60}, 0.15),
		_wave(10, {&"boss": 1, &"brute": 30, &"runner": 60, &"raider": 30}, 0.15),
	]
