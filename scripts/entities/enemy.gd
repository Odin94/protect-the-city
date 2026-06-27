class_name EnemyUnit
extends Node2D

signal died(enemy: EnemyUnit, bounty: int)
signal reached_city(enemy: EnemyUnit)

enum State { PATHING, DIVERTING, ATTACKING, DEAD }

var game: Node
var definition: EnemyDefinition
var health: float
var state := State.PATHING
var lane_path: PackedVector2Array
var lane_index := 1
var nav_path: PackedVector2Array = []
var nav_index := 0
var attack_target: Node
var attack_timer := 0.0
var retarget_timer := 0.0
var sprite: Sprite2D
var progress := 0.0
var lane_offset := 0.0

func setup(p_game: Node, p_definition: EnemyDefinition, path: PackedVector2Array) -> void:
	game = p_game
	definition = p_definition
	lane_path = path
	var first_direction := (lane_path[1] - lane_path[0]).normalized()
	var perpendicular := Vector2(-first_direction.y, first_direction.x)
	lane_offset = randf_range(-40.0, 40.0)
	global_position = lane_path[0] + perpendicular * lane_offset + first_direction * randf_range(-24.0, 10.0)
	health = definition.max_health
	sprite = Sprite2D.new()
	sprite.texture = load(definition.texture_path)
	sprite.scale = Vector2.ONE * definition.scale_factor
	sprite.position.y = -10.0 * definition.scale_factor
	add_child(sprite)
	add_to_group("enemies")
	queue_redraw()

func _process(delta: float) -> void:
	z_index = int(global_position.y)
	attack_timer -= delta
	retarget_timer -= delta
	if definition.is_raider and retarget_timer <= 0.0 and state != State.ATTACKING:
		retarget_timer = 1.0
		var target: Node = game.find_raider_target(global_position)
		if target:
			attack_target = target
			nav_path = game.get_worker_path(global_position, game.get_approach_point(target.global_position))
			nav_index = 0
			state = State.DIVERTING
	match state:
		State.PATHING:
			_follow_lane(delta)
		State.DIVERTING:
			_follow_diversion(delta)
		State.ATTACKING:
			_attack(delta)
	if state != State.DEAD:
		_apply_swarm_separation(delta)
	queue_redraw()

func _follow_lane(delta: float) -> void:
	if lane_index >= lane_path.size():
		attack_target = game.get_city()
		state = State.ATTACKING
		reached_city.emit(self)
		return
	var target := _offset_lane_target(lane_index)
	var offset := target - global_position
	if offset.length() < 8.0:
		lane_index += 1
		progress = float(lane_index) / float(lane_path.size())
		return
	var motion := offset.normalized() * definition.speed * delta
	global_position += motion
	sprite.flip_h = motion.x < 0.0

func _offset_lane_target(index: int) -> Vector2:
	var previous_index := maxi(0, index - 1)
	var direction := (lane_path[index] - lane_path[previous_index]).normalized()
	if direction == Vector2.ZERO and index + 1 < lane_path.size():
		direction = (lane_path[index + 1] - lane_path[index]).normalized()
	return lane_path[index] + Vector2(-direction.y, direction.x) * lane_offset

func _apply_swarm_separation(delta: float) -> void:
	var push := Vector2.ZERO
	var neighbor_count := 0
	var desired_spacing := 24.0 * definition.scale_factor
	for node in get_tree().get_nodes_in_group("enemies"):
		var other := node as EnemyUnit
		if other == self or not is_instance_valid(other) or other.state == State.DEAD:
			continue
		var offset := global_position - other.global_position
		var distance_squared := offset.length_squared()
		var combined_spacing := desired_spacing + 12.0 * other.definition.scale_factor
		if distance_squared >= combined_spacing * combined_spacing:
			continue
		var distance := sqrt(maxf(distance_squared, 0.001))
		var direction := offset / distance
		if distance_squared < 0.01:
			var angle := float(get_instance_id() % 360) * PI / 180.0
			direction = Vector2.from_angle(angle)
		push += direction * (1.0 - distance / combined_spacing)
		neighbor_count += 1
	if neighbor_count > 0:
		push /= float(neighbor_count)
		global_position += push.limit_length(definition.speed * 0.42) * definition.speed * 0.42 * delta

func _follow_diversion(delta: float) -> void:
	if not is_instance_valid(attack_target):
		attack_target = null
		state = State.PATHING
		return
	if global_position.distance_to(attack_target.global_position) < 54.0:
		state = State.ATTACKING
		return
	if nav_index >= nav_path.size():
		nav_path = game.get_worker_path(global_position, game.get_approach_point(attack_target.global_position))
		nav_index = 0
		if nav_path.is_empty():
			state = State.PATHING
		return
	var offset := nav_path[nav_index] - global_position
	if offset.length() < 8.0:
		nav_index += 1
		return
	var motion := offset.normalized() * definition.speed * delta
	global_position += motion
	sprite.flip_h = motion.x < 0.0

func _attack(_delta: float) -> void:
	if not is_instance_valid(attack_target):
		attack_target = null
		state = State.PATHING
		return
	if attack_target != game.get_city() and global_position.distance_to(attack_target.global_position) > 75.0:
		state = State.DIVERTING
		return
	if attack_timer <= 0.0:
		attack_timer = definition.attack_interval
		if attack_target == game.get_city():
			game.damage_city(definition.attack_damage)
		elif attack_target.has_method("take_damage"):
			attack_target.take_damage(definition.attack_damage)

func take_damage(amount: float, armor_pierce: float = 0.0) -> void:
	if state == State.DEAD:
		return
	var effective_armor := definition.armor * (1.0 - clampf(armor_pierce, 0.0, 1.0))
	health -= amount * (1.0 - effective_armor)
	sprite.modulate = Color(1.0, 0.55, 0.55)
	var tween := create_tween()
	tween.tween_property(sprite, "modulate", Color.WHITE, 0.12)
	if health <= 0.0:
		state = State.DEAD
		died.emit(self, definition.bounty)
		queue_free()
	queue_redraw()

func _draw() -> void:
	var body_radius := 17.0 * definition.scale_factor
	draw_circle(Vector2(0, 12), body_radius, Color(0, 0, 0, 0.22))
	var ratio := clampf(health / definition.max_health, 0.0, 1.0)
	draw_rect(Rect2(-23, -42 * definition.scale_factor, 46, 6), Color(0.18, 0.03, 0.03, 0.9))
	draw_rect(Rect2(-22, -41 * definition.scale_factor, 44 * ratio, 4), Color("#df5a50") if not definition.id == &"boss" else Color("#bb66df"))
