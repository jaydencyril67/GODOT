extends Node3D

const ArchitecturalGlassLibrary = preload("res://scripts/world/architectural_glass_library.gd")
## Builds a complete walk-in security building on the selected plot.
## The shared 10-person construction crew and two campus machines are reserved
## for this project until the authoritative career clock completes it.

const BuildingAssetsScript = preload("res://scripts/world/security_building_assets.gd")
const RealisticHumanScene: PackedScene = preload("res://scenes/realistic_human_character.tscn")
const FenceWorkerActorScript = preload("res://scripts/world/fence_worker_actor.gd")
const FenceWorkerProfilesScript = preload("res://scripts/world/fence_worker_profiles.gd")

const EXPECTED_WORKER_COUNT := 10
const MACHINE_COUNT := 2
const MACHINE_WORK_SHARE := 0.68
const SECTION_COLUMN_CENTERS := [-300.0, -100.0, 100.0, 300.0]
const SECTION_ROW_CENTERS := [225.0, 75.0, -75.0, -225.0]
const SECTION_HALF_WIDTH := 94.0
const SECTION_HALF_DEPTH := 69.0
const SECTION_GATE_WIDTH := 8.0
const SITE_FRONT_PROJECTION := 1.76
const SITE_VISIBLE_CLEARANCE := 0.65
const WORKER_SITE_STANDOFF := 2.7
const MACHINE_SITE_SIDE_STANDOFF := 1.5
const MACHINE_REAR_STANDOFF := 5.5

const WORK_ROLES := [
	"SITE SUPERVISOR",
	"SETTING OUT & SURVEY",
	"FOUNDATION CREW",
	"CONCRETE FINISHER",
	"STRUCTURAL FRAME",
	"MASONRY & PARTITIONS",
	"GLAZING TECHNICIAN",
	"ELECTRICAL INSTALLER",
	"INTERIOR FIT-OUT",
	"QUALITY & SAFETY INSPECTOR"
]

var _sections_root: Node3D
var _machinery_root: Node3D
var _building_root: Node3D
var _worksite_root: Node3D
var _owned_buildings: Dictionary = {}
var _pending: Dictionary = {}
var _game_date_unix := 1577836800.0
var _clock_paused := false
var _active_plot_id := ""
var _active_design_id := ""
var _active_building: Node3D
var _worker_loader: Node3D
var _worker_profiles: Array[Dictionary] = []
var _workers: Array[CharacterBody3D] = []
var _workers_loading := false
var _workers_failed := false
var _machines: Array[Node3D] = []
var _machine_routes: Array = [[], []]
var _machine_route_lengths: Array[float] = [0.0, 0.0]
var _machine_animation_players: Array[AnimationPlayer] = []


func initialize(
	sections_root: Node3D,
	machinery_root: Node3D,
	owned_buildings: Dictionary,
	pending_building: Dictionary,
	game_date_unix: float
) -> void:
	name = "Security_Building_Construction_Manager"
	_sections_root = sections_root
	_machinery_root = machinery_root
	set_meta("manager_version", "walk_in_security_building_construction_v2_fence_adjacent_layout")
	set_meta("expected_worker_count", EXPECTED_WORKER_COUNT)
	set_meta("machine_count", MACHINE_COUNT)
	set_meta("worker_count", 0)
	set_meta("worker_roles", WORK_ROLES.duplicate())
	set_meta("construction_stages", ["site_preparation", "foundation", "structure", "roofing", "finishing", "inspection_and_handover"])
	set_meta("construction_schedule_source", "authoritative_game_date_unix")
	set_meta("building_access_model", "first_person_walk_in_real_floor_collision_walls_open_doorway")
	set_meta("machine_assignment", "excavator_and_telehandler_on_separate_building_site_lanes")
	_cache_machines()
	configure_state(owned_buildings, pending_building, game_date_unix)


func configure_state(owned_buildings: Dictionary, pending_building: Dictionary, game_date_unix: float) -> void:
	var same_project := (
		owned_buildings == _owned_buildings
		and not pending_building.is_empty()
		and not _pending.is_empty()
		and str(pending_building.get("plot_id", "")) == str(_pending.get("plot_id", ""))
		and str(pending_building.get("design_id", "")) == str(_pending.get("design_id", ""))
		and is_equal_approx(
			float(pending_building.get("started_at_game_date_unix", -1.0)),
			float(_pending.get("started_at_game_date_unix", -2.0))
		)
	)
	_game_date_unix = game_date_unix
	if same_project:
		_pending = pending_building.duplicate(true)
		update_game_date(game_date_unix)
		return

	var previous_security_project_active := not _pending.is_empty()
	_clear_workers()
	# The two campus machines are shared with fences, ground and entrance gates.
	# An idle Security manager must never pause or re-label another system's job.
	if previous_security_project_active:
		_set_machinery_state(false, "parked_idle")
		_park_machines(str(_pending.get("plot_id", _active_plot_id)))
	_owned_buildings = owned_buildings.duplicate(true)
	_pending = pending_building.duplicate(true)
	_active_plot_id = str(_pending.get("plot_id", "")) if not _pending.is_empty() else ""
	_active_design_id = str(_pending.get("design_id", "")) if not _pending.is_empty() else ""
	_rebuild_building_models()
	if not _pending.is_empty():
		if BuildingAssetsScript.get_design(_active_design_id).is_empty() or not _active_plot_id.begins_with("LAND-"):
			push_warning("[SecurityBuilding] Ignoring invalid pending security building data.")
			_pending.clear()
			_active_plot_id = ""
			_active_design_id = ""
		else:
			_build_machine_routes()
			_build_worksite_set()
			_begin_worker_loading()
	update_game_date(game_date_unix)
	_update_metadata()


func set_clock_paused(should_pause: bool) -> void:
	_clock_paused = should_pause
	set_meta("clock_paused", _clock_paused)
	if _pending.is_empty():
		return
	for worker in _workers:
		if is_instance_valid(worker):
			worker.call("set_work_enabled", not _clock_paused)
	var machine_progress := _get_progress_ratio()
	var machines_active := not _clock_paused and machine_progress < MACHINE_WORK_SHARE
	_set_machinery_state(machines_active, "building_site_work" if machines_active else ("clock_paused" if _clock_paused else "building_site_standby"))


func update_game_date(game_date_unix: float) -> void:
	_game_date_unix = game_date_unix
	if _pending.is_empty():
		return
	var progress := _get_progress_ratio()
	var duration_days := maxf(float(_pending.get("duration_days", 1.0)), 1.0)
	var start_date := float(_pending.get("started_at_game_date_unix", game_date_unix))
	var elapsed_days := minf(maxf((game_date_unix - start_date) / 86400.0, 0.0), duration_days)
	var remaining_days := maxf(duration_days - elapsed_days, 0.0)
	var phase: String = BuildingAssetsScript.get_phase_for_progress(progress)
	_pending["construction_phase"] = phase
	_pending["construction_progress_percent"] = roundi(progress * 100.0)
	_pending["construction_days_elapsed"] = elapsed_days
	_pending["construction_days_remaining"] = remaining_days
	_pending["completes_at_game_date_unix"] = start_date + duration_days * 86400.0
	if is_instance_valid(_active_building):
		BuildingAssetsScript.apply_construction_progress(_active_building, progress)
	_update_machines(progress)
	for worker in _workers:
		if is_instance_valid(worker):
			worker.call("set_work_enabled", not _clock_paused)
	var machines_active := not _clock_paused and progress < MACHINE_WORK_SHARE
	_set_machinery_state(machines_active, "building_site_work" if machines_active else ("clock_paused" if _clock_paused else "building_site_standby"))
	set_meta("construction_progress", progress)
	set_meta("construction_progress_percent", roundi(progress * 100.0))
	set_meta("construction_days_remaining", remaining_days)
	set_meta("construction_phase", phase)
	set_meta("machines_progress", clampf(progress / MACHINE_WORK_SHARE, 0.0, 1.0))
	_update_metadata()


func get_construction_snapshot() -> Dictionary:
	return {
		"plot_id": _active_plot_id,
		"design_id": _active_design_id,
		"phase": str(get_meta("construction_phase", "idle")),
		"progress": _get_progress_ratio(),
		"progress_percent": roundi(_get_progress_ratio() * 100.0),
		"days_remaining": maxf(float(_pending.get("construction_days_remaining", 0.0)), 0.0),
		"worker_count": _workers.size(),
		"expected_worker_count": EXPECTED_WORKER_COUNT,
		"workers_loading": _workers_loading,
		"workers_failed": _workers_failed,
		"machine_count": MACHINE_COUNT,
		"machines_active": not _clock_paused and not _pending.is_empty() and _get_progress_ratio() < MACHINE_WORK_SHARE,
		"machine_routes_valid": _machine_routes[0].size() >= 3 and _machine_routes[1].size() >= 3,
		"building_is_walk_in": true
	}


func get_expected_worker_count() -> int:
	return EXPECTED_WORKER_COUNT


func get_machine_count() -> int:
	return MACHINE_COUNT


func get_nearby_interactive_door(player_position: Vector3, max_distance: float = 3.6) -> Node3D:
	if not is_instance_valid(_building_root):
		return null
	var closest_hinge: Node3D = null
	var closest_distance := maxf(max_distance, 0.0)
	for building_value in _building_root.get_children():
		var building := building_value as Node3D
		if not is_instance_valid(building):
			continue
		if str(building.get_meta("security_building_design_id", "")) != "standard_security_post":
			continue
		if float(building.get_meta("construction_progress", 0.0)) < 1.0:
			continue
		if str(building.get_meta("construction_state", "")) != "completed":
			continue
		var hinge_path: NodePath = building.get_meta("interactive_door_node_path", NodePath("Stage_Finishing/DoorHinge"))
		var hinge := building.get_node_or_null(hinge_path) as Node3D
		if not is_instance_valid(hinge):
			continue
		var door_centre := hinge.to_global(Vector3(0.48, 1.06, 0.0))
		var distance := Vector2(player_position.x - door_centre.x, player_position.z - door_centre.z).length()
		if distance <= closest_distance:
			closest_distance = distance
			closest_hinge = hinge
	return closest_hinge


func toggle_nearby_door(player_position: Vector3, max_distance: float = 3.6) -> bool:
	var hinge := get_nearby_interactive_door(player_position, max_distance)
	if not is_instance_valid(hinge) or bool(hinge.get_meta("door_animating", false)):
		return false
	var should_open := not bool(hinge.get_meta("door_open", false))
	var target_angle := float(hinge.get_meta("door_open_angle_radians", -PI * 0.5)) if should_open else float(hinge.get_meta("door_closed_angle_radians", 0.0))
	hinge.set_meta("door_open", should_open)
	hinge.set_meta("door_animating", true)
	var animation_seconds := maxf(float(hinge.get_meta("door_animation_seconds", 0.32)), 0.1)
	var tween := create_tween()
	tween.tween_property(hinge, "rotation:y", target_angle, animation_seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func() -> void:
		if is_instance_valid(hinge):
			hinge.set_meta("door_animating", false)
	)
	set_meta("last_interactive_door_action", "open" if should_open else "close")
	return true


func _rebuild_building_models() -> void:
	if is_instance_valid(_building_root):
		remove_child(_building_root)
		_building_root.queue_free()
	_active_building = null
	_machine_routes = [[], []]
	_building_root = Node3D.new()
	_building_root.name = "Security_Buildings"
	_building_root.set_meta("building_count", _owned_buildings.size() + (1 if not _pending.is_empty() else 0))
	add_child(_building_root)
	for plot_id_value in _owned_buildings.keys():
		var plot_id := str(plot_id_value)
		var design_id := str(_owned_buildings[plot_id_value])
		_add_building_model(plot_id, design_id, 1.0, false)
	if not _pending.is_empty():
		var duration_days := maxf(float(_pending.get("duration_days", 1.0)), 1.0)
		var start_date := float(_pending.get("started_at_game_date_unix", _game_date_unix))
		var progress := clampf((_game_date_unix - start_date) / (duration_days * 86400.0), 0.0, 1.0)
		_active_building = _add_building_model(_active_plot_id, _active_design_id, progress, true)


func _add_building_model(plot_id: String, design_id: String, progress: float, under_construction: bool) -> Node3D:
	var design: Dictionary = BuildingAssetsScript.get_design(design_id)
	if design.is_empty():
		return null
	var placement := _get_building_placement(plot_id, design)
	var frame := _get_plot_entrance_transform(plot_id)
	var section_index := int(frame.get("section_index", 0))
	var outward: Vector3 = frame.get("outward", Vector3.RIGHT)
	var building_spawn_position: Vector3 = placement["position"]
	var model: Node3D = BuildingAssetsScript.create_building_model(design_id, progress, under_construction)
	if not is_instance_valid(model):
		return null
	model.name = "SecurityBuilding_%s_%s" % [plot_id, design_id]
	model.position = building_spawn_position
	model.rotation.y = atan2(-outward.x, -outward.z)
	model.set_meta("plot_id", plot_id)
	model.set_meta("section_index", section_index)
	model.set_meta("gate_adjacent_security_site", true)
	model.set_meta("security_building_position", building_spawn_position)
	model.set_meta("security_building_facing", "toward_plot_gate")
	model.set_meta("security_building_placement_profile", "inside_plot_next_to_gate_with_independent_fence_gap")
	model.set_meta("security_building_fence_gap_metres", float(placement["fence_clearance_metres"]))
	model.set_meta("security_building_gate_side_gap_metres", float(placement["gate_clearance_metres"]))
	model.set_meta("security_building_fence_normal_offset_metres", float(placement["fence_normal_offset_metres"]))
	model.set_meta("security_building_gate_side_offset_metres", float(placement["gate_side_offset_metres"]))
	model.set_meta("is_walkable_from_campus", true)
	_building_root.add_child(model)
	return model


func _get_plot_entrance_transform(plot_id: String) -> Dictionary:
	var section_number := int(plot_id.get_slice("-", 1)) if plot_id.begins_with("LAND-") else 1
	var section_index := clampi(section_number - 1, 0, 15)
	var column_index := section_index % 4
	var row_index := floori(float(section_index) / 4.0)
	var centre := Vector3(SECTION_COLUMN_CENTERS[column_index], 0.0, SECTION_ROW_CENTERS[row_index])
	var side := "east" if column_index < 3 else "west"
	var outward := Vector3.RIGHT if side == "east" else Vector3.LEFT
	var tangent := Vector3.BACK if side == "east" else Vector3.FORWARD
	return {
		"centre": centre,
		"position": centre + outward * SECTION_HALF_WIDTH,
		"outward": outward,
		"tangent": tangent,
		"section_index": section_index,
		"side": side
	}


func _get_building_placement(plot_id: String, design: Dictionary) -> Dictionary:
	var frame := _get_plot_entrance_transform(plot_id)
	var outward: Vector3 = frame["outward"]
	var tangent: Vector3 = frame["tangent"]
	var gate_position: Vector3 = frame["position"]
	var width := maxf(float(design.get("width", 8.0)), 1.0)
	var depth := maxf(float(design.get("depth", 7.0)), 1.0)
	# The authored front canopy and temporary survey markers are the closest
	# parts to the fence. Keep a visible 0.65 m gap after those projections.
	var fence_normal_offset := depth * 0.5 + SITE_FRONT_PROJECTION + SITE_VISIBLE_CLEARANCE
	# Keep the building immediately beside the gate opening. Temporary
	# equipment is deliberately assigned to the rear and far side instead.
	var gate_side_offset := SECTION_GATE_WIDTH * 0.5 + width * 0.5 + SITE_VISIBLE_CLEARANCE
	var building_position := gate_position - outward * fence_normal_offset + tangent * gate_side_offset
	return {
		"position": building_position,
		"fence_normal_offset_metres": fence_normal_offset,
		"gate_side_offset_metres": gate_side_offset,
		"fence_clearance_metres": fence_normal_offset - depth * 0.5 - SITE_FRONT_PROJECTION,
		"gate_clearance_metres": gate_side_offset - width * 0.5 - SECTION_GATE_WIDTH * 0.5
	}


func _get_worker_site_layout(
	worker_index: int,
	width: float,
	depth: float,
	building_position: Vector3,
	outward: Vector3,
	tangent: Vector3
) -> Dictionary:
	var safe_index := clampi(worker_index, 0, EXPECTED_WORKER_COUNT - 1)
	if safe_index < 5:
		var column := safe_index
		var local_x := (float(column) - 2.0) * minf(width * 0.26, 3.0)
		var station := building_position - outward * (depth * 0.5 + WORKER_SITE_STANDOFF) + tangent * local_x
		var target := building_position - outward * (depth * 0.5 - 0.16) + tangent * (local_x * 0.45) + Vector3.UP * 1.25
		return {
			"station": station,
			"target": target,
			"zone": "rear_service_side"
		}
	var side_index := safe_index - 5
	var local_z := (float(side_index) - 2.0) * depth * 0.17
	var side_station := building_position + tangent * (width * 0.5 + WORKER_SITE_STANDOFF) - outward * local_z
	var side_target := building_position + tangent * (width * 0.5 - 0.16) - outward * (local_z * 0.45) + Vector3.UP * 1.25
	return {
		"station": side_station,
		"target": side_target,
		"zone": "far_side_service_lane"
	}


func _begin_worker_loading() -> void:
	_worker_profiles = FenceWorkerProfilesScript.get_profiles()
	if _worker_profiles.size() != EXPECTED_WORKER_COUNT:
		_workers_failed = true
		set_meta("worker_asset_status", "worker_profiles_unavailable")
		push_warning("[SecurityBuilding] The shared ten-worker profile set is incomplete.")
		return
	_worker_loader = RealisticHumanScene.instantiate() as Node3D
	if not is_instance_valid(_worker_loader):
		_workers_failed = true
		set_meta("worker_asset_status", "worker_asset_loader_unavailable")
		push_warning("[SecurityBuilding] The realistic construction-worker loader could not be created.")
		return
	_worker_loader.name = "Shared_Security_Building_Worker_Loader"
	_worker_loader.set("start_on_ready", false)
	_worker_loader.connect("load_completed", Callable(self, "_on_workers_loaded"))
	_worker_loader.connect("load_failed", Callable(self, "_on_workers_failed"))
	_worker_loader.connect("status_changed", Callable(self, "_on_worker_asset_status"))
	add_child(_worker_loader)
	_workers_loading = true
	set_meta("worker_asset_status", "loading_ten_realistic_construction_workers")
	_worker_loader.call("begin_loading")


func _on_worker_asset_status(message: String) -> void:
	set_meta("worker_asset_status_message", message)


func _on_workers_failed(message: String) -> void:
	_workers_loading = false
	_workers_failed = true
	set_meta("worker_asset_status", "asset_download_failed")
	set_meta("worker_asset_error", message)
	push_warning("[SecurityBuilding] Construction worker assets failed: " + message)


func _on_workers_loaded() -> void:
	if not is_instance_valid(_worker_loader):
		_workers_loading = false
		_workers_failed = true
		return
	if _pending.is_empty():
		_workers_loading = false
		_worker_loader.queue_free()
		_worker_loader = null
		set_meta("worker_asset_status", "loaded_after_building_completed")
		return
	var loader := _worker_loader
	for worker_index in range(EXPECTED_WORKER_COUNT):
		var profile: Dictionary = _worker_profiles[worker_index].duplicate(true)
		profile["node_name"] = "SecurityConstructionWorker_%02d" % (worker_index + 1)
		profile["label"] = WORK_ROLES[worker_index]
		var human_model := loader.call("create_variant", profile) as Node3D
		if not is_instance_valid(human_model):
			continue
		var worker := FenceWorkerActorScript.new() as CharacterBody3D
		if not is_instance_valid(worker):
			human_model.queue_free()
			continue
		worker.call("initialize", human_model, profile, worker_index, self)
		worker.name = "SecurityConstructionWorker_%02d" % (worker_index + 1)
		worker.remove_from_group("campus_fence_workers")
		worker.add_to_group("campus_gate_workers")
		worker.add_to_group("security_building_construction_workers")
		worker.set_meta("construction_assignment", WORK_ROLES[worker_index])
		worker.set_meta("construction_work_cycle", "independent_random_stand_walk")
		worker.set_meta("worker_can_perform_security_building_work", false)
		worker.set_meta("worker_can_use_tools", false)
		worker.set_meta("worker_can_carry_materials", false)
		worker.set_meta("worker_uses_bend_work_pose", false)
		worker.set_meta("worker_uses_squat_work_pose", false)
		worker.collision_mask = 1 | 4
		add_child(worker)
		_workers.append(worker)
	_workers_loading = false
	_worker_loader.queue_free()
	_worker_loader = null
	set_meta("worker_count", _workers.size())
	set_meta("worker_asset_status", "ready" if _workers.size() == EXPECTED_WORKER_COUNT else "partial")
	_assign_workers_to_site()
	update_game_date(_game_date_unix)
	if _workers.size() != EXPECTED_WORKER_COUNT:
		push_warning("[SecurityBuilding] Only %d of %d construction workers could be created." % [_workers.size(), EXPECTED_WORKER_COUNT])


func _assign_workers_to_site() -> void:
	if _workers.is_empty() or _pending.is_empty() or not is_instance_valid(_active_building):
		return
	var design: Dictionary = BuildingAssetsScript.get_design(_active_design_id)
	var width := float(design.get("width", 8.0))
	var depth := float(design.get("depth", 7.0))
	var frame := _get_plot_entrance_transform(_active_plot_id)
	var outward: Vector3 = frame["outward"]
	var tangent: Vector3 = frame["tangent"]
	var building_position: Vector3 = _active_building.global_position
	var role_equipment := [
		"SurveyTripod",
		"RebarAndFoundationBars",
		"ConcreteBlockPallet",
		"CementAndAggregateBags",
		"TimberFormworkStack",
		"SteelScaffoldFrames",
		"GlazingTransportRack",
		"ElectricalCableReels",
		"InteriorFitoutWorkbench",
		"FinalInspectionTripod"
	]
	for worker_index in range(_workers.size()):
		var layout := _get_worker_site_layout(worker_index, width, depth, building_position, outward, tangent)
		var station: Vector3 = layout["station"]
		var target: Vector3 = layout["target"]
		var inward := (building_position - station).normalized()
		var standby := station - inward * 1.35
		var work := station + inward * 0.15
		var worker := _workers[worker_index]
		var supply_station: Node3D = null
		if is_instance_valid(_worksite_root):
			supply_station = _worksite_root.get_node_or_null(role_equipment[worker_index]) as Node3D
		worker.global_position = standby
		worker.reset_physics_interpolation()
		worker.call(
			"set_security_building_work_cycle",
			work,
			standby,
			target,
			WORK_ROLES[worker_index],
			0.35 + float(worker_index) * 0.29,
			supply_station,
			_active_building,
			target,
			worker_index
		)
		worker.call("set_work_enabled", not _clock_paused)
		worker.set_meta("construction_work_role", WORK_ROLES[worker_index])
		worker.set_meta("construction_assignment", WORK_ROLES[worker_index])
		worker.set_meta("assigned_building_plot_id", _active_plot_id)
		worker.set_meta("construction_supply_station", role_equipment[worker_index])
		worker.set_meta("security_building_work_zone", str(layout["zone"]))
	set_meta("worker_assignments", WORK_ROLES.duplicate())
	set_meta("worker_work_pattern", "ten_independent_walk_stand_roamers_on_rear_and_far_sides_clear_of_gate_frontage")
	set_meta("worker_tool_and_material_interaction_enabled", false)
	set_meta("worker_count", _workers.size())


func _build_machine_routes() -> void:
	_cache_machines()
	_machine_routes = [[], []]
	_machine_route_lengths = [0.0, 0.0]
	if _machines.size() != MACHINE_COUNT:
		set_meta("machine_routes_valid", false)
		push_warning("[SecurityBuilding] Both shared campus machines are required.")
		return
	var design: Dictionary = BuildingAssetsScript.get_design(_active_design_id)
	var width := float(design.get("width", 8.0))
	var depth := float(design.get("depth", 7.0))
	var frame := _get_plot_entrance_transform(_active_plot_id)
	var outward: Vector3 = frame["outward"]
	var tangent: Vector3 = frame["tangent"]
	var gate_position: Vector3 = frame["position"]
	var placement := _get_building_placement(_active_plot_id, design)
	var building_position: Vector3 = placement["position"]
	var parking_by_section: Dictionary = _machinery_root.get_meta("parking_positions_by_section", {})
	var parking_value: Variant = parking_by_section.get(int(frame["section_index"]), {})
	var parking: Dictionary = parking_value if parking_value is Dictionary else {}
	for machine_index in range(MACHINE_COUNT):
		var machine := _machines[machine_index]
		var parking_key := "excavator" if machine_index == 0 else "telehandler"
		var parked_position: Vector3 = parking.get(parking_key, machine.global_position)
		machine.position = parked_position
		var side_sign := -1.0 if machine_index == 0 else 1.0
		var side_offset := -width * 0.5 - MACHINE_SITE_SIDE_STANDOFF if machine_index == 0 else width * 0.5 + MACHINE_SITE_SIDE_STANDOFF
		var gate_lane_offset := side_sign * 2.25
		var road_approach := gate_position + outward * 4.0 + tangent * gate_lane_offset
		var inside_gate := gate_position - outward * 6.0 + tangent * gate_lane_offset
		# After entering, both machines continue down the clear internal aisle
		# before turning behind the building into separate rear service lanes.
		var deep_entry_lane := gate_position - outward * (depth + 4.5) + tangent * gate_lane_offset
		var rear_position := building_position + tangent * side_offset - outward * (depth * 0.5 + MACHINE_REAR_STANDOFF)
		var work_position := rear_position - outward * 3.0
		var route: Array[Vector3] = [
			machine.global_position,
			road_approach,
			inside_gate,
			deep_entry_lane,
			rear_position,
			work_position
		]
		_machine_routes[machine_index] = route
		var length := 0.0
		for route_index in range(1, route.size()):
			length += route[route_index - 1].distance_to(route[route_index])
		_machine_route_lengths[machine_index] = length
		machine.set_meta("target_plot_id", _active_plot_id)
		machine.set_meta("security_building_machine", true)
		machine.set_meta("security_building_machine_role", "EXCAVATOR & SITE PREPARATION" if machine_index == 0 else "TELEHANDLER & MATERIAL LIFTING")
		machine.set_meta("security_building_route_length_metres", length)
		machine.set_meta("security_building_route_avoids_gate_frontage", true)
		set_meta("machine_%d_route_waypoints" % machine_index, route.size())
	set_meta("machine_routes_valid", _machine_routes[0].size() >= 3 and _machine_routes[1].size() >= 3)
	set_meta("machine_route_separation", "excavator_left_side_telehandler_right_side")
	set_meta("machine_route_access_model", "clear_gate_entry_then_separate_rear_service_lanes_inside_plot")


func _build_worksite_set() -> void:
	if not is_instance_valid(_building_root) or not is_instance_valid(_active_building):
		return
	if is_instance_valid(_worksite_root):
		_worksite_root.queue_free()
	_worksite_root = Node3D.new()
	_worksite_root.name = "SecurityBuilding_ActiveWorksite"
	_worksite_root.set_meta("ten_task_specific_workstations", true)
	_worksite_root.set_meta("site_equipment_visible_during_construction", true)
	_worksite_root.set_meta("worksite_layout_model", "rear_and_far_sides_only_gate_frontage_clear")
	_building_root.add_child(_worksite_root)

	var design: Dictionary = BuildingAssetsScript.get_design(_active_design_id)
	var width := float(design.get("width", 8.0))
	var depth := float(design.get("depth", 7.0))
	var building_position: Vector3 = _active_building.global_position
	var frame := _get_plot_entrance_transform(_active_plot_id)
	var outward: Vector3 = frame["outward"]
	var tangent: Vector3 = frame["tangent"]
	var steel := _worksite_material(Color("#68777C"), 0.74, 0.35)
	var timber := _worksite_material(Color("#976B42"), 0.9)
	var concrete := _worksite_material(Color("#AAA9A2"), 0.94)
	var safety := _worksite_material(Color("#D58A26"), 0.88)
	var dark := _worksite_material(Color("#313A40"), 0.82)
	var glass: Material = ArchitecturalGlassLibrary.create_material()

	var role_equipment := [
		"SurveyTripod",
		"RebarAndFoundationBars",
		"ConcreteBlockPallet",
		"CementAndAggregateBags",
		"TimberFormworkStack",
		"SteelScaffoldFrames",
		"GlazingTransportRack",
		"ElectricalCableReels",
		"InteriorFitoutWorkbench",
		"FinalInspectionTripod"
	]
	for worker_index in range(EXPECTED_WORKER_COUNT):
		var layout := _get_worker_site_layout(worker_index, width, depth, building_position, outward, tangent)
		var station: Vector3 = layout["station"]
		var equipment_position := station + tangent * 1.0 + outward * 0.7
		var equipment := Node3D.new()
		equipment.name = role_equipment[worker_index]
		equipment.position = equipment_position
		equipment.set_meta("assigned_worker_role", WORK_ROLES[worker_index])
		equipment.set_meta("worker_material_source", true)
		equipment.set_meta("assigned_worker_index", worker_index)
		_worksite_root.add_child(equipment)
		_add_pallet(equipment, timber)
		if worker_index == 0 or worker_index == 9:
			_add_tripod(equipment, steel, safety)
		elif worker_index == 1:
			_add_rebar_bundle(equipment, steel)
		elif worker_index == 2:
			_add_block_stack(equipment, concrete)
		elif worker_index == 3:
			_add_material_bags(equipment, concrete, safety)
		elif worker_index == 4:
			_add_formwork_stack(equipment, timber)
		elif worker_index == 5:
			_add_scaffold_frame(equipment, steel)
		elif worker_index == 6:
			_add_glazing_rack(equipment, steel, glass)
		elif worker_index == 7:
			_add_cable_reel(equipment, dark, safety)
		else:
			_add_interior_workbench(equipment, timber, dark)
		for cone_index in range(2):
			_add_worksite_cone(_worksite_root, equipment_position + tangent * (float(cone_index) * 1.0 - 0.5) - outward * 1.0, safety)

	for side_index in range(2):
		var lane_sign := -1.0 if side_index == 0 else 1.0
		for cone_index in range(3):
			var cone_position := building_position + tangent * lane_sign * (width * 0.5 + 5.0) - outward * (depth * 0.5 + 3.0 + float(cone_index) * 5.0)
			_add_worksite_cone(_worksite_root, cone_position, safety)
	var scaffold := Node3D.new()
	scaffold.name = "FacadeFinishingScaffold"
	_worksite_root.add_child(scaffold)
	_add_scaffold_frame(scaffold, steel)
	scaffold.position = building_position + tangent * (width * 0.5 + 2.0) - outward * 1.0
	set_meta("worksite_equipment_count", _worksite_root.get_child_count())
	set_meta("worksite_equipment_roles", role_equipment)


func _add_worksite_box(parent: Node3D, node_name: String, size: Vector3, local_position: Vector3, material: Material) -> void:
	var visual := MeshInstance3D.new()
	visual.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	visual.position = local_position
	visual.material_override = material
	parent.add_child(visual)


func _add_pallet(parent: Node3D, material: Material) -> void:
	_add_worksite_box(parent, "TimberPalletDeck", Vector3(1.15, 0.12, 0.9), Vector3(0.0, 0.14, 0.0), material)
	for x in [-0.43, 0.0, 0.43]:
		_add_worksite_box(parent, "PalletRunner", Vector3(0.12, 0.20, 0.86), Vector3(x, 0.05, 0.0), material)


func _add_tripod(parent: Node3D, steel: Material, safety: Material) -> void:
	for angle in [0.0, TAU / 3.0, TAU * 2.0 / 3.0]:
		var leg := MeshInstance3D.new()
		leg.name = "SurveyTripodLeg"
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.025
		mesh.bottom_radius = 0.045
		mesh.height = 0.95
		leg.mesh = mesh
		leg.position = Vector3(cos(angle) * 0.28, 0.48, sin(angle) * 0.28)
		leg.rotation.z = -cos(angle) * 0.24
		leg.rotation.x = sin(angle) * 0.24
		leg.material_override = steel
		parent.add_child(leg)
	_add_worksite_box(parent, "SurveyInstrument", Vector3(0.26, 0.16, 0.22), Vector3(0.0, 0.94, 0.0), safety)


func _add_rebar_bundle(parent: Node3D, steel: Material) -> void:
	for row in range(4):
		for index in range(4):
			var bar := MeshInstance3D.new()
			bar.name = "FoundationRebar"
			var mesh := CylinderMesh.new()
			mesh.top_radius = 0.035
			mesh.bottom_radius = 0.035
			mesh.height = 1.4
			bar.mesh = mesh
			bar.rotation.z = PI * 0.5
			bar.position = Vector3((float(index) - 1.5) * 0.11, 0.24 + float(row) * 0.11, 0.0)
			bar.material_override = steel
			parent.add_child(bar)


func _add_block_stack(parent: Node3D, material: Material) -> void:
	for row in range(3):
		for index in range(3 - row % 2):
			_add_worksite_box(parent, "MasonryBlock", Vector3(0.52, 0.24, 0.36), Vector3((float(index) - 1.0) * 0.54, 0.28 + float(row) * 0.25, float(row % 2) * 0.04), material)


func _add_material_bags(parent: Node3D, material: Material, accent: Material) -> void:
	for index in range(4):
		var bag := MeshInstance3D.new()
		bag.name = "CementBag"
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.55, 0.22, 0.38)
		bag.mesh = mesh
		bag.position = Vector3((float(index % 2) - 0.5) * 0.58, 0.28 + float(floori(float(index) / 2.0)) * 0.24, 0.0)
		bag.material_override = material if index % 2 == 0 else accent
		parent.add_child(bag)


func _add_formwork_stack(parent: Node3D, material: Material) -> void:
	for index in range(4):
		_add_worksite_box(parent, "TimberFormworkPanel", Vector3(1.15, 0.08, 0.48), Vector3(0.0, 0.28 + float(index) * 0.10, 0.0), material)


func _add_scaffold_frame(parent: Node3D, material: Material) -> void:
	for x in [-1.0, 1.0]:
		for z in [-0.45, 0.45]:
			var post := MeshInstance3D.new()
			post.name = "ScaffoldStandard"
			var mesh := CylinderMesh.new()
			mesh.top_radius = 0.035
			mesh.bottom_radius = 0.035
			mesh.height = 3.0
			post.mesh = mesh
			post.position = Vector3(x, 1.5, z)
			post.material_override = material
			parent.add_child(post)
	for y in [0.7, 1.6, 2.5]:
		_add_worksite_box(parent, "ScaffoldLedger", Vector3(2.0, 0.07, 0.07), Vector3(0.0, y, -0.45), material)
		_add_worksite_box(parent, "ScaffoldLedger", Vector3(2.0, 0.07, 0.07), Vector3(0.0, y, 0.45), material)


func _add_glazing_rack(parent: Node3D, steel: Material, glass: Material) -> void:
	_add_worksite_box(parent, "GlassTransportRackBase", Vector3(1.25, 0.18, 0.85), Vector3(0.0, 0.16, 0.0), steel)
	for index in range(3):
		var pane := MeshInstance3D.new()
		pane.name = "GlazingPaneOnRack"
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.055, 1.4, 0.62)
		pane.mesh = mesh
		pane.position = Vector3((float(index) - 1.0) * 0.10, 0.91, 0.0)
		pane.rotation.z = -0.14
		pane.material_override = glass
		parent.add_child(pane)


func _add_cable_reel(parent: Node3D, dark: Material, accent: Material) -> void:
	for side in [-1.0, 1.0]:
		var flange := MeshInstance3D.new()
		flange.name = "ElectricalCableReelFlange"
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.46
		mesh.bottom_radius = 0.46
		mesh.height = 0.12
		flange.mesh = mesh
		flange.rotation.z = PI * 0.5
		flange.position = Vector3(side * 0.42, 0.62, 0.0)
		flange.material_override = accent
		parent.add_child(flange)
	_add_worksite_box(parent, "CableReelCore", Vector3(0.78, 0.12, 0.12), Vector3(0.0, 0.62, 0.0), dark)


func _add_interior_workbench(parent: Node3D, timber: Material, dark: Material) -> void:
	_add_worksite_box(parent, "FitoutWorkbenchTop", Vector3(1.5, 0.12, 0.75), Vector3(0.0, 0.78, 0.0), timber)
	for x in [-0.62, 0.62]:
		_add_worksite_box(parent, "FitoutWorkbenchLeg", Vector3(0.10, 0.74, 0.10), Vector3(x, 0.37, 0.0), dark)
	_add_worksite_box(parent, "Toolbox", Vector3(0.72, 0.36, 0.42), Vector3(0.0, 1.02, -0.08), dark)


func _add_worksite_cone(parent: Node3D, spawn_position: Vector3, material: Material) -> void:
	var cone := MeshInstance3D.new()
	cone.name = "ConstructionSafetyCone"
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.055
	mesh.bottom_radius = 0.20
	mesh.height = 0.52
	cone.mesh = mesh
	cone.position = spawn_position + Vector3.UP * 0.26
	cone.material_override = material
	parent.add_child(cone)


func _worksite_material(color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


func _cache_machines() -> void:
	_machines.clear()
	_machine_animation_players.clear()
	if not is_instance_valid(_machinery_root):
		return
	for machine_name in ["Parked_Tracked_Excavator", "Parked_Telehandler"]:
		var machine := _machinery_root.get_node_or_null(machine_name) as Node3D
		if is_instance_valid(machine):
			_machines.append(machine)
			var animation_player: AnimationPlayer = null
			var candidates := machine.find_children("*", "AnimationPlayer", true, false)
			if not candidates.is_empty():
				animation_player = candidates[0] as AnimationPlayer
			_machine_animation_players.append(animation_player)


func _update_machines(progress: float) -> void:
	if _machines.size() != MACHINE_COUNT:
		return
	var drive_progress := clampf(progress / MACHINE_WORK_SHARE, 0.0, 1.0)
	for machine_index in range(MACHINE_COUNT):
		var route: Array = _machine_routes[machine_index]
		if route.size() < 2:
			continue
		var distance := _machine_route_lengths[machine_index] * drive_progress
		var pose := _get_route_pose(route, distance, _machine_route_lengths[machine_index])
		var machine := _machines[machine_index]
		machine.global_position = pose["position"]
		var direction: Vector3 = pose["direction"]
		if direction.length_squared() > 0.001:
			machine.global_rotation.y = atan2(-direction.x, -direction.z) + float(machine.get_meta("route_yaw_offset", 0.0))
		machine.set_meta("security_building_route_progress", drive_progress)
		machine.set_meta("security_building_speed_metres_per_second", _machine_route_lengths[machine_index] / maxf(float(_pending.get("duration_days", 1.0)) * 3.0 * MACHINE_WORK_SHARE, 0.001))
		machine.set_meta("construction_state", "security_building_site_work" if progress < MACHINE_WORK_SHARE else "security_building_site_complete")
		machine.set_meta("work_enabled", not _clock_paused and progress < MACHINE_WORK_SHARE)


func _get_route_pose(route: Array, distance: float, route_length: float) -> Dictionary:
	var remaining := clampf(distance, 0.0, route_length)
	for route_index in range(1, route.size()):
		var start: Vector3 = route[route_index - 1]
		var finish: Vector3 = route[route_index]
		var leg := finish - start
		var leg_length := leg.length()
		if leg_length <= 0.001:
			continue
		if remaining <= leg_length or route_index == route.size() - 1:
			var direction := leg / leg_length
			return {"position": start + direction * minf(remaining, leg_length), "direction": direction}
		remaining -= leg_length
	return {"position": route.back(), "direction": Vector3.FORWARD}


func _set_machinery_state(enabled: bool, state: String) -> void:
	if is_instance_valid(_machinery_root):
		_machinery_root.set_meta("work_enabled", enabled)
		_machinery_root.set_meta("machinery_state", state)
	for index in range(_machines.size()):
		var machine := _machines[index]
		if not is_instance_valid(machine):
			continue
		machine.set_meta("work_enabled", enabled)
		var machine_state := "idle_parked" if not enabled and state == "parked_idle" else (state if enabled else "security_building_" + state)
		machine.set_meta("construction_state", machine_state)
		machine.set_meta("animation_playback_enabled", enabled)
		if index < _machine_animation_players.size():
			var player := _machine_animation_players[index]
			if is_instance_valid(player):
				var clips := player.get_animation_list()
				if enabled and not clips.is_empty():
					player.set_process(true)
					player.set_physics_process(true)
					if not player.is_playing():
						player.play(clips[0])
				elif not enabled:
					player.stop()
					player.set_process(false)
					player.set_physics_process(false)


func _park_machines(plot_id: String) -> void:
	if not is_instance_valid(_machinery_root):
		return
	var section_number := int(plot_id.get_slice("-", 1)) if plot_id.begins_with("LAND-") else 1
	var plot_index := clampi(section_number - 1, 0, 15)
	var parking_by_section: Dictionary = _machinery_root.get_meta("parking_positions_by_section", {})
	var parking_value: Variant = parking_by_section.get(plot_index, {})
	var parking: Dictionary = parking_value if parking_value is Dictionary else {}
	for index in range(_machines.size()):
		var key := "excavator" if index == 0 else "telehandler"
		var machine := _machines[index]
		if is_instance_valid(machine):
			machine.position = parking.get(key, machine.position)
			machine.set_meta("work_enabled", false)
			machine.set_meta("construction_state", "idle_parked")


func _get_progress_ratio() -> float:
	if _pending.is_empty():
		return 0.0
	var duration_days := maxf(float(_pending.get("duration_days", 1.0)), 1.0)
	var start_date := float(_pending.get("started_at_game_date_unix", _game_date_unix))
	return clampf((_game_date_unix - start_date) / (duration_days * 86400.0), 0.0, 1.0)


func _clear_workers() -> void:
	for worker in _workers:
		if is_instance_valid(worker):
			worker.queue_free()
	_workers.clear()
	if is_instance_valid(_worker_loader):
		_worker_loader.queue_free()
	_worker_loader = null
	_workers_loading = false
	set_meta("worker_count", 0)


func _update_metadata() -> void:
	set_meta("active_plot_id", _active_plot_id)
	set_meta("active_design_id", _active_design_id)
	set_meta("worker_count", _workers.size())
	set_meta("workers_loading", _workers_loading)
	set_meta("workers_failed", _workers_failed)
	set_meta("machine_count", MACHINE_COUNT)
	set_meta("pending_project_active", not _pending.is_empty())
	set_meta("owned_building_count", _owned_buildings.size())
