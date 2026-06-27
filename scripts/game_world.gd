class_name GameWorld
extends Node2D

const CELL_SIZE := 64.0
const MAP_CELLS := Vector2i(40, 24)
const MAP_SIZE := Vector2(MAP_CELLS) * CELL_SIZE

var lanes: Array[PackedVector2Array] = []
var pad_positions: Array[Vector2] = []
var mountain_cells: Array[Vector2i] = [
	Vector2i(1, 2), Vector2i(11, 1), Vector2i(19, 2), Vector2i(37, 2),
	Vector2i(38, 8), Vector2i(38, 14), Vector2i(2, 21), Vector2i(13, 22),
	Vector2i(24, 22),
]
var placement_kind: StringName = &""
var placement_rect := Rect2()
var placement_valid := false
var selection_rect := Rect2()
var show_selection := false

func _ready() -> void:
	z_index = -100
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, MAP_SIZE), Color("#3f6546"))
	draw_rect(Rect2(Vector2(12, 12), MAP_SIZE - Vector2(24, 24)), Color("#7ca653"))
	for y in range(MAP_CELLS.y):
		for x in range(MAP_CELLS.x):
			var shade := Color(1, 1, 1, 0.035 if (x + y) % 2 == 0 else 0.0)
			draw_rect(Rect2(Vector2(x, y) * CELL_SIZE, Vector2.ONE * CELL_SIZE), shade)
	for lane in lanes:
		draw_polyline(lane, Color("#344b3b"), 166.0, true)
		draw_polyline(lane, Color("#62694f"), 148.0, true)
		draw_polyline(lane, Color("#92936b"), 130.0, true)
		draw_polyline(lane, Color("#8a6744"), 116.0, true)
		draw_polyline(lane, Color("#c49a67"), 100.0, true)
		draw_polyline(lane, Color(1, 0.91, 0.72, 0.16), 3.0, true)
	for cell in mountain_cells:
		_draw_mountain(cell_to_world(cell))
	for position in pad_positions:
		draw_circle(position, 42.0, Color(0.12, 0.18, 0.14, 0.78))
		draw_arc(position, 31.0, 0.0, TAU, 32, Color("#e5c778"), 4.0, true)
		draw_circle(position, 5.0, Color("#e5c778"))
	if placement_kind != &"":
		var color := Color(0.2, 0.9, 0.35, 0.35) if placement_valid else Color(0.95, 0.2, 0.2, 0.35)
		draw_rect(placement_rect, color)
		draw_rect(placement_rect, color.lightened(0.3), false, 3.0)
	if show_selection:
		draw_rect(selection_rect, Color(0.3, 0.75, 1.0, 0.16))
		draw_rect(selection_rect, Color(0.45, 0.85, 1.0, 0.9), false, 2.0)

func point_near_road(point: Vector2, clearance: float = 72.0) -> bool:
	for lane in lanes:
		for index in range(lane.size() - 1):
			if Geometry2D.get_closest_point_to_segment(point, lane[index], lane[index + 1]).distance_to(point) < clearance:
				return true
	return false

func point_near_mountain(point: Vector2, clearance: float = 82.0) -> bool:
	for cell in mountain_cells:
		if point.distance_to(cell_to_world(cell)) < clearance:
			return true
	return false

func cell_to_world(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2.ONE * 0.5) * CELL_SIZE

func _draw_mountain(position: Vector2) -> void:
	var shadow := PackedVector2Array([
		position + Vector2(-48, 34), position + Vector2(10, -52), position + Vector2(56, 34),
	])
	draw_colored_polygon(shadow, Color("#405844"))
	var back := PackedVector2Array([
		position + Vector2(-42, 26), position + Vector2(4, -60), position + Vector2(49, 26),
	])
	draw_colored_polygon(back, Color("#70745d"))
	var face := PackedVector2Array([
		position + Vector2(-35, 22), position + Vector2(4, -46), position + Vector2(22, 22),
	])
	draw_colored_polygon(face, Color("#9b9875"))
	var snow := PackedVector2Array([
		position + Vector2(-8, -24), position + Vector2(4, -46), position + Vector2(15, -24), position + Vector2(5, -30),
	])
	draw_colored_polygon(snow, Color("#d7d2b2"))
