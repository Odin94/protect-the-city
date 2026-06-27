class_name WorkerUnit
extends CharacterBody2D

signal died(worker: WorkerUnit)
signal assigned(resource: HarvestResourceNode)

enum State { IDLE, MOVING, TO_RESOURCE, HARVESTING, TO_DROPOFF, DEAD }

const SPEED := 125.0
const MAX_HEALTH := 80.0
const CARRY_CAPACITY := 20
const HARVEST_INTERVAL := 1.6

var game: Node
var state := State.IDLE
var health := MAX_HEALTH
var selected := false
var path: PackedVector2Array = []
var path_index := 0
var assigned_resource: HarvestResourceNode
var assignment_kind: StringName = &""
var cargo_kind: StringName = &""
var cargo_amount := 0
var harvest_timer := 0.0
var sprite: Sprite2D

func setup(p_game: Node, texture: Texture2D) -> void:
	game = p_game
	sprite = Sprite2D.new()
	sprite.texture = texture
	sprite.scale = Vector2.ONE * 1.05
	sprite.position.y = -10.0
	add_child(sprite)
	add_to_group("workers")
	queue_redraw()

func _physics_process(delta: float) -> void:
	z_index = int(global_position.y)
	if not game.is_economy_tick_active():
		velocity = Vector2.ZERO
		queue_redraw()
		return
	match state:
		State.MOVING, State.TO_RESOURCE, State.TO_DROPOFF:
			_follow_path()
		State.HARVESTING:
			harvest_timer -= delta
			if harvest_timer <= 0.0:
				_harvest_tick()
		_:
			velocity = Vector2.ZERO
	if state in [State.MOVING, State.TO_RESOURCE, State.TO_DROPOFF]:
		move_and_slide()
	queue_redraw()

func command_move(target: Vector2) -> void:
	assigned_resource = null
	assignment_kind = &""
	path = game.get_worker_path(global_position, target)
	path_index = 0
	state = State.MOVING if not path.is_empty() else State.IDLE

func command_gather(resource: HarvestResourceNode) -> void:
	if not resource or not resource.is_available():
		return
	assigned_resource = resource
	assignment_kind = resource.resource_kind
	assigned.emit(resource)
	_go_to_resource()

func _go_to_resource() -> void:
	if not is_instance_valid(assigned_resource) or not assigned_resource.is_available():
		assigned_resource = game.find_nearby_resource(assignment_kind, global_position)
		if not assigned_resource:
			state = State.IDLE
			return
	path = game.get_worker_path(global_position, game.get_approach_point(assigned_resource.global_position))
	path_index = 0
	state = State.TO_RESOURCE

func _go_to_dropoff() -> void:
	var dropoff: EconomyBuilding = game.find_dropoff(cargo_kind, global_position)
	if not dropoff:
		state = State.IDLE
		return
	path = game.get_worker_path(global_position, game.get_approach_point(dropoff.global_position))
	path_index = 0
	state = State.TO_DROPOFF

func _follow_path() -> void:
	if path_index >= path.size():
		_arrived()
		return
	var target := path[path_index]
	var offset := target - global_position
	if offset.length() < 10.0:
		path_index += 1
		if path_index >= path.size():
			_arrived()
		return
	velocity = offset.normalized() * SPEED
	sprite.flip_h = velocity.x < 0.0

func _arrived() -> void:
	velocity = Vector2.ZERO
	if state == State.TO_RESOURCE:
		state = State.HARVESTING
		harvest_timer = HARVEST_INTERVAL
	elif state == State.TO_DROPOFF:
		game.deposit_worker_cargo(self)
		cargo_amount = 0
		cargo_kind = &""
		_go_to_resource()
	else:
		state = State.IDLE

func _harvest_tick() -> void:
	if not is_instance_valid(assigned_resource) or not assigned_resource.is_available():
		if cargo_amount > 0:
			_go_to_dropoff()
		else:
			_go_to_resource()
		return
	cargo_kind = assigned_resource.resource_kind
	var gathered := assigned_resource.harvest(mini(10, CARRY_CAPACITY - cargo_amount))
	cargo_amount += gathered
	game.worker_harvested(cargo_kind, gathered)
	if cargo_amount >= CARRY_CAPACITY or not assigned_resource.is_available():
		_go_to_dropoff()
	else:
		harvest_timer = HARVEST_INTERVAL / game.get_gather_speed_multiplier(global_position, cargo_kind)

func take_damage(amount: float) -> void:
	if state == State.DEAD:
		return
	health -= amount
	if health <= 0.0:
		state = State.DEAD
		died.emit(self)
		queue_free()
	queue_redraw()

func set_selected(value: bool) -> void:
	selected = value
	queue_redraw()

func _draw() -> void:
	draw_circle(Vector2(0, 13), 15.0, Color(0, 0, 0, 0.18))
	if selected:
		draw_arc(Vector2(0, 12), 21.0, 0, TAU, 32, Color("#68d5ff"), 3.0)
	if health < MAX_HEALTH:
		draw_rect(Rect2(-18, -39, 36, 5), Color(0.18, 0.04, 0.04, 0.85))
		draw_rect(Rect2(-17, -38, 34 * health / MAX_HEALTH, 3), Color("#64ce6b"))
	if cargo_amount > 0:
		var color := Color("#d9ae3c") if cargo_kind == &"gold" else Color("#8c5e31")
		draw_circle(Vector2(17, -15), 7.0, color)
