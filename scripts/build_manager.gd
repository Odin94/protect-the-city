class_name BuildManager
extends RefCounted

var astar: AStarGrid2D
var world: GameWorld
var pad_positions: Array[Vector2]

func _init(p_astar: AStarGrid2D, p_world: GameWorld, p_pad_positions: Array[Vector2]) -> void:
	astar = p_astar
	world = p_world
	pad_positions = p_pad_positions

func can_place(cell: Vector2i, definition: BuildingDefinition) -> bool:
	for y in range(definition.footprint.y):
		for x in range(definition.footprint.x):
			var current := cell + Vector2i(x, y)
			if not astar.region.has_point(current) or astar.is_point_solid(current):
				return false
	var center := (Vector2(cell) + Vector2(definition.footprint) * 0.5) * GameWorld.CELL_SIZE
	if world.point_near_road(center, 132.0) or world.point_near_mountain(center):
		return false
	for pad_position in pad_positions:
		if center.distance_to(pad_position) < 115.0:
			return false
	return true

func occupy(building: EconomyBuilding, top_left: Vector2i) -> void:
	for y in range(building.definition.footprint.y):
		for x in range(building.definition.footprint.x):
			var cell := top_left + Vector2i(x, y)
			building.occupied_cells.append(cell)
			astar.set_point_solid(cell, true)

func release(building: EconomyBuilding) -> void:
	for cell in building.occupied_cells:
		if astar.region.has_point(cell):
			astar.set_point_solid(cell, false)

func repair_cost(building: EconomyBuilding) -> ResourceCost:
	var missing_ratio := 1.0 - building.health / building.definition.max_health
	return building.definition.cost.scaled(maxf(0.1, missing_ratio * 0.5))
