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
		"spawn_workers": true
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
	if bool(initial_snapshot.get("campus_integration_enabled", true)):
		_fail("Step one must remain independent from campus integration.")
		return
	if not bool(initial_snapshot.get("worker_ground_ready", false)):
		_fail("A local ground collider must be ready for realistic worker actors.")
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
	var scaffold_root := skeleton_root.get_node("Scaffolding") as Node3D
	var netting_root := skeleton_root.get_node("Safety_Netting") as Node3D
	if scaffold_root.get_child_count() != 3 or netting_root.get_child_count() != 3:
		_fail("Scaffolding and safety netting must be generated separately for every configured floor.")
		return

	engine.call("set_progress", 0.10)
	var foundation_snapshot: Dictionary = engine.call("get_snapshot")
	if not is_equal_approx(float(foundation_snapshot.get("progress", 0.0)), 0.10):
		_fail("The foundation progression value was not applied.")
		return
	if str(foundation_snapshot.get("stage", "")) != "COLUMNS · FLOOR 1":
		_fail("The engine did not transition from foundation to first-floor columns in order.")
		return

	engine.call("set_progress", 0.20)
	var first_columns_snapshot: Dictionary = engine.call("get_snapshot")
	if str(first_columns_snapshot.get("stage", "")) != "BEAMS · FLOOR 1":
		_fail("First-floor beams must follow the completed first-floor columns.")
		return

	engine.call("set_progress", 0.25)
	var first_beams_snapshot: Dictionary = engine.call("get_snapshot")
	if str(first_beams_snapshot.get("stage", "")) != "BEAMS · FLOOR 1":
		_fail("The first-floor beams must remain the active stage until their spans are complete.")
		return
	engine.call("set_progress", 0.30)
	var first_slab_snapshot: Dictionary = engine.call("get_snapshot")
	if str(first_slab_snapshot.get("stage", "")) != "FLOOR SLAB · LEVEL 1":
		_fail("The first-floor slab must follow the completed structural beams.")
		return

	engine.call("set_progress", 0.40)
	var first_floor_snapshot: Dictionary = engine.call("get_snapshot")
	if int(first_floor_snapshot.get("completed_floors", 0)) != 1:
		_fail("The first completed slab must be counted before upper-floor construction.")
		return
	if int(first_floor_snapshot.get("active_floor", -1)) != 1:
		_fail("The engine did not progress to the second floor after completing floor one.")
		return

	engine.call("set_progress", 0.55)
	var mid_build_snapshot: Dictionary = engine.call("get_snapshot")
	if int(mid_build_snapshot.get("scaffolded_floors", 0)) < 2:
		_fail("Scaffolding did not rise with the active and completed structural levels.")
		return
	if int(mid_build_snapshot.get("netted_floors", 0)) < 1:
		_fail("Safety netting did not appear around the growing temporary frame.")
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
		_fail("The construction skeleton must create four local realistic worker actors.")
		return
	if str(loaded_snapshot.get("worker_asset_status", "")) != "ready":
		_fail("The realistic construction-worker asset loader did not reach its ready state.")
		return

	engine.call("set_progress", 0.55)
	var crew_nodes: Array = get_nodes_in_group("construction_skeleton_workers")
	if crew_nodes.size() != 4:
		_fail("All four realistic workers must belong to the dedicated skeleton crew group.")
		return
	for crew_node in crew_nodes:
		if not (crew_node as Node).visible:
			_fail("Construction workers must be visible while the temporary frame is under construction.")
			return
	if get_nodes_in_group("campus_fence_workers").size() > 0:
		_fail("The standalone skeleton crew must not register as campus fence patrol workers.")
		return

	engine.call("set_progress", 1.0)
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
		"spawn_workers": false
	})
	var rebuilt_snapshot: Dictionary = engine.call("get_snapshot")
	if not is_equal_approx(float(rebuilt_snapshot.get("width_m", 0.0)), 12.0):
		_fail("Reconfiguration did not replace the temporary skeleton width.")
		return
	if int(rebuilt_snapshot.get("floor_count", 0)) != 1:
		_fail("Reconfiguration did not replace the temporary skeleton floor count.")
		return
	if engine.get_node("Temporary_Construction_Skeleton/Structural_Frame").get_child_count() != 1:
		_fail("Reconfiguration retained stale floor geometry from the previous preview.")
		return
	if int(engine.call("get_snapshot").get("worker_count", 0)) != 0:
		_fail("The worker-disabled configuration unexpectedly retained worker actors.")
		return
	if get_nodes_in_group("construction_skeleton_workers").size() != 0:
		_fail("Worker actors from a reset skeleton remained active after its temporary root was removed.")
		return

	var profiles: Array[Dictionary] = ConstructionSkeletonWorkerProfilesScript.get_profiles()
	if profiles.size() != 4:
		_fail("The engine must define four distinct construction crew roles.")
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

	print("CONSTRUCTION_SKELETON_ENGINE_SMOKE_TEST: PASS")
	quit()


func _fail(message: String) -> void:
	push_error("CONSTRUCTION_SKELETON_ENGINE_SMOKE_TEST: FAIL | " + message)
	quit(1)
