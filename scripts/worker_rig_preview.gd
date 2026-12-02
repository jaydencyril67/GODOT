extends Node3D
## Standalone, account-free worker rig preview. The source GLB stays unchanged;
## this page creates a lightweight spatial humanoid skin at runtime for testing.

signal back_requested

const MODEL_PATH := "res://assets/worker_replacement.glb"
const DARK := Color("#101315")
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
var worker_root: Node3D
var mode := "STAND"
var elapsed := 0.0
var turntable: Node3D
var status_label: Label
var walk_button: Button
var stand_button: Button


func _ready() -> void:
	_build_stage()
	_load_and_rig_worker()
	_build_interface()
	set_process(true)


func _build_stage() -> void:
	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = DARK
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#D8D0C4")
	environment.ambient_light_energy = 0.8
	environment_node.environment = environment
	add_child(environment_node)

	var camera := Camera3D.new()
	camera.position = Vector3(0.0, 0.92, 3.25)
	camera.fov = 38.0
	add_child(camera)
	camera.look_at(Vector3(0.0, 0.60, 0.0), Vector3.UP)
	camera.current = true

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, -25, 0)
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

	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(5.0, 5.0)
	var floor_instance := MeshInstance3D.new()
	floor_instance.mesh = floor_mesh
	floor_instance.position.y = -0.025
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color("#202426")
	floor_material.roughness = 0.9
	floor_instance.material_override = floor_material
	floor_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_instance)

	turntable = Node3D.new()
	turntable.name = "Worker_Turntable"
	add_child(turntable)


func _load_and_rig_worker() -> void:
	var packed := load(MODEL_PATH) as PackedScene
	if packed == null:
		_set_status("Could not load worker_replacement.glb")
		return
	worker_root = packed.instantiate() as Node3D
	if worker_root == null:
		_set_status("The worker GLB did not create a 3D scene")
		return
	worker_root.name = "Rigged_Worker_Preview"
	turntable.add_child(worker_root)
	worker_root.position = Vector3.ZERO
	worker_root.scale = Vector3.ONE
	skeleton = Skeleton3D.new()
	skeleton.name = "WorkerSkeleton"
	worker_root.add_child(skeleton)
	_create_skeleton()
	var mesh_count := _skin_meshes(worker_root)
	if mesh_count == 0:
		_set_status("Worker mesh found, but no compatible ArrayMesh could be skinned")
	else:
		_set_status("Preview rig ready · %d mesh node(s) · spatial test weights" % mesh_count)


func _create_skeleton() -> void:
	for bone_name in BONE_NAMES:
		skeleton.add_bone(bone_name)
	for index in range(1, BONE_NAMES.size()):
		skeleton.set_bone_parent(index, 0)
	for index in range(BONE_NAMES.size()):
		var rest := Transform3D(Basis.IDENTITY, BONE_POSITIONS[index])
		skeleton.set_bone_rest(index, rest)


func _skin_meshes(node: Node) -> int:
	var count := 0
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh is ArrayMesh:
			if _skin_one_mesh(mesh_instance):
				count += 1
	for child in node.get_children():
		count += _skin_meshes(child)
	return count


func _skin_one_mesh(instance: MeshInstance3D) -> bool:
	var source := instance.mesh as ArrayMesh
	var rebuilt := ArrayMesh.new()
	var skin := Skin.new()
	for bone_index in range(BONE_NAMES.size()):
		var inverse_rest := skeleton.get_bone_global_rest(bone_index).affine_inverse()
		skin.add_bind(bone_index, inverse_rest)
	for surface_index in range(source.get_surface_count()):
		var arrays := source.surface_get_arrays(surface_index)
		if arrays.size() <= Mesh.ARRAY_VERTEX:
			continue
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
		var side_bone := 14 if vertex.x < 0.0 else 18
		var lower_bone := 15 if vertex.x < 0.0 else 19
		var foot_bone := 16 if vertex.x < 0.0 else 20
		var toe_bone := 17 if vertex.x < 0.0 else 21
		if y < 0.12:
			return [foot_bone, 0.70, toe_bone, 0.20, lower_bone, 0.10, 0, 0.0]
		if y < 0.29:
			return [lower_bone, 0.82, side_bone, 0.18, 0, 0.0, 0, 0.0]
		return [side_bone, 0.82, lower_bone, 0.18, 1, 0.0, 0, 0.0]
	if ax > 0.105 and y > 0.58:
		var clavicle := 6 if vertex.x < 0.0 else 10
		var upper_arm := 7 if vertex.x < 0.0 else 11
		var forearm := 8 if vertex.x < 0.0 else 12
		var hand := 9 if vertex.x < 0.0 else 13
		if ax > 0.185:
			return [hand, 0.68, forearm, 0.24, upper_arm, 0.08, clavicle, 0.0]
		if ax > 0.145:
			return [forearm, 0.78, upper_arm, 0.18, hand, 0.04, clavicle, 0.0]
		return [upper_arm, 0.78, clavicle, 0.18, forearm, 0.04, 2, 0.0]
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
	layer.layer = 30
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
	back.pressed.connect(func(): back_requested.emit())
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
	controls.offset_left = 18
	controls.offset_right = -18
	controls.offset_top = -142
	controls.offset_bottom = -18
	controls.add_theme_constant_override("separation", 8)
	root.add_child(controls)

	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.add_theme_color_override("font_color", Color("#D8C7A9"))
	controls.add_child(status_label)

	var motion_row := HBoxContainer.new()
	motion_row.add_theme_constant_override("separation", 8)
	controls.add_child(motion_row)
	stand_button = _make_button("STAND")
	stand_button.pressed.connect(func(): _set_mode("STAND"))
	motion_row.add_child(stand_button)
	walk_button = _make_button("WALK")
	walk_button.pressed.connect(func(): _set_mode("WALK"))
	motion_row.add_child(walk_button)
	var wave := _make_button("WAVE")
	wave.pressed.connect(func(): _set_mode("WAVE"))
	motion_row.add_child(wave)
	var rotate := _make_button("ROTATE")
	rotate.pressed.connect(func(): _set_mode("ROTATE"))
	motion_row.add_child(rotate)
	var rotate_left := _make_button("TURN LEFT")
	rotate_left.pressed.connect(func(): turntable.rotation.y -= deg_to_rad(30.0))
	motion_row.add_child(rotate_left)
	var rotate_right := _make_button("TURN RIGHT")
	rotate_right.pressed.connect(func(): turntable.rotation.y += deg_to_rad(30.0))
	motion_row.add_child(rotate_right)
	_set_mode("STAND")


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


func _set_mode(next_mode: String) -> void:
	mode = next_mode
	elapsed = 0.0
	if is_instance_valid(stand_button):
		stand_button.disabled = mode == "STAND"
	if is_instance_valid(walk_button):
		walk_button.disabled = mode == "WALK"
	if is_instance_valid(status_label):
		status_label.text = "MOTION: " + mode + "  ·  Preview only"


func _process(delta: float) -> void:
	if not is_instance_valid(skeleton):
		return
	elapsed += delta
	if mode == "ROTATE":
		turntable.rotation.y += delta * 0.35
		_reset_pose()
		return
	_reset_pose()
	var phase := elapsed * (5.4 if mode == "WALK" else 1.6)
	if mode == "WALK":
		var swing := sin(phase) * 0.48
		_pose(14, Vector3(0, 0, swing))
		_pose(18, Vector3(0, 0, -swing))
		_pose(7, Vector3(0, 0, -swing * 0.68))
		_pose(11, Vector3(0, 0, swing * 0.68))
		_pose(15, Vector3(sin(phase + PI) * 0.22, 0, 0))
		_pose(19, Vector3(sin(phase) * 0.22, 0, 0))
		_pose(2, Vector3(0, 0, sin(phase * 2.0) * 0.025))
	elif mode == "WAVE":
		_pose(10, Vector3(0, 0, -0.55))
		_pose(11, Vector3(0, 0, -1.15 + sin(elapsed * 5.0) * 0.22))
		_pose(12, Vector3(0, 0, -0.35))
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
	else:
		call_deferred("_set_status", message)
