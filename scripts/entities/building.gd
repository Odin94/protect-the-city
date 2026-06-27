class_name EconomyBuilding
extends Node2D

signal completed(building: EconomyBuilding)
signal destroyed(building: EconomyBuilding)

var definition: BuildingDefinition
var health: float
var construction_progress := 0.0
var is_constructed := false
var repair_remaining := 0.0
var occupied_cells: Array[Vector2i] = []
var sprite: Sprite2D
var game: Node

func setup(p_definition: BuildingDefinition, p_game: Node) -> void:
	definition = p_definition
	game = p_game
	health = definition.max_health
	sprite = Sprite2D.new()
	sprite.texture = load(definition.texture_path)
	sprite.scale = Vector2.ONE * 1.35
	sprite.position.y = -18.0
	sprite.modulate = Color(1, 1, 1, 0.55)
	add_child(sprite)
	add_to_group("economy_buildings")
	queue_redraw()

func _process(delta: float) -> void:
	z_index = int(global_position.y)
	if not game.is_economy_tick_active():
		return
	if not is_constructed:
		construction_progress += delta
		if construction_progress >= definition.build_time:
			is_constructed = true
			sprite.modulate = Color.WHITE
			completed.emit(self)
		queue_redraw()
	elif repair_remaining > 0.0:
		var restored := minf(definition.max_health - health, definition.max_health * delta / 5.0)
		health += restored
		repair_remaining -= delta
		queue_redraw()

func take_damage(amount: float) -> void:
	health = maxf(0.0, health - amount)
	queue_redraw()
	if health <= 0.0:
		destroyed.emit(self)

func begin_repair() -> void:
	repair_remaining = 5.0

func is_dropoff(kind: StringName) -> bool:
	if not is_constructed:
		return false
	return definition.id == &"city_hall" or definition.dropoff_kind == kind

func _draw() -> void:
	_draw_oval(Vector2(0, 24), Vector2(48, 17), Color(0, 0, 0, 0.24))
	if not is_constructed:
		var ratio := clampf(construction_progress / definition.build_time, 0.0, 1.0)
		draw_rect(Rect2(-36, 42, 72, 8), Color(0.07, 0.08, 0.06, 0.85))
		draw_rect(Rect2(-34, 44, 68 * ratio, 4), Color("#e8d38b"))
	if health < definition.max_health:
		var hp_ratio := health / definition.max_health
		draw_rect(Rect2(-34, -51, 68, 7), Color(0.15, 0.05, 0.05, 0.85))
		draw_rect(Rect2(-32, -49, 64 * hp_ratio, 3), Color("#72d572"))

func _draw_oval(center: Vector2, radii: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for index in range(24):
		var angle := TAU * float(index) / 24.0
		points.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	draw_colored_polygon(points, color)
