class_name WaveDirector
extends RefCounted

signal wave_prepared(total_enemies: int)
signal enemies_remaining_changed(remaining: int)

var queue: Array[StringName] = []
var active_count := 0

func prepare(definition: WaveDefinition) -> void:
	queue.clear()
	active_count = 0
	for kind in definition.enemies:
		for _index in range(definition.enemies[kind]):
			queue.append(kind)
	queue.shuffle()
	if definition.enemies.has(&"boss"):
		queue.erase(&"boss")
		queue.push_front(&"boss")
	wave_prepared.emit(queue.size())
	enemies_remaining_changed.emit(remaining())

func has_pending_spawn() -> bool:
	return not queue.is_empty()

func pop_next() -> StringName:
	return queue.pop_front()

func enemy_spawned() -> void:
	active_count += 1
	enemies_remaining_changed.emit(remaining())

func enemy_defeated() -> void:
	active_count = maxi(0, active_count - 1)
	enemies_remaining_changed.emit(remaining())

func remaining() -> int:
	return active_count + queue.size()

func is_cleared() -> bool:
	return queue.is_empty() and active_count <= 0
