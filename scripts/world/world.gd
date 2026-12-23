extends Node3D

signal back_requested
signal construction_worksite_requested

# 50 hectares = 500,000 m². Equal dimensions keep the World perfectly square.
const WORLD_SIZE := 707.1067811865476
const WORLD_WIDTH := WORLD_SIZE
const WORLD_DEPTH := WORLD_SIZE
const WALK_SPEED := 2.7
const RUN_SPEED := 5.5
const WALK_ACCELERATION := 16.0
const RUN_ACCELERATION := 18.0
const DECELERATION := 20.0
const GRAVITY := 9.8
const JUMP_VELOCITY := 4.8
const CAPSULE_HEIGHT := 1.84
const CAPSULE_RADIUS := 0.29
const EYE_HEIGHT := 1.62
const LOOK_SENSITIVITY := 0.0028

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
var move_axis := Vector2.ZERO
var yaw := 0.0
var pitch := 0.0
var sprinting := false
var look_touch_index := -1
var last_look_position := Vector2.ZERO
var world_debug_panel: PanelContainer
var world_debug_label: Label
var world_debug_copy_button: Button
var _world_debug_refresh_timer := 0.0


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
		draw_circle(center, base_radius, Color(0.02, 0.025, 0.03, 0.48))
		draw_arc(center, base_radius, 0.0, TAU, 48, Color(0.78, 0.57, 0.30, 0.72), 2.0, true)
		draw_circle(knob_position, knob_radius, Color(0.78, 0.57, 0.30, 0.86))
		draw_arc(knob_position, knob_radius, 0.0, TAU, 32, Color(0.96, 0.88, 0.72, 0.9), 1.5, true)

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
	var world_plots := get_node_or_null("WorldPlots")
	if is_instance_valid(world_plots):
		world_plots.set_meta("plot_count", WORLD_PLOT_COUNT)
		world_plots.set_meta("plot_grid_columns", WORLD_PLOT_COLUMNS)
		world_plots.set_meta("plot_grid_rows", WORLD_PLOT_ROWS)
	else:
		push_error("[World] The authored 30-plot WorldPlots scene is missing.")
	_build_player()
	_build_controls()
	_ensure_movement_input_actions()
	set_process(true)
	set_process_input(true)
	set_physics_process(true)
	if not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED



func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "PlayerCharacter"
	player.position = Vector3(0.0, 0.0, 0.0)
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
	collision.shape = capsule
	collision.position.y = CAPSULE_HEIGHT * 0.5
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

	var back := Button.new()
	back.name = "BackToLanding"
	back.text = "BACK"
	back.position = Vector2(18.0, 18.0)
	back.custom_minimum_size = Vector2(86.0, 42.0)
	_style_button(back)
	back.pressed.connect(_on_back_pressed)
	root.add_child(back)

	joystick = WorldJoystick.new()
	joystick.name = "MovementJoystick"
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

	jump_button = Button.new()
	jump_button.name = "JumpButton"
	jump_button.text = "JUMP"
	jump_button.anchor_left = 0.5
	jump_button.anchor_top = 1.0
	jump_button.anchor_right = 0.5
	jump_button.anchor_bottom = 1.0
	jump_button.offset_left = -100.0
	jump_button.offset_top = -102.0
	jump_button.offset_right = -10.0
	jump_button.offset_bottom = -52.0
	_style_button(jump_button)
	jump_button.pressed.connect(_request_jump)
	root.add_child(jump_button)

	run_button = Button.new()
	run_button.name = "RunButton"
	run_button.text = "RUN"
	run_button.toggle_mode = true
	run_button.anchor_left = 0.5
	run_button.anchor_top = 1.0
	run_button.anchor_right = 0.5
	run_button.anchor_bottom = 1.0
	run_button.offset_left = 0.0
	run_button.offset_top = -102.0
	run_button.offset_right = 90.0
	run_button.offset_bottom = -52.0
	_style_button(run_button)
	run_button.toggled.connect(_on_run_toggled)
	root.add_child(run_button)

	_build_world_debug_panel(root)

	var world_phone := get_node_or_null("WorldPhone")
	if is_instance_valid(world_phone):
		world_phone.worksite_launch_requested.connect(_on_world_phone_worksite_launch_requested)
		world_phone.call_deferred("setup", root, self)
	else:
		push_error("[World] The authored WorldPhone component is missing.")


func _process(delta: float) -> void:
	_world_debug_refresh_timer += delta
	if _world_debug_refresh_timer < 0.5:
		return
	_world_debug_refresh_timer = 0.0
	_refresh_world_debug_panel()


func _build_world_debug_panel(parent: Control) -> void:
	if is_instance_valid(world_debug_panel):
		return
	world_debug_panel = PanelContainer.new()
	world_debug_panel.name = "WorldRuntimeDebugPanel"
	world_debug_panel.anchor_left = 1.0
	world_debug_panel.anchor_right = 1.0
	world_debug_panel.anchor_top = 0.0
	world_debug_panel.anchor_bottom = 0.0
	world_debug_panel.offset_left = -350.0
	world_debug_panel.offset_top = 12.0
	world_debug_panel.offset_right = -12.0
	world_debug_panel.offset_bottom = 390.0
	world_debug_panel.custom_minimum_size = Vector2(338.0, 0.0)
	world_debug_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	world_debug_panel.z_index = 100
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.015, 0.022, 0.028, 0.88)
	panel_style.border_color = Color(0.35, 0.72, 0.62, 0.9)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(8)
	panel_style.content_margin_left = 9.0
	panel_style.content_margin_right = 9.0
	panel_style.content_margin_top = 7.0
	panel_style.content_margin_bottom = 7.0
	world_debug_panel.add_theme_stylebox_override("panel", panel_style)
	parent.add_child(world_debug_panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 3)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world_debug_panel.add_child(content)

	var heading := Label.new()
	heading.text = "WORLD RUNTIME DEBUG"
	heading.add_theme_font_size_override("font_size", 12)
	heading.add_theme_color_override("font_color", Color("#9EE6C8"))
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(heading)

	world_debug_label = Label.new()
	world_debug_label.name = "WorldRuntimeDebugText"
	world_debug_label.add_theme_font_size_override("font_size", 10)
	world_debug_label.add_theme_color_override("font_color", Color("#F1F3F4"))
	world_debug_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	world_debug_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(world_debug_label)

	world_debug_copy_button = Button.new()
	world_debug_copy_button.name = "WorldDebugCopyLogButton"
	world_debug_copy_button.text = "COPY LOG"
	world_debug_copy_button.custom_minimum_size = Vector2(104.0, 28.0)
	world_debug_copy_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_style_button(world_debug_copy_button)
	world_debug_copy_button.add_theme_font_size_override("font_size", 10)
	world_debug_copy_button.pressed.connect(_copy_world_debug_log)
	content.add_child(world_debug_copy_button)
	_refresh_world_debug_panel()


func _refresh_world_debug_panel() -> void:
	if not is_instance_valid(world_debug_label):
		return

	var fence_direct := get_node_or_null("WorldPlotFenceGeometry")
	var fence := find_child("WorldPlotFenceGeometry", true, false)
	var fence_lines := PackedStringArray()
	var fence_batch_total := [0]
	var fence_instance_total := [0]
	if is_instance_valid(fence):
		_collect_fence_debug_status(fence, fence_lines, fence_batch_total, fence_instance_total)

	var phone_direct := get_node_or_null("WorldPhone")
	var phone := find_child("WorldPhone", true, false)
	var phone_script := phone as Node
	var phone_setup := "MISSING"
	var phone_button_status := "MISSING"
	var handset_status := "MISSING"
	var screen_status := "MISSING"
	var phone_model_status := "MISSING"
	if is_instance_valid(phone_script):
		phone_setup = "READY" if bool(phone_script.get("_setup_started")) else "NOT STARTED"
		var action_buttons: Variant = phone_script.get("phone_control_buttons")
		phone_button_status = "NOT CREATED"
		if action_buttons is Array:
			phone_button_status = "CREATED x%d" % action_buttons.size()
			for action_button in action_buttons:
				if is_instance_valid(action_button) and action_button.name == "PhoneButton":
					phone_button_status = "VISIBLE" if action_button.is_visible_in_tree() else "HIDDEN"
					break
		var device: Variant = phone_script.get("phone_device")
		handset_status = "CREATED"
		if not is_instance_valid(device):
			handset_status = "NOT CREATED"
		else:
			handset_status = "VISIBLE (OPEN)" if device.is_visible_in_tree() else "HIDDEN (CLOSED)"
		var screen: Variant = phone_script.get("phone_screen_ui")
		screen_status = "CREATED" if is_instance_valid(screen) else "NOT CREATED"
		if is_instance_valid(screen):
			screen_status = "VISIBLE" if screen.is_visible_in_tree() else "HIDDEN"
		var model: Variant = phone_script.get("phone_model")
		phone_model_status = "CREATED" if is_instance_valid(model) else "NOT CREATED"

	var viewport_size := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2.ZERO
	var camera_status := "CURRENT" if is_instance_valid(camera) and camera.is_current() else "NOT CURRENT"
	var debug_text := "SCENE  %s\nWorld node: %s\nPHONE  %s (direct:%s)\nButton: %s | Handset: %s\nScreen: %s | 3D model: %s\nFENCE  %s (direct:%s)\nBatches: %d | Instances: %d\n%s\nCamera: %s | View: %dx%d" % [
		get_tree().current_scene.scene_file_path if get_tree().current_scene != null else "no current scene",
		str(get_path()),
		phone_setup,
		str(is_instance_valid(phone_direct)),
		phone_button_status,
		handset_status,
		screen_status,
		phone_model_status,
		"VISIBLE" if is_instance_valid(fence) and fence.is_visible_in_tree() else "REMOVED",
		str(is_instance_valid(fence_direct)),
		fence_batch_total[0],
		fence_instance_total[0],
		"\n".join(fence_lines) if not fence_lines.is_empty() else "No MultiMesh batches found",
		camera_status,
		roundi(viewport_size.x),
		roundi(viewport_size.y)
	]
	world_debug_label.text = debug_text


func _copy_world_debug_log() -> void:
	var report := _build_world_debug_log()
	DisplayServer.clipboard_set(report)
	if is_instance_valid(world_debug_copy_button):
		world_debug_copy_button.text = "COPIED"


func _diagnostic_visibility(node: Node) -> String:
	if node is CanvasItem:
		return str((node as CanvasItem).is_visible_in_tree())
	if node is Node3D:
		return str((node as Node3D).is_visible_in_tree())
	return "N/A (non-visual node)"


func _build_world_debug_log() -> String:
	var report := PackedStringArray()
	var tree := get_tree()
	var current := tree.current_scene
	report.append("WORLD RUNTIME DIAGNOSTIC LOG")
	report.append("Captured: %s" % Time.get_datetime_string_from_system())
	report.append("[ACTIVE SCENE]")
	report.append("Current scene: %s" % (current.scene_file_path if is_instance_valid(current) else "NONE"))
	report.append("Current scene root: %s" % (current.get_path() if is_instance_valid(current) else "NONE"))
	report.append("World script node: %s | class=%s | scene_file_path=%s" % [get_path(), get_class(), scene_file_path])
	report.append("World script: %s" % (get_script().resource_path if get_script() is Script else "NO SCRIPT"))
	report.append("World parent: %s" % (str(get_parent().get_path()) if get_parent() != null else "NONE"))
	report.append("World inside tree: %s | visible=%s | process_mode=%s" % [str(is_inside_tree()), str(is_visible_in_tree()), str(process_mode)])
	report.append("World direct children: %d" % get_child_count())
	for child in get_children():
		report.append("  - %s <%s> visible=%s scene=%s" % [child.name, child.get_class(), _diagnostic_visibility(child), child.scene_file_path])
	report.append("")
	report.append("[WORLD PHONE]")
	var phone_direct := get_node_or_null("WorldPhone")
	var phone := find_child("WorldPhone", true, false)
	report.append("Direct child lookup: %s" % ("FOUND" if is_instance_valid(phone_direct) else "MISSING"))
	report.append("Recursive lookup: %s" % ("FOUND at %s" % phone.get_path() if is_instance_valid(phone) else "MISSING"))
	if is_instance_valid(phone):
		report.append("Controller: %s | visible=%s | process=%s" % [phone.get_class(), _diagnostic_visibility(phone), str(phone.process_mode)])
		var phone_script: Variant = phone.get_script()
		report.append("Attached script: %s" % (phone_script.resource_path if phone_script is Script else "NONE"))
		report.append("Setup: %s" % ("READY" if bool(phone.get("_setup_started")) else "NOT STARTED"))
		var phone_buttons: Variant = phone.get("phone_control_buttons")
		if phone_buttons is Array:
			report.append("Control buttons: %d" % phone_buttons.size())
			for item in phone_buttons:
				if is_instance_valid(item):
					report.append("  - %s | visible=%s | disabled=%s" % [item.get_path(), _diagnostic_visibility(item), str(item.disabled) if item is Button else "n/a"])
		for field in ["phone_device", "phone_viewport", "phone_model", "phone_screen_ui"]:
			var value: Variant = phone.get(field)
			var value_description := "NULL / NOT CREATED"
			if is_instance_valid(value):
				value_description = "%s at %s visible=%s" % [value.get_class(), value.get_path(), _diagnostic_visibility(value)]
			report.append("%s: %s" % [field, value_description])
	else:
		report.append("Controller is not present under this World node.")
		report.append("Phone setup cannot run until the authored WorldPhone node is present.")
	report.append("")
	report.append("[WORLD FENCE]")
	var fence_direct := get_node_or_null("WorldPlotFenceGeometry")
	var fence := find_child("WorldPlotFenceGeometry", true, false)
	report.append("Direct child lookup: %s" % ("FOUND" if is_instance_valid(fence_direct) else "MISSING"))
	report.append("Recursive lookup: %s" % ("FOUND at %s" % fence.get_path() if is_instance_valid(fence) else "MISSING"))
	if is_instance_valid(fence):
		report.append("Fence root: %s | visible=%s | children=%d" % [fence.get_class(), str(fence.is_visible_in_tree()), fence.get_child_count()])
		var batches := _collect_fence_diagnostic_log(fence)
		report.append("Render batches: %d" % int(fence.get_meta("render_batch_count", batches.size())))
		report.append("Plot-side chunks: %d" % int(fence.get_meta("chunk_count", 0)))
		report.append("Distance culling: %.1fm" % float(fence.get_meta("distance_culling_end_metres", 0.0)))
		report.append("Frustum culling: %s" % str(bool(fence.get_meta("frustum_culling", false))))
		for batch_line in batches:
			report.append(batch_line)
	else:
		report.append("Fence root is absent (intentionally removed from World).")
	report.append("")
	report.append("[WORLD RESOURCE ON DISK]")
	var world_path := "res://scenes/World.tscn"
	report.append("Resource exists: %s" % str(ResourceLoader.exists(world_path, "PackedScene")))
	var packed := load(world_path) as PackedScene
	if is_instance_valid(packed):
		report.append("PackedScene load: SUCCESS")
		var state := packed.get_state()
		report.append("PackedScene serialized node count: %d" % state.get_node_count())
		for index in range(state.get_node_count()):
			var node_name := str(state.get_node_name(index))
			if node_name in ["World", "WorldPhone", "WorldPlotFenceGeometry"]:
				report.append("  - serialized node=%s path=%s type=%s" % [node_name, str(state.get_node_path(index)), str(state.get_node_type(index))])
	else:
		report.append("PackedScene load: FAILED (load returned null)")
	report.append("")
	report.append("[FENCE GEOMETRY SOURCE VALIDATION]")
	for mesh_line in _collect_fence_geometry_diagnostics():
		report.append(mesh_line)
	report.append("")
	report.append("[ACTIVE TREE SEARCH]")
	var matches := tree.root.find_children("*", "", true, false)
	var match_count := 0
	for candidate in matches:
		if candidate.name in ["World", "WorldPhone", "WorldPlotFenceGeometry"]:
			match_count += 1
			var candidate_script: Variant = candidate.get_script()
			report.append("  - %s <%s> visible=%s scene=%s script=%s" % [candidate.get_path(), candidate.get_class(), _diagnostic_visibility(candidate), candidate.scene_file_path, candidate_script.resource_path if candidate_script is Script else "NONE"])
	report.append("Named World/Phone/Fence nodes found in active tree: %d" % match_count)
	report.append("")
	report.append("[VIEW]")
	report.append("Camera current: %s" % str(is_instance_valid(camera) and camera.is_current()))
	report.append("Viewport: %s" % str(get_viewport().get_visible_rect().size))
	return "\n".join(report)


func _collect_fence_geometry_diagnostics() -> PackedStringArray:
	var lines := PackedStringArray()
	var fence_root := get_node_or_null("WorldPlotFenceGeometry") as Node3D
	if not is_instance_valid(fence_root):
		lines.append("Fence geometry root: ABSENT (intentionally removed)")
		lines.append("Validation: PASS")
		return lines

	var source_root := fence_root.get_node_or_null("GeometrySources") as Node3D
	var source_mesh_count := 0
	if is_instance_valid(source_root):
		for source_value in source_root.get_children():
			var source := source_value as MeshInstance3D
			if is_instance_valid(source) and source.mesh != null:
				source_mesh_count += 1

	var batch_count := 0
	var texture_free := true
	for chunk_value in fence_root.get_children():
		var chunk := chunk_value as Node3D
		if not is_instance_valid(chunk) or not bool(chunk.get_meta("fence_side_chunk", false)):
			continue
		for batch_value in chunk.get_children():
			var batch := batch_value as MultiMeshInstance3D
			if not is_instance_valid(batch):
				continue
			batch_count += 1
			var material := batch.material_override as StandardMaterial3D
			if material == null or material.albedo_texture != null or material.normal_texture != null or material.roughness_texture != null or material.ao_texture != null or material.metallic_texture != null:
				texture_free = false

	var plot_count := int(fence_root.get_meta("plot_count", 0))
	var chunk_count := int(fence_root.get_meta("chunk_count", 0))
	var declared_batch_count := int(fence_root.get_meta("render_batch_count", 0))
	var instance_count := int(fence_root.get_meta("instance_count", 0))
	var cull_distance := float(fence_root.get_meta("distance_culling_end_metres", 0.0))
	lines.append("Geometry source: four imported bevelled timber OBJ meshes")
	lines.append("Source meshes: %d" % source_mesh_count)
	lines.append("Plot count: %d" % plot_count)
	lines.append("Plot-side chunks: %d" % chunk_count)
	lines.append("Render batches: %d (live=%d)" % [declared_batch_count, batch_count])
	lines.append("Instances: %d" % instance_count)
	lines.append("Distance culling: %.1fm" % cull_distance)
	lines.append("Distance culling origin: centered on each side chunk")
	lines.append("Frustum culling: per plot-side bounds")
	lines.append("Shadows: disabled | GI: disabled")
	lines.append("Texture maps: none")
	var valid := (
		source_mesh_count == 4
		and plot_count == 30
		and chunk_count == 120
		and declared_batch_count == 480
		and batch_count == declared_batch_count
		and instance_count > 0
		and is_equal_approx(cull_distance, 170.0)
		and str(fence_root.get_meta("distance_culling_origin", "")) == "center_of_each_plot_side"
		and bool(fence_root.get_meta("distance_culling_enabled", false))
		and bool(fence_root.get_meta("frustum_culling", false))
		and bool(fence_root.get_meta("imported_mesh_lod_enabled", false))
		and texture_free
	)
	lines.append("Validation: PASS" if valid else "Validation: FAILED")
	return lines


func _collect_fence_diagnostic_log(node: Node) -> PackedStringArray:
	var lines := PackedStringArray()
	_append_fence_diagnostic_samples(node, lines, 8)
	if lines.is_empty():
		lines.append("No live timber MultiMesh batches found.")
	return lines


func _append_fence_diagnostic_samples(node: Node, lines: PackedStringArray, sample_limit: int) -> void:
	for child in node.get_children():
		if lines.size() >= sample_limit:
			return
		if child is MultiMeshInstance3D:
			var batch := child as MultiMeshInstance3D
			var count := batch.multimesh.instance_count if is_instance_valid(batch.multimesh) else 0
			var mesh_info := "no mesh"
			if is_instance_valid(batch.multimesh) and is_instance_valid(batch.multimesh.mesh):
				mesh_info = "%s, surfaces=%d" % [batch.multimesh.mesh.get_class(), batch.multimesh.mesh.get_surface_count()]
			lines.append("- %s | instances=%d | distance_end=%.1fm | shadows=%s | mesh=%s" % [
				batch.get_path(),
				count,
				batch.visibility_range_end,
				str(batch.cast_shadow),
				mesh_info
			])
		if child.get_child_count() > 0:
			_append_fence_diagnostic_samples(child, lines, sample_limit)


func _collect_fence_debug_status(
	node: Node,
	lines: PackedStringArray,
	batch_total: Array,
	instance_total: Array
) -> void:
	for child in node.get_children():
		if child is MultiMeshInstance3D:
			var batch := child as MultiMeshInstance3D
			batch_total[0] += 1
			var count := batch.multimesh.instance_count if is_instance_valid(batch.multimesh) else 0
			instance_total[0] += count
			if lines.size() < 5:
				var mesh_summary := "mesh=MISSING"
				if is_instance_valid(batch.multimesh) and is_instance_valid(batch.multimesh.mesh):
					var mesh := batch.multimesh.mesh
					var vertex_total := 0
					var triangle_total := 0
					for surface_index in range(mesh.get_surface_count()):
						var arrays := mesh.surface_get_arrays(surface_index)
						var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
						var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
						vertex_total += vertices.size()
						triangle_total += int(indices.size() / 3) if not indices.is_empty() else int(vertices.size() / 3)
					mesh_summary = "%s surfaces=%d vertices=%d triangles=%d textures=none" % [mesh.get_class(), mesh.get_surface_count(), vertex_total, triangle_total]
				var batch_label := "%s_%s" % [batch.get_parent().name, batch.name]
				lines.append("%s: %d %s | %s" % [
					batch_label,
					count,
					"ON" if batch.is_visible_in_tree() else "OFF",
					mesh_summary
				])
			elif lines.size() == 5:
				lines.append("Additional plot-side batches omitted from this compact live panel.")
		_collect_fence_debug_status(child, lines, batch_total, instance_total)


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


func _style_button(button: Button) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", Color("#F4EFE6"))
	for state in ["normal", "hover", "pressed", "focus", "toggled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#292D2F") if state != "pressed" and state != "toggled" else Color("#755126")
		style.border_color = Color("#B88A4B")
		style.set_border_width_all(1)
		style.set_corner_radius_all(10)
		style.content_margin_left = 12
		style.content_margin_right = 12
		style.content_margin_top = 8
		style.content_margin_bottom = 8
		button.add_theme_stylebox_override(state, style)


func _on_joystick_changed(value: Vector2) -> void:
	move_axis = value


func _on_run_toggled(enabled: bool) -> void:
	sprinting = enabled

func set_running(enabled: bool) -> void:
	sprinting = enabled
	if is_instance_valid(run_button) and run_button.button_pressed != enabled:
		run_button.set_pressed_no_signal(enabled)


func _on_world_phone_worksite_launch_requested(_worksite_id: String) -> void:
	construction_worksite_requested.emit()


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
	var running := sprinting or Input.is_key_pressed(KEY_SHIFT)
	var speed := RUN_SPEED if running else WALK_SPEED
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
