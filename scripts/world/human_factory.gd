extends Node3D
## Human Factory preview stage with a one-at-a-time male/female character viewer.

signal back_requested

const STAGE_FLOOR_SIZE := Vector2(9.0, 9.0)
const MALE_CHARACTER_PATH := "res://assets/characters/realistic/maleasset_rigged-v1.glb"
const FEMALE_CHARACTER_PATH := "res://assets/characters/realistic/Femaleasset_rigged-v1.glb"
const ANIMATION_LIBRARY_SCRIPT = preload("res://scripts/characters/digital_world_human_animation_library.gd")
const DISPLAY_FLOOR_HEIGHT := 0.205
const TARGET_CHARACTER_HEIGHT := 1.72

var _showing_female := false
var _active_character: Node3D
var _character_name_label: Label
var _character_status_label: Label
var _switch_button: Button
var _animation_player: AnimationPlayer
var _animation_select: OptionButton
var _play_animation_button: Button
var _animation_skeleton: Skeleton3D
var _animation_root: Node3D
var _animation_root_rest_rotation := Vector3.ZERO


func _ready() -> void:
	_build_preview_environment()
	_build_stage_geometry()
	_build_preview_lighting()
	_build_preview_camera()
	_build_character_switcher()
	_show_character(false)


func _build_preview_environment() -> void:
	var world_environment := WorldEnvironment.new()
	world_environment.name = "HumanFactoryWorldEnvironment"

	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#111820")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#AAB8C8")
	environment.ambient_light_energy = 0.65
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_environment.environment = environment
	add_child(world_environment)


func _build_stage_geometry() -> void:
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color("#303943")
	floor_material.roughness = 0.88

	var studio_floor := MeshInstance3D.new()
	studio_floor.name = "StudioFloor"
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = STAGE_FLOOR_SIZE
	studio_floor.mesh = floor_mesh
	studio_floor.material_override = floor_material
	studio_floor.position.y = -0.025
	add_child(studio_floor)

	var platform_material := StandardMaterial3D.new()
	platform_material.albedo_color = Color("#465463")
	platform_material.metallic = 0.32
	platform_material.roughness = 0.38

	var platform := MeshInstance3D.new()
	platform.name = "CharacterDisplayPlatform"
	var platform_mesh := CylinderMesh.new()
	platform_mesh.top_radius = 1.35
	platform_mesh.bottom_radius = 1.42
	platform_mesh.height = 0.18
	platform_mesh.radial_segments = 48
	platform.mesh = platform_mesh
	platform.material_override = platform_material
	platform.position.y = 0.09
	add_child(platform)

	var platform_top_material := StandardMaterial3D.new()
	platform_top_material.albedo_color = Color("#687887")
	platform_top_material.metallic = 0.18
	platform_top_material.roughness = 0.48

	var platform_top := MeshInstance3D.new()
	platform_top.name = "PlatformTop"
	var top_mesh := CylinderMesh.new()
	top_mesh.top_radius = 1.29
	top_mesh.bottom_radius = 1.29
	top_mesh.height = 0.025
	top_mesh.radial_segments = 48
	platform_top.mesh = top_mesh
	platform_top.material_override = platform_top_material
	platform_top.position.y = 0.1925
	add_child(platform_top)

	var backdrop_material := StandardMaterial3D.new()
	backdrop_material.albedo_color = Color("#202A35")
	backdrop_material.roughness = 0.82

	var backdrop := MeshInstance3D.new()
	backdrop.name = "StudioBackdrop"
	var backdrop_mesh := BoxMesh.new()
	backdrop_mesh.size = Vector3(6.0, 3.6, 0.18)
	backdrop.mesh = backdrop_mesh
	backdrop.material_override = backdrop_material
	backdrop.position = Vector3(0.0, 1.85, -2.8)
	add_child(backdrop)

	var left_fin := MeshInstance3D.new()
	left_fin.name = "LeftBackdropFin"
	var fin_mesh := BoxMesh.new()
	fin_mesh.size = Vector3(0.12, 3.6, 0.75)
	left_fin.mesh = fin_mesh
	left_fin.material_override = backdrop_material
	left_fin.position = Vector3(-3.0, 1.85, -2.45)
	add_child(left_fin)

	var right_fin := MeshInstance3D.new()
	right_fin.name = "RightBackdropFin"
	right_fin.mesh = fin_mesh
	right_fin.material_override = backdrop_material
	right_fin.position = Vector3(3.0, 1.85, -2.45)
	add_child(right_fin)


func _build_preview_lighting() -> void:
	var key_light := DirectionalLight3D.new()
	key_light.name = "StudioKeyLight"
	key_light.rotation_degrees = Vector3(-42.0, -25.0, 0.0)
	key_light.light_color = Color("#FFF0DC")
	key_light.light_energy = 1.15
	key_light.shadow_enabled = false
	add_child(key_light)

	var fill_light := OmniLight3D.new()
	fill_light.name = "StudioFillLight"
	fill_light.position = Vector3(-3.0, 3.0, 2.0)
	fill_light.light_color = Color("#B9D5FF")
	fill_light.light_energy = 1.1
	fill_light.omni_range = 9.0
	fill_light.shadow_enabled = false
	add_child(fill_light)

	var rim_light := OmniLight3D.new()
	rim_light.name = "StudioRimLight"
	rim_light.position = Vector3(2.5, 3.2, -2.5)
	rim_light.light_color = Color("#FFD7B0")
	rim_light.light_energy = 1.4
	rim_light.omni_range = 8.0
	rim_light.shadow_enabled = false
	add_child(rim_light)


func _build_preview_camera() -> void:
	var camera := Camera3D.new()
	camera.name = "HumanFactoryPreviewCamera"
	camera.position = Vector3(0.0, 2.35, 4.25)
	camera.fov = 40.0
	camera.near = 0.05
	camera.far = 100.0
	add_child(camera)
	camera.look_at(Vector3(0.0, 1.0, 0.0), Vector3.UP)
	camera.make_current()


func _build_character_switcher() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "CharacterSelectionUI"
	canvas.layer = 5
	add_child(canvas)

	var panel := PanelContainer.new()
	panel.name = "CharacterSelectionPanel"
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.position = Vector2(-310.0, 20.0)
	panel.size = Vector2(290.0, 230.0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	canvas.add_child(panel)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 7)
	panel.add_child(layout)

	_character_name_label = Label.new()
	_character_name_label.text = "MALE CHARACTER"
	_character_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(_character_name_label)

	_switch_button = Button.new()
	_switch_button.text = "Switch to Female"
	_switch_button.custom_minimum_size = Vector2(0.0, 46.0)
	_switch_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_switch_button.pressed.connect(_on_switch_button_pressed)
	layout.add_child(_switch_button)

	_character_status_label = Label.new()
	_character_status_label.text = "Loading character..."
	_character_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_character_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(_character_status_label)

	var animation_title := Label.new()
	animation_title.text = "ANIMATION TEST"
	animation_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(animation_title)

	_animation_select = OptionButton.new()
	_animation_select.custom_minimum_size = Vector2(0.0, 36.0)
	_animation_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(_animation_select)

	_play_animation_button = Button.new()
	_play_animation_button.text = "Play Selected Animation"
	_play_animation_button.custom_minimum_size = Vector2(0.0, 40.0)
	_play_animation_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_play_animation_button.pressed.connect(_play_selected_animation)
	layout.add_child(_play_animation_button)


func _on_switch_button_pressed() -> void:
	_show_character(not _showing_female)


func _show_character(show_female: bool) -> void:
	_showing_female = show_female
	var character_path := FEMALE_CHARACTER_PATH if show_female else MALE_CHARACTER_PATH
	var character_title := "FEMALE CHARACTER" if show_female else "MALE CHARACTER"

	if _character_name_label != null:
		_character_name_label.text = character_title
	if _switch_button != null:
		_switch_button.text = "Switch to Male" if show_female else "Switch to Female"
		_switch_button.disabled = true
	if _character_status_label != null:
		_character_status_label.text = "Loading %s..." % character_title.to_lower()

	if is_instance_valid(_active_character):
		_active_character.free()
		_active_character = null

	var packed_character := load(character_path) as PackedScene
	if packed_character == null:
		_report_character_error("Godot could not import or load: " + character_path)
		return

	var instance := packed_character.instantiate()
	if not instance is Node3D:
		instance.free()
		_report_character_error("The selected GLB did not produce a 3D scene.")
		return

	_active_character = instance as Node3D
	_active_character.name = "DisplayedFemaleCharacter" if show_female else "DisplayedMaleCharacter"
	add_child(_active_character)
	_fit_character_to_platform(_active_character)
	_disable_character_shadows(_active_character)
	_setup_animation_controls(_active_character)

	if _character_status_label != null:
		_character_status_label.text = "Ready"
	if _switch_button != null:
		_switch_button.disabled = false


func _report_character_error(message: String) -> void:
	push_error("[HumanFactory] " + message)
	if _character_status_label != null:
		_character_status_label.text = "Could not load character. Check the GLB import."
	if _switch_button != null:
		_switch_button.disabled = false


func _fit_character_to_platform(character_root: Node3D) -> void:
	var bounds := {
		"has_mesh": false,
		"minimum": Vector3(INF, INF, INF),
		"maximum": Vector3(-INF, -INF, -INF)
	}
	_collect_character_bounds(character_root, Transform3D.IDENTITY, bounds)

	if not bounds["has_mesh"]:
		push_warning("[HumanFactory] Character scene contains no MeshInstance3D nodes.")
		return

	var minimum: Vector3 = bounds["minimum"]
	var maximum: Vector3 = bounds["maximum"]
	var dimensions := maximum - minimum
	if dimensions.y <= 0.001:
		push_warning("[HumanFactory] Character has an invalid vertical mesh bound.")
		return

	var fit_scale := TARGET_CHARACTER_HEIGHT / dimensions.y
	character_root.scale = Vector3.ONE * fit_scale
	character_root.position = Vector3(
		-((minimum.x + maximum.x) * 0.5) * fit_scale,
		DISPLAY_FLOOR_HEIGHT - minimum.y * fit_scale,
		-((minimum.z + maximum.z) * 0.5) * fit_scale
	)


func _collect_character_bounds(node: Node, parent_transform: Transform3D, bounds: Dictionary) -> void:
	var node_transform := parent_transform
	if node is Node3D:
		node_transform = parent_transform * (node as Node3D).transform

	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var mesh_instance := node as MeshInstance3D
		var local_bounds := mesh_instance.get_aabb()
		for x in [local_bounds.position.x, local_bounds.end.x]:
			for y in [local_bounds.position.y, local_bounds.end.y]:
				for z in [local_bounds.position.z, local_bounds.end.z]:
					var point := node_transform * Vector3(x, y, z)
					var current_minimum: Vector3 = bounds["minimum"]
					var current_maximum: Vector3 = bounds["maximum"]
					bounds["minimum"] = current_minimum.min(point)
					bounds["maximum"] = current_maximum.max(point)
		bounds["has_mesh"] = true

	for child in node.get_children():
		_collect_character_bounds(child, node_transform, bounds)


func _disable_character_shadows(node: Node) -> void:
	if node is GeometryInstance3D:
		var geometry := node as GeometryInstance3D
		geometry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		geometry.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	for child in node.get_children():
		_disable_character_shadows(child)


func _setup_animation_controls(character_root: Node) -> void:
	_animation_player = _find_animation_player(character_root)
	_animation_skeleton = _find_skeleton(character_root)
	_animation_select.clear()
	if _animation_player == null:
		_animation_select.add_item("No AnimationPlayer found")
		_animation_select.disabled = true
		_play_animation_button.disabled = true
		_character_status_label.text = "Loaded — no AnimationPlayer found"
		return
	if _animation_skeleton == null:
		_animation_select.add_item("No Skeleton3D found")
		_animation_select.disabled = true
		_play_animation_button.disabled = true
		_character_status_label.text = "Loaded — no Skeleton3D found"
		return

	var installation: Dictionary = ANIMATION_LIBRARY_SCRIPT.install(_animation_player, _animation_skeleton)
	if not bool(installation.get("ok", false)):
		_animation_select.add_item("Animation library unavailable")
		_animation_select.disabled = true
		_play_animation_button.disabled = true
		_character_status_label.text = "Animation setup failed — see project log"
		push_error("[HumanFactory] Animation library setup failed: " + str(installation))
		return

	_animation_root = _animation_player.get_node_or_null(_animation_player.root_node) as Node3D
	if _animation_root == null:
		_animation_root = character_root as Node3D
	_animation_root_rest_rotation = _animation_root.rotation

	var added_names: Dictionary = {}
	var preferred_index := -1
	for animation_name in _animation_player.get_animation_list():
		if str(animation_name).to_lower() in ["reset", "rest"]:
			continue
		_add_animation_option(StringName(animation_name), added_names)
		if str(animation_name) == "digital_world/standing":
			preferred_index = _animation_select.item_count - 1

	var custom_library := _animation_player.get_animation_library(&"digital_world")
	if custom_library != null:
		for animation_name in custom_library.get_animation_list():
			var full_name := StringName("digital_world/" + str(animation_name))
			_add_animation_option(full_name, added_names)
			if str(full_name) == "digital_world/standing":
				preferred_index = _animation_select.item_count - 1

	if _animation_select.item_count == 0:
		_animation_select.add_item("No playable clips found")
		_animation_select.disabled = true
		_play_animation_button.disabled = true
		_character_status_label.text = "Loaded — no playable animation clips"
		return

	_animation_select.disabled = false
	_play_animation_button.disabled = false
	_animation_select.select(preferred_index if preferred_index >= 0 else 0)
	_play_selected_animation()
	_character_status_label.text = "%d animation clip(s) available" % _animation_select.item_count


func _add_animation_option(animation_name: StringName, added_names: Dictionary) -> void:
	var full_name := str(animation_name)
	if added_names.has(full_name):
		return
	added_names[full_name] = true
	_animation_select.add_item(ANIMATION_LIBRARY_SCRIPT.get_display_name(animation_name))
	_animation_select.set_item_metadata(_animation_select.item_count - 1, full_name)

func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		var player := node as AnimationPlayer
		if not player.get_animation_list().is_empty():
			return player
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null


func _play_selected_animation() -> void:
	if _animation_player == null or _animation_select == null:
		return
	var selected_index := _animation_select.selected
	if selected_index < 0:
		return
	var animation_name := str(_animation_select.get_item_metadata(selected_index))
	if animation_name.is_empty():
		animation_name = _animation_select.get_item_text(selected_index)
	if not _animation_player.has_animation(animation_name):
		return
	_animation_player.stop()
	if is_instance_valid(_animation_skeleton):
		_animation_skeleton.reset_bone_poses()
	if is_instance_valid(_animation_root):
		_animation_root.rotation = _animation_root_rest_rotation
	_animation_player.play(animation_name)
	_animation_player.seek(0.0, true)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		back_requested.emit()
		get_viewport().set_input_as_handled()
