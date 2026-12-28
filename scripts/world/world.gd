extends Node3D

signal back_requested
signal construction_worksite_requested
signal project_launch_requested
signal world_loading_progress(progress: float, status: String)
signal world_loading_completed


const WorksiteGlassButtonScript = preload("res://scripts/phone_worksite_glass_arrow_button.gd")
const WorksiteGlassStyle = preload("res://scripts/worksites/universal_worksite_glass_style.gd")
const WORLD_GRASS_MATERIAL: StandardMaterial3D = preload("res://scenes/world/world_grass_material.tres")
const WORLD_CONCRETE_MATERIAL: StandardMaterial3D = preload("res://scenes/world/world_concrete_plot_material.tres")
const WORLD_INTERLOCK_MATERIAL: StandardMaterial3D = preload("res://scenes/world/world_interlock_plot_material.tres")
const BRICK_FENCE_SCENE_PATH := "res://scenes/world/brick_fence_step_1.tscn"
const METAL_FENCE_SCENE_PATH := "res://scenes/world/world_plot_metal_fence_geometry.tscn"
const GLASS_FENCE_SCENE_PATH := "res://scenes/world/world_plot_glass_fence_geometry.tscn"
const STANDARD_GATE_SCENE_PATH := "res://scenes/world/standard_gate_step_1.tscn"
const PREMIUM_GATE_SCENE_PATH := "res://scenes/world/premium_gate_step_1.tscn"
const ELITE_GATE_SCENE_PATH := "res://scenes/world/elite_gate_step_1.tscn"
const DEFAULT_PLOT_PERIMETER_SCENE_PATH := "res://scenes/world/world_plot_default_perimeter.tscn"

# 50 hectares = 500,000 m². Equal dimensions keep the World perfectly square.
const WORLD_SIZE := 707.1067811865476
const WORLD_WIDTH := WORLD_SIZE
const WORLD_DEPTH := WORLD_SIZE
const WALK_SPEED := 5.5
const RUN_SPEED := 11.0
const WALK_ACCELERATION := 16.0
const RUN_ACCELERATION := 18.0
const DECELERATION := 20.0
const GRAVITY := 9.8
const JUMP_VELOCITY := 4.8
const BEND_SPEED := 2.75
const CAPSULE_HEIGHT := 1.84
const BEND_CAPSULE_HEIGHT := 1.10
const CAPSULE_RADIUS := 0.29
const EYE_HEIGHT := 1.62
const BEND_EYE_HEIGHT := 0.96
const LOOK_SENSITIVITY := 0.0028
const ACTION_BUTTON_SIZE := 64.0
const ACTION_BUTTON_ORBIT_CLEARANCE := 24.0
const ACTION_BUTTON_ARC_ANGLE_DEGREES := 42.0

# The 50-hectare square property uses thirty authored plots in a 6 x 5 grid.
# Twenty-four-metre asphalt lanes separate every plot and surround the outer edge.
const WORLD_PLOT_COLUMNS := 6
const WORLD_PLOT_ROWS := 5
const WORLD_PLOT_COUNT := WORLD_PLOT_COLUMNS * WORLD_PLOT_ROWS
const WORLD_ROAD_WIDTH := 24.0
const WORLD_PLOT_EDGE_MARGIN := 6.0
const WORLD_PLOT_WIDTH := (WORLD_WIDTH - 2.0 * WORLD_PLOT_EDGE_MARGIN - (WORLD_PLOT_COLUMNS + 1) * WORLD_ROAD_WIDTH) / WORLD_PLOT_COLUMNS
const WORLD_PLOT_DEPTH := (WORLD_DEPTH - 2.0 * WORLD_PLOT_EDGE_MARGIN - (WORLD_PLOT_ROWS + 1) * WORLD_ROAD_WIDTH) / WORLD_PLOT_ROWS
const WORLD_PLOT_COLUMN_PITCH := WORLD_PLOT_WIDTH + WORLD_ROAD_WIDTH
const WORLD_PLOT_ROW_PITCH := WORLD_PLOT_DEPTH + WORLD_ROAD_WIDTH

var player: CharacterBody3D
var camera: Camera3D
var camera_pivot: Node3D
var joystick: Control
var jump_button: Button
var run_button: Button
var bend_button: Button
var interaction_button: Button
var player_collision_shape: CollisionShape3D
var player_capsule: CapsuleShape3D
var bending := false
var move_axis := Vector2.ZERO
var yaw := 0.0
var pitch := 0.0
var sprinting := false
var look_touch_index := -1
var last_look_position := Vector2.ZERO
var _selected_floor_ground_id := ""
var _selected_fence_type_id := ""
var _selected_gate_type_id := ""
var _loaded_world_variant_scenes: Dictionary = {}
var _requested_world_variant_scenes: Dictionary = {}
var _world_variant_application_in_progress := false
@onready var _floor_change_panel: PanelContainer = get_node_or_null("WorldFloorChangeControls/FloorChangePanel") as PanelContainer
@onready var _floor_selection_label: Label = get_node_or_null("WorldFloorChangeControls/FloorChangePanel/FloorChangeContent/FloorSelectionLabel") as Label
@onready var _change_floor_button: Button = get_node_or_null("WorldFloorChangeControls/FloorChangePanel/FloorChangeContent/ChangeFloorButton") as Button
@onready var _world_interaction_manager: Node = get_node_or_null("WorldInteractionManager")
@onready var _building_construction_engine: Node3D = get_node_or_null("BuildingConstructionEngine") as Node3D


class WorldJoystick extends Control:
	var axis := Vector2.ZERO
	var touch_index := -1
	var knob_position := Vector2.ZERO
	var base_radius := 96.0
	var knob_radius := 42.0
	var axis_changed: Callable

	func _ready() -> void:
		custom_minimum_size = Vector2(264.0, 264.0)
		mouse_filter = Control.MOUSE_FILTER_STOP
		knob_position = size * 0.5

	func _draw() -> void:
		var center := size * 0.5
		var outer_radius := base_radius
		var inner_radius := base_radius * 0.72

		# Match the World scene's dark, polished glass buttons: deep charcoal
		# face, soft shadow, pale metallic rim and restrained bronze detailing.
		draw_circle(center + Vector2(0.0, 3.0), outer_radius + 1.5, Color(0.0, 0.0, 0.0, 0.42))
		draw_circle(center, outer_radius, Color(0.055, 0.063, 0.071, 0.82))
		draw_arc(center, outer_radius - 1.0, PI * 1.08, PI * 1.92, 64, Color(0.94, 0.91, 0.84, 0.78), 2.0, true)
		draw_arc(center, outer_radius - 2.5, -PI * 0.08, PI * 0.88, 64, Color(0.79, 0.61, 0.35, 0.38), 1.4, true)

		# A subtle inset keeps the joystick readable without giving it a
		# different visual language from the surrounding circular controls.
		draw_circle(center, inner_radius, Color(0.16, 0.18, 0.20, 0.34))
		draw_arc(center, inner_radius, PI * 1.12, PI * 1.88, 56, Color(0.91, 0.88, 0.81, 0.20), 1.2, true)

		# The moving thumb uses the same charcoal glass face and metallic edge.
		draw_circle(knob_position + Vector2(0.0, 2.0), knob_radius + 1.0, Color(0.0, 0.0, 0.0, 0.36))
		draw_circle(knob_position, knob_radius, Color(0.10, 0.11, 0.12, 0.96))
		draw_arc(knob_position, knob_radius - 1.0, PI * 1.08, PI * 1.92, 48, Color(0.96, 0.93, 0.87, 0.88), 1.8, true)
		draw_arc(knob_position, knob_radius - 2.5, -PI * 0.08, PI * 0.88, 48, Color(0.79, 0.61, 0.35, 0.46), 1.2, true)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			if event.pressed and touch_index == -1:
				touch_index = event.index
				_update_axis(event.position)
			elif not event.pressed and event.index == touch_index:
				touch_index = -1
				axis = Vector2.ZERO
				knob_position = size * 0.5
				axis_changed.call(axis)
				queue_redraw()
		elif event is InputEventScreenDrag and event.index == touch_index:
			_update_axis(event.position)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				touch_index = -2
				_update_axis(event.position)
			elif touch_index == -2:
				touch_index = -1
				axis = Vector2.ZERO
				knob_position = size * 0.5
				axis_changed.call(axis)
				queue_redraw()
		elif event is InputEventMouseMotion and touch_index == -2:
			_update_axis(event.position)

	func _update_axis(local_position: Vector2) -> void:
		var center := size * 0.5
		var offset := local_position - center
		if offset.length() > base_radius:
			offset = offset.normalized() * base_radius
		knob_position = center + offset
		axis = Vector2(offset.x / base_radius, -offset.y / base_radius).limit_length(1.0)
		axis_changed.call(axis)
		queue_redraw()


func _ready() -> void:
	# Keep the World responsive while plot assemblies are created in small batches.
	# The landing-page loading overlay remains visible until every stage completes.
	set_process(false)
	set_process_input(false)
	set_physics_process(false)
	set_meta("world_initialization_state", "loading")
	_report_world_loading_progress(0.04, "Preparing the World layout...")
	await get_tree().process_frame

	set_meta("world_area_hectares", 50.0)
	set_meta("world_area_square_metres", WORLD_WIDTH * WORLD_DEPTH)
	set_meta("world_dimensions_metres", Vector2(WORLD_WIDTH, WORLD_DEPTH))
	set_meta("ground_design", "30_authored_rectangular_grass_plots_with_perimeter_asphalt_roads")
	set_meta("plot_count", WORLD_PLOT_COUNT)
	set_meta("plot_grid_columns", WORLD_PLOT_COLUMNS)
	set_meta("plot_grid_rows", WORLD_PLOT_ROWS)
	set_meta("plot_dimensions_metres", Vector2(WORLD_PLOT_WIDTH, WORLD_PLOT_DEPTH))
	set_meta("road_width_metres", WORLD_ROAD_WIDTH)
	set_meta("road_grid_type", "6x5_rectangular_plots_with_four_sided_asphalt_perimeters")
	var world_plots := get_node_or_null("WorldPlots") as Node3D
	var world_fences := get_node_or_null("WorldPlotFences") as Node3D
	if not is_instance_valid(world_plots) or world_plots.get_child_count() != WORLD_PLOT_COUNT:
		push_error("[World] The authored 30-plot WorldPlots scene is missing or incomplete.")
		set_meta("world_initialization_state", "failed")
		_report_world_loading_progress(1.0, "World setup failed.")
		return
	if not is_instance_valid(world_fences):
		push_error("[World] The authored WorldPlotFences root is missing.")
		set_meta("world_initialization_state", "failed")
		_report_world_loading_progress(1.0, "World setup failed.")
		return
	world_plots.set_meta("plot_count", WORLD_PLOT_COUNT)
	world_plots.set_meta("plot_grid_columns", WORLD_PLOT_COLUMNS)
	world_plots.set_meta("plot_grid_rows", WORLD_PLOT_ROWS)

	_report_world_loading_progress(0.10, "Loading the default Wood perimeter assembly...")
	var default_perimeter_scene := await _load_world_variant_scene(DEFAULT_PLOT_PERIMETER_SCENE_PATH, 0.10, 0.20, "Loading the default Wood geometry...")
	if default_perimeter_scene == null:
		push_error("[World] The authored default Wood perimeter assembly could not be loaded.")
		set_meta("world_initialization_state", "failed")
		_report_world_loading_progress(1.0, "World setup failed.")
		return

	# Instantiating all 30 detailed fences in one PackedScene.instantiate() caused
	# a long main-thread hitch. Create one authored perimeter per frame instead.
	for plot_index in range(WORLD_PLOT_COUNT):
		var plot_name := "Plot_%02d" % (plot_index + 1)
		var plot := world_plots.get_node_or_null(plot_name) as Node3D
		if not is_instance_valid(plot):
			push_error("[World] The authored plot %s is missing." % plot_name)
			set_meta("world_initialization_state", "failed")
			_report_world_loading_progress(1.0, "World setup failed.")
			return
		var perimeter := default_perimeter_scene.instantiate() as Node3D
		if not is_instance_valid(perimeter):
			push_error("[World] The default perimeter could not be instantiated for %s." % plot_name)
			set_meta("world_initialization_state", "failed")
			_report_world_loading_progress(1.0, "World setup failed.")
			return
		var plot_id := "WORLD-%02d" % (plot_index + 1)
		perimeter.name = "PlotFence_%02d" % (plot_index + 1)
		perimeter.position = plot.position
		perimeter.scale = Vector3(1.0, 1.4, 1.0)
		perimeter.set_meta("plot_id", plot_id)
		perimeter.set_meta("fence_height_scale", 1.4)
		perimeter.set_meta("brick_fence_scene", BRICK_FENCE_SCENE_PATH)
		var north_gate := perimeter.get_node_or_null("NorthWoodGate") as Node3D
		var south_gate := perimeter.get_node_or_null("SouthWoodGate") as Node3D
		if not is_instance_valid(north_gate) or not is_instance_valid(south_gate):
			perimeter.free()
			push_error("[World] The default North/South Wood gates are missing from %s." % plot_name)
			set_meta("world_initialization_state", "failed")
			_report_world_loading_progress(1.0, "World setup failed.")
			return
		north_gate.set_meta("plot_id", plot_id)
		north_gate.set_meta("gate_side", "north")
		south_gate.set_meta("plot_id", plot_id)
		south_gate.set_meta("gate_side", "south")
		world_fences.add_child(perimeter)
		var fraction := float(plot_index + 1) / float(WORLD_PLOT_COUNT)
		_report_world_loading_progress(
			0.20 + fraction * 0.40,
			"Building default Wood perimeters (%d/%d)..." % [plot_index + 1, WORLD_PLOT_COUNT]
		)
		await get_tree().process_frame
	world_fences.set_meta("wood_gate_count", WORLD_PLOT_COUNT * 2)
	world_fences.set_meta("default_perimeter_count", WORLD_PLOT_COUNT)
	set_meta("world_default_perimeter_count", WORLD_PLOT_COUNT)

	_report_world_loading_progress(0.64, "Creating the player and camera...")
	await get_tree().process_frame
	_build_player()

	_report_world_loading_progress(0.76, "Building mobile and desktop controls...")
	await get_tree().process_frame
	_build_controls()

	# The phone builds its multi-page interface in its own small batches. Wait
	# for that deferred setup as well; otherwise the loading screen could vanish
	# while hidden phone pages and their shared glass buttons are still missing.
	var world_phone := get_node_or_null("WorldPhone")
	var phone_setup_frames := 0
	while is_instance_valid(world_phone) and str(world_phone.get_meta("phone_host_scene", "")) != "world" and phone_setup_frames < 180:
		var phone_fraction := clampf(float(phone_setup_frames) / 180.0, 0.0, 1.0)
		_report_world_loading_progress(
			0.76 + phone_fraction * 0.10,
			"Preparing the World phone interface..."
		)
		await get_tree().process_frame
		phone_setup_frames += 1
	if not is_instance_valid(world_phone) or str(world_phone.get_meta("phone_host_scene", "")) != "world":
		push_error("[World] The World phone interface did not finish initialization.")
		set_meta("world_initialization_state", "failed")
		_report_world_loading_progress(1.0, "World setup failed.")
		return

	_report_world_loading_progress(0.88, "Connecting movement and gate interactions...")
	await get_tree().process_frame
	_ensure_movement_input_actions()
	if is_instance_valid(_world_interaction_manager) and _world_interaction_manager.has_method("configure") and is_instance_valid(interaction_button):
		_world_interaction_manager.call(
			"configure",
			camera,
			player,
			interaction_button,
			Callable(self, "_get_world_interaction_action"),
			Callable(self, "_handle_world_component_interaction"),
			2.8,
			8,
			1
		)
	else:
		push_error("[World] The authored contextual gate interaction system is unavailable.")
	if is_instance_valid(_change_floor_button):
		if not _change_floor_button.pressed.is_connected(_on_change_floor_button_pressed):
			_change_floor_button.pressed.connect(_on_change_floor_button_pressed)
		_change_floor_button.add_theme_font_override("font", WorksiteGlassStyle.make_strong_font())
		_change_floor_button.set_meta("button_visual_design", "plot_worksite_glass_panel")
	_update_floor_change_button_state()

	_report_world_loading_progress(0.96, "Finalizing the World...")
	await get_tree().process_frame
	set_process(true)
	set_process_input(true)
	set_physics_process(true)
	if not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await get_tree().process_frame
	set_meta("world_initialization_state", "complete")
	_report_world_loading_progress(1.0, "World ready.")
	world_loading_completed.emit()


func _report_world_loading_progress(progress: float, status: String) -> void:
	var normalized_progress := clampf(progress, 0.0, 1.0)
	set_meta("world_loading_progress", normalized_progress)
	set_meta("world_loading_status", status)
	world_loading_progress.emit(normalized_progress, status)



func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "PlayerCharacter"
	# Start on the authored surface of Plot_15. The world origin is the
	# central asphalt intersection between Plot_15 and Plot_16, not a plot.
	var starting_plot := get_node_or_null("WorldPlots/Plot_15") as Node3D
	if is_instance_valid(starting_plot):
		player.position = starting_plot.position
	else:
		push_error("[World] Plot_15 is unavailable; cannot place the player on a plot.")
		player.position = Vector3(-WORLD_PLOT_COLUMN_PITCH * 0.5, 0.0, 0.0)
	player.collision_layer = 1
	player.collision_mask = 1
	player.floor_snap_length = 0.28
	player.safe_margin = 0.06
	player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	player.set_meta("character_profile", "same_first_person_capsule_controller_as_company_campus")
	player.set_meta("walk_speed_max_metres_per_second", WALK_SPEED)
	player.set_meta("run_speed_max_metres_per_second", RUN_SPEED)
	var capsule := CapsuleShape3D.new()
	capsule.radius = CAPSULE_RADIUS
	capsule.height = CAPSULE_HEIGHT
	var collision := CollisionShape3D.new()
	collision.name = "Humanoid_Collision"
	capsule.height = CAPSULE_HEIGHT
	player_capsule = capsule
	collision.shape = capsule
	collision.position.y = CAPSULE_HEIGHT * 0.5
	player_collision_shape = collision
	player.add_child(collision)
	camera_pivot = Node3D.new()
	camera_pivot.name = "FirstPersonCameraPivot"
	camera_pivot.position = Vector3(0.0, EYE_HEIGHT, 0.0)
	player.add_child(camera_pivot)
	camera = Camera3D.new()
	camera.name = "PlayerCamera"
	camera.position = Vector3.ZERO
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 75.0
	camera.near = 0.1
	# Match the terrain chunks' 420 m visibility limit; Godot also frustum-culls
	# mesh instances outside the camera's actual view automatically.
	camera.far = 420.0
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera_pivot.add_child(camera)
	add_child(player)
	camera.make_current()


func _build_controls() -> void:
	var layer := CanvasLayer.new()
	layer.name = "WorldControlsLayer"
	layer.layer = 20
	add_child(layer)
	var root := Control.new()
	root.name = "WorldControls"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	layer.add_child(root)

	var back := _make_worksite_glass_button("BackToLanding", "BACK", 64.0, 12)
	back.position = Vector2(18.0, 18.0)
	back.pressed.connect(_on_back_pressed)
	root.add_child(back)

	joystick = WorldJoystick.new()
	joystick.name = "MovementJoystick"
	joystick.set_meta("joystick_visual_design", "world_glossy_glass_button")
	joystick.anchor_left = 0.0
	joystick.anchor_top = 1.0
	joystick.anchor_right = 0.0
	joystick.anchor_bottom = 1.0
	joystick.offset_left = 22.0
	joystick.offset_top = -290.0
	joystick.offset_right = 286.0
	joystick.offset_bottom = -26.0
	joystick.axis_changed = _on_joystick_changed
	root.add_child(joystick)

	bend_button = _make_worksite_glass_button("BendButton", "BEND", ACTION_BUTTON_SIZE, 12)
	bend_button.toggle_mode = true
	_position_action_button_on_joystick_arc(bend_button, -ACTION_BUTTON_ARC_ANGLE_DEGREES)
	bend_button.toggled.connect(_on_bend_toggled)
	root.add_child(bend_button)

	run_button = _make_worksite_glass_button("RunButton", "RUN", ACTION_BUTTON_SIZE, 12)
	run_button.toggle_mode = true
	_position_action_button_on_joystick_arc(run_button, 0.0)
	run_button.toggled.connect(_on_run_toggled)
	root.add_child(run_button)

	jump_button = _make_worksite_glass_button("JumpButton", "JUMP", ACTION_BUTTON_SIZE, 12)
	_position_action_button_on_joystick_arc(jump_button, ACTION_BUTTON_ARC_ANGLE_DEGREES)
	jump_button.pressed.connect(_request_jump)
	root.add_child(jump_button)

	interaction_button = _make_worksite_glass_button("WorldInteractionButton", "OPEN", ACTION_BUTTON_SIZE, 12)
	interaction_button.anchor_left = 1.0
	interaction_button.anchor_right = 1.0
	interaction_button.anchor_top = 0.0
	interaction_button.anchor_bottom = 0.0
	interaction_button.offset_left = -82.0
	interaction_button.offset_right = -18.0
	interaction_button.offset_top = 18.0
	interaction_button.offset_bottom = 82.0
	interaction_button.set_meta("control_side", "right")
	interaction_button.tooltip_text = "Open or close the wooden plot gate."
	interaction_button.visible = false
	root.add_child(interaction_button)

	var world_phone := get_node_or_null("WorldPhone")
	if is_instance_valid(world_phone):
		world_phone.worksite_launch_requested.connect(_on_world_phone_worksite_launch_requested)
		world_phone.project_launch_requested.connect(_on_world_phone_project_launch_requested)
		world_phone.call_deferred("setup", root, self)
	else:
		push_error("[World] The authored WorldPhone component is missing.")



func set_world_controls_visible(controls_visible: bool) -> void:
	# CanvasLayer visibility is independent of its Node3D parent. Explicitly
	# control this layer whenever another full-screen page covers the World.
	var controls_layer := get_node_or_null("WorldControlsLayer") as CanvasLayer
	if not is_instance_valid(controls_layer):
		push_warning("[World] WorldControlsLayer is unavailable.")
		return
	controls_layer.visible = controls_visible
	if is_instance_valid(_world_interaction_manager):
		_world_interaction_manager.call("set_interaction_suppressed", not controls_visible)
	var floor_controls_layer := get_node_or_null("WorldFloorChangeControls") as CanvasLayer
	if is_instance_valid(floor_controls_layer):
		floor_controls_layer.visible = controls_visible and (not _selected_floor_ground_id.is_empty() or not _selected_fence_type_id.is_empty() or not _selected_gate_type_id.is_empty())
	_update_floor_change_button_state()
	if not controls_visible:
		move_axis = Vector2.ZERO
		sprinting = false
		if is_instance_valid(run_button):
			run_button.set_pressed_no_signal(false)
		set_bending(false)
		if is_instance_valid(joystick):
			joystick.axis = Vector2.ZERO
			joystick.knob_position = joystick.size * 0.5
			joystick.queue_redraw()


func _ensure_movement_input_actions() -> void:
	var bindings := {
		"move_left": KEY_A,
		"move_right": KEY_D,
		"move_forward": KEY_W,
		"move_back": KEY_S
	}
	for action_name in bindings:
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		var key_event := InputEventKey.new()
		key_event.keycode = bindings[action_name]
		if not InputMap.action_has_event(action_name, key_event):
			InputMap.action_add_event(action_name, key_event)


func _make_worksite_glass_button(
	button_name: String,
	caption: String,
	diameter: float,
	font_size: int
) -> Button:
	var button := WorksiteGlassButtonScript.new() as Button
	button.name = button_name
	button.set("show_arrow", false)
	button.set("caption", caption)
	button.set("caption_font_size", font_size)
	button.set("button_diameter", diameter)
	button.custom_minimum_size = Vector2.ONE * diameter
	button.set_meta("button_visual_design", "plot_worksite_glass_round")
	button.add_theme_font_override("font", WorksiteGlassStyle.make_strong_font())
	button.focus_mode = Control.FOCUS_NONE
	return button


func _get_world_interaction_action(target: Node, _shape_index: int) -> String:
	if not is_instance_valid(target):
		return ""
	var interaction_type := str(target.get_meta("interaction_type", ""))
	if interaction_type == "building_door":
		var door := target.get_parent() as Node3D
		if not is_instance_valid(door) or not door.has_method("get_interaction_action"):
			return ""
		return str(door.call("get_interaction_action"))
	if interaction_type == "building_glass_window":
		var window := target.get_parent() as Node3D
		if not is_instance_valid(window) or not window.has_method("get_interaction_action"):
			return ""
		return str(window.call("get_interaction_action"))
	if interaction_type not in ["plot_wood_gate", "plot_gate"]:
		return ""
	var gate := target.get_parent() as Node3D
	if not is_instance_valid(gate) or not gate.has_method("get_interaction_action"):
		return ""
	return str(gate.call("get_interaction_action"))

func _handle_world_component_interaction(target: Node, _shape_index: int) -> bool:
	if not is_instance_valid(target):
		return false
	var interaction_type := str(target.get_meta("interaction_type", ""))
	if interaction_type == "building_door":
		var door := target.get_parent() as Node3D
		if not is_instance_valid(door) or not door.has_method("toggle_door"):
			return false
		var door_player_position := player.global_position if is_instance_valid(player) else door.global_position
		return bool(door.call("toggle_door", door_player_position))
	if interaction_type == "building_glass_window":
		var window := target.get_parent() as Node3D
		if not is_instance_valid(window) or not window.has_method("toggle_window"):
			return false
		var player_position := player.global_position if is_instance_valid(player) else window.global_position
		return bool(window.call("toggle_window", player_position))
	if interaction_type not in ["plot_wood_gate", "plot_gate"]:
		return false
	var gate := target.get_parent() as Node3D
	if not is_instance_valid(gate) or not gate.has_method("toggle_gate"):
		return false
	return bool(gate.call("toggle_gate"))

func _position_action_button_on_joystick_arc(button: Button, angle_degrees: float) -> void:
	var world_joystick := joystick as WorldJoystick
	if not is_instance_valid(world_joystick):
		return

	# Maintain a clear 24 px gap from the joystick's drawn outer ring; the smaller 64 px controls preserve the same spacing.
	# A slightly tighter 42-degree spread reduces the vertical spacing while
	# keeping Bend, Run and Jump arranged along one smooth circular arc.
	var button_radius := ACTION_BUTTON_SIZE * 0.5
	var orbit_radius := world_joystick.base_radius + button_radius + ACTION_BUTTON_ORBIT_CLEARANCE
	var joystick_center_from_bottom := Vector2(
		(world_joystick.offset_left + world_joystick.offset_right) * 0.5,
		(world_joystick.offset_top + world_joystick.offset_bottom) * 0.5
	)
	var button_center := joystick_center_from_bottom + Vector2.RIGHT.rotated(deg_to_rad(angle_degrees)) * orbit_radius

	button.anchor_left = 0.0
	button.anchor_right = 0.0
	button.anchor_top = 1.0
	button.anchor_bottom = 1.0
	button.offset_left = button_center.x - button_radius
	button.offset_right = button_center.x + button_radius
	button.offset_top = button_center.y - button_radius
	button.offset_bottom = button_center.y + button_radius
	button.custom_minimum_size = Vector2.ONE * ACTION_BUTTON_SIZE
	button.set_meta("joystick_orbit_radius", orbit_radius)
	button.set_meta("joystick_arc_angle_degrees", angle_degrees)


func _on_joystick_changed(value: Vector2) -> void:
	move_axis = value


func _on_run_toggled(enabled: bool) -> void:
	set_running(enabled)

func set_running(enabled: bool) -> void:
	sprinting = enabled and not bending
	if is_instance_valid(run_button) and run_button.button_pressed != sprinting:
		run_button.set_pressed_no_signal(sprinting)

func _on_bend_toggled(enabled: bool) -> void:
	set_bending(enabled)

func set_bending(enabled: bool) -> void:
	bending = enabled
	if bending:
		set_running(false)
	if is_instance_valid(player_capsule):
		player_capsule.height = BEND_CAPSULE_HEIGHT if bending else CAPSULE_HEIGHT
	if is_instance_valid(player_collision_shape):
		player_collision_shape.position.y = (BEND_CAPSULE_HEIGHT if bending else CAPSULE_HEIGHT) * 0.5
	if is_instance_valid(camera_pivot):
		camera_pivot.position.y = BEND_EYE_HEIGHT if bending else EYE_HEIGHT
	if is_instance_valid(bend_button) and bend_button.button_pressed != bending:
		bend_button.set_pressed_no_signal(bending)


func _on_world_phone_worksite_launch_requested(_worksite_id: String) -> void:
	construction_worksite_requested.emit()


func _on_world_phone_project_launch_requested() -> void:
	project_launch_requested.emit()


func transport_to_world_plot(plot_index: int) -> bool:
	if not is_instance_valid(player) or plot_index < 0 or plot_index >= WORLD_PLOT_COUNT:
		return false
	var plots_root := get_node_or_null("WorldPlots") as Node3D
	var plot := plots_root.get_node_or_null("Plot_%02d" % (plot_index + 1)) as Node3D if is_instance_valid(plots_root) else null
	if not is_instance_valid(plot):
		return false
	player.velocity = Vector3.ZERO
	player.global_position = plot.global_position
	player.reset_physics_interpolation()
	set_meta("last_explore_world_plot", plot_index + 1)
	_update_floor_change_button_state()
	return true


func _request_jump() -> void:
	if is_instance_valid(player) and player.is_on_floor():
		player.velocity.y = JUMP_VELOCITY


func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	var keyboard_axis := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	var direction_input := move_axis if move_axis.length_squared() > 0.0025 else keyboard_axis
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var direction := (right * direction_input.x + forward * direction_input.y).normalized()
	var running := (sprinting or Input.is_key_pressed(KEY_SHIFT)) and not bending
	var speed := RUN_SPEED if running else (BEND_SPEED if bending else WALK_SPEED)
	var target := direction * speed
	var current := Vector3(player.velocity.x, 0.0, player.velocity.z)
	var acceleration := RUN_ACCELERATION if running and direction.length_squared() > 0.0 else WALK_ACCELERATION
	if direction.is_zero_approx():
		acceleration = DECELERATION
	var smoothed := current.move_toward(target, acceleration * delta)
	player.velocity.x = smoothed.x
	player.velocity.z = smoothed.z
	if not player.is_on_floor():
		player.velocity.y -= GRAVITY * delta
	elif player.velocity.y < 0.0:
		player.velocity.y = -0.2
	if Input.is_key_pressed(KEY_SPACE) and player.is_on_floor():
		player.velocity.y = JUMP_VELOCITY
	player.move_and_slide()
	player.global_position.x = clampf(player.global_position.x, -WORLD_WIDTH * 0.5 + 1.0, WORLD_WIDTH * 0.5 - 1.0)
	player.global_position.z = clampf(player.global_position.z, -WORLD_DEPTH * 0.5 + 1.0, WORLD_DEPTH * 0.5 - 1.0)
	_update_floor_change_button_state()


func set_floor_change_mode(ground_id: String) -> bool:
	if ground_id not in ["natural_grass", "concrete_ground", "interlock_tiles"]:
		return false
	if not is_instance_valid(_floor_change_panel) or not is_instance_valid(_floor_selection_label) or not is_instance_valid(_change_floor_button):
		push_warning("[World] The authored floor-change controls are unavailable.")
		return false
	_selected_floor_ground_id = ground_id
	_selected_fence_type_id = ""
	_selected_gate_type_id = ""
	match ground_id:
		"natural_grass":
			_floor_selection_label.text = "NATURAL GRASS"
		"concrete_ground":
			_floor_selection_label.text = "CONCRETE"
		"interlock_tiles":
			_floor_selection_label.text = "INTERLOCK"
	var floor_controls_layer := get_node_or_null("WorldFloorChangeControls") as CanvasLayer
	_floor_change_panel.visible = true
	if is_instance_valid(floor_controls_layer):
		floor_controls_layer.visible = true
	set_meta("selected_floor_ground_id", _selected_floor_ground_id)
	set_meta("floor_change_mode_armed", true)
	set_meta("selected_fence_type_id", "")
	set_meta("fence_change_mode_armed", false)
	set_meta("selected_gate_type_id", "")
	set_meta("gate_change_mode_armed", false)
	_update_floor_change_button_state()
	return true


func set_fence_change_mode(fence_type_id: String) -> bool:
	if fence_type_id not in ["wood_fence", "brick_fence", "metal_fence", "glass_fence"]:
		return false
	if not is_instance_valid(_floor_change_panel) or not is_instance_valid(_floor_selection_label) or not is_instance_valid(_change_floor_button):
		push_warning("[World] The authored plot-change controls are unavailable.")
		return false
	_selected_floor_ground_id = ""
	_selected_fence_type_id = fence_type_id
	_selected_gate_type_id = ""
	if fence_type_id != "wood_fence":
		_begin_world_variant_load(_get_fence_scene_path(fence_type_id))
	_floor_selection_label.text = "BRICK FENCE" if fence_type_id == "brick_fence" else ("METAL FENCE" if fence_type_id == "metal_fence" else ("GLASS FENCE" if fence_type_id == "glass_fence" else "WOOD FENCE"))
	_floor_change_panel.visible = true
	var floor_controls_layer := get_node_or_null("WorldFloorChangeControls") as CanvasLayer
	if is_instance_valid(floor_controls_layer):
		floor_controls_layer.visible = true
	set_meta("selected_floor_ground_id", "")
	set_meta("floor_change_mode_armed", false)
	set_meta("selected_fence_type_id", _selected_fence_type_id)
	set_meta("fence_change_mode_armed", true)
	set_meta("selected_gate_type_id", "")
	set_meta("gate_change_mode_armed", false)
	_update_floor_change_button_state()
	return true


func set_gate_change_mode(gate_type_id: String) -> bool:
	if gate_type_id not in ["wood_gate", "standard_gate", "premium_gate", "elite_gate"]:
		return false
	if not is_instance_valid(_floor_change_panel) or not is_instance_valid(_floor_selection_label) or not is_instance_valid(_change_floor_button):
		push_warning("[World] The authored plot-change controls are unavailable.")
		return false
	_selected_floor_ground_id = ""
	_selected_fence_type_id = ""
	_selected_gate_type_id = gate_type_id
	if gate_type_id != "wood_gate":
		_begin_world_variant_load(_get_gate_scene_path(gate_type_id))
	_floor_selection_label.text = "ELITE GATE" if gate_type_id == "elite_gate" else ("PREMIUM GATE" if gate_type_id == "premium_gate" else ("STANDARD GATE" if gate_type_id == "standard_gate" else "WOOD GATE"))
	_floor_change_panel.visible = true
	var floor_controls_layer := get_node_or_null("WorldFloorChangeControls") as CanvasLayer
	if is_instance_valid(floor_controls_layer):
		floor_controls_layer.visible = true
	set_meta("selected_floor_ground_id", "")
	set_meta("floor_change_mode_armed", false)
	set_meta("selected_fence_type_id", "")
	set_meta("fence_change_mode_armed", false)
	set_meta("selected_gate_type_id", _selected_gate_type_id)
	set_meta("gate_change_mode_armed", true)
	_update_floor_change_button_state()
	return true


func get_current_world_plot() -> Node3D:
	if not is_instance_valid(player):
		return null
	var plots_root := get_node_or_null("WorldPlots") as Node3D
	if not is_instance_valid(plots_root):
		return null
	for plot_value in plots_root.get_children():
		var plot := plot_value as Node3D
		if not is_instance_valid(plot):
			continue
		var ground := plot.get_node_or_null("PlotGround") as MeshInstance3D
		var plane: PlaneMesh = ground.mesh as PlaneMesh if is_instance_valid(ground) else null
		if plane == null:
			continue
		var local_position := plot.to_local(player.global_position)
		if absf(local_position.x) <= plane.size.x * 0.5 and absf(local_position.z) <= plane.size.y * 0.5:
			return plot
	return null


func construct_building_on_current_plot(width_metres: int, depth_metres: int, building_shape: String = "SQUARED") -> bool:
	var current_plot := get_current_world_plot()
	if not is_instance_valid(current_plot):
		push_warning("[World] Move onto a plot before approving a building.")
		return false
	if not is_instance_valid(_building_construction_engine):
		push_error("[World] The reusable BuildingConstructionEngine node is missing.")
		return false
	var building := _building_construction_engine.call(
		"place_building_on_plot",
		current_plot,
		float(width_metres),
		float(depth_metres),
		building_shape
	) as Node3D
	return is_instance_valid(building)


func construct_building_with_configuration(configuration: Dictionary) -> bool:
	var current_plot := get_current_world_plot()
	if not is_instance_valid(current_plot):
		push_warning("[World] Move onto a plot before approving a building.")
		return false
	if not is_instance_valid(_building_construction_engine):
		push_error("[World] The reusable BuildingConstructionEngine node is missing.")
		return false
	var width_metres := float(configuration.get("width_metres", 0.0))
	var depth_metres := float(configuration.get("depth_metres", 0.0))
	var building_shape := str(configuration.get("shape", "SQUARED"))
	if width_metres <= 0.0 or depth_metres <= 0.0:
		push_warning("[World] The approved building configuration has invalid dimensions.")
		return false
	var building := _building_construction_engine.call(
		"place_building_on_plot",
		current_plot,
		width_metres,
		depth_metres,
		building_shape,
		configuration
	) as Node3D
	return is_instance_valid(building)


func _update_floor_change_button_state() -> void:
	if not is_instance_valid(_change_floor_button):
		return
	var current_plot := get_current_world_plot()
	var has_selected_finish := not _selected_floor_ground_id.is_empty() or not _selected_fence_type_id.is_empty() or not _selected_gate_type_id.is_empty()
	var can_change_plot := has_selected_finish and is_instance_valid(current_plot) and not _world_variant_application_in_progress
	_change_floor_button.disabled = not can_change_plot
	if can_change_plot:
		var plot_id := str(current_plot.get_meta("plot_id", current_plot.name))
		var action_name := "gate" if not _selected_gate_type_id.is_empty() else ("fence" if not _selected_fence_type_id.is_empty() else "floor finish")
		_change_floor_button.tooltip_text = "Apply this %s to %s." % [action_name, plot_id]
	elif not _selected_gate_type_id.is_empty():
		_change_floor_button.tooltip_text = "Enter a plot to change its gate."
	elif not _selected_fence_type_id.is_empty():
		_change_floor_button.tooltip_text = "Enter a plot to change its fence."
	elif not _selected_floor_ground_id.is_empty():
		_change_floor_button.tooltip_text = "Enter a plot to enable floor changes."
	else:
		_change_floor_button.tooltip_text = "Select a floor finish, fence or gate in Plot Worksite to enable a change."


func _on_change_floor_button_pressed() -> void:
	var current_plot := get_current_world_plot()
	if not _selected_gate_type_id.is_empty():
		var selected_gate_type := _selected_gate_type_id
		_world_variant_application_in_progress = true
		set_meta("world_variant_application_in_progress", true)
		_change_floor_button.disabled = true
		_floor_selection_label.text = "LOADING " + selected_gate_type.replace("_", " ").to_upper() + "..."
		var gate_applied := false
		if is_instance_valid(current_plot):
			gate_applied = await _apply_gate_type_to_plot(current_plot, selected_gate_type)
		if not gate_applied:
			_world_variant_application_in_progress = false
			set_meta("world_variant_application_in_progress", false)
			_floor_selection_label.text = selected_gate_type.replace("_", " ").to_upper()
			_update_floor_change_button_state()
			return
		_world_variant_application_in_progress = false
		set_meta("world_variant_application_in_progress", false)
		var gate_plot_id := str(current_plot.get_meta("plot_id", current_plot.name))
		current_plot.set_meta("gate_type", selected_gate_type)
		current_plot.set_meta("gate_finish_changed", true)
		set_meta("last_gate_changed_plot_id", gate_plot_id)
		set_meta("last_gate_changed_type", selected_gate_type)
		_selected_gate_type_id = ""
		set_meta("selected_gate_type_id", "")
		set_meta("gate_change_mode_armed", false)
		_floor_change_panel.visible = false
		var gate_controls_layer := get_node_or_null("WorldFloorChangeControls") as CanvasLayer
		if is_instance_valid(gate_controls_layer):
			gate_controls_layer.visible = false
		_update_floor_change_button_state()
		return
	if not _selected_fence_type_id.is_empty():
		var selected_fence_type := _selected_fence_type_id
		_world_variant_application_in_progress = true
		set_meta("world_variant_application_in_progress", true)
		_change_floor_button.disabled = true
		_floor_selection_label.text = "LOADING " + selected_fence_type.replace("_", " ").to_upper() + "..."
		var fence_applied := false
		if is_instance_valid(current_plot):
			fence_applied = await _apply_fence_type_to_plot(current_plot, selected_fence_type)
		if not fence_applied:
			_world_variant_application_in_progress = false
			set_meta("world_variant_application_in_progress", false)
			_floor_selection_label.text = selected_fence_type.replace("_", " ").to_upper()
			_update_floor_change_button_state()
			return
		_world_variant_application_in_progress = false
		set_meta("world_variant_application_in_progress", false)
		var fence_plot_id := str(current_plot.get_meta("plot_id", current_plot.name))
		current_plot.set_meta("fence_type", selected_fence_type)
		set_meta("last_fence_changed_plot_id", fence_plot_id)
		set_meta("last_fence_changed_type", selected_fence_type)
		_selected_fence_type_id = ""
		set_meta("selected_fence_type_id", "")
		set_meta("fence_change_mode_armed", false)
		_floor_change_panel.visible = false
		var fence_controls_layer := get_node_or_null("WorldFloorChangeControls") as CanvasLayer
		if is_instance_valid(fence_controls_layer):
			fence_controls_layer.visible = false
		_update_floor_change_button_state()
		return
	if _selected_floor_ground_id.is_empty() or not is_instance_valid(current_plot):
		_update_floor_change_button_state()
		return
	var ground := current_plot.get_node_or_null("PlotGround") as MeshInstance3D
	if not is_instance_valid(ground):
		_update_floor_change_button_state()
		return
	if _selected_floor_ground_id == "natural_grass":
		ground.material_override = WORLD_GRASS_MATERIAL
	else:
		ground.material_override = _get_plot_floor_material(_selected_floor_ground_id)
	ground.set_meta("ground_type", _selected_floor_ground_id)
	ground.set_meta("floor_finish_source", "plot_worksite_world_change")
	var plot_id := str(current_plot.get_meta("plot_id", current_plot.name))
	current_plot.set_meta("ground_type", _selected_floor_ground_id)
	current_plot.set_meta("floor_finish_changed", true)
	set_meta("last_floor_changed_plot_id", plot_id)
	set_meta("last_floor_changed_ground_id", _selected_floor_ground_id)

	# A selected finish is a one-plot action. Clear and hide it immediately
	# after a successful change; another plot requires a fresh Worksite choice.
	_selected_floor_ground_id = ""
	set_meta("selected_floor_ground_id", "")
	set_meta("floor_change_mode_armed", false)
	_floor_change_panel.visible = false
	var floor_controls_layer := get_node_or_null("WorldFloorChangeControls") as CanvasLayer
	if is_instance_valid(floor_controls_layer):
		floor_controls_layer.visible = false
	_update_floor_change_button_state()


func _get_fence_scene_path(fence_type_id: String) -> String:
	match fence_type_id:
		"brick_fence":
			return BRICK_FENCE_SCENE_PATH
		"metal_fence":
			return METAL_FENCE_SCENE_PATH
		"glass_fence":
			return GLASS_FENCE_SCENE_PATH
		_:
			return ""


func _get_fence_node_name(fence_type_id: String) -> String:
	match fence_type_id:
		"brick_fence":
			return "BrickFence"
		"metal_fence":
			return "MetalFence"
		"glass_fence":
			return "GlassFence"
		_:
			return ""


func _get_gate_scene_path(gate_type_id: String) -> String:
	match gate_type_id:
		"standard_gate":
			return STANDARD_GATE_SCENE_PATH
		"premium_gate":
			return PREMIUM_GATE_SCENE_PATH
		"elite_gate":
			return ELITE_GATE_SCENE_PATH
		_:
			return ""


func _get_gate_suffix(gate_type_id: String) -> String:
	match gate_type_id:
		"standard_gate":
			return "Standard"
		"premium_gate":
			return "Premium"
		"elite_gate":
			return "Elite"
		_:
			return "Wood"


func _begin_world_variant_load(scene_path: String) -> void:
	if scene_path.is_empty() or _loaded_world_variant_scenes.has(scene_path) or _requested_world_variant_scenes.has(scene_path):
		return
	if ResourceLoader.has_cached(scene_path):
		var cached_scene := ResourceLoader.load(scene_path, "PackedScene", ResourceLoader.CACHE_MODE_REUSE) as PackedScene
		if cached_scene != null:
			_loaded_world_variant_scenes[scene_path] = cached_scene
			return
	var request_error := ResourceLoader.load_threaded_request(scene_path, "PackedScene", true, ResourceLoader.CACHE_MODE_REUSE)
	if request_error == OK or request_error == ERR_BUSY:
		_requested_world_variant_scenes[scene_path] = true
	else:
		push_error("[World] Could not start background loading for %s (error %d)." % [scene_path, request_error])


func _load_world_variant_scene(
	scene_path: String,
	progress_start: float = -1.0,
	progress_end: float = -1.0,
	progress_status: String = ""
) -> PackedScene:
	if scene_path.is_empty():
		return null
	if _loaded_world_variant_scenes.has(scene_path):
		return _loaded_world_variant_scenes[scene_path] as PackedScene
	_begin_world_variant_load(scene_path)
	var progress: Array = []
	while true:
		var status := ResourceLoader.load_threaded_get_status(scene_path, progress)
		if not progress_status.is_empty() and progress_start >= 0.0 and progress_end >= progress_start:
			var resource_fraction := float(progress[0]) if not progress.is_empty() else 0.0
			_report_world_loading_progress(
				lerpf(progress_start, progress_end, clampf(resource_fraction, 0.0, 1.0)),
				progress_status
			)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var packed_scene := ResourceLoader.load_threaded_get(scene_path) as PackedScene
			if packed_scene != null:
				_loaded_world_variant_scenes[scene_path] = packed_scene
			_requested_world_variant_scenes.erase(scene_path)
			return packed_scene
		if status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_requested_world_variant_scenes.erase(scene_path)
			push_error("[World] Background loading failed for %s." % scene_path)
			return null
		await get_tree().process_frame
	return null


func _set_fence_physics_enabled(fence_root: Node3D, enabled: bool) -> bool:
	var physics := fence_root.get_node_or_null("FencePhysics") as StaticBody3D
	if not is_instance_valid(physics):
		return false
	physics.collision_layer = 1 if enabled else 0
	physics.collision_mask = 1 if enabled else 0
	return true


func _apply_fence_type_to_plot(current_plot: Node3D, fence_type_id: String) -> bool:
	if fence_type_id not in ["wood_fence", "brick_fence", "metal_fence", "glass_fence"]:
		return false
	var plot_suffix := current_plot.name.trim_prefix("Plot_")
	if plot_suffix == current_plot.name or plot_suffix.is_empty():
		return false
	var world_fences := get_node_or_null("WorldPlotFences") as Node3D
	var plot_fence := world_fences.get_node_or_null("PlotFence_" + plot_suffix) as Node3D if is_instance_valid(world_fences) else null
	if not is_instance_valid(plot_fence):
		push_warning("[World] The authored Wood fence assembly is missing for %s." % current_plot.name)
		return false

	var selected_fence: Node3D = null
	if fence_type_id != "wood_fence":
		var scene_path := _get_fence_scene_path(fence_type_id)
		var packed_scene := await _load_world_variant_scene(scene_path)
		if packed_scene == null:
			return false
		var node_name := _get_fence_node_name(fence_type_id)
		selected_fence = plot_fence.get_node_or_null(node_name) as Node3D
		if not is_instance_valid(selected_fence):
			selected_fence = packed_scene.instantiate() as Node3D
			if not is_instance_valid(selected_fence):
				push_error("[World] The %s fence scene could not be instantiated." % fence_type_id)
				return false
			selected_fence.name = node_name
			selected_fence.set_meta("plot_id", str(current_plot.get_meta("plot_id", current_plot.name)))
			plot_fence.add_child(selected_fence)
			# Large fence geometry is introduced one plot at a time, after the
			# threaded resource load has finished, so the active World keeps
			# presenting frames while the selected component is assembled.
			await get_tree().process_frame

	var gate_node_names := [
		"NorthWoodGate", "SouthWoodGate", "NorthStandardGate", "SouthStandardGate",
		"NorthPremiumGate", "SouthPremiumGate", "NorthEliteGate", "SouthEliteGate"
	]
	for visual_value in plot_fence.find_children("*", "GeometryInstance3D", true, false):
		var visual := visual_value as GeometryInstance3D
		if visual == null:
			continue
		var belongs_to_gate := false
		for gate_node_name in gate_node_names:
			var gate_root := plot_fence.get_node_or_null(gate_node_name)
			if is_instance_valid(gate_root) and gate_root.is_ancestor_of(visual):
				belongs_to_gate = true
				break
		var belongs_to_alternate_fence := false
		for alternate_name in ["BrickFence", "MetalFence", "GlassFence"]:
			var alternate_root := plot_fence.get_node_or_null(alternate_name)
			if is_instance_valid(alternate_root) and alternate_root.is_ancestor_of(visual):
				belongs_to_alternate_fence = true
				break
		if not belongs_to_gate and not belongs_to_alternate_fence:
			visual.visible = fence_type_id == "wood_fence"

	if not _set_fence_physics_enabled(plot_fence, fence_type_id == "wood_fence"):
		push_warning("[World] The default Wood fence collision is missing for %s." % current_plot.name)
		return false
	for alternate_name in ["BrickFence", "MetalFence", "GlassFence"]:
		var alternate_root := plot_fence.get_node_or_null(alternate_name) as Node3D
		if not is_instance_valid(alternate_root):
			continue
		var active := alternate_root == selected_fence
		alternate_root.visible = active
		for alternate_visual_value in alternate_root.find_children("*", "GeometryInstance3D", true, false):
			var alternate_visual := alternate_visual_value as GeometryInstance3D
			if alternate_visual != null:
				alternate_visual.visible = active
		if not _set_fence_physics_enabled(alternate_root, active):
			push_warning("[World] The %s fence collision is missing for %s." % [alternate_name, current_plot.name])
			return false
		alternate_root.set_meta("active_fence_type", fence_type_id)

	plot_fence.set_meta("active_fence_type", fence_type_id)
	current_plot.set_meta("fence_type", fence_type_id)
	current_plot.set_meta("fence_finish_changed", true)
	return true


func _apply_gate_type_to_plot(current_plot: Node3D, gate_type_id: String) -> bool:
	if gate_type_id not in ["wood_gate", "standard_gate", "premium_gate", "elite_gate"]:
		return false
	var plot_suffix := current_plot.name.trim_prefix("Plot_")
	if plot_suffix == current_plot.name or plot_suffix.is_empty():
		return false
	var world_fences := get_node_or_null("WorldPlotFences") as Node3D
	var plot_fence := world_fences.get_node_or_null("PlotFence_" + plot_suffix) as Node3D if is_instance_valid(world_fences) else null
	if not is_instance_valid(plot_fence):
		push_warning("[World] The authored gate assembly is missing for %s." % current_plot.name)
		return false

	var gate_suffix := _get_gate_suffix(gate_type_id)
	if gate_type_id != "wood_gate":
		var packed_gate := await _load_world_variant_scene(_get_gate_scene_path(gate_type_id))
		if packed_gate == null:
			return false
		for side in ["North", "South"]:
			var gate_name: String = str(side) + gate_suffix + "Gate"
			if plot_fence.get_node_or_null(gate_name) != null:
				continue
			var gate := packed_gate.instantiate() as Node3D
			if not is_instance_valid(gate):
				push_error("[World] The %s gate scene could not be instantiated." % gate_type_id)
				return false
			gate.name = gate_name
			gate.position = Vector3(0.0, 0.0, -55.050678 if side == "North" else 55.050678)
			if side == "South":
				gate.rotation.y = PI
			gate.set_meta("plot_id", str(current_plot.get_meta("plot_id", current_plot.name)))
			gate.set_meta("gate_side", side.to_lower())
			plot_fence.add_child(gate)
			if gate.has_method("set_gate_enabled"):
				gate.call("set_gate_enabled", false)
			gate.visible = false
			# Premium/Elite assemblies can be substantially heavier than a
			# wooden gate. Add each opening separately to avoid one large hitch.
			await get_tree().process_frame

	for side in ["North", "South"]:
		for variant_id in ["wood_gate", "standard_gate", "premium_gate", "elite_gate"]:
			var variant_suffix := _get_gate_suffix(variant_id)
			var gate := plot_fence.get_node_or_null(side + variant_suffix + "Gate") as Node3D
			if not is_instance_valid(gate):
				continue
			var should_enable: bool = str(variant_id) == gate_type_id
			if not gate.has_method("set_gate_enabled"):
				push_warning("[World] The %s/%s gate has no enable control on %s." % [side.to_lower(), variant_suffix, current_plot.name])
				return false
			gate.visible = should_enable
			gate.call("set_gate_enabled", should_enable)
			gate.set_meta("active_gate_type", gate_type_id)

	for side in ["North", "South"]:
		if plot_fence.get_node_or_null(side + gate_suffix + "Gate") == null:
			push_warning("[World] The %s/%s gate could not be fitted on %s." % [side.to_lower(), gate_suffix, current_plot.name])
			return false
	current_plot.set_meta("gate_type", gate_type_id)
	current_plot.set_meta("gate_finish_changed", true)
	return true



func _get_plot_floor_material(ground_id: String) -> StandardMaterial3D:
	match ground_id:
		"concrete_ground":
			return WORLD_CONCRETE_MATERIAL
		"interlock_tiles":
			return WORLD_INTERLOCK_MATERIAL
		_:
			return WORLD_GRASS_MATERIAL


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_apply_look(event.relative)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		# A click on a UI control should not recapture the mouse.
		if not _is_world_control_at_position(event.position):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			_on_back_pressed()
	elif event is InputEventScreenTouch:
		if event.pressed:
			# Only touches on the free world area may begin camera-look input.
			if not _is_world_control_at_position(event.position) and event.position.x > get_viewport().get_visible_rect().size.x * 0.42 and event.position.y < get_viewport().get_visible_rect().size.y - 180.0:
				look_touch_index = event.index
				last_look_position = event.position
		elif not event.pressed and event.index == look_touch_index:
			look_touch_index = -1
	elif event is InputEventScreenDrag and event.index == look_touch_index:
		var movement: Vector2 = event.position - last_look_position
		last_look_position = event.position
		_apply_look(movement)


func _is_world_control_at_position(screen_position: Vector2) -> bool:
	if is_instance_valid(_floor_change_panel) and _floor_change_panel.is_visible_in_tree() and _floor_change_panel.get_global_rect().has_point(screen_position):
		return true
	var controls := get_node_or_null("WorldControlsLayer/WorldControls") as Control
	if controls == null:
		return false
	for child in controls.get_children():
		var control := child as Control
		if control == null or not control.is_visible_in_tree() or control.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			continue
		if control.get_global_rect().has_point(screen_position):
			return true
	return false


func _apply_look(relative: Vector2) -> void:
	yaw -= relative.x * LOOK_SENSITIVITY
	pitch = clampf(pitch - relative.y * LOOK_SENSITIVITY, deg_to_rad(-85.0), deg_to_rad(85.0))
	if is_instance_valid(player):
		player.rotation.y = yaw
	if is_instance_valid(camera_pivot):
		camera_pivot.rotation.x = pitch


func _on_back_pressed() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	back_requested.emit()


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
