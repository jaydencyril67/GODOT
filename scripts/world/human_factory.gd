extends Node3D
## Human Factory preview stage with a one-at-a-time male/female character viewer.

signal back_requested

const STAGE_FLOOR_SIZE := Vector2(9.0, 9.0)
const WORKER_CHARACTER_SCENE: PackedScene = preload("res://assets/characters/realistic/Worker.glb")
const OFFICE_MAN_CHARACTER_PATH := "res://assets/characters/realistic/OfficeMan.glb"
const OFFICE_WOMAN_CHARACTER_PATH := "res://assets/characters/realistic/OfficeWoman.glb"
const DISPLAY_FLOOR_HEIGHT := 0.205
const TARGET_CHARACTER_HEIGHT := 1.72

var _character_index := 0
var _active_character: Node3D
var _shared_worker_animations: Dictionary = {}
var _shared_worker_skeleton_path := NodePath()
var _character_name_label: Label
var _character_status_label: Label
var _switch_button: Button
var _animation_player: AnimationPlayer
var _animation_select: OptionButton
var _play_animation_button: Button
var _rotation_pivot: Node3D
var _character_yaw := 0.0
var _dragging_preview := false
var _last_pointer_position := Vector2.ZERO

const PREVIEW_DRAG_RADIANS_PER_PIXEL := 0.012


func _ready() -> void:
	_build_preview_environment()
	_build_stage_geometry()
	_build_preview_lighting()
	_build_preview_camera()
	_rotation_pivot = Node3D.new()
	_rotation_pivot.name = "CharacterRotationPivot"
	add_child(_rotation_pivot)
	_build_character_switcher()
	_load_shared_worker_animations()
	set_meta("human_factory_character_count", 3)
	set_meta("shared_worker_animation_count", _shared_worker_animations.size())
	_show_character(0)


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
	panel.position = Vector2(-370.0, 20.0)
	panel.size = Vector2(360.0, 410.0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	canvas.add_child(panel)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 7)
	panel.add_child(layout)

	_character_name_label = Label.new()
	_character_name_label.text = "CONSTRUCTION WORKER"
	_character_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(_character_name_label)

	_switch_button = Button.new()
	_switch_button.text = "Next: Office Man"
	_switch_button.custom_minimum_size = Vector2(0.0, 46.0)
	_switch_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_switch_button.pressed.connect(_on_switch_button_pressed)
	layout.add_child(_switch_button)

	var rotation_hint := Label.new()
	rotation_hint.text = "TOUCH AND DRAG THE CHARACTER TO ROTATE"
	rotation_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rotation_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(rotation_hint)

	var rotation_row := HBoxContainer.new()
	rotation_row.add_theme_constant_override("separation", 5)
	layout.add_child(rotation_row)

	var rotate_left_button := Button.new()
	rotate_left_button.text = "TURN LEFT"
	rotate_left_button.custom_minimum_size = Vector2(0.0, 38.0)
	rotate_left_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rotate_left_button.pressed.connect(_rotate_character_left)
	rotation_row.add_child(rotate_left_button)

	var reset_rotation_button := Button.new()
	reset_rotation_button.text = "FRONT"
	reset_rotation_button.custom_minimum_size = Vector2(0.0, 38.0)
	reset_rotation_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_rotation_button.pressed.connect(_reset_character_rotation)
	rotation_row.add_child(reset_rotation_button)

	var rotate_right_button := Button.new()
	rotate_right_button.text = "TURN RIGHT"
	rotate_right_button.custom_minimum_size = Vector2(0.0, 38.0)
	rotate_right_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rotate_right_button.pressed.connect(_rotate_character_right)
	rotation_row.add_child(rotate_right_button)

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
	_show_character((_character_index + 1) % 3)


func _show_character(character_index: int) -> void:
	_character_index = posmod(character_index, 3)
	var character_path := ""
	var character_title := ""
	var character_node_name := ""
	match _character_index:
		0:
			character_path = "res://assets/characters/realistic/Worker.glb"
			character_title = "CONSTRUCTION WORKER"
			character_node_name = "DisplayedWorkerCharacter"
		1:
			character_path = OFFICE_MAN_CHARACTER_PATH
			character_title = "OFFICE MAN"
			character_node_name = "DisplayedOfficeManCharacter"
		_:
			character_path = OFFICE_WOMAN_CHARACTER_PATH
			character_title = "OFFICE WOMAN"
			character_node_name = "DisplayedOfficeWomanCharacter"

	if _character_name_label != null:
		_character_name_label.text = character_title
	if _switch_button != null:
		match _character_index:
			0:
				_switch_button.text = "NEXT: OFFICE MAN"
			1:
				_switch_button.text = "NEXT: OFFICE WOMAN"
			_:
				_switch_button.text = "NEXT: WORKER"
		_switch_button.disabled = true
	if _character_status_label != null:
		_character_status_label.text = "Loading %s..." % character_title.to_lower()

	if is_instance_valid(_active_character):
		_active_character.free()
		_active_character = null

	if not is_instance_valid(_rotation_pivot):
		_rotation_pivot = Node3D.new()
		_rotation_pivot.name = "CharacterRotationPivot"
		add_child(_rotation_pivot)
	_reset_character_rotation()

	var packed_character: PackedScene = WORKER_CHARACTER_SCENE if _character_index == 0 else load(character_path) as PackedScene
	if packed_character == null:
		_report_character_error("Godot could not import or load: " + character_path)
		return

	var instance := packed_character.instantiate()
	if not instance is Node3D:
		instance.free()
		_report_character_error("The selected GLB did not produce a 3D scene.")
		return

	_active_character = instance as Node3D
	_active_character.name = character_node_name
	_rotation_pivot.add_child(_active_character)
	_fit_character_to_platform(_active_character)

	if _character_index != 0 and not _attach_shared_worker_animations(_active_character):
		_report_character_error("The Worker animation library could not be retargeted to the selected 71-bone rig.")
		return

	_disable_character_shadows(_active_character)
	_setup_animation_controls(_active_character)

	if _character_status_label != null:
		_character_status_label.text = "Ready · 20 shared worker animations"
	if _switch_button != null:
		_switch_button.disabled = false


func _load_shared_worker_animations() -> void:
	_shared_worker_animations.clear()
	_shared_worker_skeleton_path = NodePath()
	var worker_instance := WORKER_CHARACTER_SCENE.instantiate() as Node3D
	if not is_instance_valid(worker_instance):
		push_error("[HumanFactory] Could not instantiate Worker.glb as the shared animation source.")
		return

	var source_player := _find_animation_player(worker_instance)
	var source_skeleton := _find_skeleton(worker_instance)
	if source_player == null or source_skeleton == null:
		push_error("[HumanFactory] Worker.glb is missing its AnimationPlayer or Skeleton3D.")
		worker_instance.free()
		return

	var source_animation_root := source_player.get_node_or_null(source_player.root_node)
	if source_animation_root == null:
		source_animation_root = worker_instance
	_shared_worker_skeleton_path = source_animation_root.get_path_to(source_skeleton)

	for animation_name in source_player.get_animation_list():
		var short_name := _get_short_animation_name(animation_name)
		if short_name.to_lower() in ["rest", "reset"]:
			continue
		var source_animation := source_player.get_animation(animation_name)
		if source_animation == null or source_animation.get_track_count() == 0:
			continue
		_shared_worker_animations[short_name] = source_animation.duplicate(true)

	worker_instance.free()
	if _shared_worker_animations.size() != 20:
		push_error(
			"[HumanFactory] Expected 20 shared Worker animations, found %d." % _shared_worker_animations.size()
		)


func _attach_shared_worker_animations(character_root: Node3D) -> bool:
	if _shared_worker_animations.size() != 20 or _shared_worker_skeleton_path.is_empty():
		return false

	var target_skeleton := _find_skeleton(character_root)
	if target_skeleton == null or target_skeleton.get_bone_count() != 71:
		return false

	var target_player := _find_animation_player(character_root)
	if target_player == null:
		target_player = AnimationPlayer.new()
		target_player.name = "SharedWorkerAnimationPlayer"
		character_root.add_child(target_player)
	target_player.root_node = NodePath("..")
	var target_animation_root := target_player.get_node_or_null(target_player.root_node)
	if target_animation_root == null:
		return false
	var target_skeleton_path: NodePath = target_animation_root.get_path_to(target_skeleton)
	var source_prefix := str(_shared_worker_skeleton_path)
	var target_prefix := str(target_skeleton_path)
	var library := AnimationLibrary.new()
	var remapped_track_count := 0

	for animation_name in _shared_worker_animations.keys():
		var animation := (_shared_worker_animations[animation_name] as Animation).duplicate(true) as Animation
		if animation == null:
			return false
		for track_index in range(animation.get_track_count()):
			var track_path := str(animation.track_get_path(track_index))
			var bone_separator := track_path.find(":")
			if bone_separator >= 0:
				# Every Worker.glb animation channel targets a humanoid joint.
				# Keep the bone/property subnames and redirect the track to the
				# target character's Skeleton3D node, whose scene path differs.
				animation.track_set_path(
					track_index,
					NodePath(target_prefix + track_path.substr(bone_separator))
				)
				remapped_track_count += 1
			elif track_path == source_prefix or track_path.begins_with(source_prefix + "/"):
				animation.track_set_path(
					track_index,
					NodePath(target_prefix + track_path.substr(source_prefix.length()))
				)
				remapped_track_count += 1
		if library.add_animation(StringName(animation_name), animation) != OK:
			return false

	if remapped_track_count <= 0:
		push_error("[HumanFactory] Worker animation tracks did not match the source Skeleton3D path.")
		return false
	if target_player.has_animation_library(""):
		target_player.remove_animation_library("")
	if target_player.add_animation_library("", library) != OK:
		return false

	target_player.set_meta("shared_worker_animation_count", library.get_animation_list().size())
	target_player.set_meta("shared_worker_animation_track_remap_count", remapped_track_count)
	target_player.set_meta("shared_worker_animation_source", "Worker.glb")
	character_root.set_meta("shared_worker_animations", true)
	character_root.set_meta("shared_worker_animation_count", library.get_animation_list().size())
	return true


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null


func _report_character_error(message: String) -> void:
	push_error("[HumanFactory] " + message)
	if _character_status_label != null:
		_character_status_label.text = "Could not load character. Check the GLB import."
	if _switch_button != null:
		_switch_button.disabled = false


func _rotate_character_left() -> void:
	_rotate_character_by_degrees(-45.0)


func _rotate_character_right() -> void:
	_rotate_character_by_degrees(45.0)


func _rotate_character_by_degrees(degrees: float) -> void:
	if not is_instance_valid(_rotation_pivot):
		return
	_character_yaw = wrapf(_character_yaw + deg_to_rad(degrees), -PI, PI)
	_rotation_pivot.rotation.y = _character_yaw


func _reset_character_rotation() -> void:
	_character_yaw = 0.0
	if is_instance_valid(_rotation_pivot):
		_rotation_pivot.rotation = Vector3.ZERO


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
	_animation_select.clear()
	if _animation_player == null:
		_animation_select.add_item("No AnimationPlayer found")
		_animation_select.disabled = true
		_play_animation_button.disabled = true
		_character_status_label.text = "Loaded — no AnimationPlayer found"
		return

	var preferred_index := -1
	for animation_name in _animation_player.get_animation_list():
		var short_name := _get_short_animation_name(animation_name)
		if short_name.to_lower() in ["rest", "reset"]:
			continue
		var animation := _animation_player.get_animation(animation_name)
		if animation == null or animation.get_track_count() == 0:
			continue
		_add_animation_option(animation_name)
		if short_name.to_lower() in ["idle_loop", "idle", "standing"]:
			preferred_index = _animation_select.item_count - 1

	if _animation_select.item_count == 0:
		_animation_select.add_item("No embedded animation clips found")
		_animation_select.disabled = true
		_play_animation_button.disabled = true
		_character_status_label.text = "Loaded — no embedded animation clips"
		return

	_animation_select.disabled = false
	_play_animation_button.disabled = false
	_animation_select.select(preferred_index if preferred_index >= 0 else 0)
	_play_selected_animation()
	_character_status_label.text = "%d embedded animation clip(s) available" % _animation_select.item_count


func _get_short_animation_name(animation_name: StringName) -> String:
	var short_name := str(animation_name)
	var separator_index := short_name.rfind("/")
	if separator_index >= 0:
		short_name = short_name.substr(separator_index + 1)
	return short_name


func _add_animation_option(animation_name: StringName) -> void:
	var full_name := str(animation_name)
	var display_name := _get_short_animation_name(animation_name).replace("_", " ").capitalize()
	_animation_select.add_item(display_name)
	_animation_select.set_item_metadata(_animation_select.item_count - 1, full_name)


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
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
		return
	var animation_key := StringName(animation_name)
	if not _animation_player.has_animation(animation_key):
		return
	# Keep the GLB's authored timing and loop settings intact.
	_animation_player.play(animation_key, 0.18, 1.0)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_dragging_preview = false
	elif event is InputEventScreenTouch and not event.pressed:
		_dragging_preview = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_dragging_preview = true
		_last_pointer_position = event.position
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and _dragging_preview:
		var delta_x: float = event.position.x - _last_pointer_position.x
		_last_pointer_position = event.position
		_character_yaw = wrapf(_character_yaw + delta_x * PREVIEW_DRAG_RADIANS_PER_PIXEL, -PI, PI)
		if is_instance_valid(_rotation_pivot):
			_rotation_pivot.rotation.y = _character_yaw
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch and event.pressed:
		_dragging_preview = true
		_last_pointer_position = event.position
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenDrag and _dragging_preview:
		var touch_delta_x: float = event.position.x - _last_pointer_position.x
		_last_pointer_position = event.position
		_character_yaw = wrapf(_character_yaw + touch_delta_x * PREVIEW_DRAG_RADIANS_PER_PIXEL, -PI, PI)
		if is_instance_valid(_rotation_pivot):
			_rotation_pivot.rotation.y = _character_yaw
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		back_requested.emit()
		get_viewport().set_input_as_handled()
