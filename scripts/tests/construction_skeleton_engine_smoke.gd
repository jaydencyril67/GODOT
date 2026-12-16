extends SceneTree

const ConstructionSkeletonEngineScript = preload("res://scripts/world/construction_skeleton_engine.gd")
const ConstructionSkeletonWorkerProfilesScript = preload("res://scripts/world/construction_skeleton_worker_profiles.gd")


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var world := Node3D.new()
	world.name = "ConstructionSkeletonSmokeWorld"
	root.add_child(world)

	var engine = ConstructionSkeletonEngineScript.new()
	engine.name = "StandaloneConstructionSkeletonEngine"
	world.add_child(engine)
	var worker_ready_signal := Signal(engine, "workers_ready")

	var configured: bool = bool(engine.call("configure_from_snapshot", {
		"width_m": 40.0,
		"depth_m": 28.0,
		"floor_count": 3,
		"floor_height_m": 3.8,
		"worker_count": 4
	}))
	if not configured:
		_fail("The standalone skeleton engine rejected a valid Worksite snapshot.")
		return

	var initial_snapshot: Dictionary = engine.call("get_snapshot")
	if not bool(initial_snapshot.get("configured", false)):
		_fail("The engine did not enter its configured state.")
		return
	if not is_equal_approx(float(initial_snapshot.get("width_m", 0.0)), 40.0):
		_fail("The skeleton width does not match its configuration snapshot.")
		return
	if not is_equal_approx(float(initial_snapshot.get("depth_m", 0.0)), 28.0):
		_fail("The skeleton depth does not match its configuration snapshot.")
		return
	if int(initial_snapshot.get("requested_worker_count", 0)) != 4:
		_fail("The skeleton must retain its configured project crew size.")
		return
	if int(initial_snapshot.get("floor_count", 0)) != 3:
		_fail("The skeleton floor count does not match its configuration snapshot.")
		return
	if not is_equal_approx(float(initial_snapshot.get("floor_height_m", 0.0)), 3.8):
		_fail("The skeleton floor height must preserve the configured 3.8-metre value.")
		return
	if not is_equal_approx(float(initial_snapshot.get("total_height_m", 0.0)), 11.4):
		_fail("The skeleton total height does not equal floor count multiplied by floor height.")
		return
	if not bool(initial_snapshot.get("temporary_geometry_only", false)) or bool(initial_snapshot.get("original_building_modified", true)):
		_fail("The engine must declare and preserve its temporary-geometry-only boundary.")
		return
	if not bool(initial_snapshot.get("physics_enabled", false)):
		_fail("The construction skeleton must enable real physics collision bodies.")
		return
	if int(initial_snapshot.get("structural_collision_shape_count", -1)) != 0:
		_fail("Structural collision must only activate as physical assemblies are installed.")
		return
	if bool(initial_snapshot.get("campus_integration_enabled", true)):
		_fail("Step one must remain independent from campus integration.")
		return
	if not bool(initial_snapshot.get("worker_ground_ready", false)):
		_fail("A local ground collider must be ready for realistic worker actors.")
		return
	if not bool(engine.get_meta("strict_footprint_containment", false)):
		_fail("The skeleton must declare strict containment within the four pinned flags.")
		return
	var initial_containment: Dictionary = engine.call("get_footprint_containment_report")
	if not bool(initial_containment.get("inside", false)) or int(initial_containment.get("audited_geometry_count", 0)) <= 0:
		_fail("Generated skeleton geometry must be audited and remain inside the pinned rectangle: %s" % str(initial_containment.get("violations", [])))
		return

	var skeleton_root := engine.get_node_or_null("Temporary_Construction_Skeleton") as Node3D
	if not is_instance_valid(skeleton_root):
		_fail("The engine did not create its own temporary geometry root.")
		return
	for required_root in ["Foundation", "Structural_Frame", "Scaffolding", "Safety_Netting", "Worker_Crew"]:
		if skeleton_root.get_node_or_null(required_root) == null:
			_fail("The temporary construction root is missing its %s section." % required_root)
			return

	var frame_root := skeleton_root.get_node("Structural_Frame") as Node3D
	if frame_root.get_child_count() != 3:
		_fail("A three-floor configuration must generate exactly three independent frame levels.")
		return
	var floor_one_physics := frame_root.get_node("Floor_01/Structural_Physics") as StaticBody3D
	if not is_instance_valid(floor_one_physics) or floor_one_physics.collision_layer == 0:
		_fail("Every structural floor must own an active StaticBody3D collision body.")
		return
	var scaffold_root := skeleton_root.get_node("Scaffolding") as Node3D
	var netting_root := skeleton_root.get_node("Safety_Netting") as Node3D
	if scaffold_root.get_child_count() != 3 or netting_root.get_child_count() != 3:
		_fail("Scaffolding and safety netting must be generated separately for every configured floor.")
		return
	var worker_ground := skeleton_root.get_node("Worker_Crew/Temporary_Worker_Ground_Collision/Worker_Ground_Collision") as CollisionShape3D
	if worker_ground == null or not (worker_ground.shape is BoxShape3D):
		_fail("Construction crew ground collision must have a dedicated footprint-sized box.")
		return
	var worker_ground_size := (worker_ground.shape as BoxShape3D).size
	if worker_ground_size.x > 40.0 or worker_ground_size.z > 28.0:
		_fail("The worker ground collider must never extend beyond the four pinned flags.")
		return

	engine.call("set_progress", 0.10)
	var foundation_snapshot: Dictionary = engine.call("get_snapshot")
	if not is_equal_approx(float(foundation_snapshot.get("progress", 0.0)), 0.10):
		_fail("The foundation progression value was not applied.")
		return
	if str(foundation_snapshot.get("stage", "")) != "COLUMNS · FLOOR 1":
		_fail("The engine did not transition from foundation to first-floor columns in order.")
		return

	if int(engine.call("get_snapshot").get("structural_collision_shape_count", 0)) < 3:
		_fail("Completed foundation and lower column lifts must have physical collision geometry.")
		return

	engine.call("set_progress", 0.14)
	var first_connections_snapshot: Dictionary = engine.call("get_snapshot")
	if str(first_connections_snapshot.get("stage", "")) != "COLUMN CONNECTIONS · FLOOR 1":
		_fail("Column-head connection assemblies must follow the vertical columns.")
		return

	engine.call("set_progress", 0.1875)
	var first_primary_stage_snapshot: Dictionary = engine.call("get_snapshot")
	if str(first_primary_stage_snapshot.get("stage", "")) != "PRIMARY BEAMS · FLOOR 1":
		_fail("Primary beams must not begin until the vertical columns and their head connections are complete.")
		return
	if floor_one_physics.get_node_or_null("Column_Head_Connections") == null:
		_fail("The vertical column-head connection plates must be physically installed before beams.")
		return
	if floor_one_physics.get_node_or_null("Primary_Beams_Span_01") != null:
		_fail("A horizontal beam span appeared before its vertical support connections.")
		return

	engine.call("set_progress", 0.20)
	var first_primary_snapshot: Dictionary = engine.call("get_snapshot")
	if str(first_primary_snapshot.get("stage", "")) != "PRIMARY BEAMS · FLOOR 1":
		_fail("The engine did not keep the primary beam installation stage active.")
		return
	var primary_beam_collider := floor_one_physics.get_node_or_null("Primary_Beams_Span_01") as CollisionShape3D
	if not is_instance_valid(primary_beam_collider) or primary_beam_collider.shape == null:
		_fail("An installed primary beam bay must receive a real CollisionShape3D, not visual-only geometry.")
		return
	if not (primary_beam_collider.shape is ConcavePolygonShape3D):
		_fail("The primary beam bay must use the intended aggregated static collision mesh.")
		return
	if floor_one_physics.collision_layer == 0 or floor_one_physics.collision_mask == 0:
		_fail("Structural collision must interact with the default world physics layers.")
		return
	if floor_one_physics.get_node_or_null("Cross_Beams_Span_01") != null:
		_fail("Cross-beams must wait until all primary beams have been installed.")
		return

	engine.call("set_progress", 0.25)
	var first_cross_stage_snapshot: Dictionary = engine.call("get_snapshot")
	if str(first_cross_stage_snapshot.get("stage", "")) != "CROSS BEAMS · FLOOR 1":
		_fail("Cross-beams must follow completion of the primary beam system.")
		return
	if floor_one_physics.get_node_or_null("Primary_Beams_Span_07") == null:
		_fail("All primary beam bays must be physically complete before cross-beam installation.")
		return
	if floor_one_physics.get_node_or_null("Cross_Beams_Span_01") != null:
		_fail("Cross-beam collision appeared before the cross-beam construction stage.")
		return

	engine.call("set_progress", 0.30)
	var first_cross_snapshot: Dictionary = engine.call("get_snapshot")
	if str(first_cross_snapshot.get("stage", "")) != "CROSS BEAMS · FLOOR 1":
		_fail("The cross-beam stage was not maintained while its spans were installed.")
		return
	if floor_one_physics.get_node_or_null("Cross_Beams_Span_01") == null:
		_fail("Installed cross-beam bays must receive real collision geometry.")
		return

	engine.call("set_progress", 0.3125)
	var first_slab_snapshot: Dictionary = engine.call("get_snapshot")
	if str(first_slab_snapshot.get("stage", "")) != "FLOOR SLAB · LEVEL 1":
		_fail("The first-floor slab must follow completed primary and cross-beam systems.")
		return

	engine.call("set_progress", 0.40)
	var first_floor_snapshot: Dictionary = engine.call("get_snapshot")
	if int(first_floor_snapshot.get("completed_floors", 0)) != 1:
		_fail("The first completed slab must be counted before upper-floor construction.")
	if floor_one_physics.get_node_or_null("Reinforced_Concrete_Slab") == null:
		_fail("A completed floor slab must have solid collision geometry.")
		return
	if int(first_floor_snapshot.get("active_floor", -1)) != 1:
		_fail("The engine did not progress to the second floor after completing floor one.")
		return

	engine.call("set_progress", 0.55)
	var mid_build_snapshot: Dictionary = engine.call("get_snapshot")
	var mid_build_containment: Dictionary = engine.call("get_footprint_containment_report")
	if not bool(mid_build_containment.get("inside", false)):
		_fail("Scaffold, netting and structural geometry must remain inside the pinned boundary during staged construction.")
		return
	if int(mid_build_snapshot.get("scaffolded_floors", 0)) < 2:
		_fail("Scaffolding did not rise with the active and completed structural levels.")
		return
	if int(mid_build_snapshot.get("netted_floors", 0)) < 1:
		_fail("Safety netting did not appear around the growing temporary frame.")
		return
	var scaffold_physics := scaffold_root.get_node("Floor_02/Scaffold_Physics") as StaticBody3D
	if not is_instance_valid(scaffold_physics) or scaffold_physics.get_node_or_null("Scaffold_Assembly") == null:
		_fail("The completed support-first scaffold assembly must also have physical collision.")
		return

	engine.call("set_progress", 1.0)
	var complete_snapshot: Dictionary = engine.call("get_snapshot")
	if int(complete_snapshot.get("completed_floors", 0)) != 3:
		_fail("The final structure did not complete all configured floor levels.")
		return
	if str(complete_snapshot.get("stage", "")) != "COMPLETE":
		_fail("The skeleton engine did not expose a completion state at 100 percent.")
		return
	if bool(complete_snapshot.get("original_building_modified", true)):
		_fail("Completing the skeleton must not modify the original finished building.")

	if bool(engine.call("get_snapshot").get("worker_loading", false)):
		await worker_ready_signal
	var loaded_snapshot: Dictionary = engine.call("get_snapshot")
	if int(loaded_snapshot.get("worker_count", 0)) != 4:
		_fail("The construction skeleton must create four local realistic worker actors; worker snapshot: %s" % str(loaded_snapshot))
		return
	if str(loaded_snapshot.get("worker_asset_status", "")) != "ready":
		_fail("The realistic construction-worker asset loader did not reach its ready state; worker snapshot: %s" % str(loaded_snapshot))
		return

	engine.call("set_progress", 0.0)
	var crew_root := engine.get_node_or_null("Temporary_Construction_Skeleton/Worker_Crew") as Node3D
	if not is_instance_valid(crew_root) or not crew_root.visible or crew_root.process_mode != Node.PROCESS_MODE_INHERIT:
		_fail("The worker crew root must remain visible and process-enabled throughout an active skeleton project.")
		return
	# Reconcile the full render hierarchy even if a parent was hidden by a
	# previous scene-state transition; actor.visible alone is not sufficient.
	crew_root.visible = false
	engine.call("set_progress", 0.0)
	if not crew_root.visible or not crew_root.is_visible_in_tree():
		_fail("Refreshing construction progress must restore visibility on the Worker_Crew parent.")
		return
	var visibility_snapshot: Dictionary = engine.call("get_snapshot")
	if int(visibility_snapshot.get("worker_visible_count", 0)) != 4 or int(visibility_snapshot.get("worker_model_visible_count", 0)) != 4:
		_fail("The engine must report every spawned worker and imported model as visible in the active project: %s" % str(visibility_snapshot))
		return
	var crew_nodes: Array = get_nodes_in_group("construction_skeleton_workers")
	if crew_nodes.size() != 4:
		_fail("All four realistic workers must belong to the dedicated skeleton crew group.")
		return
	for crew_node in crew_nodes:
		if not (crew_node as Node).visible:
			_fail("Construction workers must be visible immediately when a project starts, including at zero progress.")
			return
		var crew_actor := crew_node as CharacterBody3D
		var crew_visual_root := crew_actor.get_node_or_null("VisualRoot") as Node3D
		var crew_visual := crew_actor.get_node_or_null("VisualRoot/Rigged_Digital_World_Worker") as Node3D
		if crew_actor.process_mode != Node.PROCESS_MODE_INHERIT or not crew_actor.is_visible_in_tree() or not is_instance_valid(crew_visual_root) or not crew_visual_root.visible or not is_instance_valid(crew_visual) or not crew_visual.visible or not crew_visual.is_visible_in_tree():
			_fail("Every active construction worker must remain process-enabled and have a visible actor, visual root and imported human model.")
			return
		if int(crew_visual.get_meta("worker_render_mesh_count", 0)) <= 0:
			_fail("Every construction worker must retain its rendered skinned human mesh.")
			return
		var crew_motion_layer := crew_actor.get_node_or_null("HumanMotionLayer")
		if not is_instance_valid(crew_motion_layer) or not bool(crew_actor.get_meta("worker_procedural_motion_library_ready", false)):
			_fail("Every construction worker must own the shared procedural human motion library.")
			return
		var crew_motion_catalog: PackedStringArray = crew_motion_layer.call("get_action_catalog")
		if crew_motion_catalog.size() < 50 or bool(crew_actor.get_meta("worker_builtin_animation_playback_enabled", true)):
			_fail("Every construction worker must use the authored motion catalogue and keep imported clips disabled.")
			return
		if not _worker_renderables_visible(crew_visual):
			_fail("Every imported worker mesh must remain visible on the campus camera's default render layer.")
			return
		if not bool(crew_actor.get_meta("construction_site_bounds_enabled", false)):
			_fail("Every construction worker must have hard bounds derived from the pinned flag rectangle.")
			return
		var crew_local := engine.to_local(crew_actor.global_position)
		if absf(crew_local.x) > 20.0 - 0.85 + 0.001 or absf(crew_local.z) > 14.0 - 0.85 + 0.001:
			_fail("Construction workers must spawn inside the four pinned flags.")
			return
		var forced_outside := engine.to_global(Vector3(100.0, crew_local.y, 100.0))
		var clamped_position: Vector3 = crew_actor.call("clamp_to_construction_site", forced_outside)
		var clamped_local := engine.to_local(clamped_position)
		if absf(clamped_local.x) > 20.0 - 0.85 + 0.001 or absf(clamped_local.z) > 14.0 - 0.85 + 0.001:
			_fail("The construction-worker movement guard must clamp even extreme outside targets back inside the pinned flags.")
			return
	if get_nodes_in_group("campus_fence_workers").size() > 0:
		_fail("The standalone skeleton crew must not register as campus fence patrol workers.")
		return

	engine.call("set_progress", 1.0)
	if crew_root.visible or int(engine.call("get_snapshot").get("worker_visible_count", -1)) != 0:
		_fail("The complete worker crew must be hidden when the temporary skeleton reaches 100 percent.")
		return
	for crew_node in crew_nodes:
		if (crew_node as Node).visible:
			_fail("Workers must clear from the finished temporary skeleton at 100 percent.")
			return

	# A new preview must discard only its own previous temporary geometry.
	engine.call("configure_from_snapshot", {
		"width_m": 12.0,
		"depth_m": 8.0,
		"floor_count": 1,
		"floor_height_m": 3.8,
		"worker_count": 1
	})
	var rebuilt_snapshot: Dictionary = engine.call("get_snapshot")
	var rebuilt_containment: Dictionary = engine.call("get_footprint_containment_report")
	if not bool(rebuilt_containment.get("inside", false)):
		_fail("Reconfigured skeleton geometry must remain inside the replacement footprint.")
		return
	if not is_equal_approx(float(rebuilt_snapshot.get("width_m", 0.0)), 12.0):
		_fail("Reconfiguration did not replace the temporary skeleton width.")
		return
	if int(rebuilt_snapshot.get("floor_count", 0)) != 1:
		_fail("Reconfiguration did not replace the temporary skeleton floor count.")
		return
	if engine.get_node("Temporary_Construction_Skeleton/Structural_Frame").get_child_count() != 1:
		_fail("Reconfiguration retained stale floor geometry from the previous preview.")
		return
	if bool(engine.call("get_snapshot").get("worker_loading", false)):
		await worker_ready_signal
	if int(engine.call("get_snapshot").get("worker_count", 0)) != 1:
		_fail("A reconfigured small project must be able to deploy exactly one construction worker.")
		return
	if get_nodes_in_group("construction_skeleton_workers").size() != 1:
		_fail("Reconfiguration must remove the old crew and retain only the new project's one worker.")
		return

	var compact_project_workers := ConstructionSkeletonWorkerProfilesScript.get_project_worker_count(10.0, 10.0, 1)
	var standard_project_workers := ConstructionSkeletonWorkerProfilesScript.get_project_worker_count(48.0, 32.0, 10)
	var large_project_workers := ConstructionSkeletonWorkerProfilesScript.get_project_worker_count(100.0, 100.0, 15)
	var maximum_project_workers := ConstructionSkeletonWorkerProfilesScript.get_project_worker_count(400.0, 400.0, 30)
	if compact_project_workers != 2 or standard_project_workers <= compact_project_workers or large_project_workers <= standard_project_workers or maximum_project_workers != 50:
		_fail("Construction staffing must scale with total floor area, start with at least two workers, and respect the 50-worker runtime cap.")
		return

	var profiles: Array[Dictionary] = ConstructionSkeletonWorkerProfilesScript.get_profiles()
	var one_worker_profiles: Array[Dictionary] = ConstructionSkeletonWorkerProfilesScript.get_profiles(1)
	var two_worker_profiles: Array[Dictionary] = ConstructionSkeletonWorkerProfilesScript.get_profiles(2)
	var fifty_worker_profiles: Array[Dictionary] = ConstructionSkeletonWorkerProfilesScript.get_profiles(50)
	if profiles.size() != 4 or one_worker_profiles.size() != 1 or two_worker_profiles.size() != 2 or fifty_worker_profiles.size() != 50:
		_fail("The crew profile system must create any configured crew size from one through fifty workers.")
		return
	var profile_ids: Dictionary = {}
	for profile in profiles:
		profile_ids[str(profile.get("id", ""))] = true
		if not bool(profile.get("is_construction_worker", false)):
			_fail("A skeleton crew profile is missing its construction-worker designation.")
			return
	if profile_ids.size() != 4:
		_fail("Construction skeleton worker profile identifiers are not unique.")
		return
	var maximum_profile_ids: Dictionary = {}
	for profile in fifty_worker_profiles:
		maximum_profile_ids[str(profile.get("id", ""))] = true
	if maximum_profile_ids.size() != 50 or not two_worker_profiles[0].has("role_label"):
		_fail("Each generated worker must have a unique profile ID and a stable construction role.")
		return

	print("CONSTRUCTION_SKELETON_ENGINE_SMOKE_TEST: PASS")
	quit()


func _worker_renderables_visible(node: Node) -> bool:
	if node is GeometryInstance3D:
		var geometry := node as GeometryInstance3D
		if not geometry.visible or geometry.layers != 1:
			return false
	for child in node.get_children():
		if not _worker_renderables_visible(child):
			return false
	return true


func _fail(message: String) -> void:
	push_error("CONSTRUCTION_SKELETON_ENGINE_SMOKE_TEST: FAIL | " + message)
	quit(1)
