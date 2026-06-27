class_name DefenseTower
extends Node2D

var game: Node
var definition: TowerDefinition
var level := 1
var attack_timer := 0.0
var tracer_timer := 0.0
var tracer_target := Vector2.ZERO
var sprite: Sprite2D

func setup(p_game: Node, p_definition: TowerDefinition) -> void:
	game = p_game
	definition = p_definition
	sprite = Sprite2D.new()
	sprite.texture = load(definition.texture_path)
	sprite.scale = Vector2.ONE * 1.15
	sprite.position.y = -20
	add_child(sprite)
	add_to_group("towers")
	queue_redraw()

func _process(delta: float) -> void:
	z_index = int(global_position.y)
	attack_timer -= delta
	tracer_timer -= delta
	if attack_timer <= 0.0:
		var target := _find_target()
		if target:
			attack_timer = definition.attack_interval * pow(0.82, level - 1)
			_attack(target)
	queue_redraw()

func _find_target() -> EnemyUnit:
	var best: EnemyUnit
	var closest_to_base := INF
	var base_position: Vector2 = game.get_city().global_position
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as EnemyUnit
		if is_instance_valid(enemy) and global_position.distance_to(enemy.global_position) <= definition.attack_range * (1.0 + 0.12 * (level - 1)):
			var base_distance := enemy.global_position.distance_squared_to(base_position)
			if base_distance < closest_to_base:
				best = enemy
				closest_to_base = base_distance
	return best

func _attack(target: EnemyUnit) -> void:
	tracer_target = to_local(target.global_position)
	tracer_timer = 0.12
	var damage := definition.damage * (1.0 + 0.65 * (level - 1))
	target.take_damage(damage, definition.armor_pierce)
	if definition.splash_radius > 0.0:
		for node in get_tree().get_nodes_in_group("enemies"):
			var enemy := node as EnemyUnit
			if enemy != target and is_instance_valid(enemy) and enemy.global_position.distance_to(target.global_position) <= definition.splash_radius * (1.0 + 0.15 * (level - 1)):
				enemy.take_damage(damage * 0.55, definition.armor_pierce)
	game.play_combat_sound(definition.id)

func upgrade_cost() -> ResourceCost:
	return definition.cost.scaled(0.8 if level == 1 else 1.3)

func _draw() -> void:
	draw_circle(Vector2(0, 20), 35, Color(0, 0, 0, 0.23))
	draw_string(ThemeDB.fallback_font, Vector2(-5, 35), str(level), HORIZONTAL_ALIGNMENT_CENTER, 12, 15, Color("#fff1a8"))
	if tracer_timer > 0.0:
		draw_line(Vector2(0, -25), tracer_target, definition.projectile_color, 4.0, true)
		draw_circle(tracer_target, 7.0 if definition.splash_radius == 0 else 13.0, definition.projectile_color)
