extends SceneTree

const FenceWorkerProfilesScript = preload("res://scripts/world/fence_worker_profiles.gd")
const FenceWorkerActorScript = preload("res://scripts/world/fence_worker_actor.gd")
const FenceConstructionManagerScript = preload("res://scripts/world/fence_construction_manager.gd")
const WorkerCharacterScene: PackedScene = preload("res://assets/characters/realistic/Worker.glb")
const RealisticHumanCharacterScene: PackedScene = preload("res://scenes/realistic_human_character.tscn")


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	if not _test_worker_glb_integrity():
		return
	if not await _test_worker_runtime_setup():
		return
	var profiles: Array[Dictionary] = FenceWorkerProfilesScript.get_profiles()
	if profiles.size() != 10:
		_fail("The fence crew must provide exactly ten worker appearance profiles.")
		return

	var unique_body_builds: Dictionary = {}
	var unique_profile_ids: Dictionary = {}
	for profile in profiles:
		unique_profile_ids[str(profile.get("id", ""))] = true
		unique_body_builds["%s:%s" % [
			str(profile.get("height_scale", 1.0)),
			str(profile.get("width_scale", 1.0))
		]] = true
		if not bool(profile.get("is_construction_worker", false)):
			_fail("Every crew profile must use the complete Worker.glb character.")
			return
		if profile.has("skin_tint") or profile.has("clothing"):
			_fail("Worker profiles must not modify built-in skin or clothing materials.")
			return

	if unique_profile_ids.size() != 10 or unique_body_builds.size() < 8:
		_fail("The ten-worker crew does not contain ten named roles and scale profiles.")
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
	if not construction_manager.is_physics_processing():
		_fail("The fence manager did not enable its physics-tick update queue.")
		return

	# Every supported upgrade duration must preserve the 40/50/10 schedule.
	for duration_days in [30.0, 45.0, 60.0]:
		var schedule: Dictionary = construction_manager.call("get_schedule_split", duration_days)
		if not is_equal_approx(float(schedule.get("demolition_days", -1.0)), duration_days * 0.40):
			_fail("The demolition phase no longer uses exactly 40 percent of the upgrade duration.")
			return
		if not is_equal_approx(float(schedule.get("installation_days", -1.0)), duration_days * 0.50):
			_fail("The new fence installation must retain exactly 50 percent of the upgrade duration.")
			return
		if not is_equal_approx(float(schedule.get("finishing_days", -1.0)), duration_days * 0.10):
			_fail("The final inspection and exit phase no longer uses exactly 10 percent of the upgrade duration.")
			return

	# Verify that interpolated MultiMesh transforms are queued and only written
	# on the next physics tick, never during ordinary scene initialization.
	var test_multi := MultiMesh.new()
	test_multi.transform_format = MultiMesh.TRANSFORM_3D
	test_multi.mesh = SphereMesh.new()
	test_multi.instance_count = 1
	var test_original_transform := Transform3D(Basis.IDENTITY, Vector3(2.0, 0.0, 0.0))
	test_multi.set_instance_transform(0, test_original_transform)
	var test_multi_instance := MultiMeshInstance3D.new()
	test_multi_instance.name = "Queued_Fence_MultiMesh_Test"
	test_multi_instance.multimesh = test_multi
	world.add_child(test_multi_instance)
	var test_transforms: Array[Transform3D] = [test_original_transform]
	construction_manager.call("_set_instance_range", test_multi_instance, test_transforms, 0, 1, 0.0)
	var queued_updates: Dictionary = construction_manager.get("_pending_multimesh_transforms")
	if queued_updates.size() != 1:
		_fail("A fence MultiMesh transform was not queued for the physics tick.")
		return
	var queued_update: Dictionary = queued_updates.values()[0]
	var queued_transform: Transform3D = queued_update.get("transform", Transform3D.IDENTITY)
	if queued_transform.origin.y > -5.0 or queued_transform.basis.get_scale().length() < 0.99:
		_fail("A demolition MultiMesh update did not queue a valid transform safely below the rendered world.")
		return
	await physics_frame
	await process_frame
	var remaining_updates: Dictionary = construction_manager.get("_pending_multimesh_transforms")
	if not remaining_updates.is_empty():
		_fail("The queued MultiMesh transform was not flushed during the physics tick.")
		return
	if int(construction_manager.get_meta("last_multimesh_transform_flush_count", 0)) != 1:
		_fail("The physics tick did not apply the queued MultiMesh transform.")
		return
	construction_manager.set("_segments", [{
		"start": Vector3(2.0, 0.0, 3.0),
		"direction": Vector3.RIGHT,
		"length": 12.0,
		"section_index": 0,
		"side": "south",
		"post_start": 0,
		"post_count": 2,
		"picket_start": 0,
		"picket_count": 3
	}])
	var post_multi := MultiMesh.new()
	post_multi.transform_format = MultiMesh.TRANSFORM_3D
	post_multi.mesh = BoxMesh.new()
	post_multi.instance_count = 2
	var post_transforms: Array[Transform3D] = [
		Transform3D(Basis.IDENTITY, Vector3(2.0, 0.72, 3.0)),
		Transform3D(Basis.IDENTITY, Vector3(5.0, 0.72, 3.0))
	]
	for post_index in range(post_transforms.size()):
		post_multi.set_instance_transform(post_index, post_transforms[post_index])
	var test_posts := MultiMeshInstance3D.new()
	test_posts.multimesh = post_multi
	fence_anchor.add_child(test_posts)
	var picket_multi := MultiMesh.new()
	picket_multi.transform_format = MultiMesh.TRANSFORM_3D
	picket_multi.mesh = BoxMesh.new()
	picket_multi.instance_count = 3
	var picket_transforms: Array[Transform3D] = [
		Transform3D(Basis.IDENTITY, Vector3(2.0, 0.76, 3.0)),
		Transform3D(Basis.IDENTITY, Vector3(7.7, 0.76, 3.0)),
		Transform3D(Basis.IDENTITY, Vector3(8.5, 0.76, 3.0))
	]
	for picket_index in range(picket_transforms.size()):
		picket_multi.set_instance_transform(picket_index, picket_transforms[picket_index])
	var test_pickets := MultiMeshInstance3D.new()
	test_pickets.multimesh = picket_multi
	fence_anchor.add_child(test_pickets)
	# Register the same authored plot-local render chunks used by the live campus.
	construction_manager.set("_old_post_visual_chunks", {0: test_posts})
	construction_manager.set("_old_picket_visual_chunks", {0: test_pickets})
	construction_manager.set("_old_post_transforms", post_transforms)
	construction_manager.set("_old_picket_transforms", picket_transforms)
	# Resolve the translated fence root and child chunk transforms before queueing.
	await process_frame
	fence_anchor.force_update_transform()
	test_posts.force_update_transform()
	test_pickets.force_update_transform()
	construction_manager.call("_set_old_group_progress", 0, 0.5)
	var piece_updates: Dictionary = construction_manager.get("_pending_multimesh_transforms")
	var first_picket_update: Dictionary = {}
	var active_picket_update: Dictionary = {}
	var next_picket_update: Dictionary = {}
	for update_value in piece_updates.values():
		var update: Dictionary = update_value
		if update.get("instance") != test_pickets:
			continue
		match int(update.get("index", -1)):
			0:
				first_picket_update = update
			1:
				active_picket_update = update
			2:
				next_picket_update = update
	if first_picket_update.is_empty() or active_picket_update.is_empty() or next_picket_update.is_empty():
		_fail("The demolition manager did not queue all individual pickets for ordered removal.")
		return
	var first_removed_transform: Transform3D = first_picket_update.get("transform", Transform3D.IDENTITY)
	var active_worker_contact_transform: Transform3D = active_picket_update.get("transform", Transform3D.IDENTITY)
	var next_waiting_transform: Transform3D = next_picket_update.get("transform", Transform3D.IDENTITY)
	if first_removed_transform.origin.y > -5.0 or first_removed_transform.basis.get_scale().length() < 0.99:
		_fail("The first removed fence stick must disappear below the rendered world with a valid transform.")
		return
	if active_worker_contact_transform.basis.get_euler().length() < 0.1:
		_fail("The active fence stick must retain its existing section-by-section fall animation.")
		return
	if next_waiting_transform.origin.distance_to(picket_transforms[2].origin) > 0.001:
		_fail("Later fence sticks must remain standing until their turn in the removal sequence.")
		return
	construction_manager.set("_phase", "demolition")
	construction_manager.call("_queue_contacted_fence_picket", 0, fence_anchor.to_global(picket_transforms[1].origin), "machine:test")
	var machine_picket_events: Array = construction_manager.get("_pending_worker_picket_removals")
	var machine_picket_states: Dictionary = construction_manager.get("_worker_removed_pickets")
	if machine_picket_events.size() != 1 or str(machine_picket_states.get(1, "")) != "pending":
		_fail("A machine reaching the outside fence face must queue the exact contacted individual picket.")
		return
	construction_manager.call("_update_worker_picket_removals", 0.42)
	var machine_picket_updates: Dictionary = construction_manager.get("_pending_multimesh_transforms")
	var machine_removed_transform: Transform3D = machine_picket_updates.get("%d:%d" % [test_pickets.get_instance_id(), 1], {}).get("transform", Transform3D.IDENTITY)
	if machine_removed_transform.origin.y > -5.0 or machine_removed_transform.basis.get_scale().length() < 0.99 or str(machine_picket_states.get(1, "")) != "completed":
		_fail("A machine-contacted fence picket did not complete its pull and move below the rendered world.")
		return
	# A single removed picket must not disable the whole span; once every
	# picket inside that span is gone, its matching player collider must open.
	var collision_body := StaticBody3D.new()
	collision_body.name = "Segmented_Fence_Collision_Test"
	collision_body.position = Vector3(20.0, 0.0, 0.0)
	var span_collision := CollisionShape3D.new()
	span_collision.name = "Fence_Wall_Collision_0000"
	var span_box := BoxShape3D.new()
	span_box.size = Vector3(1.36, 1.52, 0.30)
	span_collision.shape = span_box
	span_collision.position = Vector3.UP * 0.76
	span_collision.set_meta("picket_start", 0)
	span_collision.set_meta("picket_end", 3)
	collision_body.add_child(span_collision)
	world.add_child(collision_body)
	construction_manager.set("_old_collisions", collision_body)
	construction_manager.set("_phase_progress", 0.0)
	construction_manager.set("_segments", [{
		"start": Vector3(2.0, 0.0, 3.0),
		"direction": Vector3.RIGHT,
		"length": 12.0,
		"side": "south",
		"section_index": 0,
		"picket_start": 0,
		"picket_count": 3,
		"collision_start": 0,
		"collision_count": 1
	}])
	construction_manager.call("_set_collision_group_visible", 0, true)
	if span_collision.disabled:
		_fail("One removed fence picket must not open a gap before the complete collision span is demolished.")
		return
	await physics_frame
	var span_query := PhysicsRayQueryParameters3D.create(Vector3(18.0, 1.0, 0.0), Vector3(22.0, 1.0, 0.0))
	span_query.collision_mask = 1
	if world.get_world_3d().direct_space_state.intersect_ray(span_query).is_empty():
		_fail("The remaining fence collision span must still block passage until all of its pickets are removed.")
		return
	machine_picket_states[0] = "completed"
	machine_picket_states[2] = "completed"
	construction_manager.call("_set_collision_group_visible", 0, true)
	if not span_collision.disabled:
		_fail("A fully demolished fence span must disable its matching player collision so the player can pass through.")
		return
	await physics_frame
	if not world.get_world_3d().direct_space_state.intersect_ray(span_query).is_empty():
		_fail("The completed fence opening must be physically clear, not merely invisible.")
		return
	construction_manager.set("_phase", "installation")
	construction_manager.call("_set_collision_group_visible", 0, true)
	if span_collision.disabled:
		_fail("Fence collision must be restored during installation instead of remaining disabled from demolition.")
		return
	construction_manager.set("_crew_segment_cursor_display", 0.5)
	construction_manager.set("_phase", "demolition")
	var first_worker_target: Vector3 = construction_manager.call("_get_worker_world_target", 0)
	var expected_first_target := fence_anchor.to_global(Vector3(13.0, 0.0, 3.52))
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
	mock_model.visible = false
	var mock_renderable := MeshInstance3D.new()
	mock_renderable.name = "Mock_Worker_Renderable"
	mock_renderable.mesh = SphereMesh.new()
	mock_renderable.visible = false
	mock_model.add_child(mock_renderable)
	var worker := FenceWorkerActorScript.new() as CharacterBody3D
	if worker == null:
		_fail("The physics-driven Digital World Worker actor could not be instantiated.")
		return
	worker.call("initialize", mock_model, profiles[0], 0, construction_root)
	var human_motion_layer := worker.get_node_or_null("HumanMotionLayer")
	if human_motion_layer == null or not bool(worker.get_meta("worker_human_motion_layer_enabled", false)):
		_fail("Every campus worker must receive the additive human motion layer during initialization.")
		return
	if int(human_motion_layer.get_meta("motion_layer_bone_count", 0)) < 4:
		_fail("The human motion layer did not bind the rig head, neck, torso and arm bones.")
		return
	human_motion_layer.set("_action_time", 3.0)
	human_motion_layer.call("_process", 0.20)
	if str(human_motion_layer.get("_action_name")) == "none":
		_fail("The human motion layer did not select an independent idle micro-action.")
		return
	if human_motion_layer.process_priority <= worker.process_priority:
		_fail("Additive human poses must run after the native animation controller.")
		return
	var recent_action_history: Array[String] = []
	for _action_index in range(8):
		human_motion_layer.call("_start_random_action", false)
		recent_action_history.append(str(human_motion_layer.get("_action_name")))
	var unique_action_history: Dictionary = {}
	for action_name in recent_action_history:
		unique_action_history[action_name] = true
	if unique_action_history.size() < 5:
		_fail("Independent worker idle behaviour did not produce enough action variety.")
		return
	var recent_window: Array[String] = recent_action_history.slice(4, 8)
	var recent_unique: Dictionary = {}
	for action_name in recent_window:
		recent_unique[action_name] = true
	if recent_unique.size() != recent_window.size():
		_fail("The worker repeated an action inside its recent-action avoidance window.")
		return
	construction_root.add_child(worker)
	if not worker.visible or not mock_model.visible or not mock_renderable.visible or mock_renderable.layers != 1:
		_fail("The worker actor did not restore visibility on the model and its renderable meshes.")
		return
	if bool(worker.call("ignores_collision_body", fence)):
		_fail("A construction worker must never ignore the physical fence collider.")
		return
	if worker.collision_layer != 4 or (worker.collision_mask & 1) == 0 or (worker.collision_mask & 4) == 0:
		_fail("Workers must collide with ground, active fences, machines and other workers.")
		return
	var worker_visual_root := worker.get_node_or_null("VisualRoot") as Node3D
	if worker_visual_root == null or not is_equal_approx(worker_visual_root.rotation.y, PI):
		_fail("The worker's imported +Z-facing rig must be corrected to face the fence target, not show its back.")
		return
	if str(worker.get_meta("worker_physics_mode", "")) != "character_body_respects_ground_fence_and_gate_colliders":
		_fail("The worker must use solid CharacterBody3D collision against fence and gate bodies.")
		return
	if int(worker.get_meta("finger_grip_bone_count", 0)) != 0 or bool(worker.get_meta("finger_grip_animation_enabled", true)):
		_fail("Patrol workers must not use gripping/finger poses or any fence-contact animation.")
		return
	if worker.get_node_or_null("Worker_Capsule_Collision") == null:
		_fail("The worker actor has no capsule physics body.")
		return
	if worker.find_child("Worker_Hardhat", true, false) != null or worker.find_child("Worker_Hardhat_Attachment", true, false) != null:
		_fail("A duplicate procedural helmet was added on top of the complete source model.")
		return
	if str(worker.get_meta("worker_walk_animation", "")).is_empty():
		_fail("The worker did not detect the source model's walk animation.")
		return
	if str(worker.get_meta("worker_animation_update_mode", "")) != "distance_lod_manual_blended_in_place_native_clips":
		_fail("Workers must use the mobile camera-distance-aware animation and processing budget.")
		return
	if str(worker.get_meta("worker_animation_rates_hz", "")) != "30_near_20_mid_12_far_6_distant":
		_fail("Workers must use the reduced near, mid, far and distant animation rates.")
		return
	if not is_equal_approx(float(worker.get_meta("worker_avoidance_refresh_interval_seconds", 0.0)), 0.12):
		_fail("Worker peer and machine avoidance must remain responsive with a bounded refresh interval.")
		return
	worker.call("_apply_distance_lod", 12.0)
	if str(worker.get_meta("worker_lod_tier", "")) != "near" or not is_equal_approx(float(worker.get("_pose_update_interval")), 1.0 / 30.0):
		_fail("Nearby workers must retain the highest animation and processing detail.")
		return
	worker.call("_apply_distance_lod", 36.0)
	if str(worker.get_meta("worker_lod_tier", "")) != "mid" or not is_equal_approx(float(worker.get("_pose_update_interval")), 1.0 / 20.0):
		_fail("Medium-distance workers must use the reduced update budget.")
		return
	worker.call("_apply_distance_lod", 78.0)
	if str(worker.get_meta("worker_lod_tier", "")) != "far" or not is_equal_approx(float(worker.get("_pose_update_interval")), 1.0 / 12.0):
		_fail("Far workers must retain a twelve-hertz animation budget without hard visibility culling.")
		return
	worker.call("_apply_distance_lod", 150.0)
	if str(worker.get_meta("worker_lod_tier", "")) != "distant" or not worker_visual_root.visible or bool(worker.get_meta("worker_visibility_culling_enabled", true)):
		_fail("Distant workers must remain visible; camera distance must never hard-cull the rig.")
		return
	worker.call("_apply_distance_lod", 100.0)
	if not worker_visual_root.visible:
		_fail("A worker rig must be restored when the player returns to viewing range.")
		return
	worker.call("_apply_distance_lod", 8.0)
	var worker_animation_player := worker.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if worker_animation_player == null or worker_animation_player.callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
		_fail("Worker walk clips must be manually advanced instead of evaluated at full render-frame rate.")
		return
	var worker_motion_layer := worker.get_node_or_null("HumanMotionLayer")
	if not is_instance_valid(worker_motion_layer):
		_fail("The worker must own the shared natural HumanMotionLayer.")
		return
	var natural_motion_catalog: PackedStringArray = worker_motion_layer.call("get_action_catalog")
	if natural_motion_catalog.size() < 40 or not natural_motion_catalog.has("crouch_inspect") or not natural_motion_catalog.has("talk_point"):
		_fail("The worker must expose a broad idle, inspection, movement and social-action library.")
		return
	var worker_motion_seed := int(worker_motion_layer.get_meta("motion_layer_individual_seed", 0))
	if worker_motion_seed == 0:
		_fail("Each worker must receive its own non-zero natural-motion seed.")
		return
	var worker_animation_system: Variant = worker.get("_animation_system")
	if worker_animation_system == null:
		_fail("The native worker animation controller did not bind.")
		return
	var native_motion_catalog: PackedStringArray = worker_animation_system.call("get_motion_action_catalog")
	if native_motion_catalog.size() < 10:
		_fail("The native animation controller must retain its secondary motion library.")
		return
	var natural_idle_clip := str(worker.get("_idle_animation_name"))
	if natural_idle_clip.is_empty() or not bool(worker_animation_system.call("play_clip", natural_idle_clip, 1.0)):
		_fail("The native worker controller could not enter its idle base clip.")
		return
	if not bool(worker_animation_system.call("request_motion", "inspect_bend", 1.2)):
		_fail("The native worker controller rejected the inspection-bend action.")
		return
	worker_animation_system.call("advance", 0.20)
	if str(worker_animation_system.call("get_current_motion")) != "inspect_bend" or int(worker_animation_system.call("get_motion_update_count")) <= 0:
		_fail("The native inspection-bend overlay did not advance.")
		return
	# Workers are now scenery/patrol actors only. They must never signal a
	# fence-picket removal, grip, carry, install, sweep, or use tools.
	var patrol_route: Array[Dictionary] = [
		{"position": Vector3(2.0, 0.0, -2.0), "fence_target": Vector3(1.0, 0.76, -2.0)},
		{"position": Vector3(12.0, 0.0, -2.0), "fence_target": Vector3(12.0, 0.76, -1.0)},
		{"position": Vector3(12.0, 0.0, 2.0), "fence_target": Vector3(11.0, 0.76, 2.0)},
		{"position": Vector3(2.0, 0.0, 2.0), "fence_target": Vector3(1.0, 0.76, 2.0)}
	]
	worker.global_position = patrol_route[0]["position"]
	worker.reset_physics_interpolation()
	worker.call("set_patrol_route", patrol_route, 0, 0.0)
	worker.call("set_work_enabled", true)
	worker.set("_walk_animation_name", "")
	if str(worker.call("get_action_state")) != "observing_fence":
		_fail("A patrol worker must begin by standing and looking toward the fence.")
		return
	if worker.has_signal("fence_picket_pull_completed"):
		_fail("Patrol workers must not expose a signal that can remove fence components.")
		return
	for forbidden_meta in ["worker_contact_enabled", "worker_can_pull_fence", "worker_can_carry_materials", "worker_can_install_components", "worker_can_use_tools"]:
		if bool(worker.get_meta(forbidden_meta, true)):
			_fail("Workers must remain hands-off; forbidden capability is enabled: " + forbidden_meta)
			return
	if bool(worker.call("is_carrying_load")) or bool(worker.get_meta("carries_tools_or_materials", true)):
		_fail("Patrol workers must remain empty-handed and carry no materials or tools.")
		return
	if _contains_box_mesh(worker):
		_fail("The worker actor contains forbidden box-built body or clothing geometry.")
		return

	var second_model := _make_mock_rigged_worker()
	var second_worker := FenceWorkerActorScript.new() as CharacterBody3D
	if second_worker == null:
		_fail("A second patrol worker could not be created.")
		return
	second_worker.call("initialize", second_model, profiles[1], 1, construction_root)
	construction_root.add_child(second_worker)
	second_worker.global_position = patrol_route[2]["position"]
	second_worker.reset_physics_interpolation()
	second_worker.call("set_patrol_route", patrol_route, 2, 0.65)
	second_worker.call("set_work_enabled", true)
	var second_motion_layer := second_worker.get_node_or_null("HumanMotionLayer")
	if not is_instance_valid(second_motion_layer) or int(second_motion_layer.get_meta("motion_layer_individual_seed", 0)) == worker_motion_seed:
		_fail("Each worker must receive an independent random seed for unsynchronised natural movement.")
		return
	if second_motion_layer.call("get_action_catalog").size() != natural_motion_catalog.size():
		_fail("All workers must share the same full natural-motion action library.")
		return
	if int(worker.get_meta("patrol_start_waypoint", -1)) == int(second_worker.get_meta("patrol_start_waypoint", -1)):
		_fail("Workers must begin at separately distributed patrol points.")
		return
	if is_equal_approx(float(worker.get_meta("patrol_look_duration_seconds", 0.0)), float(second_worker.get_meta("patrol_look_duration_seconds", 0.0))):
		_fail("Workers must have independent observation timing rather than synchronized pauses.")
		return
	if not bool(worker.get_meta("patrol_is_independent", false)) or not bool(second_worker.get_meta("patrol_is_independent", false)):
		_fail("Each worker must own an independent patrol state machine.")
		return

	if not bool(worker.get_meta("worker_peer_collision_enabled", false)) or not bool(second_worker.get_meta("worker_peer_collision_enabled", false)):
		_fail("Both patrol actors must expose solid peer collision instead of passing through one another.")
		return

	# A trailing worker must step into the road-side passing lane instead of
	# walking through a colleague who is standing at an observation point.
	var saved_worker_position := worker.global_position
	var saved_second_worker_position := second_worker.global_position
	var saved_worker_target: Vector3 = worker.get("_patrol_target_position")
	var saved_worker_fence_target: Vector3 = worker.get("_patrol_fence_target")
	var saved_worker_outward: Vector3 = worker.get("_patrol_outward")
	var saved_worker_patrol_state := str(worker.get("_patrol_state"))
	var saved_worker_action_state := str(worker.get("_action_state"))
	var saved_worker_velocity: Vector3 = worker.velocity
	worker.global_position = Vector3(0.0, 0.0, 1.55)
	worker.set("_patrol_target_position", Vector3(0.0, 0.0, 1.55))
	worker.set("_patrol_fence_target", Vector3.ZERO)
	worker.set("_patrol_outward", Vector3.BACK)
	second_worker.global_position = Vector3(0.72, 0.0, 1.55)
	var peer_detour: Vector3 = worker.call("_get_dynamic_avoidance_target", Vector3.RIGHT)
	if peer_detour.z < 2.50 or peer_detour.x < second_worker.global_position.x + 0.80 or str(worker.get_meta("worker_avoidance_reason", "")) != "worker_passing_lane":
		_fail("A trailing worker did not move into the clear road-side lane and beyond a standing colleague.")
		return

	# The machine's physical footprint is registered once and reused by every
	# worker. A worker yields outside that footprint, then rejoins its route.
	second_worker.global_position = Vector3(24.0, 0.0, 24.0)
	var test_machine := Node3D.new()
	test_machine.name = "Moving_Fence_Machine_Avoidance_Test"
	test_machine.add_to_group("campus_fence_machines")
	# Set local transform before adding the test node to the scene tree.
	# global_transform access is not valid for an unparented Node3D.
	test_machine.position = Vector3.ZERO
	test_machine.rotation.y = -PI * 0.5
	test_machine.set_meta("work_enabled", true)
	test_machine.set_meta("machine_half_extents", Vector3(1.7, 1.0, 2.4))
	world.add_child(test_machine)
	var machine_detour: Vector3 = worker.call("_get_dynamic_avoidance_target", Vector3.RIGHT)
	if machine_detour.z < 2.35 or str(worker.get_meta("worker_avoidance_reason", "")) != "yield_to_moving_machine":
		_fail("A worker did not clear the moving excavator footprint before it passed.")
		return
	test_machine.set_meta("work_enabled", false)
	var restored_route_target: Vector3 = worker.call("_get_dynamic_avoidance_target", Vector3.RIGHT)
	if restored_route_target.distance_to(Vector3(0.0, 0.0, 1.55)) > 0.001:
		_fail("A worker did not smoothly target its normal patrol route after machinery cleared.")
		return
	test_machine.queue_free()

	# Drive a real worker capsule directly toward the solid fence wall. The
	# worker must stop on its original side instead of walking through it.
	worker.global_position = Vector3(0.0, 0.0, -2.0)
	worker.set("_patrol_target_position", Vector3(2.0, 0.0, -2.0))
	worker.set("_patrol_fence_target", Vector3.ZERO)
	worker.set("_patrol_outward", Vector3.ZERO)
	worker.set("_patrol_state", "walking")
	worker.set("_action_state", "walking")
	worker.velocity = Vector3.ZERO
	worker.reset_physics_interpolation()
	worker.set_physics_process(true)
	for frame_index in range(75):
		await physics_frame
	if worker.global_position.x >= 0.90:
		_fail("A walking fence worker passed through the solid fence instead of stopping at its collision boundary.")
		return
	if worker.get_slide_collision_count() <= 0:
		_fail("The worker reached the fence test without reporting a physical collision.")
		return

	worker.global_position = saved_worker_position
	second_worker.global_position = saved_second_worker_position
	worker.set("_patrol_target_position", saved_worker_target)
	worker.set("_patrol_fence_target", saved_worker_fence_target)
	worker.set("_patrol_outward", saved_worker_outward)
	worker.set("_patrol_state", saved_worker_patrol_state)
	worker.set("_action_state", saved_worker_action_state)
	worker.velocity = saved_worker_velocity
	worker.reset_physics_interpolation()
	second_worker.reset_physics_interpolation()
	worker.set_physics_process(saved_worker_patrol_state == "walking" or not worker.is_on_floor())

	for frame_index in range(360):
		await physics_frame
		await process_frame
	if float(worker.call("get_distance_walked")) <= 0.5 or float(second_worker.call("get_distance_walked")) <= 0.5:
		_fail("Patrol workers must physically walk along their route, not stand in place.")
		return
	if int(worker_motion_layer.call("get_motion_update_count")) <= 0 or int(second_motion_layer.call("get_motion_update_count")) <= 0:
		_fail("Natural motion must keep updating independently while the workers patrol.")
		return
	if int(worker_motion_layer.call("get_action_count")) <= 0 or int(second_motion_layer.call("get_action_count")) <= 0:
		_fail("Patrol workers must transition through real secondary actions instead of repeating one static pose.")
		return
	if not worker.is_on_floor() or not second_worker.is_on_floor() or absf(worker.global_position.y) > 0.06 or absf(second_worker.global_position.y) > 0.06:
		_fail("Patrol grounding diagnostic | worker_y=%.4f on_floor=%s velocity=%s | second_y=%.4f on_floor=%s velocity=%s" % [
			worker.global_position.y, str(worker.is_on_floor()), str(worker.velocity),
			second_worker.global_position.y, str(second_worker.is_on_floor()), str(second_worker.velocity)
		])
		return
	if not _is_valid_patrol_action_state(worker) or not _is_valid_patrol_action_state(second_worker):
		_fail("Patrol workers entered an invalid action state | worker=%s social=%s | second=%s social=%s" % [
			str(worker.call("get_action_state")), str(worker.get("_social_phase")),
			str(second_worker.call("get_action_state")), str(second_worker.get("_social_phase"))
		])
		return
	var worker_skeleton := worker.find_child("WorkerSkeleton", true, false) as Skeleton3D
	if worker_skeleton == null:
		_fail("The procedural human gait fallback could not find its skeleton.")
		return
	var left_leg_bone := worker_skeleton.find_bone("mixamorig_LeftUpLeg")
	if left_leg_bone < 0:
		_fail("The worker rig is missing its left upper-leg bone.")
		return
	if int(worker.get_meta("walk_fallback_pose_update_count", 0)) <= 0:
		_fail("The fallback human walk cycle must update its full-body gait from real ground displacement.")
		return
	# Sample a deterministic mid-stride pose. The physics loop may legitimately
	# land on the neutral foot-crossing frame at the end of the 360-frame run.
	worker.set("_walk_phase", PI * 0.5)
	worker.call("_apply_procedural_walk_pose")
	if worker_skeleton.get_bone_pose_rotation(left_leg_bone).is_equal_approx(Quaternion.IDENTITY):
		_fail("The fallback walk cycle must animate the leg joints in sync with actual ground movement.")
		return
	if bool(worker.call("is_carrying_load")) or bool(second_worker.call("is_carrying_load")):
		_fail("Patrol workers unexpectedly acquired construction materials.")
		return

	# The replacement fence must begin laid flat toward the plot interior and
	# finish at the exact upright transform authored for its fence level.
	construction_manager.set("_segments", [{
		"start": Vector3.ZERO,
		"direction": Vector3.LEFT,
		"length": 12.0,
		"section_index": 0,
		"side": "south"
	}])
	var upright_component := Transform3D(Basis.IDENTITY, Vector3(2.0, 0.90, 3.0))
	var laid_component: Transform3D = construction_manager.call("_get_installation_component_transform", upright_component, 0, 0.0)
	var erected_component: Transform3D = construction_manager.call("_get_installation_component_transform", upright_component, 0, 1.0)
	var expected_inward := Vector3.BACK
	if absf(laid_component.origin.y - 0.035) > 0.001:
		_fail("A replacement fence component must begin resting on the ground, not remain upright.")
		return
	if laid_component.basis.y.normalized().dot(expected_inward) < 0.98:
		_fail("A replacement fence component must lie inward across the plot, not fall outward.")
		return
	if erected_component.origin.distance_to(upright_component.origin) > 0.001 or erected_component.basis.x.distance_to(upright_component.basis.x) > 0.001:
		_fail("A completed installation animation must return to the exact upright fence transform.")
		return

	# The same hands-off behavior is used during demolition, installation and
	# final inspection; phase labels never grant workers construction actions.
	if second_worker.has_signal("fence_picket_pull_completed") or bool(second_worker.get_meta("worker_contact_enabled", true)):
		_fail("Changing construction phase must never enable worker contact with the fence.")
		return
	if str(second_worker.call("get_work_role")) != "patrol_observer":
		_fail("Every construction phase must keep workers in the patrol-observer role.")
		return

	# Build a compact four-sided patrol loop and verify that the inspection route
	# wraps continuously and advances at the defined slow walking pace.
	construction_manager.set("_segments", [
		{"start": Vector3.ZERO, "direction": Vector3.RIGHT, "length": 10.0, "section_index": 0, "side": "south"},
		{"start": Vector3(10.0, 0.0, 0.0), "direction": Vector3.BACK, "length": 10.0, "section_index": 0, "side": "east"},
		{"start": Vector3(10.0, 0.0, 10.0), "direction": Vector3.LEFT, "length": 10.0, "section_index": 0, "side": "north"},
		{"start": Vector3(0.0, 0.0, 10.0), "direction": Vector3.FORWARD, "length": 10.0, "section_index": 0, "side": "west"},
		{"start": Vector3(50.0, 0.0, 50.0), "direction": Vector3.RIGHT, "length": 50.0, "section_index": 1, "side": "south"}
	])
	construction_manager.call("_build_inspection_route")
	if not is_equal_approx(float(construction_manager.get_meta("inspection_route_length_metres", 0.0)), 40.0):
		_fail("The inspection route must follow the active plot perimeter and exclude other plots.")
		return
	var route_start: Dictionary = construction_manager.call("_get_inspection_route_sample", 0.1)
	var route_wrap: Dictionary = construction_manager.call("_get_inspection_route_sample", 40.1)
	var route_start_position: Vector3 = route_start.get("local_position", Vector3.ZERO)
	var route_wrap_position: Vector3 = route_wrap.get("local_position", Vector3.ZERO)
	if route_start_position.distance_to(route_wrap_position) > 0.001:
		_fail("The inspection patrol route must loop smoothly around the complete fence perimeter.")
		return
	var patrol_waypoints: Array = construction_manager.call("_get_worker_patrol_waypoints")
	if patrol_waypoints.size() < 3:
		_fail("The crew patrol route must include multiple points around the active plot.")
		return
	for waypoint_value in patrol_waypoints:
		var waypoint: Dictionary = waypoint_value
		var patrol_position: Vector3 = waypoint.get("position", Vector3.ZERO)
		var fence_look_target: Vector3 = waypoint.get("fence_target", Vector3.ZERO)
		if patrol_position.distance_to(fence_look_target) < 1.4:
			_fail("Workers must keep a safe non-contact standoff from the fence while observing it.")
			return
	var patrol_start_a := int(construction_manager.call("_get_worker_patrol_start_index", 0, patrol_waypoints.size()))
	var patrol_start_b := int(construction_manager.call("_get_worker_patrol_start_index", 5, patrol_waypoints.size()))
	if patrol_start_a == patrol_start_b:
		_fail("The patrol distributor must assign workers across different points of the perimeter.")
		return
	if is_equal_approx(
		float(construction_manager.call("_get_worker_patrol_initial_delay", 0)),
		float(construction_manager.call("_get_worker_patrol_initial_delay", 1))
	):
		_fail("The patrol distributor must stagger the crew's initial movement times.")
		return
	var route_start_outward: Vector3 = route_start.get("outward", Vector3.ZERO)
	if route_start_outward != Vector3.BACK:
		_fail("Inspection workers must walk outside the fence rather than through the plot or fence.")
		return
	construction_manager.set("_pending", {"level": 2, "duration_days": 30.0})
	var inspection_start_target: Vector3 = construction_manager.call("_get_inspection_worker_target", 0, 0.0)
	var inspection_later_target: Vector3 = construction_manager.call("_get_inspection_worker_target", 0, 1.0)
	if inspection_start_target.distance_to(inspection_later_target) < 4.0:
		_fail("Workers must slowly progress along the fence during the inspection window.")
		return

	# The full 10 percent finishing window is active at 99 percent, then both
	# crew and machines disappear as soon as inspection progress reaches 100%.
	var test_machinery := Node3D.new()
	test_machinery.name = "Inspection_Machinery_Visibility_Test"
	world.add_child(test_machinery)
	construction_manager.set("_machinery_root", test_machinery)
	var inspection_crew: Array[CharacterBody3D] = [second_worker]
	construction_manager.set("_workers", inspection_crew)
	construction_manager.set("_phase", "finishing")
	construction_manager.set("_phase_progress", 0.99)
	construction_manager.call("_sync_construction_presence")
	construction_manager.call("_set_crew_visible", true)
	if not test_machinery.visible or not second_worker.visible:
		_fail("Construction workers and machinery must remain present during the final inspection window.")
		return
	construction_manager.set("_phase_progress", 1.0)
	construction_manager.call("_sync_construction_presence")
	if test_machinery.visible or second_worker.visible or bool(second_worker.get("_work_enabled")):
		_fail("Workers and machinery must be hidden and disabled when final inspection reaches 100 percent.")
		return

	print("FENCE_CONSTRUCTION_WORKERS_SMOKE_TEST: PASS | profiles=10 | body_scale_profiles=%d | normalized_human_height_1_84m=verified | broader_body_profiles=verified | automatic_walk_idle_cycle=verified | all_20_native_clips=verified | root_motion_extracted=verified | animation_crossfades=verified | no_distance_pop=verified | task_animation_mapping=verified | distance_lod_without_hard_cull=verified | hands_off_patrol_only=verified | individual_patrol_timing=verified | grounded_walk_cycle=verified | replacement_fence_lay_raise=verified | inspection_walk_only=verified | inspection_perimeter_route=verified | crew_machine_disappear_at_100=verified | schedule_40_50_10=verified | no_box_meshes=true" % [
		unique_body_builds.size()
	])
	world.queue_free()
	await process_frame
	quit(0)


func _test_worker_runtime_setup() -> bool:
	var worker_runtime_root := Node3D.new()
	worker_runtime_root.name = "Worker_Runtime_Test_Root"
	root.add_child(worker_runtime_root)
	var loader := RealisticHumanCharacterScene.instantiate() as Node3D
	if not is_instance_valid(loader):
		_fail("The shared realistic worker loader scene could not be instantiated.")
		return false
	loader.set("start_on_ready", false)
	root.add_child(loader)
	loader.call("begin_loading")
	if not bool(loader.call("is_loaded")):
		_fail("The shared worker loader did not complete local asset preparation.")
		loader.queue_free()
		return false

	var profile := FenceWorkerProfilesScript.get_profile(0)
	var worker_model := loader.call("create_variant", profile) as Node3D
	if not is_instance_valid(worker_model):
		_fail("The shared loader could not create a normalized human worker variant.")
		loader.queue_free()
		return false
	var model_height := _measure_worker_mesh_height(worker_model)
	if absf(model_height - 1.84) > 0.025:
		_fail("The worker model must normalize to the player's 1.84 m standing height; measured %.3f m." % model_height)
		worker_model.queue_free()
		loader.queue_free()
		return false

	var actor := FenceWorkerActorScript.new() as CharacterBody3D
	if not is_instance_valid(actor):
		_fail("The normalized worker actor could not be created.")
		worker_model.queue_free()
		loader.queue_free()
		return false
	actor.call("initialize", worker_model, profile, 0, worker_runtime_root)
	worker_runtime_root.add_child(actor)
	var actor_height := _measure_worker_mesh_height(actor)
	var expected_actor_height := 1.84 * float(profile.get("height_scale", 1.0))
	if absf(actor_height - expected_actor_height) > 0.03:
		_fail("The worker actor height must follow the player-scale profile; expected %.3f m, measured %.3f m." % [expected_actor_height, actor_height])
		actor.queue_free()
		loader.queue_free()
		return false
	if float(profile.get("width_scale", 1.0)) < 1.18 or float(actor.get_meta("worker_visual_width_scale", 0.0)) < 1.18:
		_fail("Campus worker body profiles must be visibly broader than the original slim models.")
		actor.queue_free()
		loader.queue_free()
		return false

	if int(actor.get_meta("worker_animation_catalog_count", 0)) != 20 or not bool(actor.get_meta("worker_native_animation_library_ready", false)):
		_fail("Each campus worker must receive all 20 native animation clips.")
	if int(actor.get_meta("worker_root_motion_normalized_clip_count", 0)) != 4 or int(actor.get_meta("worker_root_motion_track_count", 0)) != 4:
		_fail("All four locomotion clips must be made in-place before worker instances are created (normalized=%d, root_tracks=%d, clips=%s)." % [
		int(actor.get_meta("worker_root_motion_normalized_clip_count", 0)),
		int(actor.get_meta("worker_root_motion_track_count", 0)),
		str(actor.get_meta("worker_root_motion_normalized_clips", ""))
	])
		actor.queue_free()
		loader.queue_free()
		return false
	var animation_player := actor.get("_animation_player") as AnimationPlayer
	if not is_instance_valid(animation_player):
		_fail("The campus worker has no native AnimationPlayer.")
		actor.queue_free()
		loader.queue_free()
		return false
	var animation_clips: Dictionary = actor.get("_worker_animation_clips")
	print("FENCE_WORKER_NATIVE_CLIP_CATALOG: ", str(actor.get_meta("worker_animation_catalog", "")))
	var walk_animation_name := str(actor.call("_get_walk_animation_for_worker"))
	var walk_loop_animation := animation_player.get_animation(walk_animation_name)
	if walk_animation_name.is_empty() or walk_loop_animation == null or walk_loop_animation.loop_mode != Animation.LOOP_LINEAR:
		_fail("The native worker walk loop must be configured for seamless continuous locomotion.")
		actor.queue_free()
		loader.queue_free()
		return false
	var expected_clips := [
		"consume", "crouch_idle_loop", "death01", "driving_loop", "farm_harvest",
		"farm_plantseed", "fixing_kneeling", "idle_loop", "idle_talking_loop",
		"interact", "jump_land", "jump_start", "push_loop", "sitting_enter",
		"sitting_exit", "sitting_idle_loop", "sitting_talking_loop",
		"walk_carry_loop", "walk_formal_loop", "walk_loop"
	]
	if not animation_clips.has("walk_loop") and not animation_clips.has("walk_formal_loop") and not animation_clips.has("walk"):
		_fail("The campus worker is missing a usable native walking cycle.")
		actor.queue_free()
		loader.queue_free()
		return false
	for clip_name in expected_clips:
		if not animation_clips.has(clip_name) or not animation_player.has_animation(str(animation_clips[clip_name])):
			_fail("The campus worker is missing a playable native clip: %s." % clip_name)
			actor.queue_free()
			loader.queue_free()
			return false

	for clip_name in ["walk_loop", "walk_formal_loop", "walk_carry_loop", "push_loop"]:
		var locomotion_animation := animation_player.get_animation(str(animation_clips[clip_name]))
		var found_root_track := false
		if locomotion_animation == null:
			_fail("The %s locomotion clip could not be inspected after normalization." % clip_name)
			actor.queue_free()
			loader.queue_free()
			return false
		for track_index in range(locomotion_animation.get_track_count()):
			if locomotion_animation.track_get_type(track_index) != Animation.TYPE_POSITION_3D:
				continue
			var track_path := str(locomotion_animation.track_get_path(track_index)).to_lower()
			var track_target := track_path.get_slice(":", 0).get_file()
			var track_subname := track_path.get_slice(":", 1) if track_path.contains(":") else ""
			if track_target != "root" and track_subname != "root":
				continue
			found_root_track = true
			var first_root_value: Vector3 = locomotion_animation.track_get_key_value(track_index, 0)
			for key_index in range(1, locomotion_animation.track_get_key_count(track_index)):
				var root_value: Vector3 = locomotion_animation.track_get_key_value(track_index, key_index)
				if root_value.distance_to(first_root_value) > 0.0001:
					_fail("The %s clip still translates its root bone; movement must be physics-driven and in-place." % clip_name)
					actor.queue_free()
					loader.queue_free()
					return false
		if not found_root_track or float(locomotion_animation.get_meta("worker_native_root_motion_speed", 0.0)) <= 0.05:
			_fail("The %s clip has no measured source stride for synchronized playback." % clip_name)
			actor.queue_free()
			loader.queue_free()
			return false

	for clip_name in ["idle_loop", "idle_talking_loop", "walk_loop", "walk_formal_loop", "walk_carry_loop", "push_loop", "crouch_idle_loop", "interact", "fixing_kneeling"]:
		if not actor.call("_advance_worker_animation", str(animation_clips[clip_name]), 0.05, 1.0):
			_fail("The campus worker could not start its native state animation: %s." % clip_name)
			actor.queue_free()
			loader.queue_free()
			return false
		if animation_player.current_animation != StringName(str(animation_clips[clip_name])) or not animation_player.is_playing():
			_fail("The campus worker did not actively play the requested native animation: %s." % clip_name)
	if int(actor.get_meta("worker_animation_transition_count", 0)) < 8 or float(actor.get_meta("worker_last_animation_blend_seconds", 0.0)) < 0.15:
		_fail("Native worker clips must transition through the shared crossfade controller instead of snapping between poses.")
		actor.queue_free()
		loader.queue_free()
		return false

	# Exercise the actual automatic patrol state changes: the actor must start
	# walking when assigned a distant waypoint, then switch to its idle/standing
	# clip when it reaches an observation point.
	var automatic_route: Array[Dictionary] = [
		{"position": Vector3(3.0, 0.0, 0.0), "fence_target": Vector3(3.0, 0.0, -1.0)},
		{"position": Vector3(0.0, 0.0, 3.0), "fence_target": Vector3(0.0, 0.0, 2.0)}
	]
	actor.global_position = Vector3.ZERO
	actor.call("set_patrol_route", automatic_route, 0, 0.0)
	if not bool(actor.get("_station_roam_mode")) or not bool(actor.get_meta("worker_local_roaming_enabled", false)):
		_fail("Campus patrol workers must use a bounded local roaming zone rather than circle the full campus perimeter.")
		actor.queue_free()
		loader.queue_free()
		return false
	var roam_center: Vector3 = actor.get("_construction_roam_center")
	var roam_side: Vector3 = actor.get("_construction_roam_side_axis")
	var roam_forward: Vector3 = actor.get("_construction_roam_forward_axis")
	var local_target: Vector3 = actor.call("_get_next_local_roam_target")
	var local_offset := local_target - roam_center
	if absf(local_offset.dot(roam_side)) > 0.81 or absf(local_offset.dot(roam_forward)) > 5.61:
		_fail("A worker's random movement target escaped its assigned local roaming area.")
		actor.queue_free()
		loader.queue_free()
		return false
	actor.set("_measured_walk_speed", 1.0)
	actor.call("_process", 0.25)
	var expected_walk_clip := str(actor.call("_get_walk_animation_for_worker"))
	if str(actor.get_meta("worker_active_animation", "")) != expected_walk_clip or animation_player.current_animation != StringName(expected_walk_clip) or not animation_player.is_playing():
		_fail("Campus workers must automatically play their native walking animation while patrolling.")
		actor.queue_free()
		loader.queue_free()
		return false
	actor.call("_begin_fence_observation", 0.0)
	actor.call("_process", 0.25)
	var expected_inspection_clip := str(actor.call("_get_inspection_animation_for_worker"))
	if str(actor.get_meta("worker_active_animation", "")) != expected_inspection_clip or animation_player.current_animation != StringName(expected_inspection_clip) or not animation_player.is_playing():
		_fail("Campus workers must play a distinct one-shot inspection animation when they stop to inspect.")
		actor.queue_free()
		loader.queue_free()
		return false
	animation_player.advance(100.0)
	actor.call("_process", 0.25)
	var expected_idle_clip := str(actor.call("_get_idle_animation_for_worker"))
	if str(actor.get_meta("worker_active_animation", "")) != expected_idle_clip or animation_player.current_animation != StringName(expected_idle_clip) or not animation_player.is_playing():
		_fail("Workers must settle into a stable idle pose after the one-shot inspection animation completes.")
		actor.queue_free()
		loader.queue_free()
		return false

	# Two workers must walk to a shared meeting point, wait for one another,
	# face each other and use the native talking animation before roaming again.
	var second_profile: Dictionary = FenceWorkerProfilesScript.get_profile(1)
	var second_model := loader.call("create_variant", second_profile) as Node3D
	var second_actor := FenceWorkerActorScript.new() as CharacterBody3D
	if not is_instance_valid(second_model) or not is_instance_valid(second_actor):
		_fail("The second human worker required for the social behaviour test could not be created.")
		if is_instance_valid(second_model):
			second_model.queue_free()
		if is_instance_valid(second_actor):
			second_actor.queue_free()
		actor.queue_free()
		loader.queue_free()
		return false
	second_actor.call("initialize", second_model, second_profile, 1, worker_runtime_root)
	worker_runtime_root.add_child(second_actor)
	second_actor.global_position = Vector3(1.6, 0.0, 0.0)
	var social_duration := 6.0
	if not bool(second_actor.call("_begin_worker_discussion", actor, Vector3(1.0, 0.0, 0.78), social_duration)):
		_fail("A second worker could not accept a discussion invitation.")
		second_actor.queue_free()
		actor.queue_free()
		loader.queue_free()
		return false
	if not bool(actor.call("_begin_worker_discussion", second_actor, Vector3(0.6, 0.0, -0.78), social_duration)):
		_fail("A worker could not approach a colleague for a discussion.")
		second_actor.call("_finish_worker_discussion", false)
		second_actor.queue_free()
		actor.queue_free()
		loader.queue_free()
		return false
	actor.call("_arrive_for_worker_discussion")
	second_actor.call("_arrive_for_worker_discussion")
	actor.call("_process", 0.25)
	second_actor.call("_process", 0.25)
	var expected_talking_clip := str(actor.call("_get_talking_animation_for_worker"))
	var second_animation_player := second_actor.get("_animation_player") as AnimationPlayer
	if str(actor.get("_social_phase")) != "talking" or str(second_actor.get("_social_phase")) != "talking":
		_fail("Both workers must synchronize into the discussion state after reaching each other.")
		second_actor.queue_free()
		actor.queue_free()
		loader.queue_free()
		return false
	if animation_player.current_animation != StringName(expected_talking_clip) or second_animation_player == null or second_animation_player.current_animation != StringName(str(second_actor.call("_get_talking_animation_for_worker"))):
		_fail("Workers must use their native talking animation while discussing with one another.")
		second_actor.queue_free()
		actor.queue_free()
		loader.queue_free()
		return false
	actor.call("_finish_worker_discussion", true)
	if not str(actor.get("_social_phase")).is_empty() or not str(second_actor.get("_social_phase")).is_empty():
		_fail("A completed discussion must release both workers to resume their independent patrols.")
		second_actor.queue_free()
		actor.queue_free()
		loader.queue_free()
		return false
	second_actor.queue_free()

	actor.call("_apply_distance_lod", 120.0)
	if str(actor.get_meta("worker_lod_tier", "")) != "distant" or not is_equal_approx(float(actor.get("_pose_update_interval")), 1.0 / 6.0):
		_fail("Visible distant workers must retain a six-hertz animation budget without stopping their pose clock.")
		actor.queue_free()
		loader.queue_free()
		return false
	if not actor.call("_advance_worker_animation", walk_animation_name, 0.5, 1.0) or not animation_player.is_playing():
		_fail("A visible distant worker stopped animating before reaching the render cull distance.")
		actor.queue_free()
		loader.queue_free()
		return false

	actor.queue_free()
	loader.queue_free()
	worker_runtime_root.queue_free()
	await process_frame
	return true


func _measure_worker_mesh_height(root_node: Node3D) -> float:
	var bounds := {
		"minimum": Vector3(INF, INF, INF),
		"maximum": Vector3(-INF, -INF, -INF),
		"has_mesh": false
	}
	_collect_worker_mesh_bounds(root_node, Transform3D.IDENTITY, bounds)
	if not bool(bounds.get("has_mesh", false)):
		return 0.0
	var minimum: Vector3 = bounds["minimum"]
	var maximum: Vector3 = bounds["maximum"]
	return maxf(maximum.y - minimum.y, 0.0)


func _collect_worker_mesh_bounds(node: Node, parent_transform: Transform3D, bounds: Dictionary) -> void:
	var accumulated_transform := parent_transform
	if node is Node3D:
		accumulated_transform = parent_transform * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var local_bounds := (node as MeshInstance3D).get_aabb()
		if local_bounds.size.length_squared() > 0.000001:
			for x in [local_bounds.position.x, local_bounds.end.x]:
				for y in [local_bounds.position.y, local_bounds.end.y]:
					for z in [local_bounds.position.z, local_bounds.end.z]:
						var point := accumulated_transform * Vector3(x, y, z)
						var current_minimum: Vector3 = bounds["minimum"]
						var current_maximum: Vector3 = bounds["maximum"]
						bounds["minimum"] = current_minimum.min(point)
						bounds["maximum"] = current_maximum.max(point)
						bounds["has_mesh"] = true
	for child in node.get_children():
		_collect_worker_mesh_bounds(child, accumulated_transform, bounds)


func _test_worker_glb_integrity() -> bool:
	var worker := WorkerCharacterScene.instantiate() as Node3D
	if not is_instance_valid(worker):
		_fail("Worker.glb did not instantiate as a Node3D.")
		return false

	var skeleton := _find_worker_skeleton(worker)
	if skeleton == null or skeleton.get_bone_count() != 71:
		worker.free()
		_fail("Worker.glb must contain the shared 71-bone humanoid skeleton.")
		return false
	var animation_player := _find_worker_animation_player(worker)
	if animation_player == null:
		worker.free()
		_fail("Worker.glb has no AnimationPlayer.")
		return false
	var clip_count := 0
	var has_walk_animation := false
	var has_idle_animation := false
	for animation_name in animation_player.get_animation_list():
		var short_name := str(animation_name)
		var separator_index := short_name.rfind("/")
		if separator_index >= 0:
			short_name = short_name.substr(separator_index + 1)
		if short_name.to_lower() in ["rest", "reset"]:
			continue
		var animation := animation_player.get_animation(animation_name)
		if animation == null or animation.get_track_count() <= 0 or animation.length <= 0.0:
			worker.free()
			_fail("Worker.glb contains an empty or invalid animation: %s" % str(animation_name))
			return false
		clip_count += 1
		has_walk_animation = has_walk_animation or short_name.to_lower() in ["walk_loop", "walk_formal_loop", "walk"]
		has_idle_animation = has_idle_animation or short_name.to_lower() in ["idle_loop", "idle"]
	if clip_count != 20 or not has_walk_animation or not has_idle_animation:
		worker.free()
		_fail("Worker.glb must contain 20 playable clips including imported walk_loop and idle_loop.")
		return false
	var skinned_mesh := _find_worker_skinned_mesh(worker)
	if skinned_mesh == null:
		worker.free()
		_fail("Worker.glb has no skinned character mesh.")
		return false
	worker.free()
	return true


func _find_worker_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_worker_skeleton(child)
		if found != null:
			return found
	return null


func _find_worker_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_worker_animation_player(child)
		if found != null:
			return found
	return null


func _find_worker_skinned_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh != null and mesh_instance.skin != null:
			return mesh_instance
	for child in node.get_children():
		var found := _find_worker_skinned_mesh(child)
		if found != null:
			return found
	return null


func _make_mock_rigged_worker() -> Node3D:
	var model := Node3D.new()
	model.name = "Mock_Digital_World_Worker"
	model.set_meta("integrated_head_protection", true)
	model.set_meta("complete_construction_uniform", true)

	var skeleton := Skeleton3D.new()
	skeleton.name = "WorkerSkeleton"
	model.add_child(skeleton)
	var bone_names := [
		"mixamorig_Hips", "mixamorig_Spine", "mixamorig_Spine1", "mixamorig_Spine2",
		"mixamorig_Neck", "mixamorig_Head",
		"mixamorig_LeftShoulder", "mixamorig_LeftArm", "mixamorig_LeftForeArm", "mixamorig_LeftHand",
		"mixamorig_RightShoulder", "mixamorig_RightArm", "mixamorig_RightForeArm", "mixamorig_RightHand",
		"mixamorig_LeftUpLeg", "mixamorig_LeftLeg", "mixamorig_LeftFoot", "mixamorig_LeftToeBase",
		"mixamorig_RightUpLeg", "mixamorig_RightLeg", "mixamorig_RightFoot", "mixamorig_RightToeBase",
		"mixamorig_LeftHandThumb1", "mixamorig_LeftHandThumb2", "mixamorig_LeftHandThumb3",
		"mixamorig_LeftHandIndex1", "mixamorig_LeftHandIndex2", "mixamorig_LeftHandIndex3",
		"mixamorig_LeftHandMiddle1", "mixamorig_LeftHandMiddle2", "mixamorig_LeftHandMiddle3",
		"mixamorig_LeftHandRing1", "mixamorig_LeftHandRing2", "mixamorig_LeftHandRing3",
		"mixamorig_LeftHandPinky1", "mixamorig_LeftHandPinky2", "mixamorig_LeftHandPinky3",
		"mixamorig_RightHandThumb1", "mixamorig_RightHandThumb2", "mixamorig_RightHandThumb3",
		"mixamorig_RightHandIndex1", "mixamorig_RightHandIndex2", "mixamorig_RightHandIndex3",
		"mixamorig_RightHandMiddle1", "mixamorig_RightHandMiddle2", "mixamorig_RightHandMiddle3",
		"mixamorig_RightHandRing1", "mixamorig_RightHandRing2", "mixamorig_RightHandRing3",
		"mixamorig_RightHandPinky1", "mixamorig_RightHandPinky2", "mixamorig_RightHandPinky3"
	]
	for bone_name in bone_names:
		skeleton.add_bone(bone_name)

	var animation_library := AnimationLibrary.new()
	var walk_animation := Animation.new()
	walk_animation.length = 1.0
	walk_animation.loop_mode = Animation.LOOP_LINEAR
	animation_library.add_animation("walk", walk_animation)
	var idle_animation := Animation.new()
	idle_animation.length = 1.0
	idle_animation.loop_mode = Animation.LOOP_LINEAR
	animation_library.add_animation("idle", idle_animation)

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

func _is_valid_patrol_action_state(worker: CharacterBody3D) -> bool:
	if not is_instance_valid(worker):
		return false
	var action_state := str(worker.call("get_action_state"))
	var social_phase := str(worker.get("_social_phase"))
	match social_phase:
		"approaching":
			return action_state == "walking_to_discussion"
		"waiting":
			return action_state == "waiting_for_discussion_partner"
		"talking":
			return action_state == "discussing"
		"":
			return action_state in ["walking", "observing_fence"]
	return false
