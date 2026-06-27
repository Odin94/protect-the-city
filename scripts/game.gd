extends Node

enum SessionState { MENU, TUTORIAL, PREPARATION, WAVE, VICTORY, DEFEAT }

const CELL_SIZE := 64.0
const GRID_SIZE := Vector2i(40, 24)
const WORLD_SIZE := Vector2(GRID_SIZE) * CELL_SIZE
const CITY_POSITION := Vector2(35.5, 19.5) * CELL_SIZE
const WORKER_COST := 50
const BASE_WORKER_CAP := 5
const MAX_CITY_HEALTH := 1000.0

var state := SessionState.MENU
var game_active := false
var catalog: GameCatalog
var bank: ResourceBank
var astar := AStarGrid2D.new()
var build_manager: BuildManager
var selection_controller: SelectionController
var wave_director: WaveDirector

var world_container: Node2D
var entity_layer: Node2D
var world: GameWorld
var camera: Camera2D
var ui_layer: CanvasLayer
var hud_root: Control
var menu_overlay: Control
var modal_overlay: Control
var context_panel: PanelContainer
var context_box: VBoxContainer
var tutorial_panel: PanelContainer
var tutorial_label: Label

var gold_label: Label
var wood_label: Label
var workers_label: Label
var city_label: Label
var wave_label: Label
var countdown_label: Label
var start_wave_button: Button
var speed_button: Button

var city: EconomyBuilding
var city_health := MAX_CITY_HEALTH
var worker_cap := BASE_WORKER_CAP
var selected_building: EconomyBuilding
var selected_pad := -1
var pad_towers: Dictionary[int, DefenseTower] = {}
var pad_positions: Array[Vector2] = []
var building_definitions: Dictionary[StringName, BuildingDefinition]

var placement_kind: StringName = &""
var placement_cell := Vector2i.ZERO
var selection_start := Vector2.ZERO
var selecting := false
var camera_dragging := false

var current_wave := 0
var prep_time := -1.0
var spawn_timer := 0.0
var spawn_lane_cursor := 0
var lanes: Array[PackedVector2Array] = []
var tutorial_step := 0
var training_remaining := 0.0
var simulation_speed := 1.0

var stats := {
	&"gold_gathered": 0,
	&"wood_gathered": 0,
	&"enemies_defeated": 0,
	&"workers_lost": 0,
	&"buildings_lost": 0,
	&"elapsed_time": 0.0,
}
var sfx_players: Array[AudioStreamPlayer] = []
var ui_theme: Theme

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_create_theme()
	_create_ui_layer()
	_create_audio_pool()
	_set_cursor()
	show_main_menu()

func _exit_tree() -> void:
	Input.set_custom_mouse_cursor(null)
	for player in sfx_players:
		if is_instance_valid(player):
			player.stop()
			player.stream = null

func _create_ui_layer() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 50
	ui_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(ui_layer)

func _create_audio_pool() -> void:
	for _index in range(8):
		var player := AudioStreamPlayer.new()
		player.bus = &"Master"
		add_child(player)
		sfx_players.append(player)
	_load_volume()

func _set_cursor() -> void:
	var cursor: Texture2D = load("res://assets/kenney/cursors/pointer_toon_a.png")
	if cursor:
		Input.set_custom_mouse_cursor(cursor, Input.CURSOR_ARROW, Vector2(4, 3))

func _create_theme() -> void:
	ui_theme = Theme.new()
	ui_theme.default_font_size = 18
	ui_theme.set_font_size("font_size", "Button", 17)
	ui_theme.set_font_size("font_size", "Label", 18)
	var button_normal := _texture_style("res://assets/kenney/ui/button_brown.png")
	var button_hover := _texture_style("res://assets/kenney/ui/button_grey.png")
	var button_pressed := _texture_style("res://assets/kenney/ui/button_red.png")
	var panel_style := _style(Color(0.12, 0.09, 0.07, 0.94), Color("#9c744b"), 3, 12)
	ui_theme.set_stylebox("normal", "Button", button_normal)
	ui_theme.set_stylebox("hover", "Button", button_hover)
	ui_theme.set_stylebox("pressed", "Button", button_pressed)
	ui_theme.set_stylebox("disabled", "Button", _style(Color("#39332f"), Color("#665d55"), 2, 8))
	ui_theme.set_color("font_color", "Button", Color("#4a301f"))
	ui_theme.set_color("font_hover_color", "Button", Color("#3e3028"))
	ui_theme.set_color("font_pressed_color", "Button", Color("#4a301f"))
	ui_theme.set_color("font_disabled_color", "Button", Color("#8e8981"))
	ui_theme.set_stylebox("panel", "PanelContainer", panel_style)
	ui_theme.set_color("font_color", "Label", Color("#f8edcf"))
	ui_theme.set_color("font_color", "RichTextLabel", Color("#f8edcf"))

func _texture_style(path: String) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = load(path)
	style.set_texture_margin(SIDE_LEFT, 16)
	style.set_texture_margin(SIDE_TOP, 12)
	style.set_texture_margin(SIDE_RIGHT, 16)
	style.set_texture_margin(SIDE_BOTTOM, 12)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style

func _style(fill: Color, border: Color, border_width: int, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 9
	style.content_margin_bottom = 9
	return style

func _clear_ui() -> void:
	for child in ui_layer.get_children():
		child.queue_free()
	hud_root = null
	menu_overlay = null
	modal_overlay = null

func show_main_menu() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	state = SessionState.MENU
	game_active = false
	if world_container and is_instance_valid(world_container):
		world_container.queue_free()
	_clear_ui()
	menu_overlay = ColorRect.new()
	menu_overlay.color = Color("#315c47")
	menu_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_overlay.theme = ui_theme
	ui_layer.add_child(menu_overlay)

	var backdrop := _create_menu_backdrop()
	menu_overlay.add_child(backdrop)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 540)
	center.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 42)
	margin.add_theme_constant_override("margin_right", 42)
	margin.add_theme_constant_override("margin_top", 36)
	margin.add_theme_constant_override("margin_bottom", 36)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	margin.add_child(box)
	var title := Label.new()
	title.text = "PROTECT THE CITY"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 39)
	title.add_theme_color_override("font_color", Color("#ffe69a"))
	box.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "Raise a settlement. Guard the roads. Survive the warlord."
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", 17)
	box.add_child(subtitle)
	var crest := TextureRect.new()
	crest.texture = load("res://assets/kenney/medieval/structures/medievalStructure_02.png")
	crest.custom_minimum_size = Vector2(150, 150)
	crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.add_child(crest)
	box.add_child(_menu_button("Play", start_game))
	box.add_child(_menu_button("Controls & Settings", show_controls))
	box.add_child(_menu_button("Quit", func() -> void: get_tree().quit()))
	var credit := Label.new()
	credit.text = "Art & audio: Kenney · CC0"
	credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	credit.add_theme_font_size_override("font_size", 13)
	credit.modulate = Color(1, 1, 1, 0.62)
	box.add_child(credit)

func _create_menu_backdrop() -> Control:
	var control := Control.new()
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for index in range(11):
		var sprite := TextureRect.new()
		sprite.texture = load("res://assets/kenney/medieval/environment/medievalEnvironment_%02d.png" % (1 + index % 4))
		sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sprite.position = Vector2(20 + (index * 137) % 1180, 470 + (index % 3) * 55)
		sprite.size = Vector2(110, 110)
		sprite.modulate = Color(1, 1, 1, 0.34)
		control.add_child(sprite)
	return control

func _menu_button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(330, 54)
	button.pressed.connect(callback)
	button.pressed.connect(func() -> void: play_sfx("res://assets/kenney/audio/click1.ogg"))
	return button

func start_game() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	simulation_speed = 1.0
	game_active = true
	_clear_ui()
	_clear_world()
	catalog = GameCatalog.new()
	building_definitions = catalog.buildings
	bank = ResourceBank.new(250, 200)
	bank.resources_changed.connect(_on_resources_changed)
	selection_controller = SelectionController.new()
	wave_director = WaveDirector.new()
	_setup_astar()
	_setup_map_data()
	_create_world()
	build_manager = BuildManager.new(astar, world, pad_positions)
	_create_city()
	_create_resources()
	_create_workers()
	_create_hud()
	current_wave = 0
	wave_director.queue.clear()
	wave_director.active_count = 0
	city_health = MAX_CITY_HEALTH
	worker_cap = BASE_WORKER_CAP
	training_remaining = 0.0
	stats = {
		&"gold_gathered": 0,
		&"wood_gathered": 0,
		&"enemies_defeated": 0,
		&"workers_lost": 0,
		&"buildings_lost": 0,
		&"elapsed_time": 0.0,
	}
	tutorial_step = 0
	state = SessionState.TUTORIAL if not _tutorial_seen() else SessionState.PREPARATION
	prep_time = -1.0
	_update_tutorial()
	_refresh_hud()

func _clear_world() -> void:
	if world_container and is_instance_valid(world_container):
		world_container.queue_free()
	world_container = null
	pad_towers.clear()
	if selection_controller:
		selection_controller.clear()
	selected_building = null
	selected_pad = -1
	placement_kind = &""

func _setup_astar() -> void:
	astar = AStarGrid2D.new()
	astar.region = Rect2i(Vector2i.ZERO, GRID_SIZE)
	astar.cell_size = Vector2.ONE * CELL_SIZE
	astar.offset = Vector2.ONE * CELL_SIZE * 0.5
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()

func _setup_map_data() -> void:
	var city_gate := Vector2(34.0, 18.5) * CELL_SIZE
	lanes = [
		PackedVector2Array([
			Vector2(6.5, -0.5) * CELL_SIZE,
			Vector2(6.5, 5.5) * CELL_SIZE,
			Vector2(13.5, 5.5) * CELL_SIZE,
			Vector2(13.5, 12.0) * CELL_SIZE,
			Vector2(26.0, 12.0) * CELL_SIZE,
			city_gate,
		]),
		PackedVector2Array([
			Vector2(-0.5, 11.0) * CELL_SIZE,
			Vector2(8.5, 11.0) * CELL_SIZE,
			Vector2(8.5, 16.0) * CELL_SIZE,
			Vector2(26.0, 16.0) * CELL_SIZE,
			city_gate,
		]),
		PackedVector2Array([
			Vector2(29.5, -0.5) * CELL_SIZE,
			Vector2(29.5, 7.5) * CELL_SIZE,
			Vector2(23.5, 7.5) * CELL_SIZE,
			Vector2(23.5, 14.0) * CELL_SIZE,
			Vector2(29.0, 14.0) * CELL_SIZE,
			city_gate,
		]),
	]
	pad_positions = [
		Vector2(4.4, 4.4), Vector2(9.7, 7.0), Vector2(11.6, 10.0), Vector2(17.5, 10.4),
		Vector2(3.5, 9.2), Vector2(10.4, 14.2), Vector2(17.0, 17.8), Vector2(25.0, 17.8),
		Vector2(27.8, 5.7), Vector2(25.5, 9.4), Vector2(25.5, 12.7), Vector2(31.0, 15.8),
	]
	for index in range(pad_positions.size()):
		pad_positions[index] *= CELL_SIZE

func _create_world() -> void:
	world_container = Node2D.new()
	world_container.name = "World"
	world_container.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world_container)
	world = GameWorld.new()
	world.lanes = lanes
	world.pad_positions = pad_positions
	world_container.add_child(world)
	entity_layer = Node2D.new()
	entity_layer.y_sort_enabled = true
	world_container.add_child(entity_layer)
	for mountain_cell in world.mountain_cells:
		if astar.region.has_point(mountain_cell):
			astar.set_point_solid(mountain_cell, true)
	camera = Camera2D.new()
	camera.name = "StrategyCamera"
	camera.position = Vector2(1700, 1000)
	camera.zoom = Vector2.ONE * 1.22
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 9.0
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(WORLD_SIZE.x)
	camera.limit_bottom = int(WORLD_SIZE.y)
	world_container.add_child(camera)
	camera.make_current()
	_clamp_camera()

func _create_city() -> void:
	city = EconomyBuilding.new()
	city.setup(catalog.buildings[&"city_hall"], self)
	city.global_position = CITY_POSITION
	city.is_constructed = true
	city.construction_progress = city.definition.build_time
	city.sprite.modulate = Color.WHITE
	city.sprite.scale = Vector2.ONE * 2.1
	entity_layer.add_child(city)
	var top_left := Vector2i(34, 18)
	for y in range(3):
		for x in range(3):
			var cell := top_left + Vector2i(x, y)
			if astar.region.has_point(cell):
				astar.set_point_solid(cell, true)

func _create_resources() -> void:
	var tree_clusters := [
		[Vector2i(31, 21), Vector2i(32, 21), Vector2i(30, 22), Vector2i(33, 22)],
		[Vector2i(19, 19), Vector2i(20, 19), Vector2i(21, 20), Vector2i(19, 21), Vector2i(22, 21)],
		[Vector2i(3, 4), Vector2i(5, 4), Vector2i(4, 5), Vector2i(6, 6), Vector2i(3, 7), Vector2i(5, 7)],
	]
	var texture_numbers := [1, 2, 3, 4]
	var tree_index := 0
	for cluster in tree_clusters:
		for cell in cluster:
			var texture: Texture2D = load("res://assets/kenney/medieval/environment/medievalEnvironment_%02d.png" % texture_numbers[tree_index % texture_numbers.size()])
			_create_resource(&"wood", cell, 180 if tree_index < 4 else 240, texture)
			tree_index += 1
	_create_resource(&"gold", Vector2i(29, 21), 900, load("res://assets/kenney/medieval/environment/medievalEnvironment_19.png"))
	_create_resource(&"gold", Vector2i(16, 4), 1600, load("res://assets/kenney/medieval/environment/medievalEnvironment_19.png"))

func _create_resource(kind: StringName, cell: Vector2i, amount: int, texture: Texture2D) -> void:
	var node := HarvestResourceNode.new()
	node.setup(kind, amount, texture)
	node.global_position = cell_to_world(cell)
	entity_layer.add_child(node)
	astar.set_point_solid(cell, true)

func _create_workers() -> void:
	_spawn_worker(cell_to_world(Vector2i(31, 18)))
	_spawn_worker(cell_to_world(Vector2i(32, 19)))

func _spawn_worker(position: Vector2) -> void:
	var worker := WorkerUnit.new()
	worker.setup(self, load("res://assets/kenney/medieval/units/medievalUnit_24.png"))
	worker.global_position = position
	worker.died.connect(_on_worker_died)
	worker.assigned.connect(_on_worker_assigned)
	entity_layer.add_child(worker)

func _create_hud() -> void:
	hud_root = Control.new()
	hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.theme = ui_theme
	ui_layer.add_child(hud_root)
	var top_panel := PanelContainer.new()
	top_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_panel.offset_left = 14
	top_panel.offset_top = 12
	top_panel.offset_right = -14
	top_panel.offset_bottom = 76
	top_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	hud_root.add_child(top_panel)
	var top_margin := MarginContainer.new()
	top_margin.add_theme_constant_override("margin_left", 16)
	top_margin.add_theme_constant_override("margin_right", 16)
	top_margin.add_theme_constant_override("margin_top", 8)
	top_margin.add_theme_constant_override("margin_bottom", 8)
	top_panel.add_child(top_margin)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	top_margin.add_child(top)
	gold_label = _hud_label("Gold: 250", Color("#ffd75d"), 160)
	wood_label = _hud_label("Wood: 200", Color("#c58b57"), 160)
	workers_label = _hud_label("Workers: 2/5", Color("#b8f0ff"), 150)
	city_label = _hud_label("City: 1000", Color("#8ee694"), 155)
	wave_label = _hud_label("Wave: 0/10", Color.WHITE, 135)
	countdown_label = _hud_label("Ready", Color("#ffe69a"), 150)
	for label in [gold_label, wood_label, workers_label, city_label, wave_label, countdown_label]:
		top.add_child(label)
	start_wave_button = Button.new()
	start_wave_button.text = "Start Wave"
	start_wave_button.custom_minimum_size = Vector2(125, 42)
	start_wave_button.pressed.connect(_on_start_wave_pressed)
	top.add_child(start_wave_button)
	speed_button = Button.new()
	speed_button.text = "1×"
	speed_button.custom_minimum_size = Vector2(58, 42)
	speed_button.pressed.connect(toggle_speed)
	top.add_child(speed_button)

	var build_panel := PanelContainer.new()
	build_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	build_panel.position = Vector2(-310, -88)
	build_panel.size = Vector2(620, 76)
	build_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	hud_root.add_child(build_panel)
	var build_box := HBoxContainer.new()
	build_box.alignment = BoxContainer.ALIGNMENT_CENTER
	build_box.add_theme_constant_override("separation", 10)
	build_panel.add_child(build_box)
	for id in [&"house", &"lumber_camp", &"mining_camp"]:
		var definition: BuildingDefinition = catalog.buildings[id]
		var button := Button.new()
		button.text = "%s\n%s" % [definition.display_name, definition.cost.as_text()]
		button.tooltip_text = "Place on open grass. Construction is automatic."
		button.custom_minimum_size = Vector2(185, 58)
		button.pressed.connect(begin_placement.bind(id))
		build_box.add_child(button)

	context_panel = PanelContainer.new()
	context_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	context_panel.offset_left = -334
	context_panel.offset_top = 88
	context_panel.offset_right = -14
	context_panel.offset_bottom = 408
	context_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	context_panel.visible = false
	hud_root.add_child(context_panel)
	var context_margin := MarginContainer.new()
	context_margin.add_theme_constant_override("margin_left", 14)
	context_margin.add_theme_constant_override("margin_right", 14)
	context_margin.add_theme_constant_override("margin_top", 12)
	context_margin.add_theme_constant_override("margin_bottom", 12)
	context_panel.add_child(context_margin)
	context_box = VBoxContainer.new()
	context_box.add_theme_constant_override("separation", 9)
	context_margin.add_child(context_box)

	tutorial_panel = PanelContainer.new()
	tutorial_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tutorial_panel.offset_left = -290
	tutorial_panel.offset_top = 90
	tutorial_panel.offset_right = 290
	tutorial_panel.offset_bottom = 186
	tutorial_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	hud_root.add_child(tutorial_panel)
	var tutorial_box := VBoxContainer.new()
	tutorial_panel.add_child(tutorial_box)
	tutorial_label = Label.new()
	tutorial_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tutorial_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tutorial_box.add_child(tutorial_label)
	var skip := Button.new()
	skip.text = "Skip tutorial"
	skip.custom_minimum_size.y = 30
	skip.pressed.connect(_skip_tutorial)
	tutorial_box.add_child(skip)

func _hud_label(text: String, color: Color, width: float) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = width
	label.add_theme_color_override("font_color", color)
	return label

func _process(delta: float) -> void:
	if not game_active:
		return
	_process_camera(delta)
	_refresh_hud()
	if get_tree().paused:
		return
	stats[&"elapsed_time"] += delta
	if training_remaining > 0.0 and is_economy_tick_active():
		training_remaining -= delta
		if training_remaining <= 0.0:
			_spawn_worker(cell_to_world(Vector2i(32, 18)))
			_refresh_context()
	if state == SessionState.PREPARATION and prep_time >= 0.0:
		prep_time -= delta
		if prep_time <= 0.0:
			_begin_wave(false)
	elif state == SessionState.WAVE:
		_process_wave(delta)

func _process_camera(delta: float) -> void:
	if not camera or not is_instance_valid(camera):
		return
	var direction := Input.get_vector("camera_left", "camera_right", "camera_up", "camera_down")
	if direction != Vector2.ZERO:
		camera.position += direction * 650.0 * delta / camera.zoom.x
		_clamp_camera()

func _clamp_camera() -> void:
	var half_view := get_viewport().get_visible_rect().size * 0.5 / camera.zoom
	if half_view.x * 2.0 >= WORLD_SIZE.x:
		camera.position.x = WORLD_SIZE.x * 0.5
	else:
		camera.position.x = clampf(camera.position.x, half_view.x, WORLD_SIZE.x - half_view.x)
	if half_view.y * 2.0 >= WORLD_SIZE.y:
		camera.position.y = WORLD_SIZE.y * 0.5
	else:
		camera.position.y = clampf(camera.position.y, half_view.y, WORLD_SIZE.y - half_view.y)

func _process_wave(delta: float) -> void:
	if wave_director.has_pending_spawn():
		spawn_timer -= delta
		if spawn_timer <= 0.0:
			var kind: StringName = wave_director.pop_next()
			_spawn_enemy(kind)
			spawn_timer = catalog.waves[current_wave - 1].spawn_interval
	elif wave_director.is_cleared():
		_complete_wave()

func _on_start_wave_pressed() -> void:
	if state == SessionState.TUTORIAL:
		if tutorial_step < 3:
			_show_message("Finish the highlighted tutorial steps first.")
			return
		_mark_tutorial_seen()
		tutorial_panel.visible = false
		state = SessionState.PREPARATION
	if state == SessionState.PREPARATION:
		_begin_wave(true)

func _begin_wave(early: bool) -> void:
	if current_wave >= catalog.waves.size():
		return
	if early and current_wave > 0 and prep_time > 0.0:
		var bonus := floori(prep_time)
		bank.add(&"gold", bonus)
		_show_message("Early start bonus: +%d Gold" % bonus)
	current_wave += 1
	var definition := catalog.waves[current_wave - 1]
	wave_director.prepare(definition)
	spawn_timer = 0.1
	state = SessionState.WAVE
	start_wave_button.disabled = true
	play_sfx("res://assets/kenney/audio/switch2.ogg")

func _spawn_enemy(kind: StringName) -> void:
	var enemy := EnemyUnit.new()
	var lane_index := spawn_lane_cursor % lanes.size()
	spawn_lane_cursor += 1
	enemy.setup(self, catalog.enemies[kind], lanes[lane_index])
	enemy.died.connect(_on_enemy_died)
	entity_layer.add_child(enemy)
	wave_director.enemy_spawned()

func _complete_wave() -> void:
	if current_wave >= catalog.waves.size():
		_end_game(true)
		return
	state = SessionState.PREPARATION
	prep_time = 25.0
	start_wave_button.disabled = false
	_show_message("Wave cleared! Rebuild and prepare.")

func _end_game(victory: bool) -> void:
	state = SessionState.VICTORY if victory else SessionState.DEFEAT
	get_tree().paused = true
	Engine.time_scale = 1.0
	_show_end_overlay(victory)

func _show_end_overlay(victory: bool) -> void:
	modal_overlay = ColorRect.new()
	modal_overlay.color = Color(0.02, 0.02, 0.02, 0.72)
	modal_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	modal_overlay.theme = ui_theme
	ui_layer.add_child(modal_overlay)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(500, 460)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	var title := Label.new()
	title.text = "CITY SAVED!" if victory else "THE CITY HAS FALLEN"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color("#ffe06b") if victory else Color("#ff806d"))
	box.add_child(title)
	var summary := Label.new()
	var elapsed := int(stats[&"elapsed_time"])
	summary.text = "Time: %02d:%02d\nEnemies defeated: %d\nGold mined: %d\nWood gathered: %d\nWorkers lost: %d\nBuildings lost: %d" % [
		elapsed / 60, elapsed % 60, stats[&"enemies_defeated"], stats[&"gold_gathered"],
		stats[&"wood_gathered"], stats[&"workers_lost"], stats[&"buildings_lost"],
	]
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(summary)
	box.add_child(_menu_button("Play Again", start_game))
	box.add_child(_menu_button("Main Menu", show_main_menu))

func _refresh_hud() -> void:
	if not gold_label:
		return
	gold_label.text = "Gold: %d" % bank.gold
	wood_label.text = "Wood: %d" % bank.wood
	workers_label.text = "Workers: %d/%d" % [get_tree().get_nodes_in_group("workers").size(), worker_cap]
	city_label.text = "City: %d" % ceili(city_health)
	wave_label.text = "Wave: %d/10" % current_wave
	if get_tree().paused:
		countdown_label.text = "PAUSED"
	elif state == SessionState.TUTORIAL:
		countdown_label.text = "Training"
	elif state == SessionState.PREPARATION:
		countdown_label.text = "Ready" if prep_time < 0.0 else "Next: %ds" % ceili(prep_time)
	elif state == SessionState.WAVE:
		countdown_label.text = "%d remaining" % wave_director.remaining()
	start_wave_button.disabled = state not in [SessionState.PREPARATION, SessionState.TUTORIAL]
	if state == SessionState.TUTORIAL and tutorial_step < 3:
		start_wave_button.disabled = true

func _on_resources_changed(_gold: int, _wood: int) -> void:
	_refresh_hud()

func begin_placement(kind: StringName) -> void:
	if not game_active or state in [SessionState.VICTORY, SessionState.DEFEAT]:
		return
	placement_kind = kind
	world.placement_kind = kind
	_update_placement_preview(_mouse_world_position())
	_clear_selection()
	play_sfx("res://assets/kenney/audio/click1.ogg")

func _update_placement_preview(world_position: Vector2) -> void:
	if placement_kind == &"":
		return
	var definition: BuildingDefinition = catalog.buildings[placement_kind]
	placement_cell = world_to_cell(world_position) - definition.footprint / 2
	var size := Vector2(definition.footprint) * CELL_SIZE
	world.placement_rect = Rect2(Vector2(placement_cell) * CELL_SIZE, size)
	world.placement_valid = can_place_building(placement_cell, definition)
	world.queue_redraw()

func can_place_building(cell: Vector2i, definition: BuildingDefinition) -> bool:
	return build_manager.can_place(cell, definition)

func _try_place_building() -> void:
	var definition: BuildingDefinition = catalog.buildings[placement_kind]
	if not can_place_building(placement_cell, definition):
		_show_message("That ground is blocked or too close to a road.")
		return
	if not bank.spend(definition.cost):
		_show_message("Not enough resources: %s" % definition.cost.as_text())
		return
	var building := EconomyBuilding.new()
	building.setup(definition, self)
	building.global_position = (Vector2(placement_cell) + Vector2(definition.footprint) * 0.5) * CELL_SIZE
	build_manager.occupy(building, placement_cell)
	building.completed.connect(_on_building_completed)
	building.destroyed.connect(_on_building_destroyed)
	entity_layer.add_child(building)
	play_sfx("res://assets/kenney/audio/metalClick.ogg")
	placement_kind = &""
	world.placement_kind = &""
	world.queue_redraw()

func _cancel_placement() -> void:
	placement_kind = &""
	world.placement_kind = &""
	world.queue_redraw()

func _on_building_completed(building: EconomyBuilding) -> void:
	if building.definition.worker_cap_bonus > 0:
		worker_cap += building.definition.worker_cap_bonus
	_show_message("%s complete." % building.definition.display_name)

func _on_building_destroyed(building: EconomyBuilding) -> void:
	if building.is_constructed:
		worker_cap = maxi(BASE_WORKER_CAP, worker_cap - building.definition.worker_cap_bonus)
	build_manager.release(building)
	stats[&"buildings_lost"] += 1
	if selected_building == building:
		selected_building = null
		context_panel.visible = false
	building.queue_free()

func _unhandled_input(event: InputEvent) -> void:
	if not game_active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			toggle_tactical_pause()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE:
			if placement_kind != &"":
				_cancel_placement()
			else:
				toggle_pause_menu()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_1:
			set_speed(1.0)
		elif event.keycode == KEY_2:
			set_speed(2.0)
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			camera.zoom = (camera.zoom * 1.12).clamp(Vector2.ONE * 0.85, Vector2.ONE * 2.0)
			_clamp_camera()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			camera.zoom = (camera.zoom / 1.12).clamp(Vector2.ONE * 0.85, Vector2.ONE * 2.0)
			_clamp_camera()
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			camera_dragging = event.pressed
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				if placement_kind != &"":
					_try_place_building()
				else:
					selection_start = _mouse_world_position()
					selecting = true
			else:
				if selecting:
					var end := _mouse_world_position()
					selecting = false
					world.show_selection = false
					world.queue_redraw()
					if selection_start.distance_to(end) > 18.0:
						_select_workers_in_rect(Rect2(selection_start, end - selection_start).abs())
					else:
						_handle_world_click(end)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if placement_kind != &"":
				_cancel_placement()
			else:
				_issue_worker_command(_mouse_world_position())
	if event is InputEventPanGesture:
		camera.position += event.delta * 42.0 / camera.zoom.x
		_clamp_camera()
		get_viewport().set_input_as_handled()
	if event is InputEventMagnifyGesture:
		camera.zoom = (camera.zoom * event.factor).clamp(Vector2.ONE * 0.85, Vector2.ONE * 2.0)
		_clamp_camera()
		get_viewport().set_input_as_handled()
	if event is InputEventMouseMotion:
		if camera_dragging:
			camera.position -= event.relative / camera.zoom.x
			_clamp_camera()
		if placement_kind != &"":
			_update_placement_preview(_mouse_world_position())
		elif selecting:
			world.selection_rect = Rect2(selection_start, _mouse_world_position() - selection_start).abs()
			world.show_selection = true
			world.queue_redraw()

func _mouse_world_position() -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * get_viewport().get_mouse_position()

func _handle_world_click(position: Vector2) -> void:
	var shift := Input.is_key_pressed(KEY_SHIFT)
	var worker := _nearest_node("workers", position, 34.0) as WorkerUnit
	if worker:
		selection_controller.toggle(worker, shift)
		selected_building = null
		selected_pad = -1
		context_panel.visible = false
		if state == SessionState.TUTORIAL and tutorial_step == 0:
			tutorial_step = 1
			_update_tutorial()
		return
	for index in range(pad_positions.size()):
		if position.distance_to(pad_positions[index]) < 48.0:
			_clear_selection()
			selected_pad = index
			_refresh_context()
			return
	var building := _nearest_node("economy_buildings", position, 62.0) as EconomyBuilding
	if building:
		_clear_selection()
		selected_building = building
		selected_pad = -1
		_refresh_context()
		return
	_clear_selection()

func _select_workers_in_rect(rect: Rect2) -> void:
	_clear_selection()
	selection_controller.select_in_rect(get_tree().get_nodes_in_group("workers"), rect)
	if not selection_controller.workers.is_empty() and state == SessionState.TUTORIAL and tutorial_step == 0:
		tutorial_step = 1
		_update_tutorial()

func _clear_selection() -> void:
	selection_controller.clear()
	selected_building = null
	selected_pad = -1
	if context_panel:
		context_panel.visible = false

func _issue_worker_command(position: Vector2) -> void:
	if selection_controller.workers.is_empty():
		return
	var resource := _nearest_node("resource_nodes", position, 48.0) as HarvestResourceNode
	if resource and resource.is_available():
		selection_controller.command_gather(resource)
		return
	selection_controller.command_move(position)

func _nearest_node(group: StringName, point: Vector2, max_distance: float) -> Node:
	var nearest: Node
	var nearest_distance := max_distance
	for node in get_tree().get_nodes_in_group(group):
		if not is_instance_valid(node):
			continue
		var distance := point.distance_to(node.global_position)
		if distance < nearest_distance:
			nearest = node
			nearest_distance = distance
	return nearest

func _refresh_context() -> void:
	if not context_box:
		return
	for child in context_box.get_children():
		child.queue_free()
	context_panel.visible = selected_pad >= 0 or is_instance_valid(selected_building)
	if selected_pad >= 0:
		var tower: DefenseTower = pad_towers.get(selected_pad)
		if tower and is_instance_valid(tower):
			_add_context_title("%s · Level %d" % [tower.definition.display_name, tower.level])
			_add_context_label("Damage %.0f · Range %.0f" % [
				tower.definition.damage * (1.0 + 0.5 * (tower.level - 1)),
				tower.definition.attack_range * (1.0 + 0.08 * (tower.level - 1)),
			])
			if tower.level < 3:
				_add_context_button("Upgrade\n%s" % tower.upgrade_cost().as_text(), _upgrade_selected_tower)
			_add_context_button("Sell (70% refund)", _sell_selected_tower)
		else:
			_add_context_title("Empty Defense Pad")
			_add_context_label("Choose a permanent defense for this location.")
			for id in [&"archer", &"ballista", &"bombard"]:
				var definition: TowerDefinition = catalog.towers[id]
				_add_context_button("%s\n%s" % [definition.display_name, definition.cost.as_text()], _build_tower.bind(id))
	elif is_instance_valid(selected_building):
		_add_context_title(selected_building.definition.display_name)
		_add_context_label("Health: %d / %d" % [selected_building.health, selected_building.definition.max_health])
		if selected_building.definition.id == &"city_hall":
			var train_text := "Training: %.1fs%s" % [training_remaining, "" if is_economy_tick_active() else " · starts next wave"] if training_remaining > 0.0 else "Train Worker\n%d Gold · 8 wave-seconds" % WORKER_COST
			_add_context_button(train_text, _train_worker, training_remaining > 0.0)
		else:
			if selected_building.health < selected_building.definition.max_health and selected_building.repair_remaining <= 0.0:
				_add_context_button("Repair (proportional cost)", _repair_selected_building)
			_add_context_button("Sell (70% refund)", _sell_selected_building)

func _add_context_title(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color("#ffe69a"))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	context_box.add_child(label)

func _add_context_label(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 15)
	context_box.add_child(label)

func _add_context_button(text: String, callback: Callable, disabled := false) -> void:
	var button := Button.new()
	button.text = text
	button.disabled = disabled
	button.custom_minimum_size.y = 46
	button.pressed.connect(callback)
	context_box.add_child(button)

func _build_tower(kind: StringName) -> void:
	if selected_pad < 0 or pad_towers.has(selected_pad):
		return
	var definition: TowerDefinition = catalog.towers[kind]
	if not bank.spend(definition.cost):
		_show_message("Not enough resources: %s" % definition.cost.as_text())
		return
	var tower := DefenseTower.new()
	tower.setup(self, definition)
	tower.global_position = pad_positions[selected_pad]
	entity_layer.add_child(tower)
	pad_towers[selected_pad] = tower
	play_sfx("res://assets/kenney/audio/metalClick.ogg")
	if state == SessionState.TUTORIAL and tutorial_step == 2:
		tutorial_step = 3
		_update_tutorial()
	_refresh_context()

func _upgrade_selected_tower() -> void:
	var tower: DefenseTower = pad_towers.get(selected_pad)
	if not tower or tower.level >= 3:
		return
	var cost := tower.upgrade_cost()
	if bank.spend(cost):
		tower.level += 1
		tower.queue_redraw()
		play_sfx("res://assets/kenney/audio/metalClick.ogg")
		_refresh_context()
	else:
		_show_message("Not enough resources: %s" % cost.as_text())

func _sell_selected_tower() -> void:
	var tower: DefenseTower = pad_towers.get(selected_pad)
	if not tower:
		return
	bank.refund(tower.definition.cost.scaled(float(tower.level)), 0.7)
	tower.queue_free()
	pad_towers.erase(selected_pad)
	_refresh_context()

func _repair_selected_building() -> void:
	if not is_instance_valid(selected_building):
		return
	var repair_cost := build_manager.repair_cost(selected_building)
	if bank.spend(repair_cost):
		selected_building.begin_repair()
		_show_message("Repairs underway." if is_economy_tick_active() else "Repair queued for the next wave.")
	else:
		_show_message("Repair needs %s" % repair_cost.as_text())

func _sell_selected_building() -> void:
	if not is_instance_valid(selected_building) or selected_building.definition.id == &"city_hall":
		return
	var building := selected_building
	bank.refund(building.definition.cost, 0.7)
	if building.is_constructed:
		worker_cap = maxi(BASE_WORKER_CAP, worker_cap - building.definition.worker_cap_bonus)
	build_manager.release(building)
	building.queue_free()
	selected_building = null
	context_panel.visible = false

func _train_worker() -> void:
	if training_remaining > 0.0:
		return
	if get_tree().get_nodes_in_group("workers").size() >= worker_cap:
		_show_message("Build a House to raise the worker cap.")
		return
	if bank.gold < WORKER_COST:
		_show_message("Training a worker costs %d Gold." % WORKER_COST)
		return
	if bank.spend(ResourceCost.new(WORKER_COST, 0)):
		training_remaining = 8.0
		_show_message("Worker training started." if is_economy_tick_active() else "Worker queued for the next wave.")
		_refresh_context()

func is_economy_tick_active() -> bool:
	return game_active and state == SessionState.WAVE and not get_tree().paused

func toggle_tactical_pause() -> void:
	if state in [SessionState.VICTORY, SessionState.DEFEAT]:
		return
	get_tree().paused = not get_tree().paused
	_show_message("Planning pause" if get_tree().paused else "Battle resumed")

func toggle_speed() -> void:
	set_speed(2.0 if simulation_speed == 1.0 else 1.0)

func set_speed(value: float) -> void:
	simulation_speed = value
	Engine.time_scale = value
	speed_button.text = "%d×" % int(value)

func toggle_pause_menu() -> void:
	if modal_overlay and is_instance_valid(modal_overlay):
		_close_modal()
		return
	get_tree().paused = true
	modal_overlay = ColorRect.new()
	modal_overlay.color = Color(0.02, 0.02, 0.02, 0.62)
	modal_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	modal_overlay.theme = ui_theme
	ui_layer.add_child(modal_overlay)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(420, 360)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	var label := Label.new()
	label.text = "PAUSED"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 32)
	box.add_child(label)
	box.add_child(_menu_button("Continue", _close_modal))
	box.add_child(_menu_button("Controls & Settings", show_controls))
	box.add_child(_menu_button("Restart", start_game))
	box.add_child(_menu_button("Main Menu", show_main_menu))

func _close_modal() -> void:
	if modal_overlay and is_instance_valid(modal_overlay):
		modal_overlay.queue_free()
	modal_overlay = null
	if state not in [SessionState.VICTORY, SessionState.DEFEAT]:
		get_tree().paused = false

func show_controls() -> void:
	var previous_modal := modal_overlay
	if previous_modal and is_instance_valid(previous_modal):
		previous_modal.queue_free()
	modal_overlay = ColorRect.new()
	modal_overlay.color = Color(0.02, 0.02, 0.02, 0.76)
	modal_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	modal_overlay.theme = ui_theme
	ui_layer.add_child(modal_overlay)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(610, 540)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var title := Label.new()
	title.text = "Controls & Settings"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	box.add_child(title)
	var text := Label.new()
	text.text = "Left click / drag — select workers or inspect buildings\nRight click — move selected workers or gather a resource\nWASD / arrows — move camera\nTwo-finger touchpad drag — pan camera\nTouchpad pinch or mouse wheel — zoom\nMiddle mouse drag — pan camera\nSpace — tactical planning pause\n1 / 2 — simulation speed\nEscape — pause menu or cancel placement"
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(text)
	var volume_label := Label.new()
	volume_label.text = "Master volume"
	volume_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(volume_label)
	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = 1
	slider.step = 0.05
	slider.value = db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Master")))
	slider.value_changed.connect(_set_volume)
	box.add_child(slider)
	var back_callback := show_main_menu if state == SessionState.MENU else toggle_pause_menu
	box.add_child(_menu_button("Back", back_callback))

func _set_volume(value: float) -> void:
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(value, 0.001)))
	var config := ConfigFile.new()
	config.set_value("audio", "master", value)
	config.save("user://settings.cfg")

func _load_volume() -> void:
	var config := ConfigFile.new()
	if config.load("user://settings.cfg") == OK:
		var value: float = config.get_value("audio", "master", 0.8)
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Master"), linear_to_db(maxf(value, 0.001)))
	else:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Master"), linear_to_db(0.8))

func _tutorial_seen() -> bool:
	var config := ConfigFile.new()
	return config.load("user://settings.cfg") == OK and config.get_value("game", "tutorial_seen", false)

func _mark_tutorial_seen() -> void:
	var config := ConfigFile.new()
	config.load("user://settings.cfg")
	config.set_value("game", "tutorial_seen", true)
	config.save("user://settings.cfg")

func _skip_tutorial() -> void:
	tutorial_step = 3
	state = SessionState.PREPARATION
	tutorial_panel.visible = false
	_mark_tutorial_seen()
	_refresh_hud()

func _update_tutorial() -> void:
	if not tutorial_panel:
		return
	tutorial_panel.visible = state == SessionState.TUTORIAL
	var messages := [
		"1/4 — Left-click a worker, or drag a box around both workers.",
		"2/4 — Right-click a tree while workers are selected to begin gathering Wood.",
		"3/4 — Click a gold-ringed defense pad, then build any tower.",
		"4/4 — Your economy is moving. Press Start Wave when ready.",
	]
	tutorial_label.text = messages[clampi(tutorial_step, 0, 3)]

func _on_worker_assigned(_resource: HarvestResourceNode) -> void:
	if state == SessionState.TUTORIAL and tutorial_step == 1:
		tutorial_step = 2
		_update_tutorial()

func _on_worker_died(worker: WorkerUnit) -> void:
	selection_controller.remove(worker)
	stats[&"workers_lost"] += 1

func _on_enemy_died(enemy: EnemyUnit, bounty: int) -> void:
	wave_director.enemy_defeated()
	stats[&"enemies_defeated"] += 1
	bank.add(&"gold", bounty)
	_spawn_floating_text(enemy.global_position, "+%d Gold" % bounty, Color("#ffd85e"))
	play_sfx("res://assets/kenney/audio/handleCoins.ogg", -8.0)

func damage_city(amount: float) -> void:
	if state in [SessionState.VICTORY, SessionState.DEFEAT]:
		return
	city_health = maxf(0.0, city_health - amount)
	if city and city.sprite:
		city.sprite.modulate = Color(1.0, 0.45, 0.45)
		var tween := city.create_tween()
		tween.tween_property(city.sprite, "modulate", Color.WHITE, 0.18)
	if city_health <= 0.0:
		_end_game(false)

func get_city() -> EconomyBuilding:
	return city

func find_raider_target(position: Vector2) -> Node:
	var nearest: Node
	var nearest_distance := 700.0
	for group in [&"workers", &"economy_buildings"]:
		for node in get_tree().get_nodes_in_group(group):
			if node == city or not is_instance_valid(node):
				continue
			var distance := position.distance_to(node.global_position)
			if distance < nearest_distance:
				nearest = node
				nearest_distance = distance
	return nearest

func get_worker_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var start := world_to_cell(from)
	var end := world_to_cell(to)
	start.x = clampi(start.x, 0, GRID_SIZE.x - 1)
	start.y = clampi(start.y, 0, GRID_SIZE.y - 1)
	end.x = clampi(end.x, 0, GRID_SIZE.x - 1)
	end.y = clampi(end.y, 0, GRID_SIZE.y - 1)
	if astar.is_point_solid(start):
		start = _nearest_open_cell(start)
	if astar.is_point_solid(end):
		end = _nearest_open_cell(end)
	return astar.get_point_path(start, end)

func get_approach_point(target: Vector2) -> Vector2:
	var cell := world_to_cell(target)
	var open := _nearest_open_cell(cell)
	return cell_to_world(open)

func _nearest_open_cell(origin: Vector2i) -> Vector2i:
	if astar.region.has_point(origin) and not astar.is_point_solid(origin):
		return origin
	for radius in range(1, 5):
		for y in range(-radius, radius + 1):
			for x in range(-radius, radius + 1):
				var cell := origin + Vector2i(x, y)
				if astar.region.has_point(cell) and not astar.is_point_solid(cell):
					return cell
	return Vector2i(clampi(origin.x, 0, GRID_SIZE.x - 1), clampi(origin.y, 0, GRID_SIZE.y - 1))

func world_to_cell(position: Vector2) -> Vector2i:
	return Vector2i(floori(position.x / CELL_SIZE), floori(position.y / CELL_SIZE))

func cell_to_world(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2.ONE * 0.5) * CELL_SIZE

func find_nearby_resource(kind: StringName, position: Vector2) -> HarvestResourceNode:
	var nearest: HarvestResourceNode
	var nearest_distance := INF
	for node in get_tree().get_nodes_in_group("resource_nodes"):
		var resource := node as HarvestResourceNode
		if resource.resource_kind == kind and resource.is_available():
			var distance := position.distance_to(resource.global_position)
			if distance < nearest_distance:
				nearest = resource
				nearest_distance = distance
	return nearest

func find_dropoff(kind: StringName, position: Vector2) -> EconomyBuilding:
	var nearest: EconomyBuilding
	var nearest_distance := INF
	for node in get_tree().get_nodes_in_group("economy_buildings"):
		var building := node as EconomyBuilding
		if building.is_dropoff(kind):
			var distance := position.distance_to(building.global_position)
			if distance < nearest_distance:
				nearest = building
				nearest_distance = distance
	return nearest

func get_gather_speed_multiplier(position: Vector2, kind: StringName) -> float:
	for node in get_tree().get_nodes_in_group("economy_buildings"):
		var building := node as EconomyBuilding
		if building.is_constructed and building.definition.dropoff_kind == kind and position.distance_to(building.global_position) <= 320.0:
			return 1.0 + building.definition.gather_bonus
	return 1.0

func worker_harvested(_kind: StringName, _amount: int) -> void:
	play_sfx("res://assets/kenney/audio/chop.ogg", -13.0)

func deposit_worker_cargo(worker: WorkerUnit) -> void:
	if worker.cargo_amount <= 0:
		return
	bank.add(worker.cargo_kind, worker.cargo_amount)
	if worker.cargo_kind == &"gold":
		stats[&"gold_gathered"] += worker.cargo_amount
	else:
		stats[&"wood_gathered"] += worker.cargo_amount
	_spawn_floating_text(worker.global_position, "+%d %s" % [worker.cargo_amount, worker.cargo_kind.capitalize()], Color("#ffe083"))

func _spawn_floating_text(position: Vector2, text: String, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.position = position - Vector2(55, 55)
	label.add_theme_font_size_override("font_size", 17)
	label.add_theme_color_override("font_color", color)
	label.z_index = 4000
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	entity_layer.add_child(label)
	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position", label.position - Vector2(0, 50), 0.9)
	tween.tween_property(label, "modulate:a", 0.0, 0.9)
	tween.chain().tween_callback(label.queue_free)

func play_combat_sound(tower_kind: StringName) -> void:
	var path := "res://assets/kenney/audio/knifeSlice.ogg" if tower_kind == &"archer" else "res://assets/kenney/audio/metalClick.ogg"
	play_sfx(path, -12.0)

func play_sfx(path: String, volume_db := -4.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for player in sfx_players:
		if not player.playing:
			player.stream = load(path)
			player.volume_db = volume_db
			player.play()
			return

func _show_message(text: String) -> void:
	if not hud_root:
		return
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color("#fff0a6"))
	label.position = Vector2(360, 195)
	label.size = Vector2(560, 40)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(label)
	var tween := label.create_tween()
	tween.tween_interval(1.4)
	tween.tween_property(label, "modulate:a", 0.0, 0.5)
	tween.tween_callback(label.queue_free)
