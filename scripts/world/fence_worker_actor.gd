extends CharacterBody3D
## Physics-driven construction worker built from the shared rigged human asset.
## The body ignores fence and gate collision bodies only; ground and dropped
## materials remain physical. Workwear is supplied by fitted skinned garment assets.

const WALK_SPEED := 1.35
const GRAVITY := 18.0
const ACTION_CYCLE_SECONDS := 8.6
const WORKER_COLLISION_LAYER := 4
const MATERIAL_COLLISION_LAYER := 128

var _worker_index := 0
var _profile: Dictionary = {}
var _visual_root: Node3D
var _carry_anchor: Node3D
var _worker_model: Node3D
var _skeleton: Skeleton3D
var _hardhat_attachment: BoneAttachment3D
var _bone_indices: Dictionary = {}
var _ignored_collision_ids: Dictionary = {}
var _physics_parent: Node3D
var _load_body: RigidBody3D
var _target_position := Vector3.ZERO
var _has_target := false
var _work_phase := "idle"
var _work_role := "material_handling"
var _work_enabled := true
var _at_workstation := false
var _action_time := 0.0
var _action_state := "idle"
var _carrying_load := false
var _load_dropped := false
var _last_walk_distance := 0.0


func initialize(
	worker_model: Node3D,
	profile: Dictionary,
	worker_index: int,
	physics_parent: Node3D
) -> void:
	_worker_index = worker_index
	_profile = profile.duplicate(true)
	_worker_model = worker_model
	_physics_parent = physics_parent
	name = str(profile.get("node_name", "FenceWorker_%02d" % (worker_index + 1)))
	collision_layer = WORKER_COLLISION_LAYER
	collision_mask = 1 | MATERIAL_COLLISION_LAYER
	floor_snap_length = 0.22
	floor_max_angle = deg_to_rad(48.0)
	set_process_priority(250)

	var collision := CollisionShape3D.new()
	collision.name = "Worker_Capsule_Collision"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.72
	collision.shape = capsule
	collision.position.y = 0.86
	add_child(collision)

	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	_visual_root.visible = true
	var height_scale := float(profile.get("height_scale", 1.0))
	var width_scale := float(profile.get("width_scale", 1.0))
	_visual_root.scale = Vector3(width_scale, height_scale, width_scale)
	add_child(_visual_root)

	if is_instance_valid(_worker_model):
		_worker_model.name = "Rigged_Worker_Human"
		# The shared asset loader is intentionally hidden while downloading.
		# Force each detached worker variant visible when it is reparented here.
		_worker_model.visible = true
		_visual_root.add_child(_worker_model)
		_apply_mobile_crowd_render_budget(_worker_model)
		_cache_worker_skeleton()
		_build_worker_hardhat()
		set_meta("has_rigged_construction_workwear", bool(_worker_model.get_meta("has_rigged_construction_workwear", false)))
		set_meta("construction_shorts_hidden", bool(_worker_model.get_meta("construction_shorts_hidden", false)))

	set_meta("workwear_geometry_style", "rigged_character_garment_meshes")
	set_meta("hardhat_attached_to_head_bone", is_instance_valid(_hardhat_attachment))
	_build_carry_anchor()
	_build_physical_work_load()
	set_meta("worker_profile_id", str(profile.get("id", "")))
	set_meta("worker_role", str(profile.get("label", "WORKER")))
	set_meta("human_asset_based", true)
	set_meta("has_box_geometry", false)
	set_meta("physics_collision_layer", collision_layer)
	set_meta("physics_collision_mask", collision_mask)
	add_to_group("campus_fence_workers")


func ignore_collision_body(body: PhysicsBody3D) -> void:
	if not is_instance_valid(body):
		return
	add_collision_exception_with(body)
	_ignored_collision_ids[body.get_instance_id()] = true


func ignores_collision_body(body: PhysicsBody3D) -> bool:
	return is_instance_valid(body) and _ignored_collision_ids.has(body.get_instance_id())


func set_work_target(target: Vector3, phase_name: String, role_name: String = "") -> void:
	_target_position = target
	_has_target = true
	if _work_phase != phase_name:
		_work_phase = phase_name
		_action_time = float(_worker_index % 7) * 0.19
		_load_dropped = false
	if not role_name.is_empty():
		_work_role = role_name
	if _work_role in ["measuring", "level_check", "inspection", "quality_check"] and _carrying_load:
		_drop_work_load()


func set_work_enabled(enabled: bool) -> void:
	_work_enabled = enabled
	process_mode = Node.PROCESS_MODE_INHERIT if enabled else Node.PROCESS_MODE_DISABLED
	set_process(enabled)
	set_physics_process(enabled)
	if not enabled:
		velocity = Vector3.ZERO


func get_action_state() -> String:
	return _action_state


func is_carrying_load() -> bool:
	return _carrying_load


func get_work_profile() -> Dictionary:
	return _profile.duplicate(true)


func get_work_role() -> String:
	return _work_role


func get_distance_walked() -> float:
	return _last_walk_distance


func _physics_process(delta: float) -> void:
	if not _work_enabled:
		return
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -0.05

	var horizontal_target := _target_position - global_position
	horizontal_target.y = 0.0
	_at_workstation = not _has_target or horizontal_target.length() <= 0.34
	if _has_target and not _at_workstation:
		var direction := horizontal_target.normalized()
		velocity.x = direction.x * WALK_SPEED
		velocity.z = direction.z * WALK_SPEED
		var facing_target := global_position + direction
		if direction.length_squared() > 0.001:
			look_at(facing_target, Vector3.UP)
		_action_state = "walking"
	else:
		velocity.x = move_toward(velocity.x, 0.0, WALK_SPEED * 5.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, WALK_SPEED * 5.0 * delta)
	move_and_slide()


func _process(delta: float) -> void:
	if not _work_enabled:
		return
	if not _at_workstation:
		_apply_work_pose("walking", delta)
		return
	_action_time = fposmod(_action_time + delta, ACTION_CYCLE_SECONDS)
	var action := _get_action_for_time(_action_time)
	if action == "lifting" and not _carrying_load and not _load_dropped:
		_pick_up_work_load()
	elif action == "dropping" and _carrying_load:
		_drop_work_load()
	elif action == "settle":
		_load_dropped = false
	_action_state = action
	_apply_work_pose(action, delta)


func _get_action_for_time(time_value: float) -> String:
	if _work_role in ["measuring", "level_check", "inspection", "quality_check"]:
		if time_value < 1.5:
			return "inspect"
		if time_value < 3.6:
			return "tool_work"
		if time_value < 5.5:
			return "inspect"
		if time_value < 7.4:
			return "sweeping"
		return "settle"
	if _work_phase == "finishing":
		if time_value < 1.2:
			return "inspect"
		if time_value < 2.0:
			return "lifting"
		if time_value < 4.6:
			return "carrying"
		if time_value < 5.4:
			return "dropping"
		if time_value < 7.2:
			return "sweeping"
		return "settle"
	if time_value < 1.15:
		return "crouching"
	if time_value < 2.0:
		return "lifting"
	if time_value < 4.7:
		return "carrying"
	if time_value < 5.45:
		return "dropping"
	if time_value < 7.1:
		return "tool_work"
	if time_value < 8.15:
		return "inspect"
	return "settle"


func _apply_work_pose(action: String, delta: float) -> void:
	if not is_instance_valid(_skeleton):
		return
	var wave := sin(_action_time * 5.2 + float(_worker_index) * 0.55)
	var left_arm := 0.0
	var right_arm := 0.0
	var left_forearm := 0.0
	var right_forearm := 0.0
	var left_leg := 0.0
	var right_leg := 0.0
	var spine := 0.0
	var neck := 0.0
	match action:
		"walking":
			left_arm = wave * 0.38
			right_arm = -wave * 0.38
			left_leg = -wave * 0.44
			right_leg = wave * 0.44
		"crouching":
			left_arm = -0.86
			right_arm = -0.92
			left_forearm = -0.34
			right_forearm = -0.30
			left_leg = 0.36
			right_leg = 0.38
			spine = 0.22
			neck = -0.12
		"lifting":
			left_arm = -1.02
			right_arm = -1.08
			left_forearm = -0.44
			right_forearm = -0.42
			left_leg = 0.20
			right_leg = 0.18
			spine = 0.14
		"carrying":
			left_arm = -0.78 + wave * 0.06
			right_arm = -0.82 - wave * 0.06
			left_forearm = -0.58
			right_forearm = -0.56
			left_leg = -wave * 0.20
			right_leg = wave * 0.20
		"dropping":
			left_arm = -0.18
			right_arm = -0.22
			left_forearm = 0.16
			right_forearm = 0.18
			spine = 0.12
		"tool_work":
			left_arm = -0.56
			right_arm = -1.12 + wave * 0.28
			left_forearm = -0.25
			right_forearm = -0.42 + wave * 0.18
		"inspect":
			left_arm = -0.12
			right_arm = -0.20
			left_forearm = -0.08
			right_forearm = -0.14
			neck = 0.14
		"sweeping":
			left_arm = -0.78 + wave * 0.18
			right_arm = -0.94 - wave * 0.22
			left_forearm = -0.16
			right_forearm = -0.30
		"settle":
			left_arm = -0.04
			right_arm = -0.04
			left_leg = 0.0
			right_leg = 0.0
	_apply_bone_rotation("upperarm_left", Vector3.RIGHT, left_arm)
	_apply_bone_rotation("upperarm_right", Vector3.RIGHT, right_arm)
	_apply_bone_rotation("lowerarm_left", Vector3.RIGHT, left_forearm)
	_apply_bone_rotation("lowerarm_right", Vector3.RIGHT, right_forearm)
	_apply_bone_rotation("thigh_left", Vector3.RIGHT, left_leg)
	_apply_bone_rotation("thigh_right", Vector3.RIGHT, right_leg)
	_apply_bone_rotation("spine", Vector3.RIGHT, spine)
	_apply_bone_rotation("neck", Vector3.RIGHT, neck)
	if action == "walking":
		_last_walk_distance += delta * WALK_SPEED


func _cache_worker_skeleton() -> void:
	_skeleton = _find_skeleton(_worker_model)
	_bone_indices.clear()
	if not is_instance_valid(_skeleton):
		return
	for bone_index in range(_skeleton.get_bone_count()):
		var bone_name := _skeleton.get_bone_name(bone_index).to_lower()
		var side := _get_bone_side(bone_name)
		if bone_name.contains("upperarm") or bone_name.contains("upper_arm"):
			if side != "":
				_bone_indices["upperarm_" + side] = bone_index
		elif bone_name.contains("lowerarm") or bone_name.contains("forearm") or bone_name.contains("lower_arm"):
			if side != "":
				_bone_indices["lowerarm_" + side] = bone_index
		elif bone_name.contains("thigh"):
			if side != "":
				_bone_indices["thigh_" + side] = bone_index
		elif bone_name.contains("spine") and not _bone_indices.has("spine"):
			_bone_indices["spine"] = bone_index
		elif bone_name.contains("neck") and not _bone_indices.has("neck"):
			_bone_indices["neck"] = bone_index


func _get_bone_side(bone_name: String) -> String:
	if bone_name.contains("left") or bone_name.ends_with(".l") or bone_name.ends_with("_l"):
		return "left"
	if bone_name.contains("right") or bone_name.ends_with(".r") or bone_name.ends_with("_r"):
		return "right"
	return ""


func _apply_bone_rotation(bone_key: String, axis: Vector3, angle: float) -> void:
	if not _bone_indices.has(bone_key):
		return
	var bone_index := int(_bone_indices[bone_key])
	var rest_rotation := _skeleton.get_bone_rest(bone_index).basis.get_rotation_quaternion()
	_skeleton.set_bone_pose_rotation(bone_index, rest_rotation * Quaternion(axis, angle))


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null


func _apply_mobile_crowd_render_budget(node: Node) -> void:
	if node is GeometryInstance3D:
		var geometry := node as GeometryInstance3D
		geometry.visible = true
		geometry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		geometry.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	for child in node.get_children():
		_apply_mobile_crowd_render_budget(child)


func _build_worker_hardhat() -> void:
	if not is_instance_valid(_skeleton):
		return
	var head_bone_index := _skeleton.find_bone("head")
	if head_bone_index < 0:
		for bone_index in range(_skeleton.get_bone_count()):
			if _skeleton.get_bone_name(bone_index).to_lower().contains("head"):
				head_bone_index = bone_index
				break
	if head_bone_index < 0:
		push_warning("[FenceWorker] The human rig has no head bone for its hard hat.")
		return

	var previous_attachment := _skeleton.get_node_or_null("Worker_Hardhat_Attachment")
	if is_instance_valid(previous_attachment):
		previous_attachment.queue_free()
	_hardhat_attachment = BoneAttachment3D.new()
	_hardhat_attachment.name = "Worker_Hardhat_Attachment"
	_hardhat_attachment.bone_idx = head_bone_index
	_skeleton.add_child(_hardhat_attachment)

	var hardhat := MeshInstance3D.new()
	hardhat.name = "Worker_Hardhat"
	hardhat.mesh = _create_worker_hardhat_mesh()
	# MakeHuman's head joint sits around 1.515 m on this rig. The brim is
	# positioned above the brow, with a practical 28 cm overall shell width.
	hardhat.position = Vector3(0.0, 0.24, 0.0)
	hardhat.scale = Vector3(0.64, 0.78, 0.64)
	var helmet_material := StandardMaterial3D.new()
	helmet_material.albedo_color = Color(str(_profile.get("helmet_color", "#E6B83E")))
	helmet_material.roughness = 0.58
	helmet_material.metallic = 0.0
	helmet_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	hardhat.material_override = helmet_material
	hardhat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hardhat.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_hardhat_attachment.add_child(hardhat)


func _create_worker_hardhat_mesh() -> ArrayMesh:
	# A single shaped shell with a rolled safety brim. It stays attached to the
	# character's head bone, rather than floating at a fixed actor/world height.
	var profile: Array[Vector2] = [
		Vector2(0.000, 0.178),
		Vector2(0.040, 0.176),
		Vector2(0.080, 0.164),
		Vector2(0.118, 0.140),
		Vector2(0.148, 0.108),
		Vector2(0.169, 0.070),
		Vector2(0.178, 0.047),
		Vector2(0.197, 0.045),
		Vector2(0.216, 0.035),
		Vector2(0.219, 0.024),
		Vector2(0.208, 0.016),
		Vector2(0.184, 0.024)
	]
	const RADIAL_SEGMENTS := 32
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(profile.size() - 1):
		var upper := profile[row]
		var lower := profile[row + 1]
		for segment in range(RADIAL_SEGMENTS):
			var angle_a := TAU * float(segment) / float(RADIAL_SEGMENTS)
			var angle_b := TAU * float(segment + 1) / float(RADIAL_SEGMENTS)
			var a := Vector3(cos(angle_a) * upper.x, upper.y, sin(angle_a) * upper.x)
			var b := Vector3(cos(angle_b) * upper.x, upper.y, sin(angle_b) * upper.x)
			var c := Vector3(cos(angle_a) * lower.x, lower.y, sin(angle_a) * lower.x)
			var d := Vector3(cos(angle_b) * lower.x, lower.y, sin(angle_b) * lower.x)
			surface.add_vertex(a)
			surface.add_vertex(b)
			surface.add_vertex(c)
			surface.add_vertex(b)
			surface.add_vertex(d)
			surface.add_vertex(c)
	surface.index()
	surface.generate_normals()
	return surface.commit()


func _make_fabric_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
	material.metallic = 0.0
	material.metallic_specular = 0.12
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	return material


func _build_carry_anchor() -> void:
	_carry_anchor = Node3D.new()
	_carry_anchor.name = "Carry_Anchor"
	_carry_anchor.position = Vector3(0.0, 1.04, -0.48)
	_visual_root.add_child(_carry_anchor)


func _build_physical_work_load() -> void:
	_load_body = RigidBody3D.new()
	_load_body.name = "Fence_Material_Roll"
	_load_body.freeze = true
	_load_body.collision_layer = 0
	_load_body.collision_mask = 0
	_load_body.mass = 4.5
	_load_body.position = Vector3(0.0, 0.0, -0.16)
	var material := _make_fabric_material(Color("#8E989A"))
	var roll := MeshInstance3D.new()
	roll.name = "Rolled_Fence_Material"
	var roll_mesh := CylinderMesh.new()
	roll_mesh.top_radius = 0.075
	roll_mesh.bottom_radius = 0.075
	roll_mesh.height = 0.78
	roll_mesh.radial_segments = 20
	roll.mesh = roll_mesh
	roll.rotation.z = PI * 0.5
	roll.material_override = material
	roll.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_load_body.add_child(roll)
	var left_ring := MeshInstance3D.new()
	left_ring.name = "Roll_End_Left"
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.055
	ring_mesh.outer_radius = 0.075
	ring_mesh.ring_segments = 20
	ring_mesh.rings = 6
	left_ring.mesh = ring_mesh
	left_ring.rotation.y = PI * 0.5
	left_ring.position.x = -0.38
	left_ring.material_override = _make_fabric_material(Color("#58666D"))
	_load_body.add_child(left_ring)
	var right_ring := left_ring.duplicate() as MeshInstance3D
	right_ring.name = "Roll_End_Right"
	right_ring.position.x = 0.38
	_load_body.add_child(right_ring)
	var collision := CollisionShape3D.new()
	collision.name = "Material_Roll_Collision"
	var shape := CapsuleShape3D.new()
	shape.radius = 0.075
	shape.height = 0.78
	collision.shape = shape
	collision.rotation.z = PI * 0.5
	_load_body.add_child(collision)
	_carry_anchor.add_child(_load_body)
	_carrying_load = true


func _pick_up_work_load() -> void:
	if not is_instance_valid(_load_body) or not is_instance_valid(_carry_anchor):
		return
	if _load_body.get_parent() != _carry_anchor:
		_load_body.freeze = true
		_load_body.linear_velocity = Vector3.ZERO
		_load_body.angular_velocity = Vector3.ZERO
		_load_body.collision_layer = 0
		_load_body.collision_mask = 0
		_load_body.reparent(_carry_anchor, false)
		_load_body.transform = Transform3D.IDENTITY
		_load_body.position = Vector3(0.0, 0.0, -0.16)
	_load_body.sleeping = true
	_carrying_load = true
	_load_dropped = false


func _drop_work_load() -> void:
	if not is_instance_valid(_load_body) or not is_instance_valid(_physics_parent):
		return
	var drop_transform := _load_body.global_transform
	_load_body.reparent(_physics_parent, true)
	_load_body.global_transform = drop_transform
	_load_body.freeze = false
	_load_body.sleeping = false
	_load_body.collision_layer = MATERIAL_COLLISION_LAYER
	_load_body.collision_mask = 1
	var drop_direction := -global_transform.basis.z
	_load_body.linear_velocity = Vector3.ZERO
	_load_body.angular_velocity = Vector3.ZERO
	_load_body.apply_central_impulse(drop_direction * 0.18 + Vector3.UP * 0.82)
	_carrying_load = false
	_load_dropped = true
