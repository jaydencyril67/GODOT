extends Node3D

const AuthoredSceneLoader = preload("res://scripts/core/authored_scene_loader.gd")

const CAMPUS_PLOT_COUNT := 32
const CAMPUS_GRID_COLUMNS := 8
const SECTION_COLUMN_CENTERS := [-253.0, -347.0, -53.0, -147.0, 147.0, 53.0, 347.0, 253.0]
const SECTION_ROW_CENTERS := [225.0, 75.0, -75.0, -225.0]
## Drives a pair of real campus machines across one plot and paints only their swept area.
## The ten-person crew patrols and inspects; it never performs ground work.

const GroundLibraryScript = preload("res://scripts/world/ground_surface_library.gd")
const REALISTIC_HUMAN_SCENE_PATH := "res://scenes/realistic_human_character.tscn"
const FenceWorkerActorScript = preload("res://scripts/world/fence_worker_actor.gd")
const FenceWorkerProfilesScript = preload("res://scripts/world/fence_worker_profiles.gd")

const EXPECTED_WORKER_COUNT := 10
const MACHINE_COUNT := 2
const GROUND_DRIVE_SHARE := 0.90
const ROUTE_MARGIN_X := 6.0
const ROUTE_MARGIN_Z := 5.0
const BRUSH_RADIUS_METRES := 7.4
const GROUND_LANE_FIRST_OFFSET_METRES := 6.9
const GROUND_LANE_SPACING_METRES := 13.8
const BRUSH_STEP_METRES := 2.6
const IMAGE_WIDTH := 256
const IMAGE_HEIGHT := 192
const WORKER_ZONE_HALF_X := 8.0
const WORKER_ZONE_HALF_Z := 5.0

var _sections_root: Node3D
var _machinery_root: Node3D
var _grass_material: StandardMaterial3D
var _machines: Array[Node3D] = []
var _routes: Array = [[], []]
var _route_lengths: Array[float] = [0.0, 0.0]
var _last_machine_distances: Array[float] = [0.0, 0.0]
var _surface_images: Dictionary = {}
var _target_images: Dictionary = {}
var _surface_textures: Dictionary = {}
var _surface_materials: Dictionary = {}
var _active_plot_id := ""
var _target_ground_id := ""
var _pending: Dictionary = {}
var _game_date_unix := 1577836800.0
var _clock_paused := false
var _worker_loader: Node3D
var _workers: Array[CharacterBody3D] = []
var _worker_profiles: Array[Dictionary] = []
var _workers_loading := false
var _workers_failed := false
var _active_plot_root: Node3D
var _active_ground: MeshInstance3D
var _progress := 0.0
var _last_texture_flush_progress := -1.0
var _animation_clock := 0.0
var _excavator_animation_player: AnimationPlayer
var _telehandler_animation_player: AnimationPlayer
var _telehandler_boom: Node3D
var _telehandler_extension: Node3D
var _telehandler_forks: Node3D
var _telehandler_boom_rest_rotation := Vector3.ZERO
var _telehandler_extension_rest_position := Vector3.ZERO
var _telehandler_forks_rest_rotation := Vector3.ZERO


func initialize(
	sections_root: Node3D,
	machinery_root: Node3D,
	grass_material: StandardMaterial3D,
	parcel_values: Array,
	pending_ground: Dictionary,
	game_date_unix: float
) -> void:
	name = "Ground_Construction_Manager"
	_sections_root = sections_root
	_machinery_root = machinery_root
	_grass_material = grass_material
	set_meta("manager_version", "plot_swept_ground_installation_v1")
	set_meta("ground_work_method", "two_independent_serpentine_machine_lanes_inside_selected_plot")
	set_meta("ground_drive_share", GROUND_DRIVE_SHARE)
	set_meta("expected_worker_count", EXPECTED_WORKER_COUNT)
	set_meta("machine_count", MACHINE_COUNT)
	set_meta("worker_count", 0)
	set_meta("workers_do_ground_work", false)
	set_meta("roads_and_adjacent_plots_modified", false)
	configure_state(parcel_values, pending_ground, game_date_unix)


func configure_state(parcel_values: Array, pending_ground: Dictionary, game_date_unix: float) -> void:
	_game_date_unix = game_date_unix
	var same_project := (
		not pending_ground.is_empty()
		and not _pending.is_empty()
		and str(pending_ground.get("plot_id", "")) == str(_pending.get("plot_id", ""))
		and str(pending_ground.get("ground_id", "")) == str(_pending.get("ground_id", ""))
		and is_equal_approx(
			float(pending_ground.get("started_at_game_date_unix", -1.0)),
			float(_pending.get("started_at_game_date_unix", -2.0))
		)
	)
	if same_project:
		_pending = pending_ground.duplicate(true)
		update_game_date(game_date_unix)
		return
	var previous_ground_project_active := not _pending.is_empty()
	_apply_saved_ground_types(parcel_values)
	if pending_ground.is_empty():
		_pending.clear()
		_active_plot_id = ""
		_target_ground_id = ""
		_progress = 0.0
		_clear_workers()
		if previous_ground_project_active:
			_park_machines()
			_set_machine_state(false, "parked_idle")
		_clear_active_surface_state()
		_update_manager_metadata()
		return

	_pending = pending_ground.duplicate(true)
	_active_plot_id = str(_pending.get("plot_id", ""))
	_target_ground_id = str(_pending.get("ground_id", ""))
	if not _active_plot_id.begins_with("LAND-") or GroundLibraryScript.get_design(_target_ground_id).is_empty():
		push_warning("[GroundConstruction] Ignoring an invalid pending ground project.")
		_pending.clear()
		_active_plot_id = ""
		_target_ground_id = ""
		_park_machines()
		_update_manager_metadata()
		return

	_active_plot_root = _sections_root.get_node_or_null("Section_%02d" % _get_plot_number(_active_plot_id)) as Node3D
	_active_ground = _active_plot_root.get_node_or_null("Plot_Ground") as MeshInstance3D if is_instance_valid(_active_plot_root) else null
	if not is_instance_valid(_active_ground):
		push_error("[GroundConstruction] The selected plot has no Plot_Ground surface.")
		_pending.clear()
		_park_machines()
		return

	_build_machine_routes()
	_prepare_progressive_surface()
	_last_machine_distances = [0.0, 0.0]
	_last_texture_flush_progress = -1.0
	_workers_failed = false
	_workers_loading = false
	_begin_worker_loading()
	update_game_date(game_date_unix)
	_update_manager_metadata()


func set_clock_paused(should_pause: bool) -> void:
	_clock_paused = should_pause
	set_meta("clock_paused", _clock_paused)
	# This manager shares the campus excavator and telehandler with fences
	# and gates. When no Ground project is active, it must
	# not relabel or pause another system's machines.
	if _pending.is_empty():
		return
	for worker in _workers:
		if is_instance_valid(worker):
			worker.call("set_work_enabled", not _clock_paused)
	var machines_active := not _clock_paused and _progress < GROUND_DRIVE_SHARE
	_set_machine_state(machines_active, "ground_driving" if machines_active else ("clock_paused" if _clock_paused else "ground_inspection"))


func update_game_date(game_date_unix: float) -> void:
	_game_date_unix = game_date_unix
	if _pending.is_empty() or not is_instance_valid(_active_ground):
		return
	var duration_days := maxf(float(_pending.get("duration_days", 1.0)), 1.0)
	var start_date := float(_pending.get("started_at_game_date_unix", game_date_unix))
	_progress = clampf((game_date_unix - start_date) / (duration_days * 86400.0), 0.0, 1.0)
	var drive_progress := clampf(_progress / GROUND_DRIVE_SHARE, 0.0, 1.0)
	for machine_index in range(MACHINE_COUNT):
		_update_machine_route(machine_index, drive_progress)
	var progress_percent := roundi(_progress * 100.0)
	var phase := "machine_ground_laying" if _progress < GROUND_DRIVE_SHARE else "final_inspection_and_crew_exit"
	_pending["construction_phase"] = phase
	_pending["construction_progress_percent"] = progress_percent
	_pending["construction_days_elapsed"] = minf(_progress * duration_days, duration_days)
	_pending["construction_days_remaining"] = maxf(duration_days * (1.0 - _progress), 0.0)
	set_meta("construction_progress", _progress)
	set_meta("construction_progress_percent", progress_percent)
	set_meta("construction_days_remaining", float(_pending["construction_days_remaining"]))
	set_meta("construction_phase", phase)
	set_meta("machine_drive_progress", drive_progress)
	set_meta("machine_speed_metres_per_second", _get_machine_speed(0))
	set_meta("machine_routes_valid", _routes[0].size() >= 3 and _routes[1].size() >= 3)
	var machines_active := not _clock_paused and _progress < GROUND_DRIVE_SHARE
	_set_machine_state(machines_active, "ground_driving" if machines_active else ("clock_paused" if _clock_paused else "ground_inspection"))
	for worker in _workers:
		if is_instance_valid(worker):
			worker.call("set_work_enabled", not _clock_paused and not _pending.is_empty())
	_update_manager_metadata()


func get_construction_snapshot() -> Dictionary:
	return {
		"plot_id": _active_plot_id,
		"ground_id": _target_ground_id,
		"phase": str(get_meta("construction_phase", "idle")),
		"progress": _progress,
		"progress_percent": roundi(_progress * 100.0),
		"worker_count": _workers.size(),
		"expected_worker_count": EXPECTED_WORKER_COUNT,
		"workers_loading": _workers_loading,
		"workers_failed": _workers_failed,
		"machines": MACHINE_COUNT,
		"machine_routes_valid": _routes[0].size() >= 3 and _routes[1].size() >= 3
	}


func get_expected_worker_count() -> int:
	return EXPECTED_WORKER_COUNT


func get_machine_count() -> int:
	return MACHINE_COUNT


func get_machine_speed(machine_index: int) -> float:
	return _get_machine_speed(machine_index)


static func calculate_machine_speed(route_length_metres: float, duration_days: float) -> float:
	var real_duration_seconds := maxf(duration_days, 1.0) * 3.0 * GROUND_DRIVE_SHARE
	return maxf(route_length_metres, 0.0) / maxf(real_duration_seconds, 0.001)


func _get_machine_speed(machine_index: int) -> float:
	if machine_index < 0 or machine_index >= _route_lengths.size():
		return 0.0
	return calculate_machine_speed(_route_lengths[machine_index], float(_pending.get("duration_days", 0.0)))


func _get_plot_number(plot_id: String) -> int:
	if not plot_id.begins_with("LAND-"):
		return 1
	return clampi(int(plot_id.get_slice("-", 1)), 1, CAMPUS_PLOT_COUNT)


func _get_plot_center(plot_number: int) -> Vector3:
	var centres_x := SECTION_COLUMN_CENTERS
	var centres_z := SECTION_ROW_CENTERS
	var index := clampi(plot_number - 1, 0, CAMPUS_PLOT_COUNT - 1)
	return Vector3(centres_x[index % CAMPUS_GRID_COLUMNS], 0.0, centres_z[floori(float(index) / float(CAMPUS_GRID_COLUMNS))])


func _build_machine_routes() -> void:
	_machines.clear()
	_routes = [[], []]
	_route_lengths = [0.0, 0.0]
	_last_machine_distances = [0.0, 0.0]
	if not is_instance_valid(_machinery_root):
		push_error("[GroundConstruction] Campus construction machinery root is missing.")
		return
	var excavator := _machinery_root.get_node_or_null("Parked_Tracked_Excavator") as Node3D
	var telehandler := _machinery_root.get_node_or_null("Parked_Telehandler") as Node3D
	if not is_instance_valid(excavator) or not is_instance_valid(telehandler):
		push_error("[GroundConstruction] Both existing campus machines are required.")
		return
	_machines = [excavator, telehandler]
	_cache_machine_animations()
	var plot_number := _get_plot_number(_active_plot_id)
	var plot_index := plot_number - 1
	var center := _get_plot_center(plot_number)
	var half_width := 94.0
	var parking_by_section: Dictionary = _machinery_root.get_meta("parking_positions_by_section", {})
	var parking_value: Variant = parking_by_section.get(plot_index, {})
	var parking: Dictionary = parking_value if parking_value is Dictionary else {}

	for machine_index in range(MACHINE_COUNT):
		var machine := _machines[machine_index]
		var parking_key := "excavator" if machine_index == 0 else "telehandler"
		var parking_position: Vector3 = parking.get(parking_key, machine.position)
		machine.position = parking_position
		machine.set_meta("work_enabled", false)
		machine.set_meta("target_plot_id", _active_plot_id)
		machine.set_meta("ground_work_machine", true)
		machine.add_to_group("campus_fence_machines")
		var to_plot_side := signf(parking_position.x - center.x)
		if is_zero_approx(to_plot_side):
			to_plot_side = 1.0
		var outward_x := center.x + to_plot_side * (half_width + 5.0)
		var inside_x := center.x + to_plot_side * (half_width - ROUTE_MARGIN_X)
		var opposite_x := center.x - to_plot_side * (half_width - ROUTE_MARGIN_X)
		var lane_sign := -1.0 if machine_index == 0 else 1.0
		var lane_values: Array[float] = []
		for lane_index in range(5):
			var offset := GROUND_LANE_FIRST_OFFSET_METRES + float(lane_index) * GROUND_LANE_SPACING_METRES
			lane_values.append(lane_sign * offset)
		var route: Array[Vector3] = []
		var first_z := center.z + lane_values[0]
		var machine_start := machine.global_position
		route.append(machine_start)
		route.append(Vector3(outward_x, machine_start.y, first_z))
		route.append(Vector3(inside_x, machine_start.y, first_z))
		var current_x := inside_x
		for lane_index in range(lane_values.size()):
			var destination_x := opposite_x if lane_index % 2 == 0 else inside_x
			var lane_z := center.z + lane_values[lane_index]
			route.append(Vector3(destination_x, machine_start.y, lane_z))
			current_x = destination_x
			if lane_index < lane_values.size() - 1:
				route.append(Vector3(current_x, machine_start.y, center.z + lane_values[lane_index + 1]))
		_routes[machine_index] = route
		var route_length := 0.0
		for route_index in range(1, route.size()):
			route_length += route[route_index - 1].distance_to(route[route_index])
		_route_lengths[machine_index] = route_length
		machine.set_meta("ground_route_length_metres", route_length)
		machine.set_meta("ground_target_plot_id", _active_plot_id)
	set_meta("machine_route_lengths_metres", _route_lengths.duplicate())
	set_meta("machine_route_lane_split", "excavator_south_half_telehandler_north_half")
	set_meta("machine_route_coverage", "ten_overlapping_serpentine_passes_covering_full_plot_width")
	set_meta("machine_lane_first_offset_metres", GROUND_LANE_FIRST_OFFSET_METRES)
	set_meta("machine_lane_spacing_metres", GROUND_LANE_SPACING_METRES)
	set_meta("machine_brush_radius_metres", BRUSH_RADIUS_METRES)
	set_meta("machine_route_total_length_metres", _route_lengths[0] + _route_lengths[1])


func _cache_machine_animations() -> void:
	_excavator_animation_player = _find_animation_player(_machines[0]) if _machines.size() > 0 else null
	_telehandler_animation_player = _find_animation_player(_machines[1]) if _machines.size() > 1 else null
	var telehandler_model := _machines[1].get_node_or_null("Imported_Model") as Node3D if _machines.size() > 1 else null
	_telehandler_boom = telehandler_model.find_child("boom", true, false) as Node3D if is_instance_valid(telehandler_model) else null
	_telehandler_extension = telehandler_model.find_child("extension", true, false) as Node3D if is_instance_valid(telehandler_model) else null
	_telehandler_forks = telehandler_model.find_child("forks", true, false) as Node3D if is_instance_valid(telehandler_model) else null
	if is_instance_valid(_telehandler_boom):
		_telehandler_boom_rest_rotation = _telehandler_boom.rotation
	if is_instance_valid(_telehandler_extension):
		_telehandler_extension_rest_position = _telehandler_extension.position
	if is_instance_valid(_telehandler_forks):
		_telehandler_forks_rest_rotation = _telehandler_forks.rotation
	set_meta("excavator_animation_ready", is_instance_valid(_excavator_animation_player))
	set_meta("telehandler_wheel_animation_ready", is_instance_valid(_telehandler_animation_player) and _telehandler_animation_player.has_animation("wheel-roll"))
	set_meta("telehandler_boom_animation_ready", is_instance_valid(_telehandler_boom) and is_instance_valid(_telehandler_extension) and is_instance_valid(_telehandler_forks))


func _find_animation_player(node: Node) -> AnimationPlayer:
	if not is_instance_valid(node):
		return null
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if is_instance_valid(found):
			return found
	return null


func _animate_excavator() -> void:
	if not is_instance_valid(_excavator_animation_player):
		return
	var clips := ["boom-open", "bucket-open", "bucket-close", "boom-close"]
	var clip_index := posmod(floori(_animation_clock / 1.25), clips.size())
	var clip_name := str(clips[clip_index])
	if _excavator_animation_player.has_animation(clip_name):
		if _excavator_animation_player.current_animation != clip_name or not _excavator_animation_player.is_playing():
			_excavator_animation_player.play(clip_name, 0.10, 0.72)


func _animate_telehandler() -> void:
	if is_instance_valid(_telehandler_animation_player) and _telehandler_animation_player.has_animation("wheel-roll"):
		if _telehandler_animation_player.current_animation != "wheel-roll" or not _telehandler_animation_player.is_playing():
			_telehandler_animation_player.play("wheel-roll", 0.12, 0.70)
	var reach_cycle := 0.5 - 0.5 * cos(_animation_clock * 1.55)
	if is_instance_valid(_telehandler_boom):
		_telehandler_boom.rotation = _telehandler_boom_rest_rotation + Vector3(deg_to_rad(-9.0 * reach_cycle), 0.0, 0.0)
	if is_instance_valid(_telehandler_extension):
		_telehandler_extension.position = _telehandler_extension_rest_position + Vector3(0.0, 0.0, 0.24 * reach_cycle)
	if is_instance_valid(_telehandler_forks):
		_telehandler_forks.rotation = _telehandler_forks_rest_rotation + Vector3(deg_to_rad(10.0 * reach_cycle), 0.0, 0.0)


func _reset_telehandler_animation_pose() -> void:
	if is_instance_valid(_telehandler_boom):
		_telehandler_boom.rotation = _telehandler_boom_rest_rotation
	if is_instance_valid(_telehandler_extension):
		_telehandler_extension.position = _telehandler_extension_rest_position
	if is_instance_valid(_telehandler_forks):
		_telehandler_forks.rotation = _telehandler_forks_rest_rotation


func _prepare_progressive_surface() -> void:
	if not is_instance_valid(_active_ground):
		return
	# The construction texture begins as grass and is painted by the machines.
	# Hide decorative grass clumps immediately so they cannot overlay the
	# progressive paved surface at any camera distance.
	var campus_root := _sections_root.get_parent() if is_instance_valid(_sections_root) else null
	if is_instance_valid(campus_root) and campus_root.has_method("set_plot_grass_render_enabled"):
		campus_root.call("set_plot_grass_render_enabled", _active_plot_id, false)
	# Begin with the finish that is actually installed on this plot. The
	# machines then paint the selected finish into that image along their swept
	# routes, leaving every untouched part visually unchanged until reached.
	var source_ground_id := str(_active_ground.get_meta("ground_type", "natural_grass"))
	if not GroundLibraryScript.is_valid_ground(source_ground_id):
		source_ground_id = "natural_grass"
	var source_material := _active_ground.material_override as BaseMaterial3D
	var source: Image
	if is_instance_valid(source_material) and source_material.albedo_texture is Texture2D:
		source = (source_material.albedo_texture as Texture2D).get_image()
	if source == null or source.is_empty():
		source = GroundLibraryScript.create_ground_image(source_ground_id, IMAGE_WIDTH, IMAGE_HEIGHT)
	else:
		source = source.duplicate()
	source.resize(IMAGE_WIDTH, IMAGE_HEIGHT, Image.INTERPOLATE_LANCZOS)
	var target := GroundLibraryScript.create_ground_image(_target_ground_id, IMAGE_WIDTH, IMAGE_HEIGHT)
	var source_texture := ImageTexture.create_from_image(source)
	var material := StandardMaterial3D.new()
	material.albedo_texture = source_texture
	material.roughness = source_material.roughness if is_instance_valid(source_material) else 0.94
	material.metallic_specular = source_material.metallic_specular if is_instance_valid(source_material) else 0.0
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	material.uv1_scale = source_material.uv1_scale if is_instance_valid(source_material) else GroundLibraryScript.get_uv1_scale(source_ground_id)
	material.set_meta("ground_type", source_ground_id)
	material.set_meta("ground_target_type", _target_ground_id)
	material.set_meta("ground_transition_source_type", source_ground_id)
	material.set_meta("ground_installation_in_progress", true)
	_active_ground.material_override = material
	_active_ground.set_meta("ground_type", source_ground_id)
	_active_ground.set_meta("ground_transition_source_type", source_ground_id)
	_active_ground.set_meta("ground_target_type", _target_ground_id)
	_active_ground.set_meta("ground_installation_in_progress", true)
	_surface_images[_active_plot_id] = source
	_target_images[_active_plot_id] = target
	_surface_textures[_active_plot_id] = source_texture
	_surface_materials[_active_plot_id] = material


func _update_machine_route(machine_index: int, drive_progress: float) -> void:
	if machine_index < 0 or machine_index >= _machines.size() or _routes[machine_index].size() < 2:
		return
	var machine := _machines[machine_index]
	if not is_instance_valid(machine):
		return
	var target_distance := _route_lengths[machine_index] * drive_progress
	var previous_distance := _last_machine_distances[machine_index]
	if target_distance > previous_distance + 0.001:
		_stamp_route_range(machine_index, previous_distance, target_distance)
		_last_machine_distances[machine_index] = target_distance
	var pose := _get_route_pose(machine_index, target_distance)
	var machine_position: Vector3 = pose.get("position", machine.global_position)
	var direction: Vector3 = pose.get("direction", Vector3.FORWARD)
	machine.global_position = machine_position
	if direction.length_squared() > 0.001:
		machine.global_rotation.y = atan2(-direction.x, -direction.z) + float(machine.get_meta("route_yaw_offset", 0.0))
	machine.set_meta("ground_route_distance_metres", target_distance)
	machine.set_meta("ground_route_progress", drive_progress)
	machine.set_meta("ground_speed_metres_per_second", _get_machine_speed(machine_index))
	machine.set_meta("construction_state", "ground_laying" if drive_progress < 1.0 else "ground_route_complete")


func _get_route_pose(machine_index: int, distance_metres: float) -> Dictionary:
	var route: Array = _routes[machine_index]
	var remaining := clampf(distance_metres, 0.0, _route_lengths[machine_index])
	for route_index in range(1, route.size()):
		var start: Vector3 = route[route_index - 1]
		var finish: Vector3 = route[route_index]
		var leg := finish - start
		var length := leg.length()
		if length <= 0.001:
			continue
		if remaining <= length or route_index == route.size() - 1:
			var direction := leg / length
			return {"position": start + direction * minf(remaining, length), "direction": direction}
		remaining -= length
	var last_position: Vector3 = route.back()
	return {"position": last_position, "direction": Vector3.FORWARD}


func _stamp_route_range(machine_index: int, from_distance: float, to_distance: float) -> void:
	var images_value: Variant = _surface_images.get(_active_plot_id)
	var target_value: Variant = _target_images.get(_active_plot_id)
	if not images_value is Image or not target_value is Image:
		return
	var image: Image = images_value
	var target: Image = target_value
	var distance := from_distance + BRUSH_STEP_METRES
	while distance < to_distance:
		_stamp_ground_at(machine_index, distance, image, target)
		distance += BRUSH_STEP_METRES
	_stamp_ground_at(machine_index, to_distance, image, target)
	var texture_value: Variant = _surface_textures.get(_active_plot_id)
	if texture_value is ImageTexture:
		(texture_value as ImageTexture).update(image)
	var fraction := clampf(to_distance / maxf(_route_lengths[machine_index], 0.001), 0.0, 1.0)
	_last_texture_flush_progress = maxf(_last_texture_flush_progress, fraction)
	_active_ground.set_meta("ground_coverage_progress", _get_combined_machine_progress())


func _stamp_ground_at(machine_index: int, distance_metres: float, image: Image, target: Image) -> void:
	var pose := _get_route_pose(machine_index, distance_metres)
	var world_position: Vector3 = pose.get("position", Vector3.ZERO)
	var local_position := _active_plot_root.to_local(world_position)
	var center_x := roundi((local_position.x + 47.0) / 94.0 * float(IMAGE_WIDTH - 1))
	var center_y := roundi((local_position.z + 69.0) / 138.0 * float(IMAGE_HEIGHT - 1))
	var radius_x := ceili(BRUSH_RADIUS_METRES / 94.0 * float(IMAGE_WIDTH))
	var radius_y := ceili(BRUSH_RADIUS_METRES / 138.0 * float(IMAGE_HEIGHT))
	for y in range(maxi(center_y - radius_y, 0), mini(center_y + radius_y + 1, IMAGE_HEIGHT)):
		for x in range(maxi(center_x - radius_x, 0), mini(center_x + radius_x + 1, IMAGE_WIDTH)):
			var world_dx := float(x - center_x) * 94.0 / float(IMAGE_WIDTH)
			var world_dz := float(y - center_y) * 138.0 / float(IMAGE_HEIGHT)
			if world_dx * world_dx + world_dz * world_dz <= BRUSH_RADIUS_METRES * BRUSH_RADIUS_METRES:
				image.set_pixel(x, y, target.get_pixel(x, y))


func _get_combined_machine_progress() -> float:
	var total_length := _route_lengths[0] + _route_lengths[1]
	if total_length <= 0.001:
		return 0.0
	return (_last_machine_distances[0] + _last_machine_distances[1]) / total_length


func _apply_saved_ground_types(parcel_values: Array) -> void:
	var type_by_plot: Dictionary = {}
	for parcel_value in parcel_values:
		if parcel_value is Dictionary:
			var parcel: Dictionary = parcel_value
			var parcel_id := str(parcel.get("id", ""))
			var ground_id := str(parcel.get("ground_type", "natural_grass"))
			if GroundLibraryScript.is_valid_ground(ground_id):
				type_by_plot[parcel_id] = ground_id
	for section_index in range(CAMPUS_PLOT_COUNT):
		var plot_id := "LAND-%02d" % (section_index + 1)
		var section := _sections_root.get_node_or_null("Section_%02d" % (section_index + 1)) as Node3D if is_instance_valid(_sections_root) else null
		var ground := section.get_node_or_null("Plot_Ground") as MeshInstance3D if is_instance_valid(section) else null
		if not is_instance_valid(ground):
			continue
		var ground_id := str(type_by_plot.get(plot_id, "natural_grass"))
		if ground_id == "natural_grass" and is_instance_valid(_grass_material):
			ground.material_override = _grass_material
		else:
			ground.material_override = GroundLibraryScript.create_material(ground_id)
		ground.set_meta("ground_type", ground_id)
		ground.set_meta("ground_installation_in_progress", false)
		var campus_root := _sections_root.get_parent() if is_instance_valid(_sections_root) else null
		if is_instance_valid(campus_root) and campus_root.has_method("set_plot_grass_render_enabled"):
			campus_root.call("set_plot_grass_render_enabled", plot_id, ground_id == "natural_grass")


func _clear_active_surface_state() -> void:
	if is_instance_valid(_active_ground):
		_active_ground.set_meta("ground_installation_in_progress", false)
		_active_ground.set_meta("ground_target_type", "")
	_active_ground = null
	_active_plot_root = null
	_surface_images.clear()
	_target_images.clear()
	_surface_textures.clear()
	_surface_materials.clear()


func _process(delta: float) -> void:
	if _pending.is_empty() or _clock_paused or not bool(get_meta("machines_enabled", false)):
		return
	_animation_clock += delta
	_animate_excavator()
	_animate_telehandler()


func _set_machine_state(enabled: bool, state: String) -> void:
	for machine in _machines:
		if not is_instance_valid(machine):
			continue
		machine.set_meta("work_enabled", enabled)
		var machine_state := "idle_parked" if not enabled and state == "parked_idle" else state
		machine.set_meta("construction_state", machine_state)
		machine.set_meta("ground_project_active", not _pending.is_empty())
		machine.visible = true
	for animation_player in [_excavator_animation_player, _telehandler_animation_player]:
		if not is_instance_valid(animation_player):
			continue
		animation_player.set_process(enabled)
		animation_player.set_physics_process(enabled)
		if not enabled:
			animation_player.stop()
	if not enabled:
		_reset_telehandler_animation_pose()
	set_meta("machines_enabled", enabled)
	set_meta("machine_state", state)
	set_meta("animation_playback_enabled", enabled)
	for machine in _machines:
		if is_instance_valid(machine):
			machine.set_meta("animation_playback_enabled", enabled)


func _park_machines() -> void:
	if not is_instance_valid(_machinery_root):
		return
	var parking_by_section: Dictionary = _machinery_root.get_meta("parking_positions_by_section", {})
	var plot_number := _get_plot_number(_active_plot_id) if _active_plot_id.begins_with("LAND-") else 1
	var parking_value: Variant = parking_by_section.get(plot_number - 1, {})
	var parking: Dictionary = parking_value if parking_value is Dictionary else {}
	var excavator := _machinery_root.get_node_or_null("Parked_Tracked_Excavator") as Node3D
	var telehandler := _machinery_root.get_node_or_null("Parked_Telehandler") as Node3D
	if is_instance_valid(excavator):
		excavator.position = parking.get("excavator", Vector3(-198.0, 0.0, 215.0))
	if is_instance_valid(telehandler):
		telehandler.position = parking.get("telehandler", Vector3(-198.0, 0.0, 235.0))
	_machines = [excavator, telehandler]


func _begin_worker_loading() -> void:
	_worker_profiles = FenceWorkerProfilesScript.get_profiles()
	if _worker_profiles.size() < EXPECTED_WORKER_COUNT:
		_workers_failed = true
		set_meta("worker_asset_status", "worker_profiles_unavailable")
		push_warning("[GroundConstruction] The shared worker profiles are incomplete.")
		return
	_worker_loader = AuthoredSceneLoader.instantiate_scene(REALISTIC_HUMAN_SCENE_PATH, "Realistic Worker Loader") as Node3D
	if not is_instance_valid(_worker_loader):
		_workers_failed = true
		set_meta("worker_asset_status", "worker_asset_loader_unavailable")
		push_warning("[GroundConstruction] The realistic worker loader could not be created.")
		return
	_worker_loader.name = "Shared_Ground_Construction_Worker_Loader"
	_worker_loader.set("start_on_ready", false)
	_worker_loader.connect("load_completed", Callable(self, "_on_workers_loaded"))
	_worker_loader.connect("load_failed", Callable(self, "_on_workers_failed"))
	_worker_loader.connect("status_changed", Callable(self, "_on_worker_asset_status"))
	add_child(_worker_loader)
	_workers_loading = true
	set_meta("worker_asset_status", "loading_local_worker_glb")
	_worker_loader.call("begin_loading")


func _on_worker_asset_status(message: String) -> void:
	set_meta("worker_asset_status_message", message)


func _on_workers_failed(message: String) -> void:
	_workers_loading = false
	_workers_failed = true
	set_meta("worker_asset_status", "asset_load_failed")
	set_meta("worker_asset_error", message)
	push_warning("[GroundConstruction] Ground worker assets failed: " + message)


func _on_workers_loaded() -> void:
	if not is_instance_valid(_worker_loader):
		_workers_loading = false
		_workers_failed = true
		return
	if _pending.is_empty():
		_workers_loading = false
		_worker_loader.queue_free()
		_worker_loader = null
		set_meta("worker_asset_status", "loaded_after_ground_project_completed")
		return
	var loader := _worker_loader
	for worker_index in range(EXPECTED_WORKER_COUNT):
		var profile: Dictionary = _worker_profiles[worker_index].duplicate(true)
		profile["node_name"] = "GroundWorker_%02d" % (worker_index + 1)
		profile["label"] = "GROUND SITE INSPECTOR"
		var human_model := loader.call("create_variant", profile) as Node3D
		if not is_instance_valid(human_model):
			continue
		_create_worker_actor(human_model, profile, worker_index)
	_workers_loading = false
	loader.queue_free()
	_worker_loader = null
	set_meta("worker_count", _workers.size())
	set_meta("worker_asset_status", "ready" if _workers.size() == EXPECTED_WORKER_COUNT else "partial")
	_assign_workers_to_ground()
	_sync_worker_presence()


func _create_worker_actor(human_model: Node3D, profile: Dictionary, worker_index: int) -> CharacterBody3D:
	if not is_instance_valid(human_model):
		return null
	var worker := FenceWorkerActorScript.new() as CharacterBody3D
	if not is_instance_valid(worker):
		human_model.queue_free()
		return null
	worker.call("initialize", human_model, profile, worker_index, self)
	worker.name = "GroundWorker_%02d" % (worker_index + 1)
	worker.set_meta("construction_assignment", "ground_project_site_observer")
	worker.set_meta("worker_interaction_mode", "walk_stand_look_only")
	worker.set_meta("worker_can_lay_ground", false)
	worker.set_meta("worker_can_use_tools", false)
	worker.set_meta("worker_can_carry_materials", false)
	worker.set_meta("worker_can_operate_machinery", false)
	worker.set_meta("worker_collision_with_ground_crew", true)
	worker.collision_mask = 1 | 4
	add_child(worker)
	_workers.append(worker)
	return worker


func _assign_workers_to_ground() -> void:
	if _workers.is_empty() or _pending.is_empty() or not is_instance_valid(_active_plot_root):
		return
	var center := _active_plot_root.global_position
	var columns := 5
	for worker_index in range(_workers.size()):
		var worker := _workers[worker_index]
		if not is_instance_valid(worker):
			continue
		var row_index := floori(float(worker_index) / float(columns))
		var column_index := worker_index % columns
		var local_x := float(column_index - 2) * 34.0
		var local_z := -34.0 if row_index == 0 else 34.0
		var zone_center := center + Vector3(local_x, 0.0, local_z)
		var inward := Vector3(0.0, 0.0, 1.0) if row_index == 0 else Vector3(0.0, 0.0, -1.0)
		var points: Array[Dictionary] = []
		var local_offsets := [
			Vector3(-WORKER_ZONE_HALF_X, 0.0, -WORKER_ZONE_HALF_Z),
			Vector3(WORKER_ZONE_HALF_X, 0.0, -WORKER_ZONE_HALF_Z),
			Vector3(WORKER_ZONE_HALF_X, 0.0, WORKER_ZONE_HALF_Z),
			Vector3(-WORKER_ZONE_HALF_X, 0.0, WORKER_ZONE_HALF_Z)
		]
		for offset in local_offsets:
			var patrol_position: Vector3 = zone_center + (offset as Vector3)
			points.append({
				"position": patrol_position,
				"fence_target": patrol_position - inward * 2.4,
				"outward": inward
			})
		worker.global_position = zone_center + local_offsets[worker_index % local_offsets.size()]
		worker.reset_physics_interpolation()
		worker.call("set_patrol_route", points, worker_index % points.size(), float(worker_index) * 0.21)
		worker.call("set_work_enabled", not _clock_paused)
		worker.set_meta("ground_worker_patrol", "walk_stand_observe_walk")
		worker.set_meta("ground_worker_performs_physical_work", false)
	set_meta("worker_patrol_layout", "ten_independent_interior_inspection_zones")
	set_meta("worker_collision_enabled", true)
	set_meta("worker_peer_avoidance", "shared_fence_worker_actor_passing_lane")
	set_meta("worker_machine_avoidance", "shared_machine_yield_envelope")


func _sync_worker_presence() -> void:
	var present := not _pending.is_empty()
	for worker in _workers:
		if not is_instance_valid(worker):
			continue
		worker.visible = present
		worker.call("set_work_enabled", present and not _clock_paused)


func _clear_workers() -> void:
	for worker in _workers:
		if is_instance_valid(worker):
			worker.queue_free()
	_workers.clear()
	set_meta("worker_count", 0)
	if is_instance_valid(_worker_loader):
		_worker_loader.queue_free()
	_worker_loader = null
	_workers_loading = false


func _update_manager_metadata() -> void:
	set_meta("active_plot_id", _active_plot_id)
	set_meta("target_ground_id", _target_ground_id)
	set_meta("ground_project_active", not _pending.is_empty())
	set_meta("worker_count", _workers.size())
	set_meta("workers_loading", _workers_loading)
	set_meta("workers_failed", _workers_failed)
	set_meta("machine_count", MACHINE_COUNT)
	set_meta("construction_progress", _progress)
	set_meta("machine_routes_valid", _routes[0].size() >= 3 and _routes[1].size() >= 3)
