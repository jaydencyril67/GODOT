extends SceneTree

const SecurityBuildingAssetsScript = preload("res://scripts/world/security_building_assets.gd")
const ArchitecturalGlassLibrary = preload("res://scripts/world/architectural_glass_library.gd")
const SecurityBuildingConstructionManagerScript = preload("res://scripts/world/security_building_construction_manager.gd")
const FenceWorkerActorScript = preload("res://scripts/world/fence_worker_actor.gd")
const FenceWorkerProfilesScript = preload("res://scripts/world/fence_worker_profiles.gd")

const EXPECTED_DESIGNS := [
	{"id":"standard_security_post","price":8000000,"days":25,"width":4.8,"depth":4.2},
	{"id":"modern_security_post","price":15000000,"days":35,"width":10.5,"depth":8.5},
	{"id":"executive_security_building","price":28000000,"days":45,"width":13.0,"depth":10.0},
	{"id":"high_security_facility","price":45000000,"days":60,"width":15.0,"depth":11.5},
	{"id":"advanced_surveillance_centre","price":65000000,"days":75,"width":17.0,"depth":12.5},
	{"id":"command_control_centre","price":95000000,"days":90,"width":19.0,"depth":14.0}
]


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var designs := SecurityBuildingAssetsScript.get_designs()
	if designs.size() != EXPECTED_DESIGNS.size():
		_fail("The security-building library must expose all six approved designs.")
		return
	for index in range(EXPECTED_DESIGNS.size()):
		var design: Dictionary = designs[index]
		var expected: Dictionary = EXPECTED_DESIGNS[index]
		if str(design.get("id", "")) != str(expected["id"]):
			_fail("Security building design ordering or identifier is incorrect at index %d." % index)
			return
		for key in ["price", "duration_days", "width", "depth"]:
			var expected_key: String = "days" if str(key) == "duration_days" else str(key)
			var actual_value := float(design.get(key, -1.0))
			var expected_value := float(expected[expected_key])
			if not is_equal_approx(actual_value, expected_value):
				_fail("%s has an incorrect %s value." % [str(expected["id"]), key])
				return

		var preview_model := SecurityBuildingAssetsScript.create_building_model(str(expected["id"]), 1.0, false)
		if not is_instance_valid(preview_model):
			_fail("%s could not generate its original 3D building model." % str(expected["id"]))
			return
		if not bool(preview_model.get_meta("actual_walk_in_building", false)) or not bool(preview_model.get_meta("real_floor_plan", false)):
			_fail("%s is missing walk-in building metadata." % str(expected["id"]))
			return
		var minimum_doorway_width := 0.90 if index == 0 else 1.5
		if float(preview_model.get_meta("doorway_clear_width_metres", 0.0)) < minimum_doorway_width:
			_fail("%s does not have a human-sized clear entrance." % str(expected["id"]))
			return

		var window_pane: MeshInstance3D
		if index == 0:
			window_pane = preview_model.find_child("FrontLeftWindowPane", true, false) as MeshInstance3D
		else:
			window_pane = preview_model.find_child("GlazedWindow", true, false) as MeshInstance3D
		var window_glass_material := window_pane.material_override as ShaderMaterial if window_pane != null else null
		if window_pane == null or window_glass_material == null or window_glass_material != ArchitecturalGlassLibrary.create_material() or window_glass_material.get_shader_parameter("base_tint") != Color("#193B52", 0.24) or not is_equal_approx(float(window_glass_material.get_shader_parameter("exterior_view_opacity")), 0.94) or not is_equal_approx(float(window_glass_material.get_shader_parameter("interior_view_opacity")), 0.24) or window_glass_material.shader == null or not window_glass_material.shader.code.contains("ALPHA ="):
			_fail("%s must use the shared two-sided transparent dark-blue reflective architectural glass." % str(expected["id"]))
			return
		var floor_collision: CollisionShape3D = null
		if index == 0:
			var floor_body := preview_model.find_child("InteriorFloor_CollisionBody", true, false) as StaticBody3D
			floor_collision = floor_body.get_node_or_null("InteriorFloor_Collision") as CollisionShape3D if floor_body != null else null
		else:
			var shared_foundation_stage := preview_model.get_node_or_null("Stage_Foundations") as Node3D
			var shared_foundation_body := shared_foundation_stage.get_node_or_null("SharedCollisionBody") as StaticBody3D if shared_foundation_stage != null else null
			floor_collision = shared_foundation_body.get_node_or_null("InteriorFloor_Collision") as CollisionShape3D if shared_foundation_body != null else null
		var ramp_body := preview_model.find_child("AccessibleEntryRamp_CollisionBody", true, false) as StaticBody3D
		var door_frame := preview_model.find_child("OpenDoorFrameLeft", true, false) as MeshInstance3D
		if floor_collision == null or ramp_body == null or door_frame == null:
			_fail("%s is missing a physical floor, accessible entry ramp or doorway frame." % str(expected["id"]))
			return
		var glazing_collision: CollisionShape3D = null
		if index == 0:
			var glazing_body := preview_model.find_child("GlazedWindow_CollisionBody", true, false) as StaticBody3D
			glazing_collision = glazing_body.get_node_or_null("GlazingCollision") as CollisionShape3D if glazing_body != null else null
		else:
			glazing_collision = preview_model.find_child("GlazedWindow_Collision", true, false) as CollisionShape3D
		if glazing_collision == null or not (glazing_collision.shape is BoxShape3D):
			_fail("%s must have solid collision on its glazed windows." % str(expected["id"]))
			return
		var mesh_count := preview_model.find_children("*", "MeshInstance3D", true, false).size()
		var body_count := preview_model.find_children("*", "StaticBody3D", true, false).size()
		if index == 0:
			var hinge := preview_model.find_child("DoorHinge", true, false) as Node3D
			var door_leaf := preview_model.find_child("DoorLeaf", true, false) as AnimatableBody3D
			var door_collision := door_leaf.get_node_or_null("DoorCollision") as CollisionShape3D if is_instance_valid(door_leaf) else null
			var far_front_wall := preview_model.find_child("FarFrontWall", true, false) as MeshInstance3D
			var near_front_band := preview_model.find_child("FrontFacadeBand", true, false) as MeshInstance3D
			var foundation_visual := preview_model.find_child("ReinforcedFoundation", true, false) as MeshInstance3D
			var desk_visual := preview_model.find_child("InteriorSecurityDesk", true, false) as MeshInstance3D
			if hinge == null or door_leaf == null or door_collision == null or door_collision.shape == null:
				_fail("Level 1 must have a real hinged door leaf with collision.")
				return
			if bool(hinge.get_meta("door_open", true)) or not bool(hinge.get_meta("door_swings_inward", false)):
				_fail("Level 1 door must start closed and swing inward when opened.")
				return
			if far_front_wall == null or near_front_band == null or far_front_wall.visibility_range_begin < 34.0 or far_front_wall.visibility_range_end > 145.0 or near_front_band.visibility_range_end > 38.0:
				_fail("Level 1 must switch from close detail to a simplified distance silhouette.")
				return
			if foundation_visual == null or desk_visual == null or foundation_visual.mesh != desk_visual.mesh or not bool(preview_model.get_meta("shared_unit_box_mesh_reuse", false)):
				_fail("Level 1 rectangular details must reuse the shared low-poly box mesh.")
				return
			if mesh_count < 24 or mesh_count >= 55 or body_count < 8 or body_count >= 20:
				_fail("Level 1 must remain a compact, low-mesh guardhouse (meshes=%d bodies=%d)." % [mesh_count, body_count])
				return
		else:
			if preview_model.find_child("DoorLeaf", true, false) != null or preview_model.find_child("DoorCollision", true, false) != null:
				_fail("%s must retain its current clear, walk-through entrance until its own refactor turn." % str(expected["id"]))
				return
			if mesh_count < 45 or body_count > 8 or body_count < 4:
				_fail("%s must retain detailed geometry while consolidating static collision bodies (meshes=%d bodies=%d)." % [str(expected["id"]), mesh_count, body_count])
				return
			var shared_collision_bodies := preview_model.find_children("SharedCollisionBody", "StaticBody3D", true, false)
			if shared_collision_bodies.size() < 4:
				_fail("%s must use stage-level shared collision bodies instead of one body per architectural box." % str(expected["id"]))
				return
		if str(expected["id"]) in ["advanced_surveillance_centre", "command_control_centre"]:
			if preview_model.find_child("SecurityMonitorWallBacking", true, false) == null or preview_model.find_child("ControlRoomConsole", true, false) == null:
				_fail("%s is missing its surveillance/control-room equipment." % str(expected["id"]))
				return
		preview_model.free()

	if not SecurityBuildingAssetsScript.get_design("not_a_security_building").is_empty():
		_fail("Unknown security-building ids must not resolve to a catalogue design.")
		return
	if SecurityBuildingAssetsScript.get_phase_for_progress(0.05) != "site_preparation":
		_fail("The construction schedule must begin with site preparation.")
		return
	if SecurityBuildingAssetsScript.get_phase_for_progress(0.15) != "foundation":
		_fail("The construction schedule must progress into foundations.")
		return
	if SecurityBuildingAssetsScript.get_phase_for_progress(0.35) != "structure":
		_fail("The construction schedule must progress into the structural build.")
		return
	if SecurityBuildingAssetsScript.get_phase_for_progress(0.55) != "roofing":
		_fail("The construction schedule must include roofing.")
		return
	if SecurityBuildingAssetsScript.get_phase_for_progress(0.75) != "finishing":
		_fail("The construction schedule must include finishing and interior fit-out.")
		return
	if SecurityBuildingAssetsScript.get_phase_for_progress(0.95) != "inspection_and_handover":
		_fail("The construction schedule must finish with inspection and handover.")
		return

	var staged_model := SecurityBuildingAssetsScript.create_building_model("standard_security_post", 0.15, true)
	if not is_instance_valid(staged_model):
		_fail("The under-construction Standard Security Post could not be generated.")
		return
	var site_stage := staged_model.get_node_or_null("Stage_SitePreparation") as Node3D
	var foundation_stage := staged_model.get_node_or_null("Stage_Foundations") as Node3D
	var structure_stage := staged_model.get_node_or_null("Stage_Structure") as Node3D
	var roof_stage := staged_model.get_node_or_null("Stage_Roof") as Node3D
	if site_stage == null or foundation_stage == null or structure_stage == null or roof_stage == null:
		_fail("The physical build is missing one or more staged construction groups.")
		return
	if not foundation_stage.visible or structure_stage.visible or roof_stage.visible:
		_fail("The construction percentage is not revealing the correct physical build stage.")
		return
	var foundation_visible_components := 0
	for child in foundation_stage.get_children():
		if child is Node3D and (child as Node3D).visible:
			foundation_visible_components += 1
	if foundation_visible_components <= 0 or foundation_visible_components >= foundation_stage.get_child_count():
		_fail("Foundation components must be visibly assembled progressively across their stage.")
		return
	SecurityBuildingAssetsScript.apply_construction_progress(staged_model, 0.55)
	if not roof_stage.visible or structure_stage.get_child_count() == 0:
		_fail("The roof stage did not activate at its scheduled progress.")
		return
	SecurityBuildingAssetsScript.apply_construction_progress(staged_model, 1.0)
	var completed_door_frame := staged_model.find_child("OpenDoorFrameLeft", true, false) as MeshInstance3D
	if completed_door_frame == null:
		_fail("Completed buildings must retain their clear open entrance.")
		return
	staged_model.free()

	var test_root := Node3D.new()
	root.add_child(test_root)
	var machinery_root := Node3D.new()
	machinery_root.name = "Campus_Construction_Machinery"
	machinery_root.set_meta("machinery_count", 2)
	machinery_root.set_meta("machinery_state", "fence_construction_active")
	machinery_root.set_meta("work_enabled", true)
	var parking: Dictionary = {
		0: {
			"excavator": Vector3(-190.0, 0.0, 205.0),
			"telehandler": Vector3(-190.0, 0.0, 245.0)
		}
	}
	machinery_root.set_meta("parking_positions_by_section", parking)
	var excavator := Node3D.new()
	excavator.name = "Parked_Tracked_Excavator"
	machinery_root.add_child(excavator)
	var telehandler := Node3D.new()
	telehandler.name = "Parked_Telehandler"
	machinery_root.add_child(telehandler)
	test_root.add_child(machinery_root)
	var manager := SecurityBuildingConstructionManagerScript.new()
	test_root.add_child(manager)
	manager.call("initialize", Node3D.new(), machinery_root, {"LAND-01":"standard_security_post"}, {}, 1577836800.0)
	for design_value in designs:
		var placement_design: Dictionary = design_value
		for section_index in range(16):
			var plot_id := "LAND-%02d" % (section_index + 1)
			var placement: Dictionary = manager.call("_get_building_placement", plot_id, placement_design)
			var frame: Dictionary = manager.call("_get_plot_entrance_transform", plot_id)
			var building_position: Vector3 = placement["position"]
			var outward: Vector3 = frame["outward"]
			var tangent: Vector3 = frame["tangent"]
			var depth := float(placement_design["depth"])
			var width := float(placement_design["width"])
			var actual_fence_gap := (Vector3(frame["position"]) - building_position).dot(outward) - depth * 0.5 - 1.76
			var actual_gate_gap := (building_position - Vector3(frame["position"])).dot(tangent) - width * 0.5 - 4.0
			if not is_equal_approx(actual_fence_gap, 0.65) or not is_equal_approx(actual_gate_gap, 0.65):
				_fail("%s on %s does not preserve the required fence and gate-side clearances." % [str(placement_design["id"]), plot_id])
				return
	manager.call("set_clock_paused", true)
	if str(machinery_root.get_meta("machinery_state", "")) != "fence_construction_active" or not bool(machinery_root.get_meta("work_enabled", false)):
		_fail("An idle Security manager must never pause or overwrite a shared fence/ground construction job.")
		return
	if int(manager.call("get_expected_worker_count")) != 10 or int(manager.call("get_machine_count")) != 2:
		_fail("The construction manager must reserve exactly ten workers and two machines.")
		return
	var building_root := manager.get_node_or_null("Security_Buildings") as Node3D
	var installed_building: Node3D = null
	if building_root != null:
		installed_building = building_root.get_node_or_null("SecurityBuilding_LAND-01_standard_security_post") as Node3D
	if installed_building == null:
		_fail("A completed building must be physically restored from its saved owned-building record.")
		return
	var interactive_hinge := installed_building.find_child("DoorHinge", true, false) as Node3D
	if interactive_hinge == null:
		_fail("The saved Level 1 guardhouse must restore its interactive door hinge.")
		return
	var door_use_position: Vector3 = interactive_hinge.to_global(Vector3(0.48, 1.06, -2.0))
	var nearby_hinge := manager.call("get_nearby_interactive_door", door_use_position, 3.6) as Node3D
	if nearby_hinge != interactive_hinge:
		_fail("The manager must expose the Level 1 door only when the player is nearby.")
		return
	if not bool(manager.call("toggle_nearby_door", door_use_position, 3.6)) or not bool(interactive_hinge.get_meta("door_open", false)):
		_fail("Nearby door interaction did not open the Level 1 guardhouse door.")
		return
	await create_timer(0.40).timeout
	if not is_equal_approx(interactive_hinge.rotation.y, -PI * 0.5):
		_fail("The Level 1 door did not complete its inward opening animation.")
		return
	if not bool(manager.call("toggle_nearby_door", door_use_position, 3.6)) or bool(interactive_hinge.get_meta("door_open", true)):
		_fail("Nearby door interaction did not close the Level 1 guardhouse door.")
		return
	await create_timer(0.40).timeout
	if not is_zero_approx(interactive_hinge.rotation.y):
		_fail("The Level 1 door did not complete its closing animation.")
		return
	var standard_placement: Dictionary = manager.call("_get_building_placement", "LAND-01", SecurityBuildingAssetsScript.get_design("standard_security_post"))
	var expected_position: Vector3 = standard_placement["position"]
	if installed_building.global_position.distance_to(expected_position) > 0.01:
		_fail("The building must sit immediately inside the LAND-01 fence, beside rather than across its gate opening.")
		return
	if not is_equal_approx(float(installed_building.get_meta("security_building_fence_gap_metres", -1.0)), 0.65):
		_fail("The building must retain a small, visible, non-touching gap from the perimeter fence.")
		return
	if not is_equal_approx(float(installed_building.get_meta("security_building_gate_side_gap_metres", -1.0)), 0.65):
		_fail("The building must retain a small physical separation from the gate opening.")
		return
	var facing := installed_building.global_transform.basis * Vector3(0.0, 0.0, -1.0)
	if facing.dot(Vector3.RIGHT) < 0.99:
		_fail("The entrance facade must face outward toward the plot gate.")
		return
	if not bool(installed_building.get_meta("gate_adjacent_security_site", false)) or not bool(installed_building.get_meta("is_walkable_from_campus", false)):
		_fail("The saved building must remain a walkable gate-side campus asset.")
		return
	if int(manager.get_meta("expected_worker_count", 0)) != 10 or int(manager.get_meta("machine_count", 0)) != 2:
		_fail("Construction crew and machinery requirements must remain exposed to workflow validation.")
		return
	var worker_roles: Array = manager.get_meta("worker_roles", [])
	if worker_roles.size() != 10:
		_fail("All ten construction workers must receive a dedicated work role.")
		return

	manager.set("_pending", {
		"plot_id":"LAND-01",
		"design_id":"standard_security_post",
		"duration_days":25,
		"started_at_game_date_unix":1577836800.0
	})
	manager.set("_owned_buildings", {})
	manager.set("_active_plot_id", "LAND-01")
	manager.set("_active_design_id", "standard_security_post")
	manager.call("_rebuild_building_models")
	manager.call("_build_worksite_set")

	var profiles: Array[Dictionary] = FenceWorkerProfilesScript.get_profiles()
	var test_workers: Array[CharacterBody3D] = []
	for worker_index in range(10):
		var profile: Dictionary = profiles[worker_index].duplicate(true)
		profile["node_name"] = "SecurityConstructionWorker_%02d" % (worker_index + 1)
		profile["label"] = str(worker_roles[worker_index])
		var mock_human := Node3D.new()
		mock_human.name = "Mock_Security_Worker_Model_%02d" % (worker_index + 1)
		var worker := FenceWorkerActorScript.new() as CharacterBody3D
		worker.call("initialize", mock_human, profile, worker_index, manager)
		worker.name = "SecurityConstructionWorker_%02d" % (worker_index + 1)
		worker.remove_from_group("campus_fence_workers")
		worker.add_to_group("campus_gate_workers")
		worker.add_to_group("security_building_construction_workers")
		manager.add_child(worker)
		test_workers.append(worker)
	manager.set("_workers", test_workers)
	manager.call("_assign_workers_to_site")
	manager.call("set_clock_paused", false)

	if int(manager.get_meta("worker_count", 0)) != 10 or bool(manager.get_meta("worker_tool_and_material_interaction_enabled", true)):
		_fail("All ten Security Building workers must be assigned to hands-off independent site roaming.")
		return
	var unique_roam_seeds: Dictionary = {}
	for worker_index in range(test_workers.size()):
		var worker := test_workers[worker_index]
		if str(worker.get_meta("worker_site_movement_mode", "")) != "independent_random_stand_walk":
			_fail("Security worker %d must use independent random stand/walk movement." % (worker_index + 1))
			return
		if str(worker.call("get_action_state")) != "standing":
			_fail("Security workers must begin in a neutral standing state.")
			return
		if bool(worker.get_meta("worker_tool_present", false)) or bool(worker.get_meta("worker_task_item_present", false)):
			_fail("Security workers must not spawn with tools or carried construction items.")
			return
		if bool(worker.get_meta("worker_can_perform_security_building_work", false)) or bool(worker.get_meta("worker_can_use_tools", false)) or bool(worker.get_meta("worker_can_carry_materials", false)):
			_fail("Security workers must remain hands-off while the building assembles automatically.")
			return
		if not bool(worker.get_meta("worker_individual_walk_and_stand_cycle", false)):
			_fail("Each Security Building worker must own a separate walk and idle cycle.")
			return
		var worker_seed := str(worker.get_meta("worker_site_roam_seed", ""))
		if worker_seed.is_empty() or unique_roam_seeds.has(worker_seed):
			_fail("All ten Security Building workers must have independent random movement seeds.")
			return
		unique_roam_seeds[worker_seed] = true
		if bool(worker.get_meta("worker_uses_squat_work_pose", true)) or bool(worker.get_meta("worker_uses_bend_work_pose", true)):
			_fail("Security Building workers must not use crouching or bending placeholder poses.")
			return
	var worker_frame: Dictionary = manager.call("_get_plot_entrance_transform", "LAND-01")
	var worker_outward: Vector3 = worker_frame["outward"]
	var worker_gate_position: Vector3 = worker_frame["position"]
	for worker_index in range(test_workers.size()):
		var worker := test_workers[worker_index]
		var worker_inside_distance := (Vector3(worker_gate_position) - worker.global_position).dot(worker_outward)
		if worker_inside_distance <= 0.5 or str(worker.get_meta("security_building_work_zone", "")).is_empty():
			_fail("Security worker %d must use a rear or far-side station inside the plot, never the gate frontage." % (worker_index + 1))
			return
		var inside_plot_worksite := manager.get("_worksite_root") as Node3D
		var inside_plot_supply_station := inside_plot_worksite.get_node_or_null(str(worker.get_meta("construction_supply_station", ""))) as Node3D if is_instance_valid(inside_plot_worksite) else null
		if inside_plot_supply_station == null or (Vector3(worker_gate_position) - inside_plot_supply_station.global_position).dot(worker_outward) <= 0.5:
			_fail("Security worker %d's physical material station must remain inside the plot." % (worker_index + 1))
			return
	var observed_standing: Array[bool] = []
	var observed_walking: Array[bool] = []
	for worker_index in range(test_workers.size()):
		observed_standing.append(str(test_workers[worker_index].call("get_action_state")) == "standing")
		observed_walking.append(false)
	for frame_index in range(720):
		await physics_frame
		for worker_index in range(test_workers.size()):
			var worker := test_workers[worker_index]
			var worker_state := str(worker.call("get_action_state"))
			if worker_state == "standing":
				observed_standing[worker_index] = true
			elif worker_state == "walking":
				observed_walking[worker_index] = true
			else:
				_fail("Security workers may only stand or walk; unexpected state: " + worker_state)
				return
			if bool(worker.call("is_carrying_load")) or bool(worker.get_meta("worker_tool_present", false)) or bool(worker.get_meta("worker_task_item_present", false)):
				_fail("Security workers must not perform material handling or tool actions.")
				return
	for worker_index in range(test_workers.size()):
		if not observed_standing[worker_index] or not observed_walking[worker_index]:
			_fail("Every Security Building worker must independently alternate between standing and walking.")
			return

	manager.set("_active_plot_id", "LAND-01")
	manager.set("_active_design_id", "standard_security_post")
	manager.call("_build_machine_routes")
	if not bool(manager.get_meta("machine_routes_valid", false)) or str(manager.get_meta("machine_route_separation", "")) != "excavator_left_side_telehandler_right_side":
		_fail("The two machines must receive valid, separated construction-site routes.")
		return
	var machine_routes: Array = manager.get("_machine_routes")
	for machine_index in range(machine_routes.size()):
		var route: Array = machine_routes[machine_index]
		if route.size() < 6:
			_fail("Each construction machine must have a complete gate-entry and rear-service route.")
			return
		for route_index in range(2, route.size()):
			var route_position: Vector3 = route[route_index]
			var route_inside_distance := (Vector3(worker_gate_position) - route_position).dot(worker_outward)
			if route_inside_distance <= 0.5:
				_fail("Construction machines must remain inside the plot after passing through the gate.")
				return

	manager.call("update_game_date", 1577836800.0 + 12.5 * 86400.0)
	var progress_snapshot: Dictionary = manager.call("get_construction_snapshot")
	if not is_equal_approx(float(progress_snapshot.get("progress", 0.0)), 0.5):
		_fail("Security Building construction must advance from game time independently of worker actions.")
		return
	if str(excavator.get_meta("security_building_machine_role", "")) != "EXCAVATOR & SITE PREPARATION" or str(telehandler.get_meta("security_building_machine_role", "")) != "TELEHANDLER & MATERIAL LIFTING":
		_fail("The two campus machines must have distinct security-building construction assignments.")
		return
	manager.call("_update_machines", 0.34)
	if not bool(excavator.get_meta("security_building_machine", false)) or not bool(telehandler.get_meta("security_building_machine", false)):
		_fail("Both existing campus machines must be assigned to the security-building site.")
		return

	print("SECURITY_BUILDING_CONSTRUCTION_SMOKE_TEST: PASS | 10_independent_stand_walk_workers=verified | no_worker_tools_or_material_actions=verified | automatic_time_based_build_progress=verified | two_machines=verified | walk_in_building=verified")
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	print("SECURITY_BUILDING_CONSTRUCTION_SMOKE_TEST: FAIL: " + message)
	quit(1)
