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
	enemies[&"grunt"] = _enemy(&"grunt", "Grunt", 80.0, 65.0, 0.0, 10, 15.0, 7)
	enemies[&"runner"] = _enemy(&"runner", "Runner", 45.0, 110.0, 0.0, 9, 10.0, 10)
	enemies[&"raider"] = _enemy(&"raider", "Raider", 110.0, 80.0, 0.05, 15, 18.0, 8, true)
	enemies[&"brute"] = _enemy(&"brute", "Armored Brute", 280.0, 45.0, 0.35, 30, 35.0, 9, false, 1.15)
	enemies[&"boss"] = _enemy(&"boss", "Warlord", 2500.0, 35.0, 0.2, 200, 80.0, 11, false, 1.65)

func _wave(number: int, contents: Dictionary[StringName, int], interval: float = 0.8) -> WaveDefinition:
	var item := WaveDefinition.new()
	item.wave_number = number
	item.enemies = contents
	item.spawn_interval = interval
	return item

func _create_waves() -> void:
	waves = [
		_wave(1, {&"grunt": 12}, 0.9),
		_wave(2, {&"grunt": 20}, 0.8),
		_wave(3, {&"runner": 12, &"grunt": 8}, 0.72),
		_wave(4, {&"raider": 8, &"grunt": 12}, 0.8),
		_wave(5, {&"brute": 6, &"grunt": 16}, 0.85),
		_wave(6, {&"runner": 16, &"brute": 8}, 0.68),
		_wave(7, {&"raider": 12, &"grunt": 18}, 0.7),
		_wave(8, {&"brute": 12, &"runner": 18}, 0.7),
		_wave(9, {&"brute": 10, &"raider": 12, &"grunt": 20}, 0.62),
		_wave(10, {&"boss": 1, &"brute": 12, &"runner": 16, &"raider": 8}, 0.7),
	]
