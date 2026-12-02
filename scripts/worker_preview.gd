extends Node3D
## Human Factory preview of the same shared rigged source used by the ten campus workers.
## The source GLB is downloaded once per device and reused from the worker cache.

const WorkerAssetLoaderScene: PackedScene = preload("res://scenes/realistic_human_character.tscn")
const GOLD := Color("#C58A3A")

var model_root: Node3D
var turntable: Node3D
var skeleton: Skeleton3D
var animation_player: AnimationPlayer
var status_label: Label
var stand_button: Button
var walk_button: Button
var _worker_loader: Node3D
var _walk_animation := ""
var _idle_animation := ""
var _right_arm_bone := -1
var _right_forearm_bone := -1
var motion := "STAND"
var elapsed := 0.0


func _ready() -> void:
	_build_stage()
	_build_interface()
	_load_shared_worker_asset()
	set_process(true)


func _build_stage() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#101315")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#D8D0C4")
	environment.ambient_light_energy = 0.8
	world.environment = environment
	add_child(world)

	var camera := Camera3D.new()
	camera.position = Vector3(0.0, 0.92, 3.25)
	camera.fov = 38.0
	add_child(camera)
	camera.look_at(Vector3(0.0, 0.88, 0.0), Vector3.UP)
	camera.current = true

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35.0, -25.0, 0.0)
	key.light_energy = 1.25
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 8.0
	add_child(key)

	var fill := OmniLight3D.new()
	fill.position = Vector3(-1.8, 2.2, 1.4)
	fill.light_color = Color("#D4B88E")
	fill.light_energy = 0.8
	fill.omni_range = 5.0
	add_child(fill)

	var floor_instance := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(5.0, 5.0)
	floor_instance.mesh = plane
	floor_instance.position.y = -0.025
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color("#202426")
	floor_material.roughness = 0.9
	floor_instance.material_override = floor_material
	floor_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_instance)

	turntable = Node3D.new()
	turntable.name = "WorkerTurntable"
	add_child(turntable)


func _load_shared_worker_asset() -> void:
	_set_status("PREPARING THE SHARED 10-WORKER CHARACTER")
	_worker_loader = WorkerAssetLoaderScene.instantiate() as Node3D
	if not is_instance_valid(_worker_loader):
		_set_status("The shared worker asset loader could not be created.")
		return

	_worker_loader.set("start_on_ready", false)
	_worker_loader.connect("status_changed", Callable(self, "_on_worker_asset_status"))
	_worker_loader.connect("load_completed", Callable(self, "_on_worker_asset_loaded"))
	_worker_loader.connect("load_failed", Callable(self, "_on_worker_asset_failed"))
	add_child(_worker_loader)
	_worker_loader.call("begin_loading")


func _on_worker_asset_status(message: String) -> void:
	_set_status(message)


func _on_worker_asset_failed(message: String) -> void:
	_set_status("WORKER ASSET UNAVAILABLE · " + message)


func _on_worker_asset_loaded() -> void:
	if not is_instance_valid(_worker_loader):
		return

	var profile := {
		"node_name": "HumanFactory_WorkerPreview",
		"skin_tint": "#8A5B40"
	}
	model_root = _worker_loader.call("create_variant", profile) as Node3D
	if not is_instance_valid(model_root):
		_set_status("The shared worker model could not be assembled.")
		_worker_loader.queue_free()
		_worker_loader = null
		return

	model_root.name = "SharedTenWorkerSourcePreview"
	turntable.add_child(model_root)
	skeleton = _find_skeleton(model_root)
	animation_player = _find_animation_player(model_root)
	if is_instance_valid(animation_player):
		_walk_animation = _find_animation_clip("walk")
		_idle_animation = _find_animation_clip("idle")
	if is_instance_valid(skeleton):
		_right_arm_bone = _find_bone("rightarm")
		_right_forearm_bone = _find_bone("rightforearm")

	if is_instance_valid(_worker_loader):
		_worker_loader.queue_free()
		_worker_loader = null

	_set_motion("STAND")
	_set_status("SHARED 10-WORKER MODEL READY · RIGGED GLB")


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null


func _find_animation_clip(keyword: String) -> String:
	if not is_instance_valid(animation_player):
		return ""
	for animation_name in animation_player.get_animation_list():
		if str(animation_name).to_lower().contains(keyword):
			return str(animation_name)
	return ""


func _find_bone(name_fragment: String) -> int:
	if not is_instance_valid(skeleton):
		return -1
	for bone_index in range(skeleton.get_bone_count()):
		var bone_name := skeleton.get_bone_name(bone_index).to_lower()
		bone_name = bone_name.replace("_", "").replace("-", "").replace(":", "").replace(" ", "")
		if bone_name.contains(name_fragment):
			return bone_index
	return -1


func _build_interface() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)

	var header := HBoxContainer.new()
	header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	header.offset_left = 18
	header.offset_top = 14
	header.offset_right = -18
	header.custom_minimum_size.y = 48
	root.add_child(header)

	var back := Button.new()
	back.text = "‹  BACK"
	back.custom_minimum_size = Vector2(104, 42)
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main.tscn"))
	header.add_child(back)

	var heading := Label.new()
	heading.text = "HUMAN FACTORY  /  WORKER PREVIEW"
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.add_theme_color_override("font_color", Color("#E9E4DA"))
	header.add_child(heading)

	var controls := VBoxContainer.new()
	controls.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	controls.offset_left = 16
	controls.offset_right = -16
	controls.offset_top = -142
	controls.offset_bottom = -18
	controls.add_theme_constant_override("separation", 8)
	root.add_child(controls)

	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.add_theme_color_override("font_color", Color("#D8C7A9"))
	controls.add_child(status_label)

	var motion_row := HBoxContainer.new()
	motion_row.add_theme_constant_override("separation", 6)
	controls.add_child(motion_row)

	stand_button = _make_button("STAND")
	stand_button.pressed.connect(func(): _set_motion("STAND"))
	motion_row.add_child(stand_button)

	walk_button = _make_button("WALK")
	walk_button.pressed.connect(func(): _set_motion("WALK"))
	motion_row.add_child(walk_button)

	var wave := _make_button("WAVE")
	wave.pressed.connect(func(): _set_motion("WAVE"))
	motion_row.add_child(wave)

	var auto_rotate_button := _make_button("AUTO ROTATE")
	auto_rotate_button.pressed.connect(func(): _set_motion("ROTATE"))
	motion_row.add_child(auto_rotate_button)

	var left := _make_button("TURN LEFT")
	left.pressed.connect(func(): turntable.rotation.y -= deg_to_rad(30.0))
	motion_row.add_child(left)

	var right := _make_button("TURN RIGHT")
	right.pressed.connect(func(): turntable.rotation.y += deg_to_rad(30.0))
	motion_row.add_child(right)

	_set_motion("STAND")


func _make_button(caption: String) -> Button:
	var button := Button.new()
	button.text = caption
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 42
	button.add_theme_color_override("font_color", Color("#F3EDE3"))
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#282B2C")
	style.border_color = GOLD
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	button.add_theme_stylebox_override("normal", style)
	var hover := style.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#49402F")
	button.add_theme_stylebox_override("hover", hover)
	return button


func _set_motion(next_motion: String) -> void:
	motion = next_motion
	elapsed = 0.0
	if is_instance_valid(animation_player):
		animation_player.stop()
		_reset_pose()
		if motion == "WALK" and not _walk_animation.is_empty():
			animation_player.play(_walk_animation)
		elif motion == "STAND" and not _idle_animation.is_empty():
			animation_player.play(_idle_animation)
	if is_instance_valid(stand_button):
		stand_button.disabled = motion == "STAND"
	if is_instance_valid(walk_button):
		walk_button.disabled = motion == "WALK"
	if motion == "WALK" and _walk_animation.is_empty():
		_set_status("WALK CLIP NOT FOUND IN THE WORKER GLB")
	else:
		_set_status("MOTION: " + motion + "  ·  SHARED WORKER RIG")


func _process(delta: float) -> void:
	if motion == "ROTATE":
		turntable.rotation.y += delta * 0.35
		return
	if motion != "WAVE" or not is_instance_valid(skeleton) or _right_arm_bone < 0:
		return

	elapsed += delta
	var wave_angle := -1.05 + sin(elapsed * 5.0) * 0.24
	skeleton.set_bone_pose_rotation(
		_right_arm_bone,
		Quaternion.from_euler(Vector3(0.0, 0.0, wave_angle))
	)
	if _right_forearm_bone >= 0:
		var forearm_angle := 0.18 + sin(elapsed * 5.0 + 0.5) * 0.32
		skeleton.set_bone_pose_rotation(
			_right_forearm_bone,
			Quaternion.from_euler(Vector3(0.0, 0.0, forearm_angle))
		)


func _reset_pose() -> void:
	if not is_instance_valid(skeleton):
		return
	for bone_index in range(skeleton.get_bone_count()):
		skeleton.set_bone_pose_rotation(bone_index, Quaternion.IDENTITY)
		skeleton.set_bone_pose_position(bone_index, Vector3.ZERO)


func _set_status(message: String) -> void:
	if is_instance_valid(status_label):
		status_label.text = message
