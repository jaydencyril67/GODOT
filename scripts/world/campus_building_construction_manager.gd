extends Node3D

const AuthoredSceneLoader = preload("res://scripts/core/authored_scene_loader.gd")
## Owns campus construction visuals and installs the reusable production building runtime at completion.

const ConstructionSkeletonEngineScript = preload("res://scripts/world/construction_skeleton_engine.gd")
const ConstructionWorkerProfilesScript = preload("res://scripts/world/construction_skeleton_worker_profiles.gd")
const BUILDING_RUNTIME_SCENE_PATH := "res://scenes/building_runtime.tscn"

const FLOOR_TO_FLOOR_HEIGHT_METRES := 3.8
const PROGRESS_UPDATE_EPSILON := 0.0005

var _campus: Node3D
var _active_construction_roots: Dictionary = {}
var _completed_building_roots: Dictionary = {}
var _last_applied_progress: Dictionary = {}
var _deferred_project_ids: Dictionary = {}


func configure(campus: Node3D) -> void:
	_campus = campus
	set_meta("campus_building_construction_manager", true)
	set_meta("finished_building_mutation_enabled", false)


func sync_projects(projects: Array, current_game_date_unix: float) -> void:
	var live_project_ids: Dictionary = {}
	for project_value in projects:
		if not (project_value is Dictionary):
			continue
		var project: Dictionary = project_value.duplicate(true)
		var project_id := str(project.get("building_id", project.get("payment_id", ""))).strip_edges()
		if project_id.is_empty():
			continue
		var status := str(project.get("status", ""))
		if status != "construction_in_progress" and status != "completed":
			continue
		live_project_ids[project_id] = true
		if _deferred_project_ids.has(project_id) and status != "completed":
			continue
		var progress := _get_project_progress(project, current_game_date_unix)
		if status == "completed" or progress >= 1.0:
			if _ensure_completed_building(project):
				_remove_active_construction(project_id)
		else:
			if _ensure_active_construction(project):
				_apply_progress(project_id, progress)

	for project_id_value in _active_construction_roots.keys():
		var project_id := str(project_id_value)
		if not live_project_ids.has(project_id):
			_remove_active_construction(project_id)
	for project_id_value in _completed_building_roots.keys():
		var project_id := str(project_id_value)
		if not live_project_ids.has(project_id):
			_remove_completed_building(project_id)
	for deferred_id_value in _deferred_project_ids.keys():
		var deferred_id := str(deferred_id_value)
		if not live_project_ids.has(deferred_id):
			_deferred_project_ids.erase(deferred_id)

	set_meta("active_construction_count", _active_construction_roots.size())
	set_meta("deferred_construction_count", _deferred_project_ids.size())
	set_meta("completed_building_count", _completed_building_roots.size())


func defer_project_start(project_id: String) -> void:
	var safe_id := project_id.strip_edges()
	if not safe_id.is_empty():
		_deferred_project_ids[safe_id] = true
	set_meta("deferred_construction_count", _deferred_project_ids.size())


func release_project_start(project_id: String) -> void:
	_deferred_project_ids.erase(project_id.strip_edges())
	set_meta("deferred_construction_count", _deferred_project_ids.size())


func get_active_construction_root(project_id: String) -> Node3D:
	return _active_construction_roots.get(project_id) as Node3D


func get_completed_building_root(project_id: String) -> Node3D:
	return _completed_building_roots.get(project_id) as Node3D


func _get_project_progress(project: Dictionary, current_game_date_unix: float) -> float:
	if str(project.get("status", "")) == "completed":
		return 1.0
	var duration_days := maxf(float(project.get("duration_days", 0.0)), 0.0)
	var started_at := float(project.get("started_at_game_date_unix", current_game_date_unix))
	if duration_days > 0.0:
		var elapsed_days := maxf((current_game_date_unix - started_at) / 86400.0, 0.0)
		return clampf(elapsed_days / duration_days, 0.0, 1.0)
	return clampf(float(project.get("construction_progress_percent", 0.0)) / 100.0, 0.0, 1.0)


func _get_campus_runtime_reference(property_name: String) -> Variant:
	if not is_instance_valid(_campus):
		return null
	for property_info in _campus.get_property_list():
		if str(property_info.get("name", "")) == property_name:
			return _campus.get(property_name)
	return null


func _get_project_suffix(project_id: String) -> String:
	return project_id.replace("-", "_").replace(":", "_").replace("/", "_")


func _get_project_configuration(project: Dictionary) -> Dictionary:
	var value: Variant = project.get("configuration", {})
	return value.duplicate(true) if value is Dictionary else {}


func _get_project_position(project: Dictionary) -> Vector3:
	return Vector3(
		float(project.get("campus_position_x", 0.0)),
		float(project.get("campus_position_y", 0.0)),
		float(project.get("campus_position_z", 0.0))
	)


func _get_project_yaw(project: Dictionary) -> float:
	return float(project.get("orientation_yaw", 0.0))


func _get_project_frame_yaw(project: Dictionary) -> float:
	var corners_value: Variant = project.get("pinned_footprint_corners", [])
	if corners_value is Array and corners_value.size() >= 2:
		var first_value: Variant = corners_value[0]
		var second_value: Variant = corners_value[1]
		if first_value is Dictionary and second_value is Dictionary:
			var width_axis := Vector3(
				float(second_value.get("x", 0.0)) - float(first_value.get("x", 0.0)),
				0.0,
				float(second_value.get("z", 0.0)) - float(first_value.get("z", 0.0))
			)
			if width_axis.length_squared() > 0.001:
				return atan2(-width_axis.z, width_axis.x)
	# Legacy projects did not persist the individual corners.
	return PI * 0.5 - _get_project_yaw(project)


func _get_project_depth_scale(project: Dictionary) -> float:
	var corners_value: Variant = project.get("pinned_footprint_corners", [])
	if corners_value is Array and corners_value.size() >= 3:
		var first_value: Variant = corners_value[0]
		var depth_value: Variant = corners_value[2]
		if first_value is Dictionary and depth_value is Dictionary:
			var depth_axis := Vector3(
				float(depth_value.get("x", 0.0)) - float(first_value.get("x", 0.0)),
				0.0,
				float(depth_value.get("z", 0.0)) - float(first_value.get("z", 0.0))
			)
			if depth_axis.length_squared() > 0.001:
				var expected_local_depth := Vector3(sin(_get_project_frame_yaw(project)), 0.0, cos(_get_project_frame_yaw(project)))
				return -1.0 if expected_local_depth.dot(depth_axis) < 0.0 else 1.0
	return -1.0 if float(project.get("depth_direction_sign", 1.0)) < 0.0 else 1.0


func _ensure_active_construction(project: Dictionary) -> bool:
	var project_id := str(project.get("building_id", project.get("payment_id", "")))
	if _active_construction_roots.has(project_id):
		return is_instance_valid(_active_construction_roots[project_id])
	if _completed_building_roots.has(project_id):
		return false

	var configuration := _get_project_configuration(project)
	if configuration.is_empty():
		push_error("[CampusConstruction] The saved building configuration is missing for " + project_id)
		return false

	var width := float(configuration.get("building_width_metres", 10.0))
	var depth := float(configuration.get("building_depth_metres", 10.0))
	var floor_count := int(configuration.get("floor_count", 1))
	if width < 10.0 or depth < 10.0 or floor_count < 1:
		push_error("[CampusConstruction] Invalid saved building dimensions for " + project_id)
		return false

	var project_worker_count := ConstructionWorkerProfilesScript.get_project_worker_count(width, depth, floor_count)

	var construction_root := Node3D.new()
	construction_root.name = "Construction_Skeleton_" + _get_project_suffix(project_id)
	construction_root.position = _get_project_position(project)
	construction_root.rotation.y = _get_project_frame_yaw(project)
	construction_root.scale.z = _get_project_depth_scale(project)
	construction_root.set_meta("pinned_flag_footprint_alignment", true)
	construction_root.set_meta("pinned_depth_direction_scale", construction_root.scale.z)
	construction_root.set_meta("placement_camera_yaw", _get_project_yaw(project))
	construction_root.set_meta("frame_orientation_yaw", construction_root.rotation.y)
	construction_root.set_meta("building_construction_project_id", project_id)
	construction_root.set_meta("temporary_construction_only", true)
	construction_root.set_meta("finished_building_mutation_enabled", false)
	add_child(construction_root)

	var skeleton_engine := ConstructionSkeletonEngineScript.new() as Node3D
	skeleton_engine.name = "ConstructionSkeletonEngine"
	construction_root.add_child(skeleton_engine)
	skeleton_engine.connect(
		"workers_ready",
		Callable(self, "_on_project_workers_ready").bind(project_id),
		CONNECT_ONE_SHOT | CONNECT_DEFERRED
	)
	construction_root.set_meta("construction_worker_status", "loading")
	construction_root.set_meta("construction_worker_requested_count", project_worker_count)
	construction_root.set_meta("construction_worker_count", 0)
	var configured := bool(skeleton_engine.call("configure_from_snapshot", {
		"width_m": width,
		"depth_m": depth,
		"floor_count": floor_count,
		"floor_height_m": FLOOR_TO_FLOOR_HEIGHT_METRES,
		"worker_count": project_worker_count
	}))
	if not configured:
		construction_root.free()
		push_error("[CampusConstruction] The skeleton engine rejected the saved Worksite configuration for " + project_id)
		return false

	construction_root.set_meta("configured_width_metres", width)
	construction_root.set_meta("configured_depth_metres", depth)
	construction_root.set_meta("configured_floor_count", floor_count)
	construction_root.set_meta("configured_worker_count", project_worker_count)
	construction_root.set_meta("worker_allocation_mode", "automatic_project_scale")
	construction_root.set_meta("project_total_floor_area_square_metres", width * depth * float(floor_count))
	construction_root.set_meta("construction_duration_days", float(project.get("duration_days", 0.0)))
	_active_construction_roots[project_id] = construction_root
	_last_applied_progress[project_id] = -1.0
	return true


func _on_project_workers_ready(worker_count: int, project_id: String) -> void:
	var construction_root := _active_construction_roots.get(project_id) as Node3D
	if not is_instance_valid(construction_root):
		return
	var skeleton_engine := construction_root.get_node_or_null("ConstructionSkeletonEngine")
	if not is_instance_valid(skeleton_engine):
		return
	var snapshot: Dictionary = skeleton_engine.call("get_snapshot")
	var requested_count := int(snapshot.get("requested_worker_count", construction_root.get_meta("configured_worker_count", 0)))
	var worker_status := str(snapshot.get("worker_asset_status", "unknown"))
	var visible_worker_count := int(snapshot.get("worker_visible_count", 0))
	var visible_model_count := int(snapshot.get("worker_model_visible_count", 0))
	construction_root.set_meta("construction_worker_count", worker_count)
	construction_root.set_meta("construction_worker_requested_count", requested_count)
	construction_root.set_meta("construction_worker_status", worker_status)
	construction_root.set_meta("construction_worker_visible_count", visible_worker_count)
	construction_root.set_meta("construction_worker_model_visible_count", visible_model_count)
	construction_root.set_meta("construction_worker_asset_error", str(snapshot.get("worker_asset_error", "")))
	construction_root.set_meta("construction_worker_load_complete", true)
	if worker_count != requested_count or worker_status != "ready" or visible_worker_count != requested_count or visible_model_count != requested_count:
		push_warning(
			"[CampusConstruction] Worker crew incomplete for %s: spawned=%d/%d, visible=%d, visible_models=%d, status=%s, error=%s" % [
				project_id,
				worker_count,
				requested_count,
				visible_worker_count,
				visible_model_count,
				worker_status,
				str(snapshot.get("worker_asset_error", ""))
			]
		)
	else:
		print("[CampusConstruction] Construction crew ready for %s: %d/%d workers and human models visible inside pinned footprint." % [project_id, visible_worker_count, requested_count])


func _apply_progress(project_id: String, progress: float) -> void:
	var construction_root := _active_construction_roots.get(project_id) as Node3D
	if not is_instance_valid(construction_root):
		return
	var previous_progress := float(_last_applied_progress.get(project_id, -1.0))
	if previous_progress >= 0.0 and absf(progress - previous_progress) < PROGRESS_UPDATE_EPSILON:
		return
	var skeleton_engine := construction_root.get_node_or_null("ConstructionSkeletonEngine")
	if not is_instance_valid(skeleton_engine):
		return
	skeleton_engine.call("set_progress", progress)
	construction_root.set_meta("construction_progress_percent", progress * 100.0)
	_last_applied_progress[project_id] = progress


func _ensure_completed_building(project: Dictionary) -> bool:
	var project_id := str(project.get("building_id", project.get("payment_id", "")))
	if _completed_building_roots.has(project_id):
		return is_instance_valid(_completed_building_roots[project_id])

	var configuration := _get_project_configuration(project)
	if configuration.is_empty():
		push_error("[CampusConstruction] Cannot reveal a finished building without its saved Worksite configuration: " + project_id)
		return false

	var finished_building := AuthoredSceneLoader.instantiate_scene(BUILDING_RUNTIME_SCENE_PATH, "Building Runtime") as Node3D
	if not is_instance_valid(finished_building):
		push_error("[CampusConstruction] The reusable Building Runtime scene could not be instantiated for " + project_id)
		return false

	finished_building.name = "CampusBuilding_" + _get_project_suffix(project_id)
	finished_building.position = _get_project_position(project)
	finished_building.rotation.y = _get_project_frame_yaw(project)
	finished_building.scale.z = _get_project_depth_scale(project)
	finished_building.set_meta("pinned_flag_footprint_alignment", true)
	finished_building.set_meta("pinned_depth_direction_scale", finished_building.scale.z)
	finished_building.set_meta("placement_camera_yaw", _get_project_yaw(project))
	finished_building.set_meta("frame_orientation_yaw", finished_building.rotation.y)
	finished_building.set_meta("campus_completed_building", true)
	finished_building.set_meta("building_construction_project_id", project_id)
	finished_building.set_meta("finished_building_mesh_mutated_by_construction", false)
	finished_building.set_meta("campus_plot_id", str(project.get("plot_id", "")))
	finished_building.set_meta("building_total_cost", int(project.get("total_building_cost", 0)))
	finished_building.set_meta("building_duration_days", float(project.get("duration_days", 0.0)))
	finished_building.set_meta("finished_building_visible_after_construction", true)
	finished_building.set_meta("building_footprint_metres", Vector2(
		float(configuration.get("building_width_metres", 0.0)),
		float(configuration.get("building_depth_metres", 0.0))
	))

	var campus_player := _get_campus_runtime_reference("player") as CharacterBody3D
	var campus_camera := _get_campus_runtime_reference("player_camera") as Camera3D
	var campus_interaction_manager := _get_campus_runtime_reference("world_interaction_manager") as Node
	var campus_overlay_root := _get_campus_runtime_reference("overlay_root") as Control
	finished_building.call(
		"configure_campus_building_runtime",
		configuration,
		campus_player,
		campus_camera,
		campus_interaction_manager,
		campus_overlay_root
	)
	add_child(finished_building)

	if not bool(finished_building.call("is_building_runtime_ready")):
		var generation_error := str(finished_building.get_meta("building_runtime_generation_error", "The building engine did not finish generating the campus building."))
		finished_building.free()
		push_error("[CampusConstruction] Finished building generation failed for %s: %s" % [project_id, generation_error])
		return false

	var finished_mesh := finished_building.find_child("TestBuilding01", true, false) as Node3D
	if not is_instance_valid(finished_mesh):
		finished_building.free()
		push_error("[CampusConstruction] Building Runtime did not produce its complete building structure for " + project_id)
		return false

	finished_building.set_meta("building_footprint_metres", Vector2(
		float(configuration.get("building_width_metres", 0.0)),
		float(configuration.get("building_depth_metres", 0.0))
	))
	_completed_building_roots[project_id] = finished_building
	return true

func _remove_active_construction(project_id: String) -> void:
	var construction_root := _active_construction_roots.get(project_id) as Node3D
	if is_instance_valid(construction_root):
		construction_root.queue_free()
	_active_construction_roots.erase(project_id)
	_last_applied_progress.erase(project_id)


func _remove_completed_building(project_id: String) -> void:
	var finished_factory := _completed_building_roots.get(project_id) as Node3D
	if is_instance_valid(finished_factory):
		finished_factory.queue_free()
	_completed_building_roots.erase(project_id)
