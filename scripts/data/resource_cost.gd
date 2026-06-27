class_name ResourceCost
extends Resource

@export var gold: int = 0
@export var wood: int = 0

func _init(p_gold: int = 0, p_wood: int = 0) -> void:
	gold = p_gold
	wood = p_wood

func scaled(multiplier: float) -> ResourceCost:
	return ResourceCost.new(ceili(gold * multiplier), ceili(wood * multiplier))

func as_text() -> String:
	return "%d Gold · %d Wood" % [gold, wood]
