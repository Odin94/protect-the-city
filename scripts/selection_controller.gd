class_name SelectionController
extends RefCounted

var workers: Array[WorkerUnit] = []

func clear() -> void:
	for worker in workers:
		if is_instance_valid(worker):
			worker.set_selected(false)
	workers.clear()

func toggle(worker: WorkerUnit, additive: bool) -> void:
	if not additive:
		clear()
	if worker in workers:
		if additive:
			worker.set_selected(false)
			workers.erase(worker)
	else:
		workers.append(worker)
		worker.set_selected(true)

func select_in_rect(candidates: Array[Node], rect: Rect2) -> void:
	clear()
	for node in candidates:
		var worker := node as WorkerUnit
		if rect.has_point(worker.global_position):
			workers.append(worker)
			worker.set_selected(true)

func command_gather(resource: HarvestResourceNode) -> void:
	for worker in workers:
		worker.command_gather(resource)

func command_move(target: Vector2) -> void:
	var columns := ceili(sqrt(workers.size()))
	for index in range(workers.size()):
		var offset := Vector2(index % columns, index / columns) * 28.0 - Vector2(columns - 1, columns - 1) * 14.0
		workers[index].command_move(target + offset)

func remove(worker: WorkerUnit) -> void:
	workers.erase(worker)
