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
	for profile in profiles:
		unique_skin_tints[str(profile.get("skin_tint", ""))] = true
		unique_body_builds["%s:%s" % [
			str(profile.get("height_scale", 1.0)),
			str(profile.get("width_scale", 1.0))
		]] = true
		if not bool(profile.get("is_construction_worker", false)):
			_fail("Every crew profile must use the complete construction-worker model.")
			return
		if str(profile.get("skin_tint", "")).is_empty():
			_fail("Every crew member must have a defined skin-tone profile.")
			return

	if unique_skin_tints.size() < 8 or unique_body_builds.size() < 8:
		_fail("The ten-worker crew does not contain enough skin/build variation.")
		return

	var world := Node3D.new()
	world.name = "FenceWorkerPhysicsTestWorld"
	root.add_child(world)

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

	var mock_model := _make_mock_rigged_worker()
	var worker := FenceWorkerActorScript.new() as CharacterBody3D
	if worker == null:
		_fail("The physics-driven Grab3D worker actor could not be instantiated.")
		return
	worker.call("initialize", mock_model, profiles[0], 0, construction_root)
	construction_root.add_child(worker)
	worker.call("ignore_collision_body", fence)

	if not bool(worker.call("ignores_collision_body", fence)):
		_fail("The worker did not register the fence collision exception.")
		return
	if worker.collision_layer != 4 or (worker.collision_mask & 1) == 0:
		_fail("Workers must use their own collision layer and retain physical ground collision.")
		return
	if worker.get_node_or_null("Worker_Capsule_Collision") == null:
		_fail("The worker actor has no capsule physics body.")
		return
	if not bool(worker.get_meta("integrated_head_protection", false)):
		_fail("The worker does not retain the hard hat integrated into the source model.")
		return
	if worker.find_child("Worker_Hardhat", true, false) != null or worker.find_child("Worker_Hardhat_Attachment", true, false) != null:
		_fail("A duplicate procedural helmet was added on top of the complete source model.")
		return
	if str(worker.get_meta("worker_walk_animation", "")).is_empty():
		_fail("The worker did not detect the source model's walk animation.")
		return
	if bool(worker.call("is_carrying_load")):
		_fail("A worker must not start with construction material already in its hands.")
		return
	if _contains_box_mesh(worker):
		_fail("The worker actor contains forbidden box-built body or clothing geometry.")
		return

	worker.call("set_work_target", Vector3(3.2, 0.0, 0.0), "demolition", "panel_removal")
	for frame_index in range(300):
		await physics_frame
	if worker.global_position.x < 1.35:
		_fail("The physics-driven worker did not pass through the ignored fence collider.")
		return
	if not bool(worker.call("is_carrying_load")):
		_fail("The worker did not lift and carry a physical fence-material load.")
		return
	if str(worker.call("get_action_state")) not in ["carrying", "lifting", "dropping"]:
		_fail("The worker did not animate a physical work action.")
		return

	for frame_index in range(180):
		await physics_frame
	if bool(worker.call("is_carrying_load")):
		_fail("The worker did not release and drop its material load.")
		return
	if float(worker.call("get_distance_walked")) <= 0.5:
		_fail("The source walk animation and physics movement were not exercised.")
		return

	print("FENCE_CONSTRUCTION_WORKERS_SMOKE_TEST: PASS | profiles=10 | skin_variants=%d | body_builds=%d | integrated_hardhat=true | walk_animation=detected | fence_exception=verified | lift_drop=verified | no_box_meshes=true" % [
		unique_skin_tints.size(), unique_body_builds.size()
	])
	world.queue_free()
	await process_frame
	quit(0)


func _make_mock_rigged_worker() -> Node3D:
	var model := Node3D.new()
	model.name = "Mock_Grab3D_Rigged_Worker"
	model.set_meta("integrated_head_protection", true)
	model.set_meta("complete_construction_uniform", true)

	var skeleton := Skeleton3D.new()
	skeleton.name = "WorkerSkeleton"
	model.add_child(skeleton)
	var bone_names := [
		"mixamorig:Hips", "mixamorig:Spine", "mixamorig:Spine1", "mixamorig:Spine2",
		"mixamorig:Neck", "mixamorig:Head",
		"mixamorig:LeftShoulder", "mixamorig:LeftArm", "mixamorig:LeftForeArm", "mixamorig:LeftHand",
		"mixamorig:RightShoulder", "mixamorig:RightArm", "mixamorig:RightForeArm", "mixamorig:RightHand",
		"mixamorig:LeftUpLeg", "mixamorig:LeftLeg", "mixamorig:LeftFoot", "mixamorig:LeftToeBase",
		"mixamorig:RightUpLeg", "mixamorig:RightLeg", "mixamorig:RightFoot", "mixamorig:RightToeBase",
		"mixamorig:LeftHandThumb1", "mixamorig:LeftHandThumb2", "mixamorig:LeftHandThumb3",
		"mixamorig:LeftHandIndex1", "mixamorig:LeftHandIndex2", "mixamorig:LeftHandIndex3",
		"mixamorig:LeftHandMiddle1", "mixamorig:LeftHandMiddle2", "mixamorig:LeftHandMiddle3",
		"mixamorig:LeftHandRing1", "mixamorig:LeftHandRing2", "mixamorig:LeftHandRing3",
		"mixamorig:LeftHandPinky1", "mixamorig:LeftHandPinky2", "mixamorig:LeftHandPinky3",
		"mixamorig:RightHandThumb1", "mixamorig:RightHandThumb2", "mixamorig:RightHandThumb3",
		"mixamorig:RightHandIndex1", "mixamorig:RightHandIndex2", "mixamorig:RightHandIndex3",
		"mixamorig:RightHandMiddle1", "mixamorig:RightHandMiddle2", "mixamorig:RightHandMiddle3",
		"mixamorig:RightHandRing1", "mixamorig:RightHandRing2", "mixamorig:RightHandRing3",
		"mixamorig:RightHandPinky1", "mixamorig:RightHandPinky2", "mixamorig:RightHandPinky3"
	]
	for bone_name in bone_names:
		skeleton.add_bone(bone_name)

	var animation_library := AnimationLibrary.new()
	var walk_animation := Animation.new()
	walk_animation.length = 1.0
	walk_animation.loop_mode = Animation.LOOP_LINEAR
	animation_library.add_animation("Walk", walk_animation)

	var animation_player := AnimationPlayer.new()
	animation_player.name = "AnimationPlayer"
	animation_player.add_animation_library("", animation_library)
	model.add_child(animation_player)
	return model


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
