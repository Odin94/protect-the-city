class_name GameWorld
extends Node2D

const CELL_SIZE := 64.0
const MAP_SIZE := Vector2(48.0, 30.0) * CELL_SIZE

var lanes: Array[PackedVector2Array] = []
var pad_positions: Array[Vector2] = []
var placement_kind: StringName = &""
var placement_rect := Rect2()
var placement_valid := false
var selection_rect := Rect2()
var show_selection := false

func _ready() -> void:
	z_index = -100
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, MAP_SIZE), Color("#6ea54b"))
	for y in range(30):
		for x in range(48):
			var shade := Color(1, 1, 1, 0.025 if (x + y) % 2 == 0 else 0.0)
			draw_rect(Rect2(Vector2(x, y) * CELL_SIZE, Vector2.ONE * CELL_SIZE), shade)
	for lane in lanes:
		draw_polyline(lane, Color("#8a6744"), 74.0, true)
		draw_polyline(lane, Color("#c49a67"), 58.0, true)
		draw_polyline(lane, Color(1, 0.91, 0.72, 0.16), 3.0, true)
	for position in pad_positions:
		draw_circle(position, 38.0, Color(0.12, 0.18, 0.14, 0.72))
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
