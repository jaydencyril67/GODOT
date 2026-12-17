extends Node3D

const AuthoredSceneLoader = preload("res://scripts/core/authored_scene_loader.gd")

const ArchitecturalGlassLibrary = preload("res://scripts/world/architectural_glass_library.gd")
const FenceMaterialLibraryScript = preload("res://scripts/world/fence_material_library.gd")
## Controls the visible, section-by-section fence demolition and installation.
## Timeline is supplied by the authoritative in-game clock in digitalworld_game.gd.

const DEMOLITION_SHARE := 0.40
const INSTALLATION_SHARE := 0.50
const FINISHING_SHARE := 0.10
const PANEL_LENGTH := 3.0
const PANEL_JOINT_OVERLAP := 0.04
const CAMPUS_FENCE_HEIGHT_METRES := 3.0
const INSTALL_POSTS_STAGE := Vector2(0.01, 0.54)
const INSTALL_PANELS_STAGE := Vector2(0.26, 0.86)
const INSTALL_DETAILS_STAGE := Vector2(0.70, 1.0)
const INSPECTION_WALK_SPEED := 0.72
const INSPECTION_WALK_STANDOFF := 0.90
const INSPECTION_TARGET_LEAD := 0.85
const PATROL_STANDOFF := 1.55
const PATROL_WAYPOINT_SPACING := 18.0
const EXPECTED_WORKER_COUNT := 10
const EXCAVATOR_FENCE_STANDOFF := 2.0
const TELEHANDLER_FENCE_STANDOFF := 2.0
const FENCE_VISUAL_CHUNK_VISIBILITY_END := 205.0
const CAMPUS_PLOT_COUNT := 32
const CAMPUS_GRID_COLUMNS := 8
const SECTION_COLUMN_CENTERS := [-250.0, -350.0, -50.0, -150.0, 150.0, 50.0, 350.0, 250.0]
const SECTION_ROW_CENTERS := [225.0, 75.0, -75.0, -225.0]
const REALISTIC_HUMAN_SCENE_PATH := "res://scenes/realistic_human_character.tscn"
const FenceWorkerActorScript = preload("res://scripts/world/fence_worker_actor.gd")
const FenceWorkerProfilesScript = preload("res://scripts/world/fence_worker_profiles.gd")
const FenceGeometryScript = preload("res://scripts/world/fence_geometry.gd")

var _fence_root: Node3D
var _segments: Array = []
var _active_section_index := 0
var _old_posts: MultiMeshInstance3D
var _old_pickets: MultiMeshInstance3D
var _old_collisions: StaticBody3D
var _old_post_transforms: Array[Transform3D] = []
var _old_picket_transforms: Array[Transform3D] = []
var _old_post_visual_chunks: Dictionary = {}
var _old_picket_visual_chunks: Dictionary = {}
var _level_sets: Dictionary = {}
var _installed_level := 1
var _pending: Dictionary = {}
var _game_date_unix := 1577836800.0
var _last_machine_update_game_date_unix := 1577836800.0
var _phase := "idle"
var _overall_progress := 0.0
var _phase_progress := 0.0
var _animation_clock := 0.0
var _crew_motion_phase := ""
var _crew_segment_cursor_target := 0.0
var _crew_segment_cursor_display := 0.0
var _crew_exit_progress_target := 0.0
var _crew_exit_progress_display := 0.0
var _inspection_route: Array[Dictionary] = []
var _inspection_route_length := 0.0
var _worker_patrol_waypoints: Array[Dictionary] = []
var _crew_demolition_targets_set := false
var _workers: Array[CharacterBody3D] = []
var _worker_profiles: Array[Dictionary] = []
var _worker_asset_loader: Node3D
var _worker_assets_loading := false
var _worker_assets_failed := false
var _clock_paused := false
var _gate_visual_roots: Dictionary = {}
var _status_board: Label3D
var _pending_multimesh_transforms: Dictionary = {}
var _worker_removed_pickets: Dictionary = {}
var _pending_worker_picket_removals: Array[Dictionary] = []
var _machine_last_contact_points: Dictionary = {}
var _machinery_root: Node3D
var _excavator_root: Node3D
var _telehandler_root: Node3D
var _excavator_animation_player: AnimationPlayer
var _telehandler_animation_player: AnimationPlayer
var _telehandler_boom: Node3D
var _telehandler_extension: Node3D
var _telehandler_forks: Node3D
var _telehandler_boom_rest_rotation := Vector3.ZERO
var _telehandler_extension_rest_position := Vector3.ZERO
var _telehandler_forks_rest_rotation := Vector3.ZERO
var _machine_route: Array[Dictionary] = []
var _telehandler_route: Array[Dictionary] = []
var _machine_install_route: Array[Dictionary] = []
var _telehandler_install_route: Array[Dictionary] = []
var _machine_segment_visual_progress: Dictionary = {}
var _machine_initial_sync_pending := false
var _excavator_parked_yaw := 0.0
var _telehandler_parked_yaw := 0.0
var _machine_route_length := 0.0
var _telehandler_route_length := 0.0
var _machine_distance := 0.0
var _telehandler_distance := 0.0
var _machine_phase := ""
var _excavator_yaw_offset := 0.0
var _telehandler_yaw_offset := 0.0


func _ready() -> void:
	# Visual interpolation updates must be flushed on physics ticks even when
	# the in-game construction clock is paused during campus initialization.
	set_physics_process(true)


func _physics_process(_delta: float) -> void:
	if _pending_multimesh_transforms.is_empty():
		return
	var queued_updates := _pending_multimesh_transforms
	_pending_multimesh_transforms = {}
	var applied_update_count := 0
	for update_value in queued_updates.values():
		var update: Dictionary = update_value
		var instance := update.get("instance") as MultiMeshInstance3D
		if not is_instance_valid(instance) or instance.multimesh == null:
			continue
		var instance_index := int(update.get("index", -1))
		if instance_index < 0 or instance_index >= instance.multimesh.instance_count:
			continue
		var target_transform: Transform3D = update.get("transform", Transform3D.IDENTITY)
		instance.multimesh.set_instance_transform(instance_index, target_transform)
		applied_update_count += 1
	set_meta("last_multimesh_transform_flush_count", applied_update_count)
	set_meta(
		"total_multimesh_transform_flushes",
		int(get_meta("total_multimesh_transform_flushes", 0)) + applied_update_count
	)

func initialize(fence_root: Node3D, installed_level: int, pending_upgrade: Dictionary, game_date_unix: float, active_section_index: int = 0) -> void:
	_fence_root = fence_root
	if not is_instance_valid(_fence_root):
		push_error("[FenceConstruction] The campus fence root is missing.")
		return
	_segments = _fence_root.get_meta("construction_segments", [])
	_active_section_index = clampi(int(pending_upgrade.get("section_index", active_section_index)), 0, CAMPUS_PLOT_COUNT - 1)
	_fence_root.set_meta("active_construction_section_index", _active_section_index)
	_build_inspection_route()
	_old_posts = _fence_root.get_node_or_null("Fence_Posts") as MultiMeshInstance3D
	_old_pickets = _fence_root.get_node_or_null("Fence_Vertical_Pickets") as MultiMeshInstance3D
	_old_collisions = _fence_root.get_node_or_null("Fence_Collisions") as StaticBody3D
	_old_post_visual_chunks.clear()
	_old_picket_visual_chunks.clear()
	for section_index in range(CAMPUS_PLOT_COUNT):
		var post_chunk_name := "Fence_Visual_Chunks/Plot_%02d_Posts" % (section_index + 1)
		var picket_chunk_name := "Fence_Visual_Chunks/Plot_%02d_Pickets" % (section_index + 1)
		var post_chunk := _fence_root.get_node_or_null(post_chunk_name) as MultiMeshInstance3D
		var picket_chunk := _fence_root.get_node_or_null(picket_chunk_name) as MultiMeshInstance3D
		if is_instance_valid(post_chunk):
			_old_post_visual_chunks[section_index] = post_chunk
		if is_instance_valid(picket_chunk):
			_old_picket_visual_chunks[section_index] = picket_chunk
	_build_gate_visual_sets()
	_old_post_transforms = _capture_transforms(_old_posts)
	_old_picket_transforms = _capture_transforms(_old_pickets)
	set_meta("manager_version", "physical_fence_construction_v1")
	set_meta("construction_segment_count", _segments.size())
	set_meta("demolition_share", DEMOLITION_SHARE)
	set_meta("installation_share", INSTALLATION_SHARE)
	set_meta("finishing_share", FINISHING_SHARE)
	set_meta("installation_method", "lay_flat_on_ground_then_raise_align_and_secure")
	set_meta("fence_orientation_model", "plot_center_outward_normal_edge_basis")
	set_meta("panel_joint_overlap_metres", PANEL_JOINT_OVERLAP)
	set_meta("installation_stage_posts", INSTALL_POSTS_STAGE)
	set_meta("installation_stage_panels", INSTALL_PANELS_STAGE)
	set_meta("installation_stage_details", INSTALL_DETAILS_STAGE)
	_create_construction_crew()
	configure_state(installed_level, pending_upgrade, game_date_unix)


func restore_persistent_state() -> void:
	# PackedScene snapshots preserve the visible fence nodes, but manager arrays
	# such as segment ranges, plot-local transforms and worker references are
	# runtime data. Rebind those arrays from the already-saved meshes/metadata.
	if not is_instance_valid(_fence_root):
		var campus_root := get_parent()
		_fence_root = campus_root.get_node_or_null("Campus_Wooden_Fences") as Node3D if is_instance_valid(campus_root) else null
	if not is_instance_valid(_fence_root):
		push_error("[FenceConstruction] Cannot restore the cached fence manager without its fence root.")
		return

	_segments = _fence_root.get_meta("construction_segments", [])
	_active_section_index = clampi(int(_fence_root.get_meta("active_construction_section_index", 0)), 0, CAMPUS_PLOT_COUNT - 1)
	_old_posts = _fence_root.get_node_or_null("Fence_Posts") as MultiMeshInstance3D
	_old_pickets = _fence_root.get_node_or_null("Fence_Vertical_Pickets") as MultiMeshInstance3D
	_old_collisions = _fence_root.get_node_or_null("Fence_Collisions") as StaticBody3D
	_refresh_restored_fence_multimesh(_old_posts, 1, "posts", Vector3.ZERO)
	_refresh_restored_fence_multimesh(_old_pickets, 1, "pickets", Vector3.ZERO)
	_old_post_transforms = _capture_transforms(_old_posts)
	_old_picket_transforms = _capture_transforms(_old_pickets)
	_old_post_visual_chunks.clear()
	_old_picket_visual_chunks.clear()
	for section_index in range(CAMPUS_PLOT_COUNT):
		var post_chunk := _fence_root.get_node_or_null("Fence_Visual_Chunks/Plot_%02d_Posts" % (section_index + 1)) as MultiMeshInstance3D
		var picket_chunk := _fence_root.get_node_or_null("Fence_Visual_Chunks/Plot_%02d_Pickets" % (section_index + 1)) as MultiMeshInstance3D
		if is_instance_valid(post_chunk):
			_refresh_restored_fence_multimesh(post_chunk, 1, "posts", post_chunk.position)
			_old_post_visual_chunks[section_index] = post_chunk
		if is_instance_valid(picket_chunk):
			_refresh_restored_fence_multimesh(picket_chunk, 1, "pickets", picket_chunk.position)
			_old_picket_visual_chunks[section_index] = picket_chunk

	_gate_visual_roots.clear()
	var gates_root := _fence_root.get_node_or_null("Property_Gates") as Node3D
	if is_instance_valid(gates_root):
		for gate_value in gates_root.get_children():
			var gate := gate_value as StaticBody3D
			if not is_instance_valid(gate):
				continue
			var gate_styles: Dictionary = {}
			for level in [2, 3, 4]:
				var style_root := gate.get_node_or_null("Upgraded_Gate_Level_%02d" % level) as Node3D
				if is_instance_valid(style_root):
					gate_styles[level] = style_root
			_gate_visual_roots[str(gate.name)] = gate_styles
		_refresh_restored_gate_materials(gates_root)

	_level_sets.clear()
	for level in [2, 3, 4]:
		var posts_node := _fence_root.get_node_or_null("Fence_Level_%02d_Posts" % level) as MultiMeshInstance3D
		var panels_node := _fence_root.get_node_or_null("Fence_Level_%02d_Panels" % level) as MultiMeshInstance3D
		var details_node := _fence_root.get_node_or_null("Fence_Level_%02d_Details" % level) as MultiMeshInstance3D
		if not is_instance_valid(posts_node) or not is_instance_valid(panels_node) or not is_instance_valid(details_node):
			continue
		_refresh_restored_fence_multimesh(posts_node, level, "posts", Vector3.ZERO)
		_refresh_restored_fence_multimesh(panels_node, level, "panels", Vector3.ZERO)
		_refresh_restored_fence_multimesh(details_node, level, "details", Vector3.ZERO)
		var visual_chunks := {"posts": {}, "panels": {}, "details": {}}
		var plot_posts: Array = []
		var plot_panels: Array = []
		var plot_details: Array = []
		for section_index in range(CAMPUS_PLOT_COUNT):
			var posts_chunk := _fence_root.get_node_or_null("Fence_Visual_Chunks/Fence_Level_%02d_Plot_%02d_Posts" % [level, section_index + 1]) as MultiMeshInstance3D
			var panels_chunk := _fence_root.get_node_or_null("Fence_Visual_Chunks/Fence_Level_%02d_Plot_%02d_Panels" % [level, section_index + 1]) as MultiMeshInstance3D
			var details_chunk := _fence_root.get_node_or_null("Fence_Visual_Chunks/Fence_Level_%02d_Plot_%02d_Details" % [level, section_index + 1]) as MultiMeshInstance3D
			if is_instance_valid(posts_chunk):
				_refresh_restored_fence_multimesh(posts_chunk, level, "posts", posts_chunk.position)
			if is_instance_valid(panels_chunk):
				_refresh_restored_fence_multimesh(panels_chunk, level, "panels", panels_chunk.position)
			if is_instance_valid(details_chunk):
				_refresh_restored_fence_multimesh(details_chunk, level, "details", details_chunk.position)
			visual_chunks["posts"][section_index] = posts_chunk
			visual_chunks["panels"][section_index] = panels_chunk
			visual_chunks["details"][section_index] = details_chunk
			plot_posts.append(_capture_transforms(posts_chunk))
			plot_panels.append(_capture_transforms(panels_chunk))
			plot_details.append(_capture_transforms(details_chunk))
		_level_sets[level] = {
			"posts_node": posts_node,
			"panels_node": panels_node,
			"details_node": details_node,
			"posts": _capture_transforms(posts_node),
			"panels": _capture_transforms(panels_node),
			"details": _capture_transforms(details_node),
			"ranges": _build_level_set_ranges(level),
			"plot_posts": plot_posts,
			"plot_panels": plot_panels,
			"plot_details": plot_details,
			"visual_chunks": visual_chunks
		}

	_status_board = find_child("Fence_Construction_Status", true, false) as Label3D
	_worker_profiles = FenceWorkerProfilesScript.get_profiles()
	_workers.clear()
	for child in get_children():
		if child is CharacterBody3D:
			_workers.append(child)
	_worker_asset_loader = find_child("Shared_Realistic_Worker_Asset_Loader", true, false) as Node3D
	_worker_assets_loading = false
	_worker_assets_failed = false
	if _workers.size() < EXPECTED_WORKER_COUNT and is_instance_valid(_worker_asset_loader):
		_worker_asset_loader.queue_free()
		_worker_asset_loader = null
	if is_instance_valid(_machinery_root):
		configure_machinery(_machinery_root)
	else:
		var campus := get_parent()
		var machinery := campus.get_node_or_null("Campus_Construction_Machinery") as Node3D if is_instance_valid(campus) else null
		if is_instance_valid(machinery):
			configure_machinery(machinery)
	_build_inspection_route()
	set_meta("construction_segment_count", _segments.size())
	set_meta("worker_count", _workers.size())
	set_meta("worker_asset_status", "ready" if _workers.size() == EXPECTED_WORKER_COUNT else "waiting_for_fence_upgrade")


func _build_level_set_ranges(level: int) -> Array[Dictionary]:
	var ranges: Array[Dictionary] = []
	var post_cursor := 0
	var panel_cursor := 0
	var detail_cursor := 0
	var plot_post_cursors: Array[int] = []
	var plot_panel_cursors: Array[int] = []
	var plot_detail_cursors: Array[int] = []
	for _section_index in range(CAMPUS_PLOT_COUNT):
		plot_post_cursors.append(0)
		plot_panel_cursors.append(0)
		plot_detail_cursors.append(0)

	for segment_value in _segments:
		var segment: Dictionary = segment_value
		var section_index := clampi(int(segment.get("section_index", 0)), 0, CAMPUS_PLOT_COUNT - 1)
		var post_count := 0
		var panel_count := 0
		var detail_count := 0
		var side_ranges: Array[Vector2] = []
		var length := maxf(float(segment.get("length", 0.0)), 0.0)
		if bool(segment.get("has_entrance", false)):
			var gate_width := float(segment.get("gate_width", 8.0))
			var gate_start := (length - gate_width) * 0.5
			side_ranges.append(Vector2(0.0, gate_start))
			side_ranges.append(Vector2(gate_start + gate_width, length))
		else:
			side_ranges.append(Vector2(0.0, length))
		for side_range in side_ranges:
			var cursor := side_range.x
			while cursor < side_range.y - 0.1:
				var panel_span := minf(PANEL_LENGTH, side_range.y - cursor)
				post_count += 2
				match level:
					2:
						panel_count += 1
						detail_count += 1
					3:
						panel_count += maxi(2, ceili(panel_span / 0.42))
						detail_count += 2
					4:
						panel_count += 1
						detail_count += 2
				cursor += panel_span
		ranges.append({
			"post_start": post_cursor,
			"post_count": post_count,
			"post_plot_start": plot_post_cursors[section_index],
			"panel_start": panel_cursor,
			"panel_count": panel_count,
			"panel_plot_start": plot_panel_cursors[section_index],
			"detail_start": detail_cursor,
			"detail_count": detail_count,
			"detail_plot_start": plot_detail_cursors[section_index]
		})
		post_cursor += post_count
		panel_cursor += panel_count
		detail_cursor += detail_count
		plot_post_cursors[section_index] += post_count
		plot_panel_cursors[section_index] += panel_count
		plot_detail_cursors[section_index] += detail_count
	return ranges


func configure_state(installed_level: int, pending_upgrade: Dictionary, game_date_unix: float, active_section_index: int = -1) -> void:
	if not is_instance_valid(_fence_root):
		return
	var next_level := clampi(installed_level, 1, 4)
	var requested_section_index := int(pending_upgrade.get("section_index", active_section_index))
	if requested_section_index < 0:
		requested_section_index = _active_section_index
	var next_section_index := clampi(requested_section_index, 0, CAMPUS_PLOT_COUNT - 1)
	var active_section_changed := _active_section_index != next_section_index
	var previous_upgrade_start := float(_pending.get("started_at_game_date_unix", -1.0))
	var next_upgrade_start := float(pending_upgrade.get("started_at_game_date_unix", -1.0))
	var upgrade_boundary_changed := _installed_level != next_level or _pending.is_empty() != pending_upgrade.is_empty() or active_section_changed
	if not pending_upgrade.is_empty() and not _pending.is_empty():
		upgrade_boundary_changed = upgrade_boundary_changed or int(_pending.get("level", 0)) != int(pending_upgrade.get("level", 0)) or not is_equal_approx(previous_upgrade_start, next_upgrade_start)
	if upgrade_boundary_changed:
		_worker_removed_pickets.clear()
		_pending_worker_picket_removals.clear()
		_machine_last_contact_points.clear()
		_machine_segment_visual_progress.clear()
		_machine_phase = ""
		_machine_initial_sync_pending = is_instance_valid(_machinery_root)
		_pending_multimesh_transforms.clear()
	_active_section_index = next_section_index
	_fence_root.set_meta("active_construction_section_index", _active_section_index)
	_installed_level = next_level
	_pending = pending_upgrade.duplicate(true)
	_game_date_unix = game_date_unix
	_last_machine_update_game_date_unix = game_date_unix
	var target_level := int(_pending.get("level", 0)) if not _pending.is_empty() else _installed_level
	if _installed_level > 1:
		_ensure_level_set(_installed_level)
	if not _pending.is_empty() and target_level > 1:
		_ensure_level_set(target_level)
		_ensure_workers_ready()
	if active_section_changed:
		_refresh_level_set_scope()
		_build_inspection_route()
		_worker_patrol_waypoints.clear()
		if is_instance_valid(_machinery_root):
			_build_machine_route()
	_update_construction_visuals()
	if not _workers.is_empty():
		_assign_workers_to_patrol(active_section_changed)
	# Synchronize the machines immediately with the newly calculated phase;
	# do not leave them parked until a later idle process frame.
	_update_machinery(0.0)
	_fence_root.set_meta("current_fence_level", _installed_level)
	_fence_root.set_meta("pending_fence_level", target_level if not _pending.is_empty() else 0)


func set_clock_paused(should_pause: bool) -> void:
	_clock_paused = should_pause
	set_process(not should_pause)
	for worker in _workers:
		if is_instance_valid(worker):
			worker.call("set_work_enabled", not should_pause and not _pending.is_empty())
	var machines_should_work := (
		not should_pause
		and not _pending.is_empty()
		and _phase in ["demolition", "installation"]
	)
	var machine_state := (
		"working_%s" % _phase if machines_should_work
		else ("clock_paused" if should_pause else ("parked_inspection" if _phase == "finishing" else "parked_idle"))
	)
	_set_machinery_work_enabled(machines_should_work, machine_state)

func get_schedule_split(duration_days: float) -> Dictionary:
	var safe_duration := maxf(duration_days, 0.0)
	return {
		"demolition_days": safe_duration * DEMOLITION_SHARE,
		"installation_days": safe_duration * INSTALLATION_SHARE,
		"finishing_days": safe_duration * FINISHING_SHARE,
		"total_days": safe_duration
	}


func get_construction_snapshot() -> Dictionary:
	return {
		"phase": _phase,
		"progress": _overall_progress,
		"phase_progress": _phase_progress,
		"segment_count": _segments.size(),
		"active_section_index": _active_section_index,
		"active_segment_count": get_active_segment_count(),
		"target_level": int(_pending.get("level", 0)),
		"worker_count": _workers.size(),
		"expected_worker_count": EXPECTED_WORKER_COUNT,
		"worker_assets_loading": _worker_assets_loading,
		"worker_assets_failed": _worker_assets_failed
	}


func get_expected_worker_count() -> int:
	return EXPECTED_WORKER_COUNT


func get_worker_profile_count() -> int:
	return _worker_profiles.size()


func get_spawned_worker_count() -> int:
	return _workers.size()


func get_active_section_index() -> int:
	return _active_section_index


func get_active_segment_count() -> int:
	return _get_active_segment_indices().size()


func _get_active_segment_indices() -> Array[int]:
	var result: Array[int] = []
	for index in range(_segments.size()):
		var segment: Dictionary = _segments[index]
		if int(segment.get("section_index", -1)) == _active_section_index:
			result.append(index)
	return result


func _get_active_segment_position(segment_index: int) -> int:
	return _get_active_segment_indices().find(segment_index)


func configure_machinery(machinery_root: Node3D) -> void:
	_machinery_root = machinery_root
	_excavator_root = _machinery_root.get_node_or_null("Parked_Tracked_Excavator") as Node3D if is_instance_valid(_machinery_root) else null
	_telehandler_root = _machinery_root.get_node_or_null("Parked_Telehandler") as Node3D if is_instance_valid(_machinery_root) else null
	_excavator_animation_player = _find_animation_player(_excavator_root)
	_telehandler_animation_player = _find_animation_player(_telehandler_root)
	var telehandler_model := _telehandler_root.get_node_or_null("Imported_Model") as Node3D if is_instance_valid(_telehandler_root) else null
	_telehandler_boom = telehandler_model.find_child("boom", true, false) as Node3D if is_instance_valid(telehandler_model) else null
	_telehandler_extension = telehandler_model.find_child("extension", true, false) as Node3D if is_instance_valid(telehandler_model) else null
	_telehandler_forks = telehandler_model.find_child("forks", true, false) as Node3D if is_instance_valid(telehandler_model) else null
	if is_instance_valid(_telehandler_boom):
		_telehandler_boom_rest_rotation = _telehandler_boom.rotation
	if is_instance_valid(_telehandler_extension):
		_telehandler_extension_rest_position = _telehandler_extension.position
	if is_instance_valid(_telehandler_forks):
		_telehandler_forks_rest_rotation = _telehandler_forks.rotation
	if is_instance_valid(_excavator_root):
		_excavator_yaw_offset = float(_excavator_root.get_meta("route_yaw_offset", _excavator_root.rotation.y))
		_excavator_parked_yaw = _excavator_root.global_rotation.y
	if is_instance_valid(_telehandler_root):
		_telehandler_yaw_offset = float(_telehandler_root.get_meta("route_yaw_offset", _telehandler_root.rotation.y))
		_telehandler_parked_yaw = _telehandler_root.global_rotation.y
	_build_machine_route()
	_machine_initial_sync_pending = true
	set_meta("machinery_count", int(is_instance_valid(_excavator_root)) + int(is_instance_valid(_telehandler_root)))
	set_meta("machinery_route_length_metres", _machine_route_length)
	set_meta("telehandler_route_length_metres", _telehandler_route_length)
	set_meta("machinery_control_mode", "independent_boundary_routes_demolition_and_reverse_installation")
	set_meta("machine_boundary_offset_metres", 0.0)
	_sync_construction_presence()
	_update_machinery(0.0)

func _build_machine_route() -> void:
	_machine_route.clear()
	_telehandler_route.clear()
	_machine_install_route.clear()
	_telehandler_install_route.clear()
	_machine_route_length = 0.0
	_telehandler_route_length = 0.0

	var segments_by_side: Dictionary = {}
	for segment_value in _segments:
		var segment: Dictionary = segment_value
		if int(segment.get("section_index", -1)) != _active_section_index:
			continue
		segments_by_side[str(segment.get("side", ""))] = segment.duplicate(true)

	# Each machine owns one continuous half-perimeter. Together these paths
	# cover all four exact fence edges once, with no overlap or missing side.
	for side_name in ["south", "west"]:
		if not segments_by_side.has(side_name):
			_machine_route.clear()
			break
		var excavator_leg: Dictionary = segments_by_side[side_name].duplicate(true)
		excavator_leg["reverse_travel"] = false
		_machine_route.append(excavator_leg)
		_machine_route_length += float(excavator_leg.get("length", 0.0))

	for side_name in ["north", "east"]:
		if not segments_by_side.has(side_name):
			_telehandler_route.clear()
			break
		var telehandler_leg: Dictionary = segments_by_side[side_name].duplicate(true)
		telehandler_leg["reverse_travel"] = false
		_telehandler_route.append(telehandler_leg)
		_telehandler_route_length += float(telehandler_leg.get("length", 0.0))

	if _machine_route.size() == 2:
		for route_index in range(_machine_route.size() - 1, -1, -1):
			var reverse_leg: Dictionary = _machine_route[route_index].duplicate(true)
			reverse_leg["reverse_travel"] = true
			_machine_install_route.append(reverse_leg)
	if _telehandler_route.size() == 2:
		for route_index in range(_telehandler_route.size() - 1, -1, -1):
			var reverse_leg: Dictionary = _telehandler_route[route_index].duplicate(true)
			reverse_leg["reverse_travel"] = true
			_telehandler_install_route.append(reverse_leg)

	var routes_valid := (
		_machine_route.size() == 2
		and _telehandler_route.size() == 2
		and _machine_install_route.size() == 2
		and _telehandler_install_route.size() == 2
		and _is_machine_route_contiguous(_machine_route)
		and _is_machine_route_contiguous(_telehandler_route)
		and _is_machine_route_contiguous(_machine_install_route)
		and _is_machine_route_contiguous(_telehandler_install_route)
	)
	if not routes_valid:
		_machine_route.clear()
		_telehandler_route.clear()
		_machine_install_route.clear()
		_telehandler_install_route.clear()
		_machine_route_length = 0.0
		_telehandler_route_length = 0.0
		push_error("[FenceConstruction] Could not build two continuous machine paths around the active plot boundary.")

	_machine_segment_visual_progress.clear()
	set_meta("machine_routes_valid", routes_valid)
	set_meta("excavator_demolition_sides", ["south", "west"] if routes_valid else [])
	set_meta("telehandler_demolition_sides", ["north", "east"] if routes_valid else [])
	set_meta("excavator_installation_sides", ["west", "south"] if routes_valid else [])
	set_meta("telehandler_installation_sides", ["east", "north"] if routes_valid else [])
	set_meta("machinery_route_length_metres", _machine_route_length)
	set_meta("telehandler_route_length_metres", _telehandler_route_length)


func _is_machine_route_contiguous(route: Array[Dictionary]) -> bool:
	if route.size() < 2:
		return false
	for route_index in range(1, route.size()):
		var previous: Dictionary = route[route_index - 1]
		var current: Dictionary = route[route_index]
		var previous_start: Vector3 = previous.get("start", Vector3.ZERO)
		var previous_direction: Vector3 = previous.get("direction", Vector3.RIGHT).normalized()
		var previous_length := float(previous.get("length", 0.0))
		var previous_reverse := bool(previous.get("reverse_travel", false))
		var current_start: Vector3 = current.get("start", Vector3.ZERO)
		var current_direction: Vector3 = current.get("direction", Vector3.RIGHT).normalized()
		var current_length := float(current.get("length", 0.0))
		var current_reverse := bool(current.get("reverse_travel", false))
		var previous_travel_end := previous_start if previous_reverse else previous_start + previous_direction * previous_length
		var current_travel_start := current_start + current_direction * current_length if current_reverse else current_start
		if previous_travel_end.distance_to(current_travel_start) > 0.05:
			return false
	return true

func _process(delta: float) -> void:
	# Workers remain independent patrol scenery. Machinery alone drives the
	# active plot's demolition and installation progress.
	_animation_clock += delta


func update_game_date(game_date_unix: float) -> void:
	if not is_instance_valid(_fence_root):
		return
	var previous_date := _last_machine_update_game_date_unix
	_game_date_unix = game_date_unix
	_last_machine_update_game_date_unix = game_date_unix
	if _pending.is_empty():
		return
	_update_construction_visuals()
	# Derive elapsed real simulation seconds from the authoritative game clock.
	# This callback is invoked by the main game even while the campus scene is
	# temporarily hidden behind another app, so machine progress never falls
	# behind the paid construction schedule.
	var machine_delta := maxf((game_date_unix - previous_date) / 28800.0, 0.0)
	_update_machinery(machine_delta)

func _set_crew_motion_target(segment_cursor: float, phase_name: String) -> void:
	if _crew_motion_phase != phase_name:
		_crew_segment_cursor_display = segment_cursor
		if phase_name == "demolition":
			_crew_demolition_targets_set = false
	_crew_motion_phase = phase_name
	_crew_segment_cursor_target = segment_cursor


func _set_crew_exit_target(exit_progress: float) -> void:
	# Keep the same independent patrol running through the final 10 percent.
	_crew_motion_phase = "finishing"
	_crew_exit_progress_target = exit_progress
	_crew_exit_progress_display = exit_progress


func _position_workers_for_inspection(_inspection_progress: float) -> void:
	# Compatibility hook: reassign without synchronizing the workers' pauses.
	_assign_workers_to_patrol(false)


func _capture_transforms(instance: MultiMeshInstance3D) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	if not is_instance_valid(instance) or instance.multimesh == null:
		return result
	for index in range(instance.multimesh.instance_count):
		result.append(instance.multimesh.get_instance_transform(index))
	return result


func _collapsed_transform(original: Transform3D) -> Transform3D:
	# MultiMesh rejects near-singular bases and may silently retain the previous
	# visible transform. Keep a valid original basis and move removed instances
	# far below the campus instead; this is deterministic for aggregate and
	# plot-local render buffers and cannot leave a fence section visible.
	const REMOVED_INSTANCE_DEPTH := 10.0
	var hidden_transform := original
	var hidden_origin: Vector3 = hidden_transform.origin
	hidden_origin.y -= REMOVED_INSTANCE_DEPTH
	hidden_transform.origin = hidden_origin
	return hidden_transform


func _set_old_group_progress(segment_index: int, visible_ratio: float) -> void:
	if segment_index < 0 or segment_index >= _segments.size():
		return
	var segment: Dictionary = _segments[segment_index]
	var direction: Vector3 = segment.get("direction", Vector3.RIGHT).normalized()
	var start: Vector3 = segment.get("start", Vector3.ZERO)
	var length := maxf(float(segment.get("length", 0.0)), 0.001)
	var section_index := int(segment.get("section_index", 0))
	# Each picket and post is removed by its real coordinate on this exact edge,
	# not by array index. Gate openings therefore do not shift removal ahead of
	# or behind the machine that is physically travelling the fence line.
	var removed_progress := clampf(1.0 - visible_ratio, 0.0, 1.0)
	_set_ordered_instance_range(
		_old_pickets, _old_picket_transforms,
		int(segment.get("picket_start", 0)), int(segment.get("picket_count", 0)),
		removed_progress, start, direction, length, direction, CAMPUS_FENCE_HEIGHT_METRES * 0.5, 0.0, 1.6,
		_old_picket_visual_chunks.get(section_index) as MultiMeshInstance3D,
		int(segment.get("picket_plot_start", 0))
	)
	_set_ordered_instance_range(
		_old_posts, _old_post_transforms,
		int(segment.get("post_start", 0)), int(segment.get("post_count", 0)),
		removed_progress,
		start, direction, length, direction, CAMPUS_FENCE_HEIGHT_METRES * 0.5, 0.45, 2.2,
		_old_post_visual_chunks.get(section_index) as MultiMeshInstance3D,
		int(segment.get("post_plot_start", 0))
	)


func _set_ordered_instance_range(
	instance: MultiMeshInstance3D,
	originals: Array[Transform3D],
	range_start: int,
	range_count: int,
	removed_progress: float,
	segment_start: Vector3,
	segment_direction: Vector3,
	segment_length: float,
	pull_axis: Vector3,
	pivot_height: float,
	start_delay_metres: float = 0.0,
	removal_window_metres: float = 1.6,
	render_instance: MultiMeshInstance3D = null,
	render_range_start: int = -1
) -> void:
	if not is_instance_valid(instance) or instance.multimesh == null:
		return
	var safe_start := maxi(range_start, 0)
	var end_index := mini(range_start + range_count, originals.size())
	var safe_progress := clampf(removed_progress, 0.0, 1.0)
	var safe_length := maxf(segment_length, 0.001)
	var window_ratio := maxf(removal_window_metres / safe_length, 0.0001)
	var delay_ratio := start_delay_metres / safe_length
	for index in range(safe_start, end_index):
		var local_index := index - range_start
		var next_transform := originals[index]
		# The coordinate-based demolition window intentionally leaves each
		# component in place until the machine reaches it. At full completion,
		# however, the terminal post/picket can sit beyond the last travel window
		# because its centre is exactly at the segment endpoint. Explicitly
		# collapse the complete edge so no wooden sliver survives at a corner.
		if safe_progress >= 1.0:
			next_transform = _collapsed_transform(originals[index])
		elif instance == _old_pickets and _worker_removed_pickets.has(index):
			if str(_worker_removed_pickets[index]) == "completed":
				next_transform = _collapsed_transform(originals[index])
			else:
				continue
		else:
			var along_ratio := clampf(
				(originals[index].origin - segment_start).dot(segment_direction) / safe_length,
				0.0,
				1.0
			)
			var component_progress := clampf(
				(safe_progress - along_ratio - delay_ratio + window_ratio * 0.25) / window_ratio,
				0.0,
				1.0
			)
			if component_progress >= 1.0:
				next_transform = _collapsed_transform(originals[index])
			elif component_progress > 0.0:
				var angle := -1.12 * (0.5 - 0.5 * cos(component_progress * PI))
				var rotation_basis := Basis(pull_axis, angle)
				var pivot := originals[index].origin - Vector3.UP * pivot_height
				next_transform.origin = pivot + rotation_basis * (originals[index].origin - pivot)
				next_transform.basis = rotation_basis * originals[index].basis
		_queue_multimesh_transform(instance, index, next_transform)
		if is_instance_valid(render_instance) and render_range_start >= 0:
			var chunk_transform := next_transform
			chunk_transform.origin -= render_instance.position
			_queue_multimesh_transform(render_instance, render_range_start + local_index, chunk_transform)

func _queue_multimesh_transform(instance: MultiMeshInstance3D, instance_index: int, instance_transform: Transform3D) -> void:
	if not is_instance_valid(instance) or instance.multimesh == null:
		return
	if instance_index < 0 or instance_index >= instance.multimesh.instance_count:
		return
	# Queue per-instance render changes for the next physics tick.
	var update_key := "%d:%d" % [instance.get_instance_id(), instance_index]
	_pending_multimesh_transforms[update_key] = {
		"instance": instance,
		"index": instance_index,
		"transform": instance_transform
	}


func _queue_old_visual_chunk_transform(segment_index: int, component_name: String, global_index: int, world_transform: Transform3D) -> void:
	if segment_index < 0 or segment_index >= _segments.size():
		return
	var segment: Dictionary = _segments[segment_index]
	var section_index := int(segment.get("section_index", -1))
	var chunk := (
		_old_picket_visual_chunks.get(section_index) as MultiMeshInstance3D
		if component_name == "pickets"
		else _old_post_visual_chunks.get(section_index) as MultiMeshInstance3D
	)
	if not is_instance_valid(chunk):
		return
	var global_start := int(segment.get("picket_start" if component_name == "pickets" else "post_start", 0))
	var plot_start := int(segment.get("picket_plot_start" if component_name == "pickets" else "post_plot_start", 0))
	var local_index := plot_start + global_index - global_start
	var local_transform := world_transform
	local_transform.origin -= chunk.position
	_queue_multimesh_transform(chunk, local_index, local_transform)




func _set_instance_range(
	instance: MultiMeshInstance3D,
	originals: Array[Transform3D],
	range_start: int,
	range_count: int,
	visible_ratio: float,
	render_instance: MultiMeshInstance3D = null,
	render_range_start: int = -1
) -> void:
	if not is_instance_valid(instance) or instance.multimesh == null:
		return
	var safe_start := maxi(range_start, 0)
	var end_index := mini(range_start + range_count, originals.size())
	var visible_count := clampi(roundi(float(range_count) * clampf(visible_ratio, 0.0, 1.0)), 0, range_count)
	for index in range(safe_start, end_index):
		var local_index := index - range_start
		var instance_transform := originals[index] if local_index < visible_count else _collapsed_transform(originals[index])
		_queue_multimesh_transform(instance, index, instance_transform)
		if is_instance_valid(render_instance) and render_range_start >= 0:
			var chunk_transform := instance_transform
			chunk_transform.origin -= render_instance.position
			_queue_multimesh_transform(render_instance, render_range_start + local_index, chunk_transform)




func _set_collision_group_progress(segment_index: int, route_progress: float, reverse_travel: bool = false) -> void:
	if not is_instance_valid(_old_collisions) or segment_index < 0 or segment_index >= _segments.size():
		return
	var segment: Dictionary = _segments[segment_index]
	var first := int(segment.get("collision_start", 0))
	var count := int(segment.get("collision_count", 0))
	var segment_start: Vector3 = segment.get("start", Vector3.ZERO)
	var segment_direction: Vector3 = segment.get("direction", Vector3.RIGHT).normalized()
	var segment_length := maxf(float(segment.get("length", 0.0)), 0.001)
	var progress := clampf(route_progress, 0.0, 1.0)
	for child_index in range(first, first + count):
		if child_index < 0 or child_index >= _old_collisions.get_child_count():
			continue
		var collision := _old_collisions.get_child(child_index) as CollisionShape3D
		if not is_instance_valid(collision):
			continue
		var collision_center: Vector3 = collision.global_position
		var along_distance := (collision_center - segment_start).dot(segment_direction)
		var collision_shape := collision.shape as BoxShape3D
		var half_span := collision_shape.size.x * 0.5 if is_instance_valid(collision_shape) else 0.0
		var centre_ratio := clampf(along_distance / segment_length, 0.0, 1.0)
		var travel_centre_ratio := 1.0 - centre_ratio if reverse_travel else centre_ratio
		var span_end_ratio := travel_centre_ratio + half_span / segment_length
		var span_complete := span_end_ratio <= progress + 0.0001
		collision.disabled = span_complete if _phase == "demolition" else not span_complete

func _set_collision_group_visible(segment_index: int, should_be_visible: bool) -> void:
	if not is_instance_valid(_old_collisions) or segment_index < 0 or segment_index >= _segments.size():
		return
	var segment: Dictionary = _segments[segment_index]
	var first := int(segment.get("collision_start", 0))
	var count := int(segment.get("collision_count", 0))
	var picket_start := int(segment.get("picket_start", 0))
	var picket_count := int(segment.get("picket_count", 0))
	var scheduled_removed_count := 0
	var active_segment_position := _get_active_segment_position(segment_index)
	if _phase == "demolition" and _installed_level == 1 and active_segment_position >= 0:
		var segment_cursor := _phase_progress * float(get_active_segment_count())
		var segment_removed_progress := clampf(segment_cursor - float(active_segment_position), 0.0, 1.0)
		scheduled_removed_count = clampi(floori(float(picket_count) * segment_removed_progress), 0, picket_count)
	for child_index in range(first, first + count):
		if child_index < 0 or child_index >= _old_collisions.get_child_count():
			continue
		var collision := _old_collisions.get_child(child_index) as CollisionShape3D
		if not is_instance_valid(collision):
			continue
		var span_start := int(collision.get_meta("picket_start", picket_start))
		var span_end := int(collision.get_meta("picket_end", picket_start + picket_count))
		var span_removed := span_end <= picket_start + scheduled_removed_count
		if _phase == "demolition" and not span_removed and span_end > span_start:
			span_removed = true
			for picket_index in range(span_start, span_end):
				if not _worker_removed_pickets.has(picket_index) or str(_worker_removed_pickets[picket_index]) != "completed":
					span_removed = false
					break
		collision.disabled = not should_be_visible or (_phase == "demolition" and span_removed)


func _ensure_level_set(level: int) -> void:
	if level <= 1 or _level_sets.has(level):
		return
	var posts: Array[Transform3D] = []
	var panels: Array[Transform3D] = []
	var details: Array[Transform3D] = []
	var ranges: Array[Dictionary] = []
	var plot_posts: Array = []
	var plot_panels: Array = []
	var plot_details: Array = []
	for plot_index in range(CAMPUS_PLOT_COUNT):
		plot_posts.append([])
		plot_panels.append([])
		plot_details.append([])

	if level < 2 or level > 4:
		return
	var post_material := FenceMaterialLibraryScript.create_material(level, "posts")
	var panel_material: Material
	if level == 4:
		panel_material = ArchitecturalGlassLibrary.create_material()
	else:
		panel_material = FenceMaterialLibraryScript.create_material(level, "panels")
	var detail_material := FenceMaterialLibraryScript.create_material(level, "details")

	for segment_value in _segments:
		var segment: Dictionary = segment_value
		var section_index := clampi(int(segment.get("section_index", 0)), 0, CAMPUS_PLOT_COUNT - 1)
		var row_index := floori(float(section_index) / float(CAMPUS_GRID_COLUMNS))
		var column_index := section_index % CAMPUS_GRID_COLUMNS
		var plot_center := Vector3(
			SECTION_COLUMN_CENTERS[column_index],
			0.0,
			SECTION_ROW_CENTERS[row_index]
		)
		var post_start := posts.size()
		var panel_start := panels.size()
		var detail_start := details.size()
		var post_plot_start: int = plot_posts[section_index].size()
		var panel_plot_start: int = plot_panels[section_index].size()
		var detail_plot_start: int = plot_details[section_index].size()
		var start: Vector3 = segment.get("start", Vector3.ZERO)
		var direction: Vector3 = segment.get("direction", Vector3.RIGHT)
		var length := float(segment.get("length", 0.0))
		var edge_frame: Dictionary = FenceGeometryScript.get_edge_frame(start, direction, length, plot_center)
		start = edge_frame["start"]
		direction = edge_frame["direction"]
		var edge_basis: Basis = edge_frame["basis"]
		var ranges_for_side: Array[Vector2] = []
		if bool(segment.get("has_entrance", false)):
			var gate_width := float(segment.get("gate_width", 8.0))
			var gate_start := (length - gate_width) * 0.5
			ranges_for_side.append(Vector2(0.0, gate_start))
			ranges_for_side.append(Vector2(gate_start + gate_width, length))
		else:
			ranges_for_side.append(Vector2(0.0, length))
		for side_range in ranges_for_side:
			var cursor := side_range.x
			while cursor < side_range.y - 0.1:
				var panel_span := minf(PANEL_LENGTH, side_range.y - cursor)
				var panel_center := start + direction * (cursor + panel_span * 0.5)
				var panel_basis := edge_basis
				var panel_width := maxf(panel_span + PANEL_JOINT_OVERLAP, 0.12)
				var post_height := CAMPUS_FENCE_HEIGHT_METRES
				var post_width := 0.30
				match level:
					2:
						post_width = 0.38
						post_height = CAMPUS_FENCE_HEIGHT_METRES
					3:
						post_width = 0.22
						post_height = CAMPUS_FENCE_HEIGHT_METRES
					4:
						post_width = 0.52
						post_height = CAMPUS_FENCE_HEIGHT_METRES
				var post_scale := Vector3(post_width, post_height, post_width)
				var first_post := Transform3D(panel_basis.scaled_local(post_scale), start + direction * cursor + Vector3.UP * (post_height * 0.5))
				var second_post := Transform3D(panel_basis.scaled_local(post_scale), start + direction * (cursor + panel_span) + Vector3.UP * (post_height * 0.5))
				posts.append(first_post)
				posts.append(second_post)
				var local_first_post := first_post
				local_first_post.origin -= plot_center
				var local_second_post := second_post
				local_second_post.origin -= plot_center
				plot_posts[section_index].append(local_first_post)
				plot_posts[section_index].append(local_second_post)
				match level:
					2:
						var panel_transform := Transform3D(panel_basis.scaled_local(Vector3(panel_width, CAMPUS_FENCE_HEIGHT_METRES - 0.28, 0.25)), panel_center + Vector3.UP * (CAMPUS_FENCE_HEIGHT_METRES * 0.5))
						var detail_transform := Transform3D(panel_basis.scaled_local(Vector3(panel_width + 0.06, 0.12, 0.34)), panel_center + Vector3.UP * (CAMPUS_FENCE_HEIGHT_METRES - 0.08))
						panels.append(panel_transform)
						details.append(detail_transform)
						panel_transform.origin -= plot_center
						detail_transform.origin -= plot_center
						plot_panels[section_index].append(panel_transform)
						plot_details[section_index].append(detail_transform)
					3:
						var bar_count := maxi(2, ceili(panel_span / 0.42))
						for bar_index in range(bar_count):
							var bar_offset := (float(bar_index) + 0.5) * panel_span / float(bar_count)
							var bar_scale := Vector3(0.105, CAMPUS_FENCE_HEIGHT_METRES - 0.20, 0.105)
							var bar_transform := Transform3D(panel_basis.scaled_local(bar_scale), start + direction * (cursor + bar_offset) + Vector3.UP * (CAMPUS_FENCE_HEIGHT_METRES * 0.5))
							panels.append(bar_transform)
							bar_transform.origin -= plot_center
							plot_panels[section_index].append(bar_transform)
						for rail_height in [0.16, CAMPUS_FENCE_HEIGHT_METRES - 0.16]:
							var rail_transform := Transform3D(panel_basis.scaled_local(Vector3(panel_width, 0.11, 0.13)), panel_center + Vector3.UP * rail_height)
							details.append(rail_transform)
							rail_transform.origin -= plot_center
							plot_details[section_index].append(rail_transform)
					4:
						var premium_panel := Transform3D(panel_basis.scaled_local(Vector3(panel_width, CAMPUS_FENCE_HEIGHT_METRES - 0.18, 0.09)), panel_center + Vector3.UP * (CAMPUS_FENCE_HEIGHT_METRES * 0.5))
						var premium_post_detail := Transform3D(panel_basis.scaled_local(Vector3(0.07, CAMPUS_FENCE_HEIGHT_METRES - 0.10, 0.16)), panel_center + Vector3.UP * (CAMPUS_FENCE_HEIGHT_METRES * 0.5))
						var premium_top_detail := Transform3D(panel_basis.scaled_local(Vector3(panel_width, 0.08, 0.18)), panel_center + Vector3.UP * (CAMPUS_FENCE_HEIGHT_METRES - 0.04))
						panels.append(premium_panel)
						details.append(premium_post_detail)
						details.append(premium_top_detail)
						premium_panel.origin -= plot_center
						premium_post_detail.origin -= plot_center
						premium_top_detail.origin -= plot_center
						plot_panels[section_index].append(premium_panel)
						plot_details[section_index].append(premium_post_detail)
						plot_details[section_index].append(premium_top_detail)
				cursor += panel_span
		ranges.append({
			"post_start": post_start, "post_count": posts.size() - post_start,
			"post_plot_start": post_plot_start,
			"panel_start": panel_start, "panel_count": panels.size() - panel_start,
			"panel_plot_start": panel_plot_start,
			"detail_start": detail_start, "detail_count": details.size() - detail_start,
			"detail_plot_start": detail_plot_start
		})

	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3.ONE
	var panel_mesh := BoxMesh.new()
	panel_mesh.size = Vector3.ONE
	var detail_mesh := BoxMesh.new()
	detail_mesh.size = Vector3.ONE
	var post_instance := _create_multimesh_instance("Fence_Level_%02d_Posts" % level, post_mesh, post_material, posts, level, "posts")
	var panel_instance := _create_multimesh_instance("Fence_Level_%02d_Panels" % level, panel_mesh, panel_material, panels, level, "panels")
	var detail_instance := _create_multimesh_instance("Fence_Level_%02d_Details" % level, detail_mesh, detail_material, details, level, "details")
	post_instance.layers = 2
	panel_instance.layers = 2
	detail_instance.layers = 2

	var visuals_root := _fence_root.get_node_or_null("Fence_Visual_Chunks") as Node3D
	if not is_instance_valid(visuals_root):
		visuals_root = Node3D.new()
		visuals_root.name = "Fence_Visual_Chunks"
		_fence_root.add_child(visuals_root)
	var visual_chunks := {"posts": {}, "panels": {}, "details": {}}
	for section_index in range(CAMPUS_PLOT_COUNT):
		var row_index := floori(float(section_index) / float(CAMPUS_GRID_COLUMNS))
		var column_index := section_index % CAMPUS_GRID_COLUMNS
		var plot_center := Vector3(
			SECTION_COLUMN_CENTERS[column_index],
			0.0,
			SECTION_ROW_CENTERS[row_index]
		)
		visual_chunks["posts"][section_index] = _create_level_plot_chunk(
			visuals_root, "Fence_Level_%02d_Plot_%02d_Posts" % [level, section_index + 1],
			post_mesh, post_material, plot_posts[section_index], plot_center, section_index, level, "posts"
		)
		visual_chunks["panels"][section_index] = _create_level_plot_chunk(
			visuals_root, "Fence_Level_%02d_Plot_%02d_Panels" % [level, section_index + 1],
			panel_mesh, panel_material, plot_panels[section_index], plot_center, section_index, level, "panels"
		)
		visual_chunks["details"][section_index] = _create_level_plot_chunk(
			visuals_root, "Fence_Level_%02d_Plot_%02d_Details" % [level, section_index + 1],
			detail_mesh, detail_material, plot_details[section_index], plot_center, section_index, level, "details"
		)
	var hidden := level != _installed_level
	post_instance.visible = not hidden
	panel_instance.visible = not hidden
	detail_instance.visible = not hidden
	for component_chunks in visual_chunks.values():
		for chunk_value in component_chunks.values():
			var chunk := chunk_value as MultiMeshInstance3D
			if is_instance_valid(chunk):
				chunk.visible = not hidden
	_level_sets[level] = {
		"posts_node": post_instance, "panels_node": panel_instance, "details_node": detail_instance,
		"posts": posts, "panels": panels, "details": details, "ranges": ranges,
		"plot_posts": plot_posts, "plot_panels": plot_panels, "plot_details": plot_details,
		"visual_chunks": visual_chunks
	}
	_set_level_set_scope(level)


func _create_level_plot_chunk(
	parent: Node3D,
	node_name: String,
	mesh: Mesh,
	material: Material,
	local_transforms: Array,
	plot_center: Vector3,
	section_index: int,
	level: int,
	component: String
) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	var supports_instance_colors := material is StandardMaterial3D and (material as StandardMaterial3D).vertex_color_use_as_albedo
	multi.use_colors = supports_instance_colors
	multi.mesh = mesh
	multi.instance_count = local_transforms.size()
	for index in range(local_transforms.size()):
		var local_transform: Transform3D = local_transforms[index]
		multi.set_instance_transform(index, local_transform)
		if supports_instance_colors:
			multi.set_instance_color(index, FenceMaterialLibraryScript.get_instance_tint(level, component, local_transform.origin + plot_center))
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.position = plot_center
	instance.multimesh = multi
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	instance.visibility_range_end = FENCE_VISUAL_CHUNK_VISIBILITY_END
	instance.set_meta("plot_index", section_index)
	instance.set_meta("fence_level_visual", true)
	parent.add_child(instance)
	return instance




func _set_level_set_scope(level: int) -> void:
	if not _level_sets.has(level):
		return
	var level_set: Dictionary = _level_sets[level]
	var ranges: Array = level_set.get("ranges", [])
	var visual_chunks: Dictionary = level_set.get("visual_chunks", {})
	for segment_index in range(mini(_segments.size(), ranges.size())):
		var segment: Dictionary = _segments[segment_index]
		var section_index := clampi(int(segment.get("section_index", 0)), 0, CAMPUS_PLOT_COUNT - 1)
		var should_exist := section_index == _active_section_index
		var range_data: Dictionary = ranges[segment_index]
		for component in [
			{"key": "posts", "node_key": "posts_node", "data_key": "posts", "plot_data_key": "plot_posts", "start_key": "post_start", "plot_start_key": "post_plot_start", "count_key": "post_count"},
			{"key": "panels", "node_key": "panels_node", "data_key": "panels", "plot_data_key": "plot_panels", "start_key": "panel_start", "plot_start_key": "panel_plot_start", "count_key": "panel_count"},
			{"key": "details", "node_key": "details_node", "data_key": "details", "plot_data_key": "plot_details", "start_key": "detail_start", "plot_start_key": "detail_plot_start", "count_key": "detail_count"}
		]:
			var master := level_set.get(component["node_key"]) as MultiMeshInstance3D
			var originals: Array = level_set.get(component["data_key"], [])
			var chunks_for_component: Dictionary = visual_chunks.get(component["key"], {})
			var chunk := chunks_for_component.get(section_index) as MultiMeshInstance3D
			var plot_arrays: Array = level_set.get(component["plot_data_key"], [])
			var plot_originals: Array = plot_arrays[section_index] if section_index < plot_arrays.size() else []
			if not is_instance_valid(master) or master.multimesh == null:
				continue
			var range_start := int(range_data.get(component["start_key"], 0))
			var range_count := int(range_data.get(component["count_key"], 0))
			var plot_range_start := int(range_data.get(component["plot_start_key"], 0))
			var range_end := mini(range_start + range_count, originals.size())
			for instance_index in range(range_start, range_end):
				var instance_transform: Transform3D = originals[instance_index] if should_exist else _collapsed_transform(originals[instance_index])
				_queue_multimesh_transform(master, instance_index, instance_transform)
				if is_instance_valid(chunk) and chunk.multimesh != null:
					var local_index := plot_range_start + instance_index - range_start
					if local_index >= 0 and local_index < plot_originals.size():
						var local_transform: Transform3D = plot_originals[local_index] if should_exist else _collapsed_transform(plot_originals[local_index])
						_queue_multimesh_transform(chunk, local_index, local_transform)
			if is_instance_valid(chunk):
				chunk.visible = should_exist




func _refresh_level_set_scope() -> void:
	for level_value in _level_sets.keys():
		_set_level_set_scope(int(level_value))


func _create_multimesh_instance(
	node_name: String,
	mesh: Mesh,
	material: Material,
	transforms: Array[Transform3D],
	level: int,
	component: String
) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	var supports_instance_colors := material is StandardMaterial3D and (material as StandardMaterial3D).vertex_color_use_as_albedo
	multi.use_colors = supports_instance_colors
	multi.mesh = mesh
	multi.instance_count = transforms.size()
	for index in range(transforms.size()):
		var instance_transform: Transform3D = transforms[index]
		multi.set_instance_transform(index, instance_transform)
		if supports_instance_colors:
			multi.set_instance_color(index, FenceMaterialLibraryScript.get_instance_tint(level, component, instance_transform.origin))
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multi
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	instance.layers = 2
	instance.set_meta("fence_level_visual", true)
	_fence_root.add_child(instance)
	return instance


func _set_level_group_progress(level: int, segment_index: int, visible_ratio: float) -> void:
	if not _level_sets.has(level):
		return
	var level_set: Dictionary = _level_sets[level]
	var ranges: Array = level_set.get("ranges", [])
	if segment_index < 0 or segment_index >= ranges.size():
		return
	var segment: Dictionary = _segments[segment_index]
	var section_index := clampi(int(segment.get("section_index", 0)), 0, CAMPUS_PLOT_COUNT - 1)
	var range_data: Dictionary = ranges[segment_index]
	var visual_chunks: Dictionary = level_set.get("visual_chunks", {})
	var posts_chunk := (visual_chunks.get("posts", {}) as Dictionary).get(section_index) as MultiMeshInstance3D
	var panels_chunk := (visual_chunks.get("panels", {}) as Dictionary).get(section_index) as MultiMeshInstance3D
	var details_chunk := (visual_chunks.get("details", {}) as Dictionary).get(section_index) as MultiMeshInstance3D
	_set_instance_range(level_set.get("posts_node") as MultiMeshInstance3D, level_set.get("posts", []), int(range_data.get("post_start", 0)), int(range_data.get("post_count", 0)), visible_ratio, posts_chunk, int(range_data.get("post_plot_start", 0)))
	_set_instance_range(level_set.get("panels_node") as MultiMeshInstance3D, level_set.get("panels", []), int(range_data.get("panel_start", 0)), int(range_data.get("panel_count", 0)), visible_ratio, panels_chunk, int(range_data.get("panel_plot_start", 0)))
	_set_instance_range(level_set.get("details_node") as MultiMeshInstance3D, level_set.get("details", []), int(range_data.get("detail_start", 0)), int(range_data.get("detail_count", 0)), visible_ratio, details_chunk, int(range_data.get("detail_plot_start", 0)))




func _set_level_installation_progress(
	level: int,
	segment_index: int,
	segment_progress: float,
	reverse_travel: bool = false
) -> void:
	if not _level_sets.has(level):
		return
	var level_set: Dictionary = _level_sets[level]
	var ranges: Array = level_set.get("ranges", [])
	if segment_index < 0 or segment_index >= ranges.size():
		return
	var range_data: Dictionary = ranges[segment_index]
	var segment: Dictionary = _segments[segment_index]
	var section_index := clampi(int(segment.get("section_index", 0)), 0, CAMPUS_PLOT_COUNT - 1)
	var visual_chunks: Dictionary = level_set.get("visual_chunks", {})
	var posts_chunk := (visual_chunks.get("posts", {}) as Dictionary).get(section_index) as MultiMeshInstance3D
	var panels_chunk := (visual_chunks.get("panels", {}) as Dictionary).get(section_index) as MultiMeshInstance3D
	var details_chunk := (visual_chunks.get("details", {}) as Dictionary).get(section_index) as MultiMeshInstance3D
	_set_installation_instance_range(
		level_set.get("posts_node") as MultiMeshInstance3D,
		level_set.get("posts", []),
		int(range_data.get("post_start", 0)),
		int(range_data.get("post_count", 0)),
		segment_index,
		segment_progress,
		INSTALL_POSTS_STAGE,
		posts_chunk,
		int(range_data.get("post_plot_start", 0)),
		reverse_travel
	)
	_set_installation_instance_range(
		level_set.get("panels_node") as MultiMeshInstance3D,
		level_set.get("panels", []),
		int(range_data.get("panel_start", 0)),
		int(range_data.get("panel_count", 0)),
		segment_index,
		segment_progress,
		INSTALL_PANELS_STAGE,
		panels_chunk,
		int(range_data.get("panel_plot_start", 0)),
		reverse_travel
	)
	_set_installation_instance_range(
		level_set.get("details_node") as MultiMeshInstance3D,
		level_set.get("details", []),
		int(range_data.get("detail_start", 0)),
		int(range_data.get("detail_count", 0)),
		segment_index,
		segment_progress,
		INSTALL_DETAILS_STAGE,
		details_chunk,
		int(range_data.get("detail_plot_start", 0)),
		reverse_travel
	)


func _set_installation_instance_range(
	instance: MultiMeshInstance3D,
	originals: Array,
	range_start: int,
	range_count: int,
	segment_index: int,
	segment_progress: float,
	_stage: Vector2,
	render_instance: MultiMeshInstance3D = null,
	render_range_start: int = -1,
	reverse_travel: bool = false
) -> void:
	if not is_instance_valid(instance) or instance.multimesh == null:
		return
	if segment_index < 0 or segment_index >= _segments.size():
		return
	var segment: Dictionary = _segments[segment_index]
	var segment_start: Vector3 = segment.get("start", Vector3.ZERO)
	var segment_direction: Vector3 = segment.get("direction", Vector3.RIGHT).normalized()
	var segment_length := maxf(float(segment.get("length", 0.0)), 0.001)
	var safe_start := maxi(range_start, 0)
	var end_index := mini(range_start + range_count, originals.size())
	var safe_progress := clampf(segment_progress, 0.0, 1.0)
	var reveal_window := clampf(1.8 / segment_length, 0.004, 0.03)
	for index in range(safe_start, end_index):
		var original: Transform3D = originals[index]
		var along_ratio := clampf((original.origin - segment_start).dot(segment_direction) / segment_length, 0.0, 1.0)
		var machine_ratio := 1.0 - along_ratio if reverse_travel else along_ratio
		var reveal_start := maxf(machine_ratio - reveal_window * 0.5, 0.0)
		var reveal_end := minf(reveal_start + reveal_window, 1.0)
		var component_progress := clampf((safe_progress - reveal_start) / maxf(reveal_end - reveal_start, 0.0001), 0.0, 1.0)
		var next_transform := _collapsed_transform(original)
		if component_progress > 0.0:
			next_transform = _get_installation_component_transform(original, segment_index, component_progress)
		_queue_multimesh_transform(instance, index, next_transform)
		if is_instance_valid(render_instance) and render_range_start >= 0:
			var chunk_transform := next_transform
			chunk_transform.origin -= render_instance.position
			_queue_multimesh_transform(render_instance, render_range_start + index - range_start, chunk_transform)

func _get_segment_outward_normal(segment: Dictionary) -> Vector3:
	var stored_normal: Variant = segment.get("outward_normal", Vector3.ZERO)
	if stored_normal is Vector3:
		var normal_value: Vector3 = stored_normal
		if normal_value.length_squared() > 0.000001:
			return normal_value.normalized()
	if segment.has("plot_center"):
		var segment_start: Vector3 = segment.get("start", Vector3.ZERO)
		var segment_direction: Vector3 = segment.get("direction", Vector3.RIGHT)
		return FenceGeometryScript.get_outward_normal(
			segment_start,
			segment_direction,
			float(segment.get("length", 0.0)),
			segment.get("plot_center", Vector3.ZERO)
		)
	# Compatibility fallback for isolated legacy/test routes without plot data.
	var legacy_outward := Vector3.BACK
	match str(segment.get("side", "")):
		"north":
			legacy_outward = Vector3.FORWARD
		"east":
			legacy_outward = Vector3.RIGHT
		"west":
			legacy_outward = Vector3.LEFT
	return legacy_outward


func _get_installation_component_transform(
	original: Transform3D,
	segment_index: int,
	progress: float
) -> Transform3D:
	if segment_index < 0 or segment_index >= _segments.size():
		return original
	var segment: Dictionary = _segments[segment_index]
	var inward_normal := Vector3.ZERO
	if segment.has("outward_normal") or segment.has("plot_center"):
		# Production parcel segments use the exact same plot-derived frame as
		# the visible fence and collision geometry.
		inward_normal = -_get_segment_outward_normal(segment)
	else:
		# Preserve the old direction-based behavior for isolated legacy test
		# segments that do not describe a real parcel boundary.
		var legacy_direction: Vector3 = segment.get("direction", Vector3.RIGHT)
		legacy_direction = legacy_direction.normalized()
		inward_normal = Vector3(legacy_direction.z, 0.0, -legacy_direction.x)
		if str(segment.get("side", "")) == "east":
			inward_normal = -inward_normal
	if inward_normal.length_squared() <= 0.001:
		return original
	var rotation_axis := Vector3.UP.cross(inward_normal.normalized()).normalized()
	if rotation_axis.length_squared() <= 0.001:
		return original
	var eased_progress := 0.5 - 0.5 * cos(clampf(progress, 0.0, 1.0) * PI)
	var lay_angle := deg_to_rad(90.0) * (1.0 - eased_progress)
	var lay_rotation := Basis(rotation_axis, lay_angle)
	# Rotate each new component around its foot so it begins flat on the plot,
	# then rises smoothly into the exact transform used by the finished fence.
	var ground_pivot := Vector3(original.origin.x, 0.035, original.origin.z)
	var result := original
	result.origin = ground_pivot + lay_rotation * (original.origin - ground_pivot)
	result.basis = lay_rotation * original.basis
	return result


func _set_level_set_visible(level: int, should_be_visible: bool) -> void:
	if not _level_sets.has(level):
		return
	var level_set: Dictionary = _level_sets[level]
	for key in ["posts_node", "panels_node", "details_node"]:
		var node := level_set.get(key) as MultiMeshInstance3D
		if is_instance_valid(node):
			node.visible = should_be_visible
	var visual_chunks: Dictionary = level_set.get("visual_chunks", {})
	for component_chunks_value in visual_chunks.values():
		var component_chunks: Dictionary = component_chunks_value
		for section_index_value in component_chunks.keys():
			var section_index := int(section_index_value)
			var chunk := component_chunks.get(section_index_value) as MultiMeshInstance3D
			if is_instance_valid(chunk):
				# The compatibility aggregate is not rendered by the player
				# camera. Keep plot-local replacement geometry scoped to the
				# commissioned parcel whenever a level set is enabled.
				chunk.visible = should_be_visible and section_index == _active_section_index




func _set_all_collisions(should_be_visible: bool) -> void:
	for index in range(_segments.size()):
		_set_collision_group_visible(index, should_be_visible)


func _set_base_wooden_fence_visible(_should_be_visible: bool) -> void:
	# These MultiMesh nodes contain all 32 plots. Never hide them globally;
	# the active plot is demolished by collapsing only its instance ranges.
	if is_instance_valid(_old_posts):
		_old_posts.visible = true
	if is_instance_valid(_old_pickets):
		_old_pickets.visible = true


func _set_old_level_group_progress(segment_index: int, visible_ratio: float) -> void:
	if _installed_level == 1:
		_set_old_group_progress(segment_index, visible_ratio)
	else:
		_set_level_group_progress(_installed_level, segment_index, visible_ratio)


func _update_construction_visuals() -> void:
	var active_indices := _get_active_segment_indices()
	if active_indices.is_empty():
		push_error("[FenceConstruction] No fence segments exist for active plot %d." % _active_section_index)
		return

	# The shared wooden buffers and every untouched plot remain enabled.
	_set_base_wooden_fence_visible(true)
	var previous_phase := _phase
	if _pending.is_empty():
		_phase = "idle"
		_crew_motion_phase = "idle"
		_overall_progress = 1.0
		_phase_progress = 1.0
		if _installed_level == 1:
			_set_old_group_progress_for_all(1.0)
			for level in _level_sets.keys():
				_set_level_set_visible(int(level), false)
		else:
			_set_old_group_progress_for_all(0.0)
			for level in _level_sets.keys():
				_set_level_set_visible(int(level), int(level) == _installed_level)
			for index in active_indices:
				_set_level_group_progress(_installed_level, index, 1.0)
		_set_all_collisions(true)
		for index in active_indices:
			_update_gate_for_segment(index, _installed_level, 1.0, 0, 0.0)
		_set_crew_visible(false)
		_machine_phase = "idle"
		_set_machinery_work_enabled(false, "parked_idle")
		_sync_construction_presence()
		return

	var duration_days := maxf(float(_pending.get("duration_days", 30.0)), 1.0)
	var start_date := float(_pending.get("started_at_game_date_unix", _game_date_unix))
	var elapsed_days := maxf((_game_date_unix - start_date) / 86400.0, 0.0)
	_overall_progress = clampf(elapsed_days / duration_days, 0.0, 1.0)
	var target_level := clampi(int(_pending.get("level", _installed_level + 1)), 2, 4)
	_phase = (
		"demolition" if _overall_progress < DEMOLITION_SHARE
		else ("installation" if _overall_progress < DEMOLITION_SHARE + INSTALLATION_SHARE else "finishing")
	)

	if _phase != previous_phase:
		if _installed_level > 1:
			_set_old_group_progress_for_all(0.0)
		_machine_phase = ""
		_machine_segment_visual_progress.clear()
		match _phase:
			"demolition":
				if target_level > 1:
					_set_level_set_visible(target_level, false)
				for index in active_indices:
					_set_old_level_group_progress(index, 1.0)
					_set_collision_group_progress(index, 0.0)
					_update_gate_for_segment(index, _installed_level, 1.0, 0, 0.0)
			"installation":
				# Finish the demolition sweep before any replacement component
				# can appear. The reverse machine routes now start at the exact
				# corner where each demolition route ended.
				for index in active_indices:
					_set_old_level_group_progress(index, 0.0)
					_set_collision_group_progress(index, 0.0, true)
					_update_gate_for_segment(index, 0, 0.0, target_level, 0.0)
				_set_level_set_visible(target_level, true)
				if _installed_level > 1:
					_set_level_set_visible(_installed_level, false)
				for index in active_indices:
					_set_level_installation_progress(target_level, index, 0.0, true)
			"finishing":
				for index in active_indices:
					_set_old_level_group_progress(index, 0.0)
				if _installed_level > 1:
					_set_level_set_visible(_installed_level, false)
				_set_level_set_visible(target_level, true)
				for index in active_indices:
					_set_level_group_progress(target_level, index, 1.0)
					_set_collision_group_visible(index, true)
					_update_gate_for_segment(index, 0, 0.0, target_level, 1.0)

	if _phase == "demolition":
		_phase_progress = clampf(_overall_progress / DEMOLITION_SHARE, 0.0, 1.0)
		if target_level > 1:
			_set_level_set_visible(target_level, false)
		_set_crew_visible(true)
		_set_crew_motion_target(_phase_progress, "demolition")
	elif _phase == "installation":
		_phase_progress = clampf((_overall_progress - DEMOLITION_SHARE) / INSTALLATION_SHARE, 0.0, 1.0)
		_set_level_set_visible(target_level, true)
		_set_crew_visible(true)
		_set_crew_motion_target(_phase_progress, "installation")
	else:
		_phase_progress = clampf((_overall_progress - DEMOLITION_SHARE - INSTALLATION_SHARE) / FINISHING_SHARE, 0.0, 1.0)
		_set_level_set_visible(target_level, true)
		_set_crew_visible(_phase_progress < 1.0)
		_set_crew_exit_target(_phase_progress)
		if is_instance_valid(_machinery_root) and _machine_phase != "inspection_parked":
			_park_machines_for_inspection()

	set_meta("construction_phase", _phase)
	set_meta("construction_progress", _overall_progress)
	set_meta("construction_phase_progress", _phase_progress)
	set_meta("construction_target_level", target_level)
	set_meta("active_section_index", _active_section_index)
	set_meta("active_segment_count", active_indices.size())
	if is_instance_valid(_fence_root):
		_fence_root.set_meta("construction_phase", _phase)
		_fence_root.set_meta("construction_progress", _overall_progress)
	_sync_construction_presence()

func _sync_construction_presence() -> void:
	# Construction actors are scenery only while a paid upgrade is in progress.
	# Keep them completely out of the campus between upgrades.
	var inspection_finished := _phase == "finishing" and _phase_progress >= 1.0
	var construction_active := not _pending.is_empty() and _phase != "idle" and not inspection_finished
	if is_instance_valid(_machinery_root):
		_machinery_root.visible = construction_active
	if not construction_active:
		_set_crew_visible(false)


func _set_old_group_progress_for_all(visible_ratio: float) -> void:
	for index in _get_active_segment_indices():
		_set_old_group_progress(index, visible_ratio)

func _get_fence_surface_material(level: int, component: String) -> Material:
	if level == 4 and component == "panels":
		return ArchitecturalGlassLibrary.create_material()
	return FenceMaterialLibraryScript.create_material(level, component, true)


func _refresh_restored_fence_multimesh(
	instance: MultiMeshInstance3D,
	level: int,
	component: String,
	world_offset: Vector3
) -> void:
	if not is_instance_valid(instance) or instance.multimesh == null:
		return
	var previous := instance.multimesh
	if previous.mesh == null:
		return
	var surface_material := _get_fence_surface_material(level, component)
	var supports_instance_colors := surface_material is StandardMaterial3D and (surface_material as StandardMaterial3D).vertex_color_use_as_albedo
	var refreshed := MultiMesh.new()
	refreshed.transform_format = MultiMesh.TRANSFORM_3D
	refreshed.use_colors = supports_instance_colors
	refreshed.mesh = previous.mesh
	refreshed.instance_count = previous.instance_count
	for index in range(previous.instance_count):
		var instance_transform: Transform3D = previous.get_instance_transform(index)
		refreshed.set_instance_transform(index, instance_transform)
		if supports_instance_colors:
			refreshed.set_instance_color(index, FenceMaterialLibraryScript.get_instance_tint(level, component, instance_transform.origin + world_offset))
	instance.multimesh = refreshed
	instance.material_override = surface_material


func _refresh_restored_gate_materials(gates_root: Node3D) -> void:
	if not is_instance_valid(gates_root):
		return
	for gate_value in gates_root.get_children():
		var gate := gate_value as StaticBody3D
		if not is_instance_valid(gate):
			continue
		var base_gate_mesh := gate.get_node_or_null("GateMesh") as MeshInstance3D
		if is_instance_valid(base_gate_mesh):
			base_gate_mesh.material_override = FenceMaterialLibraryScript.create_material(1, "pickets", true)
		for level in [2, 3, 4]:
			var style_root := gate.get_node_or_null("Upgraded_Gate_Level_%02d" % level) as Node3D
			if not is_instance_valid(style_root):
				continue
			var style_mesh := style_root.get_node_or_null("GateStyleMesh") as MeshInstance3D
			if is_instance_valid(style_mesh):
				style_mesh.material_override = FenceMaterialLibraryScript.create_material(level, "posts", true)
			var glass_mesh := style_root.get_node_or_null("GateArchitecturalGlassPanel") as MeshInstance3D
			if is_instance_valid(glass_mesh):
				glass_mesh.material_override = ArchitecturalGlassLibrary.create_material()


func _build_gate_visual_sets() -> void:
	var gates_root := _fence_root.get_node_or_null("Property_Gates") as Node3D
	if not is_instance_valid(gates_root):
		return
	var materials: Dictionary = {}
	for level in [2, 3, 4]:
		var material := FenceMaterialLibraryScript.create_material(level, "posts", true)
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		materials[level] = material
	for gate_value in gates_root.get_children():
		var gate := gate_value as StaticBody3D
		if not is_instance_valid(gate):
			continue
		var gate_styles: Dictionary = {}
		for level in [2, 3, 4]:
			var style_root := Node3D.new()
			style_root.name = "Upgraded_Gate_Level_%02d" % level
			style_root.visible = false
			gate.add_child(style_root)
			var surface := SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			surface.set_material(materials[level])
			style_root.set_meta("gate_height_metres", CAMPUS_FENCE_HEIGHT_METRES)
			style_root.set_meta("gate_height_matches_fence", true)
			match level:
				2:
					# Concrete piers and infill now rise to the same full height as
					# the installed campus fence instead of stopping at ~2 metres.
					_append_visual_box(surface, Vector3(0.30, CAMPUS_FENCE_HEIGHT_METRES, 0.28), Vector3(-3.72, CAMPUS_FENCE_HEIGHT_METRES * 0.5, 0.0), Color("#AEB4B7"))
					_append_visual_box(surface, Vector3(0.30, CAMPUS_FENCE_HEIGHT_METRES, 0.28), Vector3(3.72, CAMPUS_FENCE_HEIGHT_METRES * 0.5, 0.0), Color("#AEB4B7"))
					_append_visual_box(surface, Vector3(7.16, CAMPUS_FENCE_HEIGHT_METRES - 0.40, 0.20), Vector3(0.0, CAMPUS_FENCE_HEIGHT_METRES * 0.5, 0.0), Color("#C3C8C8"))
					_append_visual_box(surface, Vector3(7.72, 0.15, 0.32), Vector3(0.0, CAMPUS_FENCE_HEIGHT_METRES - 0.075, 0.0), Color("#858D91"))
				3:
					# Steel uprights, rails and pickets share the fence's 3 m top line.
					_append_visual_box(surface, Vector3(0.22, CAMPUS_FENCE_HEIGHT_METRES, 0.22), Vector3(-3.78, CAMPUS_FENCE_HEIGHT_METRES * 0.5, 0.0), Color("#303A40"))
					_append_visual_box(surface, Vector3(0.22, CAMPUS_FENCE_HEIGHT_METRES, 0.22), Vector3(3.78, CAMPUS_FENCE_HEIGHT_METRES * 0.5, 0.0), Color("#303A40"))
					_append_visual_box(surface, Vector3(7.72, 0.11, 0.14), Vector3(0.0, 0.10, 0.0), Color("#A6B1B5"))
					_append_visual_box(surface, Vector3(7.72, 0.11, 0.14), Vector3(0.0, CAMPUS_FENCE_HEIGHT_METRES - 0.10, 0.0), Color("#A6B1B5"))
					for bar_index in range(21):
						var bar_x := lerpf(-3.52, 3.52, float(bar_index) / 20.0)
						_append_visual_box(surface, Vector3(0.095, CAMPUS_FENCE_HEIGHT_METRES - 0.32, 0.095), Vector3(bar_x, CAMPUS_FENCE_HEIGHT_METRES * 0.5, 0.0), Color("#667780"))
				4:
					# Architectural piers and glass infill also meet the full fence line.
					_append_visual_box(surface, Vector3(0.48, CAMPUS_FENCE_HEIGHT_METRES, 0.32), Vector3(-3.74, CAMPUS_FENCE_HEIGHT_METRES * 0.5, 0.0), Color("#D0C8B7"))
					_append_visual_box(surface, Vector3(0.48, CAMPUS_FENCE_HEIGHT_METRES, 0.32), Vector3(3.74, CAMPUS_FENCE_HEIGHT_METRES * 0.5, 0.0), Color("#D0C8B7"))
					_append_visual_box(surface, Vector3(7.72, 0.09, 0.18), Vector3(0.0, CAMPUS_FENCE_HEIGHT_METRES - 0.045, 0.0), Color("#292F32"))
			surface.generate_normals()
			var visual := MeshInstance3D.new()
			visual.name = "GateStyleMesh"
			visual.mesh = surface.commit()
			visual.material_override = materials[level]
			visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			style_root.add_child(visual)
			if level == 4:
				var glass_surface := SurfaceTool.new()
				glass_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
				glass_surface.set_material(ArchitecturalGlassLibrary.create_material())
				_append_visual_box(glass_surface, Vector3(7.08, CAMPUS_FENCE_HEIGHT_METRES - 0.30, 0.10), Vector3(0.0, CAMPUS_FENCE_HEIGHT_METRES * 0.5, 0.0), Color.WHITE)
				glass_surface.generate_normals()
				var glass_visual := MeshInstance3D.new()
				glass_visual.name = "GateArchitecturalGlassPanel"
				glass_visual.mesh = glass_surface.commit()
				glass_visual.material_override = ArchitecturalGlassLibrary.create_material()
				glass_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				glass_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
				style_root.add_child(glass_visual)
			gate_styles[level] = style_root
		_gate_visual_roots[str(gate.name)] = gate_styles


func _append_visual_box(surface: SurfaceTool, size: Vector3, center: Vector3, color: Color) -> void:
	var half := size * 0.5
	var p000 := center + Vector3(-half.x, -half.y, -half.z)
	var p001 := center + Vector3(-half.x, -half.y, half.z)
	var p010 := center + Vector3(-half.x, half.y, -half.z)
	var p011 := center + Vector3(-half.x, half.y, half.z)
	var p100 := center + Vector3(half.x, -half.y, -half.z)
	var p101 := center + Vector3(half.x, -half.y, half.z)
	var p110 := center + Vector3(half.x, half.y, -half.z)
	var p111 := center + Vector3(half.x, half.y, half.z)
	_append_visual_face(surface, p001, p101, p111, p011, color)
	_append_visual_face(surface, p100, p000, p010, p110, color)
	_append_visual_face(surface, p101, p100, p110, p111, color)
	_append_visual_face(surface, p000, p001, p011, p010, color)
	_append_visual_face(surface, p011, p111, p110, p010, color)
	_append_visual_face(surface, p000, p100, p101, p001, color)


func _append_visual_face(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	var face_normal := (b - a).cross(c - a).normalized()
	var uv_u_axis := Vector3.RIGHT
	var uv_v_axis := Vector3.UP
	if absf(face_normal.y) > 0.9:
		uv_v_axis = Vector3.FORWARD
	elif absf(face_normal.x) > 0.9:
		uv_u_axis = Vector3.FORWARD
	_append_visual_vertex(surface, a, color, uv_u_axis, uv_v_axis)
	_append_visual_vertex(surface, b, color, uv_u_axis, uv_v_axis)
	_append_visual_vertex(surface, c, color, uv_u_axis, uv_v_axis)
	_append_visual_vertex(surface, a, color, uv_u_axis, uv_v_axis)
	_append_visual_vertex(surface, c, color, uv_u_axis, uv_v_axis)
	_append_visual_vertex(surface, d, color, uv_u_axis, uv_v_axis)


func _append_visual_vertex(surface: SurfaceTool, point: Vector3, surface_color: Color, uv_u_axis: Vector3, uv_v_axis: Vector3) -> void:
	surface.set_color(surface_color)
	surface.set_uv(Vector2(point.dot(uv_u_axis), point.dot(uv_v_axis)))
	surface.add_vertex(point)


func _update_gate_for_segment(segment_index: int, old_level: int, old_progress: float, new_level: int, new_progress: float) -> void:
	if segment_index < 0 or segment_index >= _segments.size():
		return
	var segment: Dictionary = _segments[segment_index]
	if not bool(segment.get("has_entrance", false)):
		return
	var gate_root := _fence_root.get_node_or_null("Property_Gates") as Node3D
	if not is_instance_valid(gate_root):
		return
	var parcel_number := int(segment.get("section_index", 0)) + 1
	var side_name := str(segment.get("side", "")).capitalize()
	var gate_name := "PropertyGate_%02d_%s" % [parcel_number, side_name]
	var gate := gate_root.get_node_or_null(gate_name) as StaticBody3D
	if not is_instance_valid(gate):
		return
	var original_gate_mesh := gate.get_node_or_null("GateMesh") as MeshInstance3D
	var old_ratio := clampf(old_progress, 0.0, 1.0)
	if is_instance_valid(original_gate_mesh):
		original_gate_mesh.visible = old_level == 1 and old_ratio > 0.0
		original_gate_mesh.scale = Vector3(1.0, old_ratio, 1.0)
	var style_roots: Dictionary = _gate_visual_roots.get(gate_name, {})
	for level in [2, 3, 4]:
		var style_root := style_roots.get(level) as Node3D
		if not is_instance_valid(style_root):
			continue
		var ratio := 0.0
		if level == old_level:
			ratio = old_ratio
		elif level == new_level:
			ratio = clampf(new_progress, 0.0, 1.0)
		style_root.visible = ratio > 0.0
		style_root.scale = Vector3(1.0, ratio, 1.0)


func _create_construction_crew() -> void:
	_worker_profiles = FenceWorkerProfilesScript.get_profiles()
	var board := Label3D.new()
	board.name = "Fence_Construction_Status"
	board.text = "FENCE PATROL · CREW STANDING BY"
	board.font_size = 36
	board.pixel_size = 0.012
	board.modulate = Color("#F3E9D8")
	board.outline_size = 7
	board.outline_modulate = Color("#20272A")
	board.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	board.position = Vector3(0.0, 4.6, 0.0)
	board.visible = false
	add_child(board)
	_status_board = board
	set_meta("expected_worker_count", EXPECTED_WORKER_COUNT)
	set_meta("worker_profile_count", _worker_profiles.size())
	set_meta("worker_model_source", "Digital_World_Worker_GLb")
	set_meta("worker_geometry_style", "complete_worker_glb_with_integrated_clothing")
	set_meta("worker_physics_mode", "character_body_respects_fence_and_gate_colliders")
	set_meta("worker_demolition_interaction", "disabled_hands_off_independent_perimeter_patrol")
	set_meta("worker_interaction_mode", "walk_observe_walk_no_fence_contact")
	set_meta("worker_patrol_timing_mode", "per_worker_independent_speeds_and_observation_pauses")
	set_meta("worker_asset_status", "waiting_for_fence_upgrade")


func _ensure_workers_ready() -> void:
	if _workers.size() == EXPECTED_WORKER_COUNT or _worker_assets_loading or _worker_assets_failed:
		return
	if _worker_profiles.size() != EXPECTED_WORKER_COUNT:
		_worker_profiles = FenceWorkerProfilesScript.get_profiles()
	if _worker_profiles.size() != EXPECTED_WORKER_COUNT:
		_worker_assets_failed = true
		set_meta("worker_asset_status", "invalid_worker_profile_set")
		push_error("[FenceConstruction] The 10-worker profile set is incomplete.")
		return
	_worker_asset_loader = AuthoredSceneLoader.instantiate_scene(REALISTIC_HUMAN_SCENE_PATH, "Realistic Worker Loader") as Node3D
	if not is_instance_valid(_worker_asset_loader):
		_worker_assets_failed = true
		set_meta("worker_asset_status", "human_asset_loader_unavailable")
		push_error("[FenceConstruction] The shared realistic human asset loader could not be created.")
		return
	_worker_asset_loader.name = "Shared_Realistic_Worker_Asset_Loader"
	_worker_asset_loader.set("start_on_ready", false)
	_worker_asset_loader.connect("load_completed", Callable(self, "_on_worker_assets_loaded"))
	_worker_asset_loader.connect("load_failed", Callable(self, "_on_worker_assets_failed"))
	_worker_asset_loader.connect("status_changed", Callable(self, "_on_worker_asset_status"))
	add_child(_worker_asset_loader)
	_worker_assets_loading = true
	set_meta("worker_asset_status", "loading_local_digital_world_worker")
	if is_instance_valid(_status_board):
		_status_board.text = "PREPARING 10 CONSTRUCTION WORKERS"
	_worker_asset_loader.call("begin_loading")


func _on_worker_asset_status(message: String) -> void:
	set_meta("worker_asset_status_message", message)
	if is_instance_valid(_status_board) and _workers.is_empty():
		_status_board.text = "CREW ASSETS · " + message


func _on_worker_assets_failed(message: String) -> void:
	_worker_assets_loading = false
	_worker_assets_failed = true
	set_meta("worker_asset_status", "asset_load_failed")
	set_meta("worker_asset_error", message)
	if is_instance_valid(_status_board):
		_status_board.text = "WORKER ASSETS UNAVAILABLE · CHECK CONNECTION"
	push_warning("[FenceConstruction] The realistic worker assets could not be prepared: " + message)


func _on_worker_assets_loaded() -> void:
	if not is_instance_valid(_worker_asset_loader):
		_worker_assets_loading = false
		_worker_assets_failed = true
		return
	var loader := _worker_asset_loader
	for worker_index in range(EXPECTED_WORKER_COUNT):
		var profile: Dictionary = _worker_profiles[worker_index]
		var human_model := loader.call("create_variant", profile) as Node3D
		if not is_instance_valid(human_model):
			push_warning("[FenceConstruction] Could not assemble worker %02d." % (worker_index + 1))
			continue
		var worker := FenceWorkerActorScript.new() as CharacterBody3D
		if not is_instance_valid(worker):
			human_model.queue_free()
			continue
		worker.call("initialize", human_model, profile, worker_index, self)
		add_child(worker)
		worker.visible = not _pending.is_empty() and _phase != "idle"
		worker.reset_physics_interpolation()
		_workers.append(worker)
	_worker_assets_loading = false
	set_meta("worker_count", _workers.size())
	set_meta("worker_asset_status", "ready" if _workers.size() == EXPECTED_WORKER_COUNT else "partial")
	if _workers.size() != EXPECTED_WORKER_COUNT:
		push_warning("[FenceConstruction] Worker assembly completed with %d of %d characters." % [_workers.size(), EXPECTED_WORKER_COUNT])
	else:
		print("[FenceConstruction] 10 realistic, individually profiled workers are ready.")
	_worker_asset_loader.queue_free()
	_worker_asset_loader = null
	_update_construction_visuals()
	# Reposition once more after the phase has been recalculated. This also
	# handles a cached-asset load that completes synchronously during setup.
	_position_workers_at_current_worksite()


func _position_workers_at_current_worksite() -> void:
	_assign_workers_to_patrol(true)


func _get_worker_patrol_waypoints() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not is_instance_valid(_fence_root):
		return result
	if _inspection_route.is_empty():
		_build_inspection_route()
	if _inspection_route.is_empty() or _inspection_route_length <= 0.01:
		return result

	var route_distance := 0.0
	while route_distance < _inspection_route_length:
		var sample := _get_inspection_route_sample(route_distance)
		var local_fence_position: Vector3 = sample.get("local_position", Vector3.ZERO)
		var outward: Vector3 = sample.get("outward", Vector3.BACK).normalized()
		if outward.length_squared() <= 0.001:
			outward = Vector3.BACK
		result.append({
			"position": _fence_root.to_global(local_fence_position + outward * PATROL_STANDOFF),
			"fence_target": _fence_root.to_global(local_fence_position + Vector3.UP * (CAMPUS_FENCE_HEIGHT_METRES * 0.5)),
			"outward": (_fence_root.global_transform.basis * outward).normalized()
		})
		route_distance += PATROL_WAYPOINT_SPACING
	return result


func _get_worker_patrol_start_index(worker_index: int, waypoint_count: int) -> int:
	if waypoint_count <= 0:
		return 0
	var crew_slot := posmod(worker_index, EXPECTED_WORKER_COUNT)
	return wrapi(
		floori(float(waypoint_count) * float(crew_slot) / float(EXPECTED_WORKER_COUNT)),
		0,
		waypoint_count
	)


func _get_worker_patrol_initial_delay(worker_index: int) -> float:
	# Separate start times so the crew never moves or pauses as one synchronized unit.
	return float(posmod(worker_index * 7, EXPECTED_WORKER_COUNT)) * 0.17


func _assign_workers_to_patrol(should_reposition: bool) -> void:
	if _workers.is_empty():
		return
	_worker_patrol_waypoints = _get_worker_patrol_waypoints()
	if _worker_patrol_waypoints.is_empty():
		return

	for worker_index in range(_workers.size()):
		var worker := _workers[worker_index]
		if not is_instance_valid(worker):
			continue
		var start_index := _get_worker_patrol_start_index(worker_index, _worker_patrol_waypoints.size())
		var waypoint: Dictionary = _worker_patrol_waypoints[start_index]
		var patrol_start: Vector3 = waypoint.get("position", _fence_root.global_position)
		if should_reposition:
			worker.global_position = patrol_start
			worker.reset_physics_interpolation()
		worker.call(
			"set_patrol_route",
			_worker_patrol_waypoints,
			start_index,
			_get_worker_patrol_initial_delay(worker_index)
		)
		worker.call("set_work_enabled", not _clock_paused and not _pending.is_empty())

	set_meta("worker_patrol_waypoint_count", _worker_patrol_waypoints.size())
	set_meta("worker_patrol_mode", "assigned_section_local_roaming_with_inspection_and_social_discussion")
	set_meta("worker_social_discussions_enabled", true)
	set_meta("worker_patrol_standoff_metres", PATROL_STANDOFF)
	set_meta("worker_patrol_contact_enabled", false)


func _get_worker_demolition_spot(worker_index: int) -> Dictionary:
	var active_indices := _get_active_segment_indices()
	if not is_instance_valid(_fence_root) or active_indices.is_empty():
		return {"work_position": global_position, "fence_position": global_position, "direction": Vector3.FORWARD}
	# Ten workers are spread over the four sides of the commissioned plot.
	var segment_indices := [0, 0, 0, 3, 3, 2, 2, 2, 1, 1]
	var along_distances := [12.0, 48.0, 88.0, 24.0, 70.0, 18.0, 62.0, 112.0, 32.0, 95.0]
	var relative_segment_index := clampi(int(segment_indices[worker_index % segment_indices.size()]), 0, active_indices.size() - 1)
	var segment_index := active_indices[relative_segment_index]
	var segment: Dictionary = _segments[segment_index]
	var start: Vector3 = segment.get("start", Vector3.ZERO)
	var direction: Vector3 = segment.get("direction", Vector3.RIGHT)
	direction = direction.normalized()
	var side_normal := Vector3(direction.z, 0.0, -direction.x)
	if str(segment.get("side", "")) == "east":
		side_normal = -side_normal
	var along_distance := minf(float(along_distances[worker_index % along_distances.size()]), float(segment.get("length", 0.0)) - 1.0)
	var fence_position_local := start + direction * along_distance + Vector3.UP * (CAMPUS_FENCE_HEIGHT_METRES * 0.5)
	# The perpendicular points into the plot. Workers stand on its opposite side,
	# outside the fence, with enough clearance for their CharacterBody3D capsule.
	var work_position_local := fence_position_local - Vector3.UP * (CAMPUS_FENCE_HEIGHT_METRES * 0.5) - side_normal * 0.52
	return {
		"work_position": _fence_root.to_global(work_position_local),
		"fence_position": _fence_root.to_global(fence_position_local),
		"direction": direction,
		"segment_index": segment_index
	}


func _get_worker_fence_direction(worker_index: int) -> Vector3:
	return _get_worker_demolition_spot(worker_index).get("direction", Vector3.FORWARD)


func _get_worker_fence_world_target(worker_index: int) -> Vector3:
	var active_indices := _get_active_segment_indices()
	if not is_instance_valid(_fence_root) or active_indices.is_empty():
		return global_position
	if _phase == "demolition":
		return _get_worker_demolition_spot(worker_index).get("fence_position", global_position)
	var active_position := clampi(floori(_crew_segment_cursor_display), 0, active_indices.size() - 1)
	var segment_index := active_indices[active_position]
	var segment: Dictionary = _segments[segment_index]
	var start: Vector3 = segment.get("start", Vector3.ZERO)
	var direction: Vector3 = segment.get("direction", Vector3.RIGHT)
	var local_progress := clampf(_crew_segment_cursor_display - float(active_position), 0.0, 1.0)
	var fence_point := start + direction * (float(segment.get("length", 0.0)) * local_progress)
	fence_point += direction * _worker_along_offset(worker_index) + Vector3.UP * (CAMPUS_FENCE_HEIGHT_METRES * 0.5)
	return _fence_root.to_global(fence_point)


func _get_worker_world_target(worker_index: int) -> Vector3:
	if not is_instance_valid(_fence_root):
		return global_position
	if _phase == "demolition":
		return _get_worker_demolition_spot(worker_index).get("work_position", _fence_root.global_position)
	if _phase == "finishing":
		return _get_inspection_worker_target(worker_index, _crew_exit_progress_display)
	var active_indices := _get_active_segment_indices()
	if active_indices.is_empty():
		return _fence_root.global_position
	var cursor := _crew_segment_cursor_display
	var active_position := clampi(floori(cursor), 0, active_indices.size() - 1)
	var segment_index := active_indices[active_position]
	var segment: Dictionary = _segments[segment_index]
	var local_progress := clampf(cursor - float(active_position), 0.0, 1.0)
	var start: Vector3 = segment.get("start", Vector3.ZERO)
	var direction: Vector3 = segment.get("direction", Vector3.RIGHT)
	var side_normal := Vector3(direction.z, 0.0, -direction.x)
	var work_position := start + direction * (float(segment.get("length", 0.0)) * local_progress)
	return _fence_root.to_global(work_position + _worker_position_offset(worker_index, direction, side_normal))


func _worker_role_for_index(_worker_index: int, _phase_name: String) -> String:
	return "patrol_observer"


func _worker_along_offset(worker_index: int) -> float:
	var along_offsets := [-8.1, -5.4, -2.6, 0.2, 3.0, 5.8, 8.5, -6.8, -0.9, 4.4]
	return float(along_offsets[worker_index % along_offsets.size()])


func _worker_position_offset(worker_index: int, direction: Vector3, side_normal: Vector3) -> Vector3:
	# A staggered work line avoids a parade-ground formation. Each person has
	# a slightly different reach point and alternates sides of the fence line.
	var side_offsets := [1.05, -1.10, 0.92, -1.18, 1.12, -0.96, 1.20, -0.82, 1.14, -1.04]
	var side_offset := float(side_offsets[worker_index % side_offsets.size()])
	return direction * _worker_along_offset(worker_index) + side_normal * side_offset



func _set_machinery_work_enabled(enabled: bool, requested_state: String = "working") -> void:
	var active := enabled and is_instance_valid(_machinery_root)
	var state_name := requested_state if active or requested_state in ["parked_idle", "parked_inspection"] else "clock_paused"
	if is_instance_valid(_machinery_root):
		_machinery_root.set_meta("work_enabled", active)
		_machinery_root.set_meta("machinery_state", state_name)
		_machinery_root.set_meta("animation_playback_enabled", active)
	for machine in [_excavator_root, _telehandler_root]:
		if not is_instance_valid(machine):
			continue
		var individual_state := "idle_parked" if state_name == "parked_idle" else ("inspection_parked" if state_name == "parked_inspection" else state_name)
		machine.set_meta("work_enabled", active)
		machine.set_meta("construction_state", individual_state)
		machine.set_meta("animation_playback_enabled", active)
		machine.set_meta("inspection_stationary", not active and state_name == "parked_inspection")
	for player in [_excavator_animation_player, _telehandler_animation_player]:
		if not is_instance_valid(player):
			continue
		player.set_process(active)
		player.set_physics_process(active)
		if not active:
			player.stop()

func _get_machine_speed_for_phase(duration_days: float, phase_name: String, route_length: float) -> float:
	var phase_share := DEMOLITION_SHARE if phase_name == "demolition" else INSTALLATION_SHARE
	var phase_seconds := maxf(maxf(duration_days, 1.0) * 3.0 * phase_share, 1.0)
	return maxf(route_length, 0.0) / phase_seconds


func _update_machinery(delta: float) -> void:
	if not is_instance_valid(_machinery_root):
		return
	if _pending.is_empty() or _phase == "idle":
		if _machine_phase != "idle":
			_set_machinery_work_enabled(false, "parked_idle")
			_machine_phase = "idle"
		return
	if _clock_paused:
		return
	if _phase == "finishing":
		if _machine_phase != "inspection_parked":
			_park_machines_for_inspection()
		return
	if _phase not in ["demolition", "installation"]:
		return
	if not bool(get_meta("machine_routes_valid", false)):
		_set_machinery_work_enabled(false, "parked_idle")
		set_meta("machinery_route_error", "two_independent_contiguous_half_perimeters_required")
		return

	var is_installation := _phase == "installation"
	var phase_name := "installation" if is_installation else "demolition"
	if _machine_phase != _phase:
		_machine_phase = _phase
		_machine_segment_visual_progress.clear()
		if _machine_initial_sync_pending:
			_machine_distance = _phase_progress * _machine_route_length
			_telehandler_distance = _phase_progress * _telehandler_route_length
		else:
			_machine_distance = 0.0
			_telehandler_distance = 0.0
		_machine_initial_sync_pending = false
		_set_machinery_work_enabled(true, "working_%s" % phase_name)

	var duration_days := maxf(float(_pending.get("duration_days", 30.0)), 1.0)
	var machine_route: Array[Dictionary] = _machine_install_route if is_installation else _machine_route
	var telehandler_route: Array[Dictionary] = _telehandler_install_route if is_installation else _telehandler_route
	var required_speed := _get_machine_speed_for_phase(duration_days, phase_name, _machine_route_length)
	var telehandler_speed := _get_machine_speed_for_phase(duration_days, phase_name, _telehandler_route_length)
	var target_distance := clampf(_phase_progress, 0.0, 1.0) * _machine_route_length
	var telehandler_target_distance := clampf(_phase_progress, 0.0, 1.0) * _telehandler_route_length
	_machine_distance = move_toward(_machine_distance, target_distance, required_speed * maxf(delta, 0.0))
	_telehandler_distance = move_toward(_telehandler_distance, telehandler_target_distance, telehandler_speed * maxf(delta, 0.0))
	var route_distance := clampf(_machine_distance, 0.0, _machine_route_length)
	var telehandler_route_distance := clampf(_telehandler_distance, 0.0, _telehandler_route_length)

	# Both chassis stay centered on the exact canonical fence edge. The
	# excavator and telehandler never take an inside-plot or roadside offset.
	_place_machine_on_route(_excavator_root, machine_route, route_distance, 0.0, _excavator_yaw_offset)
	_place_machine_on_route(_telehandler_root, telehandler_route, telehandler_route_distance, 0.0, _telehandler_yaw_offset)
	_apply_machine_route_fence_progress(machine_route, route_distance, phase_name, int(_pending.get("level", _installed_level + 1)))
	_apply_machine_route_fence_progress(telehandler_route, telehandler_route_distance, phase_name, int(_pending.get("level", _installed_level + 1)))
	_animate_excavator()
	_animate_telehandler()
	_machinery_root.set_meta("work_enabled", true)
	_machinery_root.set_meta("machinery_state", "working_%s" % phase_name)
	set_meta("machinery_state", "working_%s" % phase_name)
	set_meta("machinery_progress", clampf(route_distance / maxf(_machine_route_length, 0.001), 0.0, 1.0))
	set_meta("telehandler_progress", clampf(telehandler_route_distance / maxf(_telehandler_route_length, 0.001), 0.0, 1.0))
	set_meta("machinery_speed_metres_per_second", required_speed)
	set_meta("telehandler_speed_metres_per_second", telehandler_speed)
	set_meta("demolition_time_budget_seconds", duration_days * 3.0 * DEMOLITION_SHARE)
	set_meta("installation_time_budget_seconds", duration_days * 3.0 * INSTALLATION_SHARE)
	set_meta("machinery_fence_standoff_metres", 0.0)
	set_meta("excavator_route_sides", ["south", "west"])
	set_meta("telehandler_route_sides", ["north", "east"])


func _apply_machine_route_fence_progress(
	route: Array[Dictionary],
	route_distance: float,
	phase_name: String,
	target_level: int
) -> void:
	var remaining_distance := maxf(route_distance, 0.0)
	for route_segment in route:
		var segment_length := maxf(float(route_segment.get("length", 0.0)), 0.001)
		var segment_index := int(route_segment.get("segment_index", -1))
		var segment_progress := clampf(remaining_distance / segment_length, 0.0, 1.0)
		var progress_key := "%s:%d" % [phase_name, segment_index]
		var previous_progress := float(_machine_segment_visual_progress.get(progress_key, -1.0))
		if previous_progress < 0.0 or absf(segment_progress - previous_progress) >= 0.005 or segment_progress >= 0.999:
			if phase_name == "demolition":
				_set_old_level_group_progress(segment_index, 1.0 - segment_progress)
				_set_collision_group_progress(segment_index, segment_progress)
				_update_gate_for_segment(segment_index, _installed_level, 1.0 - segment_progress, 0, 0.0)
			else:
				_set_level_installation_progress(target_level, segment_index, segment_progress, bool(route_segment.get("reverse_travel", false)))
				_set_collision_group_progress(segment_index, segment_progress, bool(route_segment.get("reverse_travel", false)))
				_update_gate_for_segment(segment_index, 0, 0.0, target_level, segment_progress)
			_machine_segment_visual_progress[progress_key] = segment_progress
		remaining_distance = maxf(remaining_distance - segment_length, 0.0)


func _park_machines_for_inspection() -> void:
	if not is_instance_valid(_machinery_root) or not is_instance_valid(_fence_root):
		return
	var parking_by_section: Dictionary = _machinery_root.get_meta("parking_positions_by_section", {})
	var section_parking: Dictionary = parking_by_section.get(_active_section_index, {})
	var fallback_center: Vector3 = _segments[0].get("plot_center", Vector3.ZERO) if not _segments.is_empty() else Vector3.ZERO
	var excavator_local: Vector3 = section_parking.get("excavator", fallback_center + Vector3(102.0, 0.0, -10.0))
	var telehandler_local: Vector3 = section_parking.get("telehandler", fallback_center + Vector3(102.0, 0.0, 10.0))
	if is_instance_valid(_excavator_root):
		_excavator_root.global_position = _fence_root.to_global(excavator_local)
		var excavator_rotation := _excavator_root.global_rotation
		excavator_rotation.y = _excavator_parked_yaw
		_excavator_root.global_rotation = excavator_rotation
		_excavator_root.set_meta("parking_surface", "asphalt_road")
		_excavator_root.set_meta("inspection_parked", true)
		_excavator_root.set_meta("inspection_parking_local_position", excavator_local)
	if is_instance_valid(_telehandler_root):
		_telehandler_root.global_position = _fence_root.to_global(telehandler_local)
		var telehandler_rotation := _telehandler_root.global_rotation
		telehandler_rotation.y = _telehandler_parked_yaw
		_telehandler_root.global_rotation = telehandler_rotation
		_telehandler_root.set_meta("parking_surface", "asphalt_road")
		_telehandler_root.set_meta("inspection_parked", true)
		_telehandler_root.set_meta("inspection_parking_local_position", telehandler_local)
	_machine_phase = "inspection_parked"
	_set_machinery_work_enabled(false, "parked_inspection")
	_machinery_root.set_meta("machinery_state", "inspection_parked")
	_machinery_root.set_meta("inspection_parking_section_index", _active_section_index)
	set_meta("machinery_state", "inspection_parked")
	set_meta("machinery_stationary_during_inspection", true)

func _place_machine_on_route(
	machine: Node3D,
	route: Array[Dictionary],
	distance: float,
	_side_offset: float,
	yaw_offset: float
) -> void:
	if not is_instance_valid(machine) or route.is_empty():
		return
	var route_length := 0.0
	for route_segment in route:
		route_length += maxf(float(route_segment.get("length", 0.0)), 0.0)
	var remaining := clampf(distance, 0.0, route_length)
	var chosen: Dictionary = route[route.size() - 1]
	var local_distance := float(chosen.get("length", 0.0))
	for route_segment in route:
		var segment_length := maxf(float(route_segment.get("length", 0.0)), 0.0)
		if remaining <= segment_length:
			chosen = route_segment
			local_distance = remaining
			break
		remaining -= segment_length
	var segment_direction: Vector3 = chosen.get("direction", Vector3.RIGHT).normalized()
	var reverse_travel := bool(chosen.get("reverse_travel", false))
	var travel_direction_local := -segment_direction if reverse_travel else segment_direction
	var distance_ratio := clampf(local_distance / maxf(float(chosen.get("length", 0.0)), 0.001), 0.0, 1.0)
	if reverse_travel:
		distance_ratio = 1.0 - distance_ratio
	var start: Vector3 = chosen.get("start", Vector3.ZERO)
	var fence_line_position := start + segment_direction * (float(chosen.get("length", 0.0)) * distance_ratio)
	machine.global_position = _fence_root.to_global(fence_line_position)

	# Route directions are stored in fence-local space, while vehicle yaw is
	# world-space. Transform the travel vector before deriving the chassis yaw;
	# never add a side-facing quarter-turn to the route heading.
	var travel_direction_world := _fence_root.global_transform.basis * travel_direction_local
	travel_direction_world.y = 0.0
	if travel_direction_world.length_squared() <= 0.001:
		return
	travel_direction_world = travel_direction_world.normalized()
	var route_heading := atan2(-travel_direction_world.x, -travel_direction_world.z) + yaw_offset
	machine.global_rotation.y = route_heading
	var chassis_forward := -machine.global_transform.basis.z.normalized()
	machine.set_meta("route_travel_direction_world", travel_direction_world)
	machine.set_meta("route_heading_world_radians", route_heading)
	machine.set_meta("route_heading_alignment_dot", chassis_forward.dot(travel_direction_world))
	machine.set_meta("fence_contact_point_world", _fence_root.to_global(fence_line_position + Vector3.UP * (CAMPUS_FENCE_HEIGHT_METRES * 0.5)))
	machine.set_meta("fence_contact_segment_index", int(chosen.get("segment_index", -1)))
	machine.set_meta("machine_boundary_alignment", "canonical_fence_centerline")
	machine.set_meta("machine_boundary_offset_metres", 0.0)

func _update_machine_fence_contact(machine: Node3D) -> void:
	if not is_instance_valid(machine) or not is_instance_valid(_old_collisions):
		return
	var contact_target: Vector3 = machine.get_meta("fence_contact_point_world", machine.global_position)
	var ray_origin := machine.global_position + Vector3.UP * (CAMPUS_FENCE_HEIGHT_METRES * 0.5)
	if ray_origin.distance_to(contact_target) < 0.25:
		machine.set_meta("fence_contact_detected", false)
		return
	var world := get_world_3d()
	if world == null:
		machine.set_meta("fence_contact_detected", false)
		return
	var query := PhysicsRayQueryParameters3D.create(ray_origin, contact_target)
	query.collision_mask = 1
	var machine_collision := machine.get_node_or_null("Machine_Collision") as StaticBody3D
	if is_instance_valid(machine_collision):
		query.exclude = [machine_collision.get_rid()]
	var hit := world.direct_space_state.intersect_ray(query)
	var contacted: bool = not hit.is_empty() and hit.get("collider") == _old_collisions
	machine.set_meta("fence_contact_detected", contacted)
	machine.set_meta("fence_contact_point", hit.get("position", Vector3.ZERO) if contacted else Vector3.ZERO)
	machine.set_meta("fence_contact_state", "touching_fence" if contacted else "approaching_fence")
	if not contacted:
		_machine_last_contact_points.erase(machine.get_instance_id())
		return

	# As the bucket/forks travel along the outside face, queue one picket for each
	# new 30 cm of physical contact. A held contact alone does not clear the wall.
	var machine_id := machine.get_instance_id()
	var contact_position: Vector3 = hit.get("position", contact_target)
	var previous_contact: Vector3 = _machine_last_contact_points.get(machine_id, Vector3(INF, INF, INF))
	if previous_contact.distance_to(contact_position) >= 0.30:
		_machine_last_contact_points[machine_id] = contact_position
		_queue_contacted_fence_picket(
			int(machine.get_meta("fence_contact_segment_index", -1)),
			contact_position,
			"machine:%s" % str(machine.get_meta("machine_type", "construction_vehicle"))
		)


func _queue_contacted_fence_picket(segment_index: int, world_contact: Vector3, source_name: String) -> void:
	if _phase != "demolition" or _installed_level != 1:
		return
	if not is_instance_valid(_fence_root):
		return
	if not is_instance_valid(_old_pickets) or _old_pickets.multimesh == null:
		return
	if segment_index < 0 or segment_index >= _segments.size():
		return
	var segment: Dictionary = _segments[segment_index]
	var first := maxi(int(segment.get("picket_start", 0)), 0)
	var last := mini(first + int(segment.get("picket_count", 0)), _old_picket_transforms.size())
	var local_target := _fence_root.to_local(world_contact)
	var nearest_index := -1
	var nearest_distance_squared := INF
	for picket_index in range(first, last):
		if _worker_removed_pickets.has(picket_index):
			continue
		var picket_position := _old_picket_transforms[picket_index].origin
		var distance_squared := Vector2(
			picket_position.x - local_target.x,
			picket_position.z - local_target.z
		).length_squared()
		if distance_squared < nearest_distance_squared:
			nearest_distance_squared = distance_squared
			nearest_index = picket_index
	if nearest_index < 0 or nearest_distance_squared > 0.46 * 0.46:
		return
	_worker_removed_pickets[nearest_index] = "pending"
	_pending_worker_picket_removals.append({
		"index": nearest_index,
		"worker_index": -1,
		"segment_index": segment_index,
		"source": source_name,
		"progress": 0.0
	})
	set_meta("last_machine_removed_picket_index", nearest_index)
	set_meta("last_machine_removal_source", source_name)


func _on_worker_fence_picket_pull_completed(_worker_index: int, _segment_index: int, _fence_target: Vector3) -> void:
	# Legacy callback intentionally does nothing: only machinery can move fence pieces.
	return


func _update_worker_picket_removals(delta: float) -> void:
	if _pending_worker_picket_removals.is_empty():
		return
	if not is_instance_valid(_old_pickets) or _old_pickets.multimesh == null or not is_instance_valid(_fence_root):
		_pending_worker_picket_removals.clear()
		return
	var remaining_events: Array[Dictionary] = []
	for event_value in _pending_worker_picket_removals:
		var event: Dictionary = event_value
		var picket_index := int(event.get("index", -1))
		if picket_index < 0 or picket_index >= _old_picket_transforms.size():
			continue
		var progress := clampf(float(event.get("progress", 0.0)) + delta / 0.42, 0.0, 1.0)
		var original := _old_picket_transforms[picket_index]
		var segment_index := int(event.get("segment_index", -1))
		var segment: Dictionary = _segments[segment_index] if segment_index >= 0 and segment_index < _segments.size() else {}
		var axis: Vector3 = segment.get("direction", Vector3.RIGHT).normalized()
		if str(segment.get("side", "")) == "east":
			axis = -axis
		var next_transform := original
		if progress >= 1.0:
			next_transform = _collapsed_transform(original)
			_worker_removed_pickets[picket_index] = "completed"
		else:
			var eased := 0.5 - 0.5 * cos(progress * PI)
			var rotation_basis := Basis(axis, -1.12 * eased)
			var pivot := original.origin - Vector3.UP * (CAMPUS_FENCE_HEIGHT_METRES * 0.5)
			next_transform.origin = pivot + rotation_basis * (original.origin - pivot)
			next_transform.basis = rotation_basis * original.basis
			event["progress"] = progress
			remaining_events.append(event)
		_queue_multimesh_transform(_old_pickets, picket_index, next_transform)
		_queue_old_visual_chunk_transform(segment_index, "pickets", picket_index, next_transform)
	_pending_worker_picket_removals = remaining_events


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
	# The imported telehandler has separate boom, extension, and fork pivots.
	# Animate those nodes directly while the wheel clip rolls continuously.
	var reach_cycle := 0.5 - 0.5 * cos(_animation_clock * 1.55)
	if is_instance_valid(_telehandler_boom):
		_telehandler_boom.rotation = _telehandler_boom_rest_rotation + Vector3(deg_to_rad(-9.0 * reach_cycle), 0.0, 0.0)
	if is_instance_valid(_telehandler_extension):
		_telehandler_extension.position = _telehandler_extension_rest_position + Vector3(0.0, 0.0, 0.24 * reach_cycle)
	if is_instance_valid(_telehandler_forks):
		_telehandler_forks.rotation = _telehandler_forks_rest_rotation + Vector3(deg_to_rad(10.0 * reach_cycle), 0.0, 0.0)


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


func _set_crew_visible(should_be_visible: bool) -> void:
	var inspection_finished := _phase == "finishing" and _phase_progress >= 1.0
	var crew_active := should_be_visible and not _pending.is_empty() and _phase != "idle" and not inspection_finished
	for worker in _workers:
		if not is_instance_valid(worker):
			continue
		worker.visible = crew_active
		worker.call("set_work_enabled", crew_active and not _clock_paused)
	if is_instance_valid(_status_board):
		_status_board.visible = crew_active or (not _pending.is_empty() and _worker_assets_loading)
	if is_instance_valid(_status_board) and not crew_active and not _worker_assets_loading:
		_status_board.text = "FENCE PATROL · CREW STANDING BY"


func _move_crew_along_active_segment(segment_cursor: float, phase_name: String) -> void:
	# Compatibility display hook only. Patrol actors own their own movement.
	if not is_instance_valid(_status_board) or not is_instance_valid(_fence_root):
		return
	var active_indices := _get_active_segment_indices()
	if active_indices.is_empty():
		return
	var active_position := clampi(floori(segment_cursor), 0, active_indices.size() - 1)
	var segment: Dictionary = _segments[active_indices[active_position]]
	var start: Vector3 = segment.get("start", Vector3.ZERO)
	_status_board.global_position = _fence_root.to_global(start + Vector3(0.0, 4.8, 0.0))
	_status_board.text = "FENCE PATROL · %s · %d WORKERS" % [
		phase_name.to_upper(), _workers.size()
	]


func _build_inspection_route() -> void:
	_inspection_route.clear()
	_inspection_route_length = 0.0
	# The crew patrols the four sides of the active starter parcel in order.
	# This follows the real fence segments instead of walking to an off-site depot.
	for segment_value in _segments:
		var segment: Dictionary = segment_value
		if int(segment.get("section_index", -1)) != _active_section_index:
			continue
		var segment_length := maxf(float(segment.get("length", 0.0)), 0.0)
		if segment_length <= 0.1:
			continue
		_inspection_route.append(segment.duplicate(true))
		_inspection_route_length += segment_length
	set_meta("inspection_route_segment_count", _inspection_route.size())
	set_meta("inspection_route_length_metres", _inspection_route_length)
	set_meta("inspection_walk_speed_metres_per_second", INSPECTION_WALK_SPEED)


func _get_inspection_route_sample(route_distance: float) -> Dictionary:
	if _inspection_route.is_empty() or _inspection_route_length <= 0.01:
		return {
			"local_position": Vector3.ZERO,
			"outward": Vector3.BACK,
			"direction": Vector3.RIGHT,
			"segment_index": -1
		}
	var remaining_distance := fposmod(route_distance, _inspection_route_length)
	for route_index in range(_inspection_route.size()):
		var segment: Dictionary = _inspection_route[route_index]
		var segment_length := maxf(float(segment.get("length", 0.0)), 0.0)
		if remaining_distance <= segment_length or route_index == _inspection_route.size() - 1:
			var direction: Vector3 = segment.get("direction", Vector3.RIGHT)
			direction = direction.normalized()
			var start: Vector3 = segment.get("start", Vector3.ZERO)
			var outward := _get_segment_outward_normal(segment)
			return {
				"local_position": start + direction * clampf(remaining_distance, 0.0, segment_length),
				"outward": outward,
				"direction": direction,
				"segment_index": route_index
			}
		remaining_distance -= segment_length
	return {
		"local_position": Vector3.ZERO,
		"outward": Vector3.BACK,
		"direction": Vector3.RIGHT,
		"segment_index": -1
	}


func _get_inspection_worker_target(worker_index: int, inspection_progress: float) -> Vector3:
	if not is_instance_valid(_fence_root):
		return global_position
	if _inspection_route.is_empty():
		_build_inspection_route()
	if _inspection_route.is_empty():
		return _fence_root.global_position
	var crew_spacing_count := maxi(EXPECTED_WORKER_COUNT, _workers.size())
	var start_offset := _inspection_route_length * float(worker_index % crew_spacing_count) / float(crew_spacing_count)
	var duration_days := maxf(float(_pending.get("duration_days", 30.0)), 1.0)
	var inspection_seconds := maxf(duration_days * 3.0 * FINISHING_SHARE, 1.0)
	var travelled_distance := clampf(inspection_progress, 0.0, 1.0) * inspection_seconds * INSPECTION_WALK_SPEED
	var sample := _get_inspection_route_sample(start_offset + travelled_distance + INSPECTION_TARGET_LEAD)
	var local_target: Vector3 = sample.get("local_position", Vector3.ZERO)
	var outward: Vector3 = sample.get("outward", Vector3.BACK)
	return _fence_root.to_global(local_target + outward * INSPECTION_WALK_STANDOFF)


func _move_crew_to_exit(_exit_progress: float) -> void:
	if is_instance_valid(_status_board) and is_instance_valid(_fence_root):
		var board_sample := _get_inspection_route_sample(0.0)
		var board_position: Vector3 = board_sample.get("local_position", Vector3.ZERO)
		_status_board.global_position = _fence_root.to_global(board_position + Vector3(0.0, 4.8, 0.0))
		_status_board.text = "FENCE PATROL · %d WORKERS" % _workers.size()
