extends SceneTree

const GateAssetsScript = preload("res://scripts/world/owned_plot_gate_assets.gd")
const GateConstructionManagerScript = preload("res://scripts/world/owned_plot_gate_construction_manager.gd")
const FenceWorkerProfilesScript = preload("res://scripts/world/fence_worker_profiles.gd")

const EXPECTED_GATES := [
	{"id":"standard","price":10000,"days":15},
	{"id":"modern","price":15000,"days":20},
	{"id":"premium","price":24000,"days":25},
	{"id":"high_security","price":35000,"days":30}
]


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var designs: Array[Dictionary] = GateAssetsScript.get_designs()
	if designs.size() != EXPECTED_GATES.size():
		_fail("The owned plot gate library must contain exactly four designs.")
		return

	for expected in EXPECTED_GATES:
		var design := GateAssetsScript.get_design(str(expected["id"]))
		if design.is_empty():
			_fail("The gate asset library is missing " + str(expected["id"]) + ".")
			return
		if int(design.get("price", -1)) != int(expected["price"]):
			_fail("The " + str(expected["id"]) + " gate price does not match its approved USD price.")
			return
		if int(design.get("duration_days", -1)) != int(expected["days"]):
			_fail("The " + str(expected["id"]) + " gate installation duration is incorrect.")
			return
		var closed_model := GateAssetsScript.create_gate_model(str(expected["id"]), false)
		if closed_model == null or closed_model.get_child_count() < 4:
			_fail("The " + str(expected["id"]) + " gate did not build its original 3D geometry.")
			return
		var meshes := closed_model.find_children("*", "MeshInstance3D", true, false)
		if meshes.size() < 20:
			_fail("The " + str(expected["id"]) + " gate model does not contain enough architectural detail.")
			return
		if not (closed_model.find_child("GateLeafPivot_Left", true, false) is Node3D) or not (closed_model.find_child("GateLeafPivot_Right", true, false) is Node3D):
			_fail("The " + str(expected["id"]) + " gate must have two independent gate leaves.")
			return
		if not closed_model.find_children("*", "Light3D", true, false).is_empty():
			_fail("Gate catalogue models must not add expensive realtime lights.")
			return
		closed_model.free()

		var open_model := GateAssetsScript.create_gate_model(str(expected["id"]), true)
		var left_pivot := open_model.find_child("GateLeafPivot_Left", true, false) as Node3D
		var right_pivot := open_model.find_child("GateLeafPivot_Right", true, false) as Node3D
		if left_pivot == null or right_pivot == null or not bool(open_model.get_meta("gate_passage_clear_when_open", false)):
			_fail("The " + str(expected["id"]) + " gate must support its clear-open campus installation state.")
			return
		if not is_equal_approx(absf(left_pivot.rotation.y), PI * 0.5) or not is_equal_approx(absf(right_pivot.rotation.y), PI * 0.5):
			_fail("The " + str(expected["id"]) + " gate leaves are not folded clear of the entrance.")
			return
		open_model.free()

	var world := Node3D.new()
	world.name = "OwnedPlotGateSmokeWorld"
	root.add_child(world)
	var floor_body := StaticBody3D.new()
	floor_body.name = "CampusGroundTest"
	floor_body.position.y = -0.5
	var floor_collision := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(1000.0, 1.0, 1000.0)
	floor_collision.shape = floor_shape
	floor_body.add_child(floor_collision)
	world.add_child(floor_body)

	var manager := GateConstructionManagerScript.new() as Node3D
	world.add_child(manager)
	manager.call("initialize", {"LAND-01":"standard"}, {}, 1577836800.0)
	await process_frame

	var asset_root := manager.get_node_or_null("Owned_Plot_Gate_Assets") as Node3D
	var installed_gate := asset_root.get_node_or_null("OwnedPlotGate_LAND-01") as StaticBody3D if asset_root != null else null
	if asset_root == null or installed_gate == null:
		_fail("An installed player-owned gate must appear beneath its own dedicated campus asset root.")
		return
	if installed_gate.global_position.distance_to(Vector3(-206.0, 0.0, 225.0)) > 0.01:
		_fail("LAND-01's gate must align with the actual east-side player entrance.")
		return
	if str(installed_gate.get_meta("entrance_side", "")) != "east" or not bool(installed_gate.get_meta("gate_passage_clear", false)):
		_fail("The starter property gate must face the road and preserve the open player passage.")
		return
	if installed_gate.find_children("*", "CollisionShape3D", true, false).size() != 2:
		_fail("The installed gate must retain physical support-pillar collision without blocking the open leaves.")
		return
	if installed_gate.is_in_group("locked_land_gates") or world.find_child("Property_Gates", true, false) != null:
		_fail("Owned-plot entrance gates must not join or replace the locked unowned-plot gate system.")
		return

	if int(manager.get_meta("machinery_count", -1)) != 0 or bool(manager.get_meta("machinery_enabled", true)):
		_fail("The owned gate installation manager must not create or enable construction machinery.")
		return
	if int(manager.call("get_expected_worker_count")) != 3:
		_fail("Gate installation must use exactly three construction workers.")
		return
	var entrance: Dictionary = manager.call("get_plot_entrance_transform", "LAND-01")
	var entrance_position: Vector3 = entrance.get("position", Vector3.ZERO)
	if str(entrance.get("side", "")) != "east" or entrance_position.distance_to(Vector3(-206.0, 0.0, 225.0)) > 0.01:
		_fail("The plot entrance resolver does not match the starter plot entrance.")
		return

	manager.set("_pending", {
		"plot_id":"LAND-01",
		"design_id":"standard",
		"duration_days":15,
		"started_at_game_date_unix":1577836800.0
	})
	manager.set("_active_plot_id", "LAND-01")
	manager.call("_sync_installed_gate_models")
	var staged_gate := asset_root.get_node_or_null("OwnedPlotGate_LAND-01") as StaticBody3D
	var staged_model := staged_gate.get_node_or_null("GateModel_standard") as Node3D if staged_gate != null else null
	var staged_foundation := staged_model.find_child("LeftFoundation", true, false) as MeshInstance3D if staged_model != null else null
	if staged_model == null or staged_foundation == null or staged_foundation.visible:
		_fail("A new gate must begin as an empty site instead of appearing as a completed model.")
		return
	var profiles: Array[Dictionary] = FenceWorkerProfilesScript.get_profiles()
	for worker_index in range(3):
		var profile: Dictionary = profiles[worker_index].duplicate(true)
		profile["node_name"] = "GateWorker_%02d" % (worker_index + 1)
		profile["label"] = "GATE INSTALLATION OBSERVER"
		var mock_human := Node3D.new()
		mock_human.name = "Mock_Gate_Worker_Model_%02d" % (worker_index + 1)
		manager.call("_create_worker_actor", mock_human, profile, worker_index)
	manager.call("_assign_workers_to_gate")
	manager.call("_sync_worker_presence")
	if not bool(manager.get_meta("gate_worksite_enabled", false)) or int(manager.get_meta("gate_worksite_station_count", 0)) != 3:
		_fail("Gate construction must create three visible, separate physical material-supply stations.")
		return
	await physics_frame
	await process_frame

	if int(manager.get_meta("worker_count", 0)) != 3:
		_fail("The gate installation crew must contain exactly three live workers.")
		return
	var unique_start_positions: Dictionary = {}
	for worker_index in range(3):
		var worker := manager.get_node_or_null("GateWorker_%02d" % (worker_index + 1)) as CharacterBody3D
		if worker == null or not worker.is_in_group("campus_gate_workers"):
			_fail("Every gate installation worker must be present in the campus gate-worker group.")
			return
		if worker.is_in_group("campus_fence_workers"):
			_fail("Gate installers must not be counted as part of the separate fence crew.")
			return
		if not worker.visible or not bool(worker.get_meta("gate_installation_worker", false)):
			_fail("Gate workers must be visible during an active installation.")
			return
		if str(worker.call("get_action_state")) != "standing_looking_at_gate":
			_fail("Gate workers must begin by standing and inspecting the entrance before approaching.")
			return
		if not bool(worker.get_meta("gate_work_cycle_enabled", false)):
			_fail("Each gate worker must be assigned the dedicated material-handling and tool-work cycle.")
			return
		if not bool(worker.get_meta("worker_tool_present", false)) or not bool(worker.get_meta("worker_task_item_present", false)):
			_fail("Every gate installer must visibly receive a 3D tool and a physical 3D gate component.")
			return
		var tool_nodes := worker.find_children("WorkerTool_*", "Node3D", true, false)
		if tool_nodes.is_empty() or (tool_nodes[0] as Node3D).find_children("*", "MeshInstance3D", true, false).is_empty():
			_fail("Gate workers' tools must contain rendered 3D geometry, not metadata-only placeholders.")
			return
		var gate_worksite := manager.get("_gate_worksite_root") as Node3D
		var supply_station: Node3D = null
		if is_instance_valid(gate_worksite):
			supply_station = gate_worksite.get_node_or_null("GateSupplyStation_%02d" % (worker_index + 1)) as Node3D
		var material_nodes: Array[Node] = []
		if is_instance_valid(supply_station):
			material_nodes = supply_station.find_children("WorkerMaterial_*", "Node3D", true, false)
		if material_nodes.is_empty() or (material_nodes[0] as Node3D).find_children("*", "MeshInstance3D", true, false).is_empty():
			_fail("Gate workers must collect actual rendered 3D components from their own supply stations.")
			return
		if not bool(worker.get_meta("worker_can_carry_materials", false)) or not bool(worker.get_meta("worker_can_use_tools", false)):
			_fail("Gate installers must be equipped to carry components and operate tools.")
			return
		if bool(worker.get_meta("worker_uses_squat_work_pose", true)) or bool(worker.get_meta("worker_uses_bend_work_pose", true)):
			_fail("Gate work must not use the old crouching or bending placeholder poses.")
			return
		if worker.collision_layer != 4 or (worker.collision_mask & 1) == 0 or (worker.collision_mask & 4) == 0:
			_fail("Gate workers must collide with campus geometry and with each other to prevent overlap.")
			return
		unique_start_positions[worker.global_position] = true
	if unique_start_positions.size() != 3:
		_fail("The three workers must be distributed to separate positions around the entrance.")

	manager.call("set_clock_paused", true)
	for worker_index in range(3):
		var worker := manager.get_node_or_null("GateWorker_%02d" % (worker_index + 1)) as CharacterBody3D
		if worker == null or bool(worker.get("_work_enabled")):
			_fail("Gate workers must pause when the campus game clock is paused.")
			return
	manager.call("set_clock_paused", false)
	manager.call("update_game_date", 1577836800.0 + 7.5 * 86400.0)
	var snapshot: Dictionary = manager.call("get_construction_snapshot")
	if not is_equal_approx(float(snapshot.get("progress", 0.0)), 0.5):
		_fail("Gate construction progress must follow the selected in-game day duration.")
		return
	if int(snapshot.get("machinery_count", -1)) != 0:
		_fail("The gate installation snapshot must confirm zero machinery.")
		return
	if int(manager.get_meta("gate_assembly_stage", -1)) != 3:
		_fail("At 50 percent progress, foundations, piers and header components should be assembled, but not the leaves.")
		return
	staged_model = staged_gate.get_node_or_null("GateModel_standard") as Node3D
	var left_pillar := staged_model.find_child("LeftEntrancePillar", true, false) as MeshInstance3D if staged_model != null else null
	var left_leaf_pivot := staged_model.find_child("GateLeafPivot_Left", true, false) as Node3D if staged_model != null else null
	if left_pillar == null or not left_pillar.visible or left_leaf_pivot == null or left_leaf_pivot.visible:
		_fail("Gate support piers and gate leaves are not appearing in their correct assembly order.")
		return
	manager.call("update_game_date", 1577836800.0 + 12.0 * 86400.0)
	if int(manager.get_meta("gate_assembly_stage", -1)) != 5 or not left_leaf_pivot.visible:
		_fail("Gate leaf frames and infill must appear gradually in later construction stages.")
		return

	var observed_carry := false
	var observed_tool_work := false
	var observed_return := false
	var observed_material_attached := false
	var squat_pose_seen := false
	for frame_index in range(900):
		await physics_frame
		var live_workers: Array[CharacterBody3D] = []
		for worker_index in range(3):
			var live_worker := manager.get_node_or_null("GateWorker_%02d" % (worker_index + 1)) as CharacterBody3D
			if live_worker != null:
				live_workers.append(live_worker)
				var worker_state := str(live_worker.call("get_action_state"))
				observed_carry = observed_carry or worker_state == "carrying_material_to_site"
				observed_tool_work = observed_tool_work or worker_state == "tool_working"
				observed_return = observed_return or worker_state == "walking_back_to_standby"
				observed_material_attached = observed_material_attached or bool(live_worker.call("is_carrying_load"))
				squat_pose_seen = squat_pose_seen or bool(live_worker.get_meta("worker_uses_squat_work_pose", false))
		for first_index in range(live_workers.size()):
			for second_index in range(first_index + 1, live_workers.size()):
				if live_workers[first_index].global_position.distance_to(live_workers[second_index].global_position) < 0.54:
					_fail("Gate installers overlapped during their independent movement cycles.")
					return
	if not observed_carry or not observed_material_attached or not observed_tool_work or not observed_return:
		_fail("The gate crew must collect, visibly carry/pull real 3D materials, operate hand tools, and return to separate lanes.")
		return
	if squat_pose_seen:
		_fail("The gate worker system still enabled a squat placeholder pose.")
		return

	manager.call("configure_state", {"LAND-01":"premium"}, {}, 1577836800.0 + 15.0 * 86400.0)
	await process_frame
	var updated_gate := asset_root.get_node_or_null("OwnedPlotGate_LAND-01") as StaticBody3D
	if updated_gate == null or str(updated_gate.get_meta("gate_design_id", "")) != "premium":
		_fail("Completed gate replacement did not install the selected 3D design on the owned plot.")
		return
	var completed_snapshot: Dictionary = manager.call("get_construction_snapshot")
	if int(completed_snapshot.get("worker_count", -1)) != 0:
		_fail("The three installation workers must leave when gate construction is complete.")
		return
	if int(manager.get_meta("machinery_count", -1)) != 0:
		_fail("The gate manager must remain machine-free after installation.")

	print("OWNED_PLOT_GATES_SMOKE_TEST: PASS | designs=4 | prices_and_durations=verified | original_3d_models=verified | progressive_assembly=verified | physical_material_carrying_and_tool_work=verified | no_squat_placeholders=verified | worker_separation=verified | player_plot_entrance=verified | independent_locked_gates=preserved | workers=3 | machinery=0 | game_clock_progress=verified")
	world.queue_free()
	await process_frame
	quit(0)


func _fail(message: String) -> void:
	push_error("OWNED_PLOT_GATES_SMOKE_TEST: FAIL | " + message)
	quit(1)
