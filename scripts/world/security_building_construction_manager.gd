extends Node3D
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
	set_meta("manager_version", "walk_in_security_building_construction_v1")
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

	_clear_workers()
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
			_begin_worker_loading()
	update_game_date(game_date_unix)
	_update_metadata()


func set_clock_paused(should_pause: bool) -> void:
	_clock_paused = should_pause
	for worker in _workers:
		if is_instance_valid(worker):
			worker.call("set_work_enabled", not _clock_paused and not _pending.is_empty())
	var machine_progress := _get_progress_ratio()
	var machines_active := not _clock_paused and not _pending.is_empty() and machine_progress < MACHINE_WORK_SHARE
	_set_machinery_state(machines_active, "building_site_work" if machines_active else ("clock_paused" if _clock_paused else "building_site_standby"))
	set_meta("clock_paused", _clock_paused)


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
			worker.call("set_work_enabled", not _clock_paused and not _pending.is_empty())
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
	var frame := _get_plot_entrance_transform(plot_id)
	var section_index := int(frame.get("section_index", 0))
	var centre: Vector3 = frame.get("centre", Vector3.ZERO)
	var outward: Vector3 = frame.get("outward", Vector3.RIGHT)
	var tangent: Vector3 = frame.get("tangent", Vector3.BACK)
	var building_spawn_position: Vector3 = frame["position"] - outward * 18.0 + tangent * 11.0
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
		worker.set_meta("construction_work_cycle", "walk_to_workstation_squat_perform_task_stand_inspect_walk_back")
		worker.set_meta("worker_can_perform_security_building_work", true)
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
	for worker_index in range(_workers.size()):
		var row := floori(float(worker_index) / 5.0)
		var column := worker_index % 5
		var x := (float(column) - 2.0) * minf(width * 0.26, 3.0)
		var z := -depth * 0.5 - 2.7 if row == 0 else depth * 0.5 + 2.7
		if worker_index >= 8:
			x = -width * 0.5 - 3.0 if worker_index == 8 else width * 0.5 + 3.0
			z = 0.0
		var station := building_position + tangent * x - outward * z
		var inward := (building_position - station).normalized()
		var standby := station - inward * 1.35
		var work := station + inward * 0.15
		var target := building_position + tangent * (x * 0.45) + Vector3.UP * 1.2
		var worker := _workers[worker_index]
		worker.global_position = standby
		worker.reset_physics_interpolation()
		worker.call("set_gate_work_cycle", work, standby, target, 0.35 + float(worker_index) * 0.29)
		worker.call("set_work_enabled", not _clock_paused)
		worker.set_meta("construction_work_role", WORK_ROLES[worker_index])
		worker.set_meta("assigned_building_plot_id", _active_plot_id)
	set_meta("worker_assignments", WORK_ROLES.duplicate())
	set_meta("worker_work_pattern", "ten_individual_workstations_around_one_building")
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
	var building_position: Vector3 = gate_position - outward * 18.0 + tangent * 11.0
	var parking_by_section: Dictionary = _machinery_root.get_meta("parking_positions_by_section", {})
	var parking_value: Variant = parking_by_section.get(int(frame["section_index"]), {})
	var parking: Dictionary = parking_value if parking_value is Dictionary else {}
	for machine_index in range(MACHINE_COUNT):
		var machine := _machines[machine_index]
		var parking_key := "excavator" if machine_index == 0 else "telehandler"
		var parked_position: Vector3 = parking.get(parking_key, machine.global_position)
		machine.position = parked_position
		var side_sign := -1.0 if machine_index == 0 else 1.0
		var side_offset := side_sign * (width * 0.5 + 5.0)
		var gate_lane_offset := side_sign * 2.25
		var road_approach := gate_position + outward * 4.0 + tangent * gate_lane_offset
		var inside_gate := gate_position - outward * 6.0 + tangent * gate_lane_offset
		var front_position: Vector3 = building_position + tangent * side_offset + outward * (depth * 0.5 + 5.5)
		var rear_position: Vector3 = building_position + tangent * side_offset - outward * (depth * 0.5 + 5.5)
		var route: Array[Vector3] = [
			machine.global_position,
			road_approach,
			inside_gate,
			front_position,
			rear_position,
			rear_position + tangent * (-side_sign * 2.0)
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
		set_meta("machine_%d_route_waypoints" % machine_index, route.size())
	set_meta("machine_routes_valid", _machine_routes[0].size() >= 3 and _machine_routes[1].size() >= 3)
	set_meta("machine_route_separation", "excavator_left_side_telehandler_right_side")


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
		machine.set_meta("construction_state", state if enabled else "security_building_" + state)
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
