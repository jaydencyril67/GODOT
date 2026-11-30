extends SceneTree

const FenceWorkerProfilesScript = preload("res://scripts/world/fence_worker_profiles.gd")
const FenceWorkerActorScript = preload("res://scripts/world/fence_worker_actor.gd")
const FenceConstructionManagerScript = preload("res://scripts/world/fence_construction_manager.gd")


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var profiles: Array[Dictionary] = FenceWorkerProfilesScript.get_profiles()
	if profiles.size() != 10:
		_fail("The fence crew must provide exactly ten worker appearance profiles.")
		return
	var unique_skin_tints: Dictionary = {}
	var unique_body_builds: Dictionary = {}
	var facial_variation_count := 0
	for profile in profiles:
		unique_skin_tints[str(profile.get("skin_tint", ""))] = true
		unique_body_builds["%s:%s" % [str(profile.get("height_scale", 1.0)), str(profile.get("width_scale", 1.0))]] = true
		if not (profile.get("morphs", {}) as Dictionary).is_empty():
			facial_variation_count += 1
		if not bool(profile.get("is_construction_worker", false)):
			_fail("Every fence crew profile must request the integrated construction uniform.")
			return
		if str(profile.get("uniform_color", "")).is_empty() or str(profile.get("helmet_color", "")).is_empty() or str(profile.get("trouser_color", "")).is_empty():
			_fail("Every worker must have a defined rigged uniform, helmet and trouser palette.")
			return
	if unique_skin_tints.size() < 8 or unique_body_builds.size() < 8 or facial_variation_count != 10:
		_fail("The worker team does not contain enough visible skin, body-build and facial variation.")
		return

	var world := Node3D.new()
	world.name = "FenceWorkerPhysicsTestWorld"
	root.add_child(world)

	# Regression: workers must spawn at the live fence position, not the
	# campus origin, while the operation board is already at the work site.
	var fence_anchor := Node3D.new()
	fence_anchor.name = "TranslatedFenceRoot"
	fence_anchor.position = Vector3(12.0, 0.0, -8.0)
	world.add_child(fence_anchor)
	var construction_manager := FenceConstructionManagerScript.new() as Node3D
	construction_manager.name = "WorkerSpawnCoordinateTestManager"
	world.add_child(construction_manager)
	construction_manager.set("_fence_root", fence_anchor)
	construction_manager.set("_segments", [{
		"start": Vector3(2.0, 0.0, 3.0),
		"direction": Vector3.RIGHT,
		"length": 12.0
	}])
	construction_manager.set("_crew_segment_cursor_display", 0.5)
	construction_manager.set("_phase", "demolition")
	var first_worker_target: Vector3 = construction_manager.call("_get_worker_world_target", 0)
	var expected_first_target := fence_anchor.to_global(Vector3(4.7, 0.0, 4.5))
	if first_worker_target.distance_to(expected_first_target) > 0.001:
		_fail("Workers are not being positioned in world space beside the active fence operation.")
		return

	var ground := StaticBody3D.new()
	ground.name = "Ground"
	ground.collision_layer = 1
	var ground_shape := CollisionShape3D.new()
	var ground_box := BoxShape3D.new()
	ground_box.size = Vector3(40.0, 1.0, 40.0)
	ground_shape.shape = ground_box
	ground.position.y = -0.5
	ground.add_child(ground_shape)
	world.add_child(ground)

	var fence := StaticBody3D.new()
	fence.name = "Fence_To_Pass_Through"
	fence.collision_layer = 1
	var fence_shape := CollisionShape3D.new()
	var fence_box := BoxShape3D.new()
	fence_box.size = Vector3(0.18, 2.2, 8.0)
	fence_shape.shape = fence_box
	fence.position = Vector3(1.0, 1.1, 0.0)
	fence.add_child(fence_shape)
	world.add_child(fence)

	var construction_root := Node3D.new()
	construction_root.name = "ConstructionRoot"
	world.add_child(construction_root)

	var mock_model := _make_mock_rigged_human()
	var worker := FenceWorkerActorScript.new() as CharacterBody3D
	if worker == null:
		_fail("The realistic worker actor could not be instantiated as a physics character.")
		return
	worker.call("initialize", mock_model, profiles[0], 0, construction_root)
	construction_root.add_child(worker)
	worker.call("ignore_collision_body", fence)
	if not bool(worker.call("ignores_collision_body", fence)):
		_fail("The worker did not register the fence collision exception.")
		return
	if worker.collision_layer != 4 or (worker.collision_mask & 1) == 0:
		_fail("Workers must have their own collision layer and retain physical ground collision.")
		return
	if worker.get_node_or_null("Worker_Capsule_Collision") == null:
		_fail("The realistic worker actor has no capsule physics body.")
		return

	for child_name in ["Workwear_Top", "Workwear_Bottom", "Workwear_Boots"]:
		var garment := worker.find_child(child_name, true, false)
		if garment == null:
			_fail("A real skinned construction garment is missing from the worker: " + child_name)
			return
		if garment.get_child_count() == 0 or not _contains_skeleton(garment):
			_fail("Construction garment is not linked to its own humanoid skin rig: " + child_name)
			return
	var hardhat_attachment := worker.find_child("Worker_Hardhat_Attachment", true, false) as BoneAttachment3D
	if hardhat_attachment == null or not (hardhat_attachment.get_parent() is Skeleton3D):
		_fail("The safety hard hat is not attached to the worker's skeleton.")
		return
	var head_skeleton := hardhat_attachment.get_parent() as Skeleton3D
	if hardhat_attachment.bone_idx < 0 or head_skeleton.get_bone_name(hardhat_attachment.bone_idx).to_lower() != "head":
		_fail("The safety hard hat must follow the actual head bone.")
		return
	if head_skeleton.get_bone_count() != 53 or head_skeleton.find_bone("pelvis") < 0 or head_skeleton.find_bone("upperarm_l") < 0:
		_fail("Worker rig does not match the downloaded 53-bone human asset.")
		return
	if hardhat_attachment.get_node_or_null("Worker_Hardhat") == null:
		_fail("The hard hat shell is missing from the head attachment.")
		return
	if not bool(worker.get_meta("has_rigged_construction_workwear", false)) or not bool(worker.get_meta("construction_shorts_hidden", false)):
		_fail("Workers must wear the fitted outfit and hide the original shorts mesh.")

	if _contains_box_mesh(worker):
		_fail("The new realistic worker contains forbidden box-built body or clothing geometry.")
		return

	worker.call("set_work_target", Vector3(3.2, 0.0, 0.0), "demolition", "panel_removal")
	for frame_index in range(300):
		await physics_frame
	if worker.global_position.x < 1.35:
		_fail("The physics-driven worker did not pass through the ignored fence collider toward the work target.")
		return
	if not bool(worker.call("is_carrying_load")):
		_fail("The worker did not lift and carry a physical fence-material load during its work cycle.")
		return
	if str(worker.call("get_action_state")) not in ["carrying", "lifting", "dropping"]:
		_fail("The worker is not animating a physical work action while on task.")
		return

	for frame_index in range(180):
		await physics_frame
	if bool(worker.call("is_carrying_load")):
		_fail("The worker did not release and drop its material load after carrying it.")
		return
	if float(worker.call("get_distance_walked")) <= 0.5:
		_fail("The worker locomotion animation and physics movement were not exercised.")
		return

	print("FENCE_CONSTRUCTION_WORKERS_SMOKE_TEST: PASS | profiles=10 | skin_variants=%d | body_builds=%d | rigged_workwear=verified | headgear_bone_attachment=verified | fence_exception=verified | lift_drop=verified | no_box_meshes=true" % [unique_skin_tints.size(), unique_body_builds.size()])
	world.queue_free()
	await process_frame
	quit(0)


func _make_mock_rigged_human() -> Node3D:
	var model := Node3D.new()
	model.name = "Synthetic_53_Bone_Human_Rig"
	var skeleton := _make_mock_skeleton("HumanoidSkeleton")
	model.add_child(skeleton)
	for garment_name in ["Workwear_Top", "Workwear_Bottom", "Workwear_Boots"]:
		var garment := Node3D.new()
		garment.name = garment_name
		garment.add_child(_make_mock_skeleton(garment_name + "_Skeleton"))
		model.add_child(garment)
	model.set_meta("has_rigged_construction_workwear", true)
	model.set_meta("construction_shorts_hidden", true)
	return model


func _make_mock_skeleton(node_name: String) -> Skeleton3D:
	var skeleton := Skeleton3D.new()
	skeleton.name = node_name
	# Match the exact 53-bone naming scheme used by the downloaded human,
	# trousers, top and boots GLBs so the pose-sharing path is exercised.
	var names := [
		"Root", "pelvis", "spine_01", "spine_02", "spine_03",
		"clavicle_l", "upperarm_l", "lowerarm_l", "hand_l",
		"index_01_l", "index_02_l", "index_03_l",
		"middle_01_l", "middle_02_l", "middle_03_l",
		"pinky_01_l", "pinky_02_l", "pinky_03_l",
		"ring_01_l", "ring_02_l", "ring_03_l",
		"thumb_01_l", "thumb_02_l", "thumb_03_l",
		"clavicle_r", "upperarm_r", "lowerarm_r", "hand_r",
		"index_01_r", "index_02_r", "index_03_r",
		"middle_01_r", "middle_02_r", "middle_03_r",
		"pinky_01_r", "pinky_02_r", "pinky_03_r",
		"ring_01_r", "ring_02_r", "ring_03_r",
		"thumb_01_r", "thumb_02_r", "thumb_03_r",
		"neck_01", "head", "thigh_l", "calf_l", "foot_l", "ball_l",
		"thigh_r", "calf_r", "foot_r", "ball_r"
	]
	for bone_name in names:
		skeleton.add_bone(bone_name)
	return skeleton


func _contains_skeleton(node: Node) -> bool:
	if node is Skeleton3D:
		return true
	for child in node.get_children():
		if _contains_skeleton(child):
			return true
	return false


func _contains_box_mesh(node: Node) -> bool:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh is BoxMesh:
		return true
	for child in node.get_children():
		if _contains_box_mesh(child):
			return true
	return false


func _fail(message: String) -> void:
	push_error("FENCE_CONSTRUCTION_WORKERS_SMOKE_TEST: FAIL | " + message)
	quit(1)
