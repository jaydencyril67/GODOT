extends SceneTree

const FenceWorkerProfilesScript = preload("res://scripts/world/fence_worker_profiles.gd")
const FenceWorkerActorScript = preload("res://scripts/world/fence_worker_actor.gd")
const FenceConstructionManagerScript = preload("res://scripts/world/fence_construction_manager.gd")
const WorkerAssetLoaderScript = preload("res://scripts/realistic_human_character.gd")


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	if not _test_worker_glb_integrity():
		return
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
	world.add_child(test_posts)
	var picket_multi := MultiMesh.new()
	picket_multi.transform_format = MultiMesh.TRANSFORM_3D
	picket_multi.mesh = BoxMesh.new()
	picket_multi.instance_count = 3
	var picket_transforms: Array[Transform3D] = [
		Transform3D(Basis.IDENTITY, Vector3(2.0, 0.76, 3.0)),
		Transform3D(Basis.IDENTITY, Vector3(2.34, 0.76, 3.0)),
		Transform3D(Basis.IDENTITY, Vector3(2.68, 0.76, 3.0))
	]
	for picket_index in range(picket_transforms.size()):
		picket_multi.set_instance_transform(picket_index, picket_transforms[picket_index])
	var test_pickets := MultiMeshInstance3D.new()
	test_pickets.multimesh = picket_multi
	world.add_child(test_pickets)
	construction_manager.set("_old_posts", test_posts)
	construction_manager.set("_old_pickets", test_pickets)
	construction_manager.set("_old_post_transforms", post_transforms)
	construction_manager.set("_old_picket_transforms", picket_transforms)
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
		_fail("The physics-driven Grab3D worker actor could not be instantiated.")
		return
	worker.call("initialize", mock_model, profiles[0], 0, construction_root)
	construction_root.add_child(worker)
	if not worker.visible or not mock_model.visible or not mock_renderable.visible or mock_renderable.layers != 1:
		_fail("The worker actor did not restore visibility on the model and its renderable meshes.")
		return
	if bool(worker.call("ignores_collision_body", fence)):
		_fail("A construction worker must never ignore the physical fence collider.")
		return
	if worker.collision_layer != 4 or (worker.collision_mask & 1) == 0:
		_fail("Workers must retain physical collision with ground, fences and machines.")
		return
	var worker_visual_root := worker.get_node_or_null("VisualRoot") as Node3D
	if worker_visual_root == null or not is_equal_approx(worker_visual_root.rotation.y, PI):
		_fail("The worker's imported +Z-facing rig must be corrected to face the fence target, not show its back.")
		return
	if str(worker.get_meta("worker_physics_mode", "")) != "character_body_respects_fence_and_gate_colliders":
		_fail("The worker must use solid CharacterBody3D collision against fence and gate bodies.")
		return
	if int(worker.get_meta("finger_grip_bone_count", 0)) < 20:
		_fail("The worker rig must expose hand and finger joints for visible two-handed fence gripping.")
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
	if str(worker.get_meta("worker_animation_update_mode", "")) != "camera_distance_aware_manual_animation_steps":
		_fail("Workers must use the mobile camera-distance-aware animation budget.")
		return
	var worker_animation_player := worker.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if worker_animation_player == null or worker_animation_player.callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
		_fail("Worker walk clips must be manually advanced instead of evaluated at full render-frame rate.")
		return
	worker.call("set_work_target", worker.global_position, "installation", "panel_lifting")
	if worker.is_physics_processing():
		_fail("A worker already at its workstation must sleep its CharacterBody physics updates.")
		return
	if bool(worker.call("is_carrying_load")):
		_fail("A worker must not start with construction material already in its hands.")
		return
	if _contains_box_mesh(worker):
		_fail("The worker actor contains forbidden box-built body or clothing geometry.")
		return

	worker.call("set_fence_work_target", Vector3(3.2, 0.0, 0.0), Vector3(3.2, 0.76, 0.0), "demolition", "picket_removal", Vector3.RIGHT)
	if not worker.is_physics_processing():
		_fail("A worker must wake its physics body when assigned a distant work target.")
		return
	for frame_index in range(300):
		await physics_frame
	if worker.global_position.x > 0.80 or worker.global_position.x < 0.35:
		_fail("The worker crossed the fence or failed to stop against its solid collision body.")
		return
	if bool(worker.call("is_carrying_load")):
		_fail("Demolition workers must pull the fence directly and must never carry a separate prop.")
		return
	if worker.find_child("Carry_Anchor", true, false) != null or worker.find_child("Fence_Material_Roll", true, false) != null:
		_fail("The old carried-material placeholder is still attached to the worker.")
		return
	if str(worker.call("_get_action_for_time", 0.25)) != "checking_fence":
		_fail("The worker must pause to inspect the individual stick before gripping it.")
		return
	if str(worker.call("_get_action_for_time", 1.8)) != "holding_fence":
		_fail("The demolition action cycle does not include the two-handed fence-pulling motion.")
		return
	if str(worker.call("_get_action_for_time", 0.8)) != "gripping_fence" or str(worker.call("_get_action_for_time", 2.8)) != "releasing_fence" or str(worker.call("_get_action_for_time", 3.3)) != "standing":
		_fail("The demolition action cycle is missing its hold, release or stand phases.")
		return
	if str(worker.call("_get_action_for_time", 3.8)) != "step_to_next":
		_fail("The worker must advance only after the stick has been pulled and released.")
		return
	if not bool(worker.get_meta("hand_contact_enabled", false)) or str(worker.get_meta("demolition_state_machine", "")) != "walk_check_grip_hold_release_step":
		_fail("The worker is not configured for visible two-handed fence contact and an ordered work cycle.")
		return
	if str(worker.get_meta("demolition_method", "")) != "direct_hand_contact_static_hold_then_release" or bool(worker.get_meta("carries_tools_or_materials", true)):
		_fail("The worker is not configured for direct, empty-handed fence removal.")
		return

	for frame_index in range(180):
		await physics_frame
	if bool(worker.call("is_carrying_load")):
		_fail("A demolition worker unexpectedly acquired a carried prop.")
		return
	if float(worker.call("get_distance_walked")) <= 0.5:
		_fail("The source walk animation and actual physics displacement were not exercised.")
		return

	var second_fence := StaticBody3D.new()
	second_fence.name = "Fence_For_Grip_Cycle"
	second_fence.collision_layer = 1
	var second_fence_shape := CollisionShape3D.new()
	var second_fence_box := BoxShape3D.new()
	second_fence_box.size = Vector3(0.18, 2.2, 8.0)
	second_fence_shape.shape = second_fence_box
	second_fence.position = Vector3(1.0, 1.1, 10.0)
	second_fence.add_child(second_fence_shape)
	world.add_child(second_fence)

	var second_model := _make_mock_rigged_worker()
	var second_worker := FenceWorkerActorScript.new() as CharacterBody3D
	if second_worker == null:
		_fail("A second worker could not be created for the real grip-cycle test.")
		return
	second_worker.call("initialize", second_model, profiles[1], 1, construction_root)
	construction_root.add_child(second_worker)
	second_worker.global_position = Vector3(0.0, 0.0, 10.0)
	var pull_event := {"completed": false, "segment_index": -1}
	second_worker.fence_picket_pull_completed.connect(func(_worker_index: int, segment_index: int, _fence_target: Vector3):
		pull_event["completed"] = true
		pull_event["segment_index"] = segment_index
	)
	second_worker.call(
		"set_fence_work_target",
		Vector3(0.58, 0.0, 10.0),
		Vector3(1.0, 0.76, 10.0),
		"demolition",
		"picket_removal",
		Vector3.RIGHT,
		0
	)
	for frame_index in range(300):
		await physics_frame
	if not bool(pull_event["completed"]) or int(pull_event["segment_index"]) != 0:
		_fail("A worker who reaches the fence must maintain hand contact for the hold interval before emitting its removal event.")
		return
	if str(second_worker.call("get_action_state")) not in ["releasing_fence", "standing", "step_to_next", "walking"]:
		_fail("The worker did not complete the expected grip-hold-and-release state sequence.")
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

	second_worker.call("set_work_target", second_worker.global_position, "installation", "panel_lifting")
	if str(second_worker.call("_get_action_for_time", 1.4)) != "lifting":
		_fail("The installation worker action cycle is missing its lifting phase.")
		return
	if str(second_worker.call("_get_action_for_time", 2.8)) != "carrying":
		_fail("The installation worker action cycle is missing its carrying phase.")
		return
	if str(second_worker.call("_get_action_for_time", 4.8)) != "laying_panel":
		_fail("The installation worker action cycle is missing its panel-laying phase.")
		return
	if str(second_worker.call("_get_action_for_time", 5.7)) != "aligning_panel":
		_fail("The installation worker action cycle is missing its panel-alignment phase.")
		return

	# During final inspection, every worker role must use a relaxed walking-only
	# cycle. No quality-check, cleanup, lifting, carrying, dropping, or sweeping.
	second_worker.call("set_work_target", second_worker.global_position, "finishing", "site_cleanup")
	for inspection_time in [0.2, 2.8, 4.8, 6.4, 8.2]:
		if str(second_worker.call("_get_action_for_time", inspection_time)) != "inspection_walk":
			_fail("Final inspection must remain a hands-off walking phase for every worker role.")
			return
	if str(second_worker.get_meta("finishing_method", "")) != "slow_fence_perimeter_walk_only_no_component_contact":
		_fail("Workers are not marked for a slow, non-contact fence inspection walk.")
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

	print("FENCE_CONSTRUCTION_WORKERS_SMOKE_TEST: PASS | profiles=10 | skin_variants=%d | body_builds=%d | direct_picket_hold=verified | grip_hold_release_cycle=verified | replacement_fence_lay_raise=verified | inspection_walk_only=verified | inspection_perimeter_route=verified | crew_machine_disappear_at_100=verified | schedule_40_50_10=verified | no_box_meshes=true" % [
		unique_skin_tints.size(), unique_body_builds.size()
	])
	world.queue_free()
	await process_frame
	quit(0)


func _test_worker_glb_integrity() -> bool:
	var loader := WorkerAssetLoaderScript.new()
	var test_path := "user://worker_glb_integrity_test.glb"
	# Minimal GLB 2.0 container: 12-byte header, JSON chunk, and BIN chunk.
	var valid_glb := PackedByteArray([
		0x67, 0x6C, 0x54, 0x46, 2, 0, 0, 0, 36, 0, 0, 0,
		4, 0, 0, 0, 0x4A, 0x53, 0x4F, 0x4E, 0x7B, 0x7D, 0x20, 0x20,
		4, 0, 0, 0, 0x42, 0x49, 0x4E, 0, 0, 0, 0, 0
	])
	var file := FileAccess.open(test_path, FileAccess.WRITE)
	if file == null:
		loader.free()
		_fail("Could not create the temporary GLB integrity test file.")
		return false
	file.store_buffer(valid_glb)
	file.close()
	if not bool(loader.call("_is_valid_glb_file", test_path, 0)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))
		loader.free()
		_fail("The GLB integrity validator rejected a structurally valid GLB 2.0 file.")
		return false

	var truncated_glb := valid_glb.duplicate()
	truncated_glb.resize(valid_glb.size() - 2)
	file = FileAccess.open(test_path, FileAccess.WRITE)
	if file == null:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))
		loader.free()
		_fail("Could not write the truncated GLB integrity test file.")
		return false
	file.store_buffer(truncated_glb)
	file.close()
	if bool(loader.call("_is_valid_glb_file", test_path, 0)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))
		loader.free()
		_fail("The GLB integrity validator accepted a truncated download.")
		return false

	var bad_chunk_glb := valid_glb.duplicate()
	bad_chunk_glb[12] = 40
	file = FileAccess.open(test_path, FileAccess.WRITE)
	if file == null:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))
		loader.free()
		_fail("Could not write the malformed GLB chunk test file.")
		return false
	file.store_buffer(bad_chunk_glb)
	file.close()
	if bool(loader.call("_is_valid_glb_file", test_path, 0)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))
		loader.free()
		_fail("The GLB integrity validator accepted a chunk that exceeds the file boundary.")
		return false

	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))
	loader.free()
	return true


func _make_mock_rigged_worker() -> Node3D:
	var model := Node3D.new()
	model.name = "Mock_Grab3D_Rigged_Worker"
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
