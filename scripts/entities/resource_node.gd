class_name HarvestResourceNode
extends Node2D

signal depleted(node: HarvestResourceNode)

var resource_kind: StringName
var amount: int
var max_amount: int
var radius: float = 30.0
var sprite: Sprite2D

func setup(kind: StringName, starting_amount: int, texture: Texture2D) -> void:
	resource_kind = kind
	amount = starting_amount
	max_amount = starting_amount
	sprite = Sprite2D.new()
	sprite.texture = texture
	sprite.scale = Vector2.ONE * (1.1 if kind == &"wood" else 1.35)
	sprite.position.y = -10.0
	add_child(sprite)
	add_to_group("resource_nodes")
	queue_redraw()

func harvest(requested: int) -> int:
	var taken := mini(requested, amount)
	amount -= taken
	if amount <= 0:
		depleted.emit(self)
		if sprite:
			sprite.modulate = Color(0.5, 0.5, 0.5, 0.55)
	queue_redraw()
	return taken

func is_available() -> bool:
	return amount > 0

func _draw() -> void:
	_draw_oval(Vector2(0, 18), Vector2(28, 11), Color(0, 0, 0, 0.2))
	if amount > 0:
		var ratio := float(amount) / float(max_amount)
		draw_rect(Rect2(-24, 30, 48, 5), Color(0.08, 0.12, 0.08, 0.8))
		draw_rect(Rect2(-23, 31, 46 * ratio, 3), Color("#e4bd4b") if resource_kind == &"gold" else Color("#7cc957"))

func _draw_oval(center: Vector2, radii: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for index in range(24):
		var angle := TAU * float(index) / 24.0
		points.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	draw_colored_polygon(points, color)
