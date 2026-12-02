extends Node3D
## Standalone public worker preview. The source GLB is kept intact; a spatial
## humanoid skin is assembled at runtime so this page remains self-contained.

const RIGGED_MODEL_PATH := "res://assets/characters/worker_rigged_test.glb"
const MODEL_PATH := "res://assets/worker_replacement.glb"
const GOLD := Color("#C58A3A")
const BONE_NAMES := [
	"Root", "Pelvis", "Spine_01", "Spine_02", "Neck", "Head",
	"L_Clavicle", "L_UpperArm", "L_Forearm", "L_Hand",
	"R_Clavicle", "R_UpperArm", "R_Forearm", "R_Hand",
	"L_UpperLeg", "L_LowerLeg", "L_Foot", "L_Toe",
	"R_UpperLeg", "R_LowerLeg", "R_Foot", "R_Toe"
]
const BONE_POSITIONS := [
	Vector3.ZERO, Vector3(0, 0.52, 0), Vector3(0, 0.68, 0),
	Vector3(0, 0.83, 0), Vector3(0, 0.99, 0), Vector3(0, 1.09, 0),
	Vector3(-0.075, 0.91, 0), Vector3(-0.13, 0.88, 0),
	Vector3(-0.18, 0.75, 0), Vector3(-0.205, 0.65, 0),
	Vector3(0.075, 0.91, 0), Vector3(0.13, 0.88, 0),
	Vector3(0.18, 0.75, 0), Vector3(0.205, 0.65, 0),
	Vector3(-0.075, 0.48, 0), Vector3(-0.08, 0.25, 0),
	Vector3(-0.08, 0.07, 0), Vector3(-0.08, 0.025, -0.09),
	Vector3(0.075, 0.48, 0), Vector3(0.08, 0.25, 0),
	Vector3(0.08, 0.07, 0), Vector3(0.08, 0.025, -0.09)
]

var skeleton: Skeleton3D
var model_root: Node3D
var turntable: Node3D
var motion := "STAND"
var elapsed := 0.0
var status_label: Label
var stand_button: Button
var walk_button: Button


func _ready() -> void:
	_build_stage()
	_build_interface()
	_load_and_rig_worker()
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
	camera.look_at(Vector3(0.0, 0.60, 0.0), Vector3.UP)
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


func _load_and_rig_worker() -> void:
	var use_saved_rig := ResourceLoader.exists(RIGGED_MODEL_PATH)
	var selected_path := RIGGED_MODEL_PATH if use_saved_rig else MODEL_PATH
	var packed := load(selected_path) as PackedScene
	if packed == null:
		_set_status("Could not load the worker GLB: " + selected_path)
		return
	model_root = packed.instantiate() as Node3D
	if model_root == null:
		_set_status("The worker GLB did not create a 3D scene")
		return
	model_root.name = "WorkerRigPreviewModel"
	turntable.add_child(model_root)
	if use_saved_rig:
		skeleton = _find_skeleton(model_root)
		if skeleton == null:
			_set_status("The saved rigged GLB has no Skeleton3D")
			return
		_set_status("Saved rig loaded · %d bones" % skeleton.get_bone_count())
		return
	skeleton = Skeleton3D.new()
	skeleton.name = "WorkerSkeleton"
	model_root.add_child(skeleton)
	_create_skeleton()
	var mesh_count := _skin_meshes(model_root)
	if mesh_count == 0:
		_set_status("No compatible worker mesh could be skinned")
	else:
		_set_status("Runtime preview rig ready · %d mesh node(s) · 22 bones" % mesh_count)


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null


func _create_skeleton() -> void:
	for bone_name in BONE_NAMES:
		skeleton.add_bone(bone_name)
	for index in range(1, BONE_NAMES.size()):
		skeleton.set_bone_parent(index, 0)
	for index in range(BONE_NAMES.size()):
		skeleton.set_bone_rest(index, Transform3D(Basis.IDENTITY, BONE_POSITIONS[index]))


func _skin_meshes(node: Node) -> int:
	var count := 0
	if node is MeshInstance3D and (node as MeshInstance3D).mesh is ArrayMesh:
		if _skin_one_mesh(node as MeshInstance3D):
			count += 1
	for child in node.get_children():
		count += _skin_meshes(child)
	return count


func _skin_one_mesh(instance: MeshInstance3D) -> bool:
	var source := instance.mesh as ArrayMesh
	var rebuilt := ArrayMesh.new()
	var skin := Skin.new()
	for bone_index in range(BONE_NAMES.size()):
		skin.add_bind(bone_index, skeleton.get_bone_global_rest(bone_index).affine_inverse())
	for surface_index in range(source.get_surface_count()):
		var arrays := source.surface_get_arrays(surface_index)
		var vertices := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
		if vertices.is_empty():
			continue
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		bones.resize(vertices.size() * 4)
		weights.resize(vertices.size() * 4)
		for vertex_index in range(vertices.size()):
			var influence := _weights_for_vertex(vertices[vertex_index])
			for slot in range(4):
				bones[vertex_index * 4 + slot] = int(influence[slot * 2])
				weights[vertex_index * 4 + slot] = float(influence[slot * 2 + 1])
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		rebuilt.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var new_surface := rebuilt.get_surface_count() - 1
		var material := source.surface_get_material(surface_index)
		if material != null:
			rebuilt.surface_set_material(new_surface, material)
	if rebuilt.get_surface_count() == 0:
		return false
	instance.mesh = rebuilt
	instance.skin = skin
	instance.skeleton = instance.get_path_to(skeleton)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return true


func _weights_for_vertex(vertex: Vector3) -> Array:
	var ax := absf(vertex.x)
	var y := vertex.y
	if y < 0.49:
		var side := 14 if vertex.x < 0.0 else 18
		var lower := 15 if vertex.x < 0.0 else 19
		var foot := 16 if vertex.x < 0.0 else 20
		var toe := 17 if vertex.x < 0.0 else 21
		if y < 0.12:
			return [foot, 0.70, toe, 0.20, lower, 0.10, 0, 0.0]
		if y < 0.29:
			return [lower, 0.82, side, 0.18, 0, 0.0, 0, 0.0]
		return [side, 0.82, lower, 0.18, 1, 0.0, 0, 0.0]
	if ax > 0.105 and y > 0.58:
		var clavicle := 6 if vertex.x < 0.0 else 10
		var upper := 7 if vertex.x < 0.0 else 11
		var forearm := 8 if vertex.x < 0.0 else 12
		var hand := 9 if vertex.x < 0.0 else 13
		if ax > 0.185:
			return [hand, 0.68, forearm, 0.24, upper, 0.08, clavicle, 0.0]
		if ax > 0.145:
			return [forearm, 0.78, upper, 0.18, hand, 0.04, clavicle, 0.0]
		return [upper, 0.78, clavicle, 0.18, forearm, 0.04, 2, 0.0]
	if y > 1.0:
		return [5, 0.82, 4, 0.18, 3, 0.0, 0, 0.0]
	if y > 0.91:
		return [4, 0.72, 3, 0.28, 2, 0.0, 0, 0.0]
	if y > 0.79:
		return [3, 0.72, 2, 0.28, 1, 0.0, 0, 0.0]
	if y > 0.62:
		return [2, 0.75, 1, 0.25, 0, 0.0, 0, 0.0]
	return [1, 0.9, 2, 0.1, 0, 0.0, 0, 0.0]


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
	stand_button.disabled = motion == "STAND"
	walk_button.disabled = motion == "WALK"
	status_label.text = "MOTION: " + motion + "  ·  PREVIEW ONLY"


func _process(delta: float) -> void:
	if not is_instance_valid(skeleton):
		return
	elapsed += delta
	if motion == "ROTATE":
		turntable.rotation.y += delta * 0.35
		_reset_pose()
		return
	_reset_pose()
	var phase := elapsed * (5.4 if motion == "WALK" else 1.6)
	if motion == "WALK":
		var swing := sin(phase) * 0.48
		_pose(14, Vector3(swing, 0, 0))
		_pose(18, Vector3(-swing, 0, 0))
		_pose(7, Vector3(0, 0, -swing * 0.68))
		_pose(11, Vector3(0, 0, swing * 0.68))
		_pose(15, Vector3(sin(phase + PI) * 0.22, 0, 0))
		_pose(19, Vector3(sin(phase) * 0.22, 0, 0))
		_pose(2, Vector3(0, 0, sin(phase * 2.0) * 0.025))
	elif motion == "WAVE":
		_pose(11, Vector3(0, 0, -1.15 + sin(elapsed * 5.0) * 0.22))
		_pose(12, Vector3(-0.35, 0, 0))
		_pose(5, Vector3(0, sin(elapsed * 1.8) * 0.08, 0))
	else:
		_pose(7, Vector3(0, 0, -0.08))
		_pose(11, Vector3(0, 0, 0.08))
		_pose(5, Vector3(0, sin(phase) * 0.025, 0))


func _reset_pose() -> void:
	for index in range(1, BONE_NAMES.size()):
		skeleton.set_bone_pose_rotation(index, Quaternion.IDENTITY)
		skeleton.set_bone_pose_position(index, Vector3.ZERO)


func _pose(index: int, euler: Vector3) -> void:
	skeleton.set_bone_pose_rotation(index, Quaternion.from_euler(euler))


func _set_status(message: String) -> void:
	if is_instance_valid(status_label):
		status_label.text = message
