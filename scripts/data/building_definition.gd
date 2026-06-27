class_name BuildingDefinition
extends Resource

@export var id: StringName
@export var display_name: String
@export var cost: ResourceCost
@export var build_time: float = 8.0
@export var max_health: float = 400.0
@export var footprint: Vector2i = Vector2i(2, 2)
@export var worker_cap_bonus: int = 0
@export var dropoff_kind: StringName
@export var gather_bonus: float = 0.0
@export var texture_path: String
