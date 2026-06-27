class_name ResourceBank
extends RefCounted

signal resources_changed(gold: int, wood: int)

var gold: int
var wood: int

func _init(starting_gold: int = 0, starting_wood: int = 0) -> void:
	gold = starting_gold
	wood = starting_wood

func can_afford(cost: ResourceCost) -> bool:
	return gold >= cost.gold and wood >= cost.wood

func spend(cost: ResourceCost) -> bool:
	if not can_afford(cost):
		return false
	gold -= cost.gold
	wood -= cost.wood
	resources_changed.emit(gold, wood)
	return true

func add(kind: StringName, amount: int) -> void:
	if kind == &"gold":
		gold += amount
	elif kind == &"wood":
		wood += amount
	resources_changed.emit(gold, wood)

func refund(cost: ResourceCost, ratio: float = 1.0) -> void:
	gold += floori(cost.gold * ratio)
	wood += floori(cost.wood * ratio)
	resources_changed.emit(gold, wood)
