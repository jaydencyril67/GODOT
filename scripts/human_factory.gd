extends Node3D

signal back_requested

const AMBER := Color("#C58A3A")
const TEXT := Color("#F0ECE4")
const MUTED := Color("#A9A297")
const CAMERA_TARGET := Vector3(0.0, 0.95, 0.0)
const CAMERA_ORBIT_DIRECTION := Vector3(0.39, 0.23, 0.89)
const DEFAULT_ZOOM := 4.4
const MIN_ZOOM := 2.5
const MAX_ZOOM := 8.5
const RealisticHumanScene: PackedScene = preload("res://scenes/realistic_human_character.tscn")

var camera: Camera3D
var preview_pivot: Node3D
var preview_character: Node3D
var zoom_distance := DEFAULT_ZOOM
var auto_rotate_enabled := false
var auto_rotate_button: Button
var mouse_drag_active := false
var touch_points: Dictionary = {}
var pinch_start_distance := 0.0
var pinch_start_zoom := DEFAULT_ZOOM
var status_label: Label
@export var skip_character_download := false


func _process(delta: float) -> void:
	if is_instance_valid(preview_pivot) and auto_rotate_enabled and not mouse_drag_active and touch_points.is_empty():
		preview_pivot.rotation.y += delta * 0.22


func _ready() -> void:
	_build_studio()
	_build_interface()
	_start_character_asset_loading()


func _build_studio() -> void:
	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#101316")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#D2C8B8")
	environment.ambient_light_energy = 0.76
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment_node.environment = environment
	add_child(environment_node)

	camera = Camera3D.new()
	camera.name = "HumanFactory_Camera"
	camera.fov = 36.0
	add_child(camera)
	_update_camera_transform()
	camera.current = true

	var key := DirectionalLight3D.new()
	key.name = "Studio_Key_Light"
	key.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	key.light_color = Color("#F1E7D5")
	key.light_energy = 1.18
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 20.0
	add_child(key)

	var fill := OmniLight3D.new()
	fill.name = "Soft_Front_Fill"
	fill.position = Vector3(4.0, 3.0, 5.0)
	fill.light_color = Color("#E6D7C5")
	fill.light_energy = 0.42
	fill.omni_range = 12.0
	add_child(fill)

	var rim := OmniLight3D.new()
	rim.name = "Studio_Amber_Rim"
	rim.position = Vector3(-5.0, 4.0, -3.0)
	rim.light_color = AMBER
	rim.light_energy = 0.88
	rim.omni_range = 18.0
	add_child(rim)

	var studio_floor := MeshInstance3D.new()
	studio_floor.name = "Studio_Floor"
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(30.0, 30.0)
	studio_floor.mesh = floor_mesh
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color("#171B1E")
	floor_material.roughness = 0.86
	studio_floor.material_override = floor_material
	studio_floor.position.y = -0.04
	add_child(studio_floor)

	var platform := MeshInstance3D.new()
	platform.name = "Character_Stage"
	var platform_mesh := CylinderMesh.new()
	platform_mesh.top_radius = 2.35
	platform_mesh.bottom_radius = 2.45
	platform_mesh.height = 0.24
	platform_mesh.radial_segments = 64
	platform.mesh = platform_mesh
	platform.position = Vector3(0.0, 0.12, 0.0)
	var platform_material := StandardMaterial3D.new()
	platform_material.albedo_color = Color("#25292B")
	platform_material.metallic = 0.38
	platform_material.roughness = 0.46
	platform.material_override = platform_material
	add_child(platform)

	var ring := MeshInstance3D.new()
	ring.name = "Stage_Amber_Rim"
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 2.38
	ring_mesh.outer_radius = 2.43
	ring_mesh.rings = 64
	ring_mesh.ring_segments = 8
	ring.mesh = ring_mesh
	ring.position.y = 0.25
	var ring_material := StandardMaterial3D.new()
	ring_material.albedo_color = AMBER
	ring_material.emission_enabled = true
	ring_material.emission = Color("#805621")
	ring_material.emission_energy_multiplier = 0.38
	ring_material.roughness = 0.4
	ring.material_override = ring_material
	add_child(ring)

	preview_pivot = Node3D.new()
	preview_pivot.name = "Character_Rotation_Pivot"
	preview_pivot.position = Vector3(0.0, 0.25, 0.0)
	add_child(preview_pivot)

	preview_character = RealisticHumanScene.instantiate() as Node3D
	if is_instance_valid(preview_character):
		preview_character.name = "RealisticHumanCharacter"
		preview_character.set("start_on_ready", false)
		preview_character.connect("status_changed", Callable(self, "_on_character_status_changed"))
		preview_character.connect("load_failed", Callable(self, "_on_character_load_failed"))
		preview_pivot.add_child(preview_character)
	else:
		push_error("The realistic human character scene could not be instantiated.")


func _build_interface() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HumanFactory_Interface"
	layer.layer = 30
	add_child(layer)

	var root := Control.new()
	root.name = "HumanFactory_UI"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	layer.add_child(root)

	var top := HBoxContainer.new()
	top.name = "Header"
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 24.0
	top.offset_top = 20.0
	top.offset_right = -24.0
	top.offset_bottom = 76.0
	top.add_theme_constant_override("separation", 16)
	root.add_child(top)

	var back := Button.new()
	back.name = "BackButton"
	back.text = "‹  BACK"
	back.custom_minimum_size = Vector2(112.0, 44.0)
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(func() -> void: back_requested.emit())
	_style_button(back, false)
	top.add_child(back)

	var heading := VBoxContainer.new()
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_theme_constant_override("separation", 2)
	top.add_child(heading)

	var title := Label.new()
	title.text = "HUMAN FACTORY"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", TEXT)
	heading.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "CHARACTER DEVELOPMENT STUDIO  ·  STEP 02"
	subtitle.add_theme_font_size_override("font_size", 10)
	subtitle.add_theme_color_override("font_color", AMBER)
	heading.add_child(subtitle)

	_build_information_panel(root)
	_build_view_controls(root)


func _build_information_panel(root: Control) -> void:
	var info := PanelContainer.new()
	info.name = "Workshop_Information"
	info.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	info.offset_left = 24.0
	info.offset_top = -132.0
	info.offset_right = 382.0
	info.offset_bottom = -22.0
	_style_panel(info)
	root.add_child(info)

	var copy := VBoxContainer.new()
	copy.add_theme_constant_override("separation", 5)
	info.add_child(copy)

	status_label = Label.new()
	status_label.name = "CharacterAssetStatus"
	status_label.text = "REALISTIC HUMAN · INITIALIZING"
	status_label.add_theme_font_size_override("font_size", 11)
	status_label.add_theme_color_override("font_color", AMBER)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.add_child(status_label)

	var description := Label.new()
	description.text = "High-detail human body with PBR skin, facial assets, a deformation rig and fitted shorts."
	description.add_theme_font_size_override("font_size", 12)
	description.add_theme_color_override("font_color", TEXT)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.add_child(description)

	var note := Label.new()
	note.text = "FIRST DOWNLOAD IS CACHED ON THIS DEVICE"
	note.add_theme_font_size_override("font_size", 9)
	note.add_theme_color_override("font_color", MUTED)
	copy.add_child(note)


func _start_character_asset_loading() -> void:
	if not is_instance_valid(preview_character):
		_on_character_load_failed("The character assembly scene is unavailable.")
		return
	if skip_character_download:
		_on_character_status_changed("TEST MODE · CHARACTER DOWNLOAD SKIPPED")
		return
	preview_character.call("begin_loading")


func _on_character_status_changed(message: String) -> void:
	if is_instance_valid(status_label):
		status_label.text = message


func _on_character_load_failed(message: String) -> void:
	if is_instance_valid(status_label):
		status_label.text = "ASSET LOAD FAILED · " + message
		status_label.add_theme_color_override("font_color", Color("#E2A16C"))

func _build_view_controls(root: Control) -> void:
	var panel := PanelContainer.new()
	panel.name = "ViewControls"
	panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	panel.offset_left = -326.0
	panel.offset_top = -144.0
	panel.offset_right = -24.0
	panel.offset_bottom = -22.0
	panel.custom_minimum_size = Vector2(302.0, 122.0)
	_style_panel(panel)
	root.add_child(panel)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 7)
	panel.add_child(stack)

	var heading := Label.new()
	heading.text = "MANUAL VIEW CONTROLS"
	heading.add_theme_font_size_override("font_size", 10)
	heading.add_theme_color_override("font_color", AMBER)
	stack.add_child(heading)

	var rotation_row := HBoxContainer.new()
	rotation_row.add_theme_constant_override("separation", 6)
	stack.add_child(rotation_row)
	_add_view_button(rotation_row, "RotateLeftButton", "↶", Callable(self, "rotate_preview").bind(-PI / 12.0))
	_add_view_button(rotation_row, "RotateRightButton", "↷", Callable(self, "rotate_preview").bind(PI / 12.0))
	_add_view_button(rotation_row, "ZoomOutButton", "−", Callable(self, "zoom_out"))
	_add_view_button(rotation_row, "ZoomInButton", "+", Callable(self, "zoom_in"))
	_add_view_button(rotation_row, "ResetViewButton", "RESET", Callable(self, "reset_preview_view"))

	var auto_row := HBoxContainer.new()
	auto_row.add_theme_constant_override("separation", 6)
	stack.add_child(auto_row)
	auto_rotate_button = _add_view_button(auto_row, "AutoRotateButton", "AUTO SPIN: OFF", Callable(self, "toggle_auto_rotation"))
	auto_rotate_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _add_view_button(parent: Control, node_name: String, label: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = label
	button.custom_minimum_size = Vector2(42.0, 34.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	_style_button(button, false)
	button.add_theme_font_size_override("font_size", 11)
	parent.add_child(button)
	return button


func _style_panel(panel: PanelContainer) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.042, 0.048, 0.94)
	style.border_color = Color("#6B5637")
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 11
	style.content_margin_bottom = 11
	panel.add_theme_stylebox_override("panel", style)


func _style_button(button: Button, primary: bool) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#3A2C1B") if primary else Color("#25292B")
	style.border_color = AMBER
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	style.content_margin_left = 9
	style.content_margin_right = 9
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", TEXT)
	button.add_theme_color_override("font_hover_color", Color.WHITE)


func rotate_preview(radians: float) -> void:
	if is_instance_valid(preview_pivot):
		preview_pivot.rotate_y(radians)


func set_zoom_distance(distance: float) -> void:
	zoom_distance = clampf(distance, MIN_ZOOM, MAX_ZOOM)
	_update_camera_transform()


func zoom_in() -> void:
	set_zoom_distance(zoom_distance - 0.55)


func zoom_out() -> void:
	set_zoom_distance(zoom_distance + 0.55)


func reset_preview_view() -> void:
	if is_instance_valid(preview_pivot):
		preview_pivot.rotation = Vector3.ZERO
	set_zoom_distance(DEFAULT_ZOOM)


func toggle_auto_rotation() -> void:
	auto_rotate_enabled = not auto_rotate_enabled
	if is_instance_valid(auto_rotate_button):
		auto_rotate_button.text = "AUTO SPIN: ON" if auto_rotate_enabled else "AUTO SPIN: OFF"


func _update_camera_transform() -> void:
	if not is_instance_valid(camera):
		return
	camera.position = CAMERA_TARGET + CAMERA_ORBIT_DIRECTION.normalized() * zoom_distance
	camera.look_at(CAMERA_TARGET, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_button := event as InputEventMouseButton
		if mouse_button.button_index == MOUSE_BUTTON_LEFT:
			mouse_drag_active = mouse_button.pressed
			return
		if mouse_button.pressed and mouse_button.button_index == MOUSE_BUTTON_WHEEL_UP:
			set_zoom_distance(zoom_distance - 0.48)
			return
		if mouse_button.pressed and mouse_button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			set_zoom_distance(zoom_distance + 0.48)
			return

	if event is InputEventMouseMotion and mouse_drag_active:
		var mouse_motion := event as InputEventMouseMotion
		rotate_preview(-mouse_motion.relative.x * 0.008)
		return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			touch_points[touch.index] = touch.position
			if touch_points.size() >= 2:
				_begin_pinch_zoom()
		else:
			touch_points.erase(touch.index)
			if touch_points.size() >= 2:
				_begin_pinch_zoom()
			else:
				pinch_start_distance = 0.0
		return

	if event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		touch_points[drag.index] = drag.position
		if touch_points.size() >= 2:
			_update_pinch_zoom()
		else:
			rotate_preview(-drag.relative.x * 0.009)


func _begin_pinch_zoom() -> void:
	var positions: Array = touch_points.values()
	if positions.size() < 2:
		return
	var first_position: Vector2 = positions[0]
	var second_position: Vector2 = positions[1]
	pinch_start_distance = first_position.distance_to(second_position)
	pinch_start_zoom = zoom_distance


func _update_pinch_zoom() -> void:
	if pinch_start_distance <= 0.0:
		_begin_pinch_zoom()
		return
	var positions: Array = touch_points.values()
	if positions.size() < 2:
		return
	var first_position: Vector2 = positions[0]
	var second_position: Vector2 = positions[1]
	var current_distance := first_position.distance_to(second_position)
	set_zoom_distance(pinch_start_zoom - (current_distance - pinch_start_distance) * 0.010)
