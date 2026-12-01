extends Node3D
## Controls the visible, section-by-section fence demolition and installation.
## Timeline is supplied by the authoritative in-game clock in digitalworld_game.gd.

const DEMOLITION_SHARE := 0.40
const INSTALLATION_SHARE := 0.50
const FINISHING_SHARE := 0.10
const PANEL_LENGTH := 3.0
const INSTALL_POSTS_STAGE := Vector2(0.01, 0.54)
const INSTALL_PANELS_STAGE := Vector2(0.26, 0.86)
const INSTALL_DETAILS_STAGE := Vector2(0.70, 1.0)
const INSPECTION_WALK_SPEED := 0.72
const INSPECTION_WALK_STANDOFF := 0.90
const INSPECTION_TARGET_LEAD := 0.85
const EXPECTED_WORKER_COUNT := 10
const EXCAVATOR_FENCE_STANDOFF := 2.0
const TELEHANDLER_FENCE_STANDOFF := 2.0
const FENCE_VISUAL_CHUNK_VISIBILITY_END := 205.0
const RealisticHumanScene: PackedScene = preload("res://scenes/realistic_human_character.tscn")
const FenceWorkerActorScript = preload("res://scripts/world/fence_worker_actor.gd")
const FenceWorkerProfilesScript = preload("res://scripts/world/fence_worker_profiles.gd")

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
	var updates_by_instance: Dictionary = {}
	for update_value in queued_updates.values():
		var update: Dictionary = update_value
		var instance := update.get("instance") as MultiMeshInstance3D
		if not is_instance_valid(instance) or instance.multimesh == null:
			continue
		var instance_index := int(update.get("index", -1))
		if instance_index < 0 or instance_index >= instance.multimesh.instance_count:
			continue
		var instance_id := instance.get_instance_id()
		if not updates_by_instance.has(instance_id):
			updates_by_instance[instance_id] = {"instance": instance, "updates": []}
		var instance_updates: Array = updates_by_instance[instance_id]["updates"]
		instance_updates.append(update)

	var applied_update_count := 0
	for group_value in updates_by_instance.values():
		var group: Dictionary = group_value
		var instance := group.get("instance") as MultiMeshInstance3D
		if not is_instance_valid(instance) or instance.multimesh == null:
			continue
		var multimesh := instance.multimesh
		if multimesh.transform_format != MultiMesh.TRANSFORM_3D:
			continue
		# Write the packed transform buffer in one batch per MultiMesh. On
		# Godot 4.7, repeated set_instance_transform calls can leave the
		# CPU-side instance readback stale for these large generated buffers.
		var stride := 12
		if multimesh.use_colors:
			stride += 4
		if multimesh.use_custom_data:
			stride += 4
		var packed_buffer: PackedFloat32Array = multimesh.buffer
		for update_value in group.get("updates", []):
			var update: Dictionary = update_value
			var instance_index := int(update.get("index", -1))
			if instance_index < 0 or instance_index >= multimesh.instance_count:
				continue
			var target_transform: Transform3D = update.get("transform", Transform3D.IDENTITY)
			var offset := instance_index * stride
			if offset + 11 >= packed_buffer.size():
				continue
			var basis := target_transform.basis
			var origin := target_transform.origin
			packed_buffer[offset] = basis.x.x
			packed_buffer[offset + 1] = basis.y.x
			packed_buffer[offset + 2] = basis.z.x
			packed_buffer[offset + 3] = origin.x
			packed_buffer[offset + 4] = basis.x.y
			packed_buffer[offset + 5] = basis.y.y
			packed_buffer[offset + 6] = basis.z.y
			packed_buffer[offset + 7] = origin.y
			packed_buffer[offset + 8] = basis.x.z
			packed_buffer[offset + 9] = basis.y.z
			packed_buffer[offset + 10] = basis.z.z
			packed_buffer[offset + 11] = origin.z
			applied_update_count += 1
		multimesh.buffer = packed_buffer
		if instance == _old_posts:
			for update_value in group.get("updates", []):
				var update: Dictionary = update_value
				if int(update.get("index", -1)) == 0:
					var target_transform: Transform3D = update.get("transform", Transform3D.IDENTITY)
					print("FENCE_POST_FLUSH_READBACK: node=%s id=%d requested_y=%.2f actual_y=%.2f" % [
						instance.name,
						instance.get_instance_id(),
						target_transform.origin.y,
						multimesh.get_instance_transform(0).origin.y
					])
					break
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
	_active_section_index = clampi(int(pending_upgrade.get("section_index", active_section_index)), 0, 15)
	_fence_root.set_meta("active_construction_section_index", _active_section_index)
	_build_inspection_route()
	_old_posts = _fence_root.get_node_or_null("Fence_Posts") as MultiMeshInstance3D
	_old_pickets = _fence_root.get_node_or_null("Fence_Vertical_Pickets") as MultiMeshInstance3D
	_old_collisions = _fence_root.get_node_or_null("Fence_Collisions") as StaticBody3D
	_old_post_visual_chunks.clear()
	_old_picket_visual_chunks.clear()
	for section_index in range(16):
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
	set_meta("installation_stage_posts", INSTALL_POSTS_STAGE)
	set_meta("installation_stage_panels", INSTALL_PANELS_STAGE)
	set_meta("installation_stage_details", INSTALL_DETAILS_STAGE)
	_create_construction_crew()
	configure_state(installed_level, pending_upgrade, game_date_unix)


func configure_state(installed_level: int, pending_upgrade: Dictionary, game_date_unix: float, active_section_index: int = -1) -> void:
	if not is_instance_valid(_fence_root):
		return
	var next_level := clampi(installed_level, 1, 4)
	var requested_section_index := int(pending_upgrade.get("section_index", active_section_index))
	if requested_section_index < 0:
		requested_section_index = _active_section_index
	var next_section_index := clampi(requested_section_index, 0, 15)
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
		_pending_multimesh_transforms.clear()
	_active_section_index = next_section_index
	_fence_root.set_meta("active_construction_section_index", _active_section_index)
	_installed_level = next_level
	_pending = pending_upgrade.duplicate(true)
	_game_date_unix = game_date_unix
	var target_level := int(_pending.get("level", 0)) if not _pending.is_empty() else _installed_level
	if _installed_level > 1:
		_ensure_level_set(_installed_level)
	if not _pending.is_empty() and target_level > 1:
		_ensure_level_set(target_level)
		_ensure_workers_ready()
	if active_section_changed:
		_refresh_level_set_scope()
		_build_inspection_route()
		if is_instance_valid(_machinery_root):
			_build_machine_route()
	_update_construction_visuals()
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
	_set_machinery_work_enabled(not should_pause and _phase == "demolition")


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
	_excavator_yaw_offset = float(_excavator_root.get_meta("route_yaw_offset", _excavator_root.rotation.y)) if is_instance_valid(_excavator_root) else 0.0
	_telehandler_yaw_offset = float(_telehandler_root.get_meta("route_yaw_offset", _telehandler_root.rotation.y)) if is_instance_valid(_telehandler_root) else 0.0
	_build_machine_route()
	set_meta("machinery_count", int(is_instance_valid(_excavator_root)) + int(is_instance_valid(_telehandler_root)))
	set_meta("machinery_route_length_metres", _machine_route_length)
	set_meta("telehandler_route_length_metres", _telehandler_route_length)
	set_meta("machinery_control_mode", "time_scaled_fence_edge_demolition_drive")
	_sync_construction_presence()
	_set_machinery_work_enabled(not _clock_paused and _phase == "demolition")
	_update_machinery(0.0)


func _build_machine_route() -> void:
	_machine_route.clear()
	_telehandler_route.clear()
	_machine_route_length = 0.0
	_telehandler_route_length = 0.0
	# The excavator and telehandler take opposite long sides of the owned plot.
	# They work in parallel instead of driving nose-to-tail or jumping corners.
	for segment_value in _segments:
		var segment: Dictionary = segment_value
		if int(segment.get("section_index", -1)) != _active_section_index:
			continue
		var side_name := str(segment.get("side", ""))
		if side_name == "south":
			var excavator_leg := segment.duplicate(true)
			excavator_leg["reverse_travel"] = false
			_machine_route.append(excavator_leg)
			_machine_route_length += float(segment.get("length", 0.0))
		elif side_name == "north":
			var telehandler_leg := segment.duplicate(true)
			telehandler_leg["reverse_travel"] = true
			_telehandler_route.append(telehandler_leg)
			_telehandler_route_length += float(segment.get("length", 0.0))
	if _machine_route.is_empty() or _telehandler_route.is_empty():
		_machine_route.clear()
		_telehandler_route.clear()
		_machine_route_length = 0.0
		_telehandler_route_length = 0.0
		for segment_value in _segments:
			var segment: Dictionary = segment_value
			if int(segment.get("section_index", -1)) != _active_section_index:
				continue
			var route_segment := segment.duplicate(true)
			route_segment["reverse_travel"] = false
			_machine_route.append(route_segment)
			_telehandler_route.append(route_segment.duplicate(true))
			_machine_route_length += float(segment.get("length", 0.0))
			_telehandler_route_length += float(segment.get("length", 0.0))


func _process(delta: float) -> void:
	_animation_clock += delta
	_update_worker_picket_removals(delta)
	_update_machinery(delta)
	if _workers.is_empty():
		return
	if _phase == "demolition" or _phase == "installation":
		var duration_days := maxf(float(_pending.get("duration_days", 30.0)), 1.0)
		var phase_share := DEMOLITION_SHARE if _phase == "demolition" else INSTALLATION_SHARE
		var active_segment_count := maxi(get_active_segment_count(), 1)
		var route_speed := float(active_segment_count) / maxf(duration_days * 3.0 * phase_share, 1.0)
		_crew_segment_cursor_display = move_toward(_crew_segment_cursor_display, _crew_segment_cursor_target, delta * route_speed * 1.2)
		_move_crew_along_active_segment(_crew_segment_cursor_display, _phase)
	elif _phase == "finishing":
		var finishing_duration_days := maxf(float(_pending.get("duration_days", 30.0)), 1.0)
		var inspection_duration_seconds := maxf(finishing_duration_days * 3.0 * FINISHING_SHARE, 1.0)
		_crew_exit_progress_display = move_toward(_crew_exit_progress_display, _crew_exit_progress_target, delta / inspection_duration_seconds)
		_move_crew_to_exit(_crew_exit_progress_display)


func _set_crew_motion_target(segment_cursor: float, phase_name: String) -> void:
	if _crew_motion_phase != phase_name:
		_crew_segment_cursor_display = segment_cursor
		if phase_name == "demolition":
			_crew_demolition_targets_set = false
	_crew_motion_phase = phase_name
	_crew_segment_cursor_target = segment_cursor


func _set_crew_exit_target(exit_progress: float) -> void:
	var entering_inspection := _crew_motion_phase != "finishing"
	if entering_inspection:
		_crew_exit_progress_display = exit_progress
	_crew_motion_phase = "finishing"
	_crew_exit_progress_target = exit_progress
	if entering_inspection:
		_position_workers_for_inspection(_crew_exit_progress_display)


func _position_workers_for_inspection(inspection_progress: float) -> void:
	# Start the final phase with the ten workers already spaced around the fence,
	# rather than making them cross the entire campus from the last build point.
	for index in range(_workers.size()):
		var worker := _workers[index]
		if not is_instance_valid(worker):
			continue
		var target := _get_inspection_worker_target(index, inspection_progress)
		worker.global_position = target
		worker.reset_physics_interpolation()
		worker.call("set_work_target", target, "finishing", "inspection_walk")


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
	var section_index := int(segment.get("section_index", 0))
	# Rotate around the fence line so each picket tips inward toward the plot,
	# rather than twisting sideways along the fence run.
	var pull_axis := direction
	if str(segment.get("side", "")) == "east":
		pull_axis = -direction
	var removed_progress := clampf(1.0 - visible_ratio, 0.0, 1.0)
	# People remove individual vertical sticks first. The excavator follows behind
	# and pulls the structural posts after the picket run has been cleared.
	var machine_post_progress := clampf((removed_progress - 0.22) / 0.78, 0.0, 1.0)
	if section_index == _active_section_index:
		print("FENCE_POST_REQUEST: seg=%d section=%d visible=%.3f removed=%.3f machine=%.3f start=%d count=%d chunk_start=%d chunk_ok=%s" % [
			segment_index, section_index, visible_ratio, removed_progress, machine_post_progress,
			int(segment.get("post_start", 0)), int(segment.get("post_count", 0)),
			int(segment.get("post_plot_start", 0)),
			str(is_instance_valid(_old_post_visual_chunks.get(section_index) as MultiMeshInstance3D))
		])
	_set_ordered_instance_range(
		_old_pickets, _old_picket_transforms,
		int(segment.get("picket_start", 0)), int(segment.get("picket_count", 0)),
		removed_progress, pull_axis, 0.59,
		_old_picket_visual_chunks.get(section_index) as MultiMeshInstance3D,
		int(segment.get("picket_plot_start", 0))
	)
	_set_ordered_instance_range(
		_old_posts, _old_post_transforms,
		int(segment.get("post_start", 0)), int(segment.get("post_count", 0)),
		machine_post_progress, pull_axis, 0.72,
		_old_post_visual_chunks.get(section_index) as MultiMeshInstance3D,
		int(segment.get("post_plot_start", 0))
	)


func _set_ordered_instance_range(
	instance: MultiMeshInstance3D,
	originals: Array[Transform3D],
	range_start: int,
	range_count: int,
	removed_progress: float,
	pull_axis: Vector3,
	pivot_height: float,
	render_instance: MultiMeshInstance3D = null,
	render_range_start: int = -1
) -> void:
	if not is_instance_valid(instance) or instance.multimesh == null:
		return
	var safe_start := maxi(range_start, 0)
	var end_index := mini(range_start + range_count, originals.size())
	var safe_progress := clampf(removed_progress, 0.0, 1.0)
	var removed_count := clampi(floori(float(range_count) * safe_progress), 0, range_count)
	var active_fraction := clampf(safe_progress * float(range_count) - float(removed_count), 0.0, 1.0)
	for index in range(safe_start, end_index):
		var local_index := index - range_start
		var next_transform := originals[index]
		if instance == _old_pickets and _worker_removed_pickets.has(index):
			if str(_worker_removed_pickets[index]) == "completed":
				next_transform = _collapsed_transform(originals[index])
			else:
				continue
		elif local_index < removed_count:
			next_transform = _collapsed_transform(originals[index])
		elif local_index == removed_count and removed_count < range_count and active_fraction > 0.0:
			var angle := -1.12 * (0.5 - 0.5 * cos(active_fraction * PI))
			var rotation_basis := Basis(pull_axis, angle)
			var pivot := originals[index].origin - Vector3.UP * pivot_height
			next_transform.origin = pivot + rotation_basis * (originals[index].origin - pivot)
			next_transform.basis = rotation_basis * originals[index].basis
		if instance == _old_posts and index == 0:
			print("FENCE_POST_QUEUE: scale=%.5f render_ok=%s render_start=%d" % [
				next_transform.basis.get_scale().length(),
				str(is_instance_valid(render_instance)),
				render_range_start
			])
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
	# Batch all per-instance changes and flush the packed MultiMesh buffer
	# once per render chunk on the next physics tick.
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
	for plot_index in range(16):
		plot_posts.append([])
		plot_panels.append([])
		plot_details.append([])

	var post_material := StandardMaterial3D.new()
	var panel_material := StandardMaterial3D.new()
	var detail_material := StandardMaterial3D.new()
	post_material.roughness = 0.88
	panel_material.roughness = 0.82
	detail_material.roughness = 0.72
	match level:
		2:
			post_material.albedo_color = Color("#AEB4B7")
			panel_material.albedo_color = Color("#BFC4C5")
			detail_material.albedo_color = Color("#858D91")
		3:
			post_material.albedo_color = Color("#303A40")
			panel_material.albedo_color = Color("#4D5C64")
			detail_material.albedo_color = Color("#A6B1B5")
			post_material.metallic = 0.55
			panel_material.metallic = 0.62
			detail_material.metallic = 0.68
		4:
			post_material.albedo_color = Color("#D0C8B7")
			panel_material.albedo_color = Color(0.24, 0.43, 0.48, 0.50)
			panel_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			panel_material.roughness = 0.22
			panel_material.metallic = 0.28
			detail_material.albedo_color = Color("#292F32")
			detail_material.metallic = 0.72
		_:
			return

	for segment_value in _segments:
		var segment: Dictionary = segment_value
		var section_index := clampi(int(segment.get("section_index", 0)), 0, 15)
		var row_index := floori(float(section_index) / 4.0)
		var column_index := section_index % 4
		var plot_center := Vector3(
			[-300.0, -100.0, 100.0, 300.0][column_index],
			0.0,
			[225.0, 75.0, -75.0, -225.0][row_index]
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
		var yaw := 0.0 if absf(direction.x) > 0.5 else PI * 0.5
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
				var panel_basis := Basis(Vector3.UP, yaw)
				var panel_width := maxf(panel_span - 0.06, 0.12)
				var post_height := 1.82
				var post_width := 0.30
				match level:
					2:
						post_width = 0.38
						post_height = 1.82
					3:
						post_width = 0.22
						post_height = 1.92
					4:
						post_width = 0.52
						post_height = 2.02
				var post_scale := Vector3(post_width, post_height, post_width)
				var first_post := Transform3D(panel_basis.scaled(post_scale), start + direction * cursor + Vector3.UP * (post_height * 0.5))
				var second_post := Transform3D(panel_basis.scaled(post_scale), start + direction * (cursor + panel_span) + Vector3.UP * (post_height * 0.5))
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
						var panel_transform := Transform3D(panel_basis.scaled(Vector3(panel_width, 1.46, 0.25)), panel_center + Vector3.UP * 0.78)
						var detail_transform := Transform3D(panel_basis.scaled(Vector3(panel_width + 0.06, 0.12, 0.34)), panel_center + Vector3.UP * 1.58)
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
							var bar_scale := Vector3(0.105, 1.70, 0.105)
							var bar_transform := Transform3D(panel_basis.scaled(bar_scale), start + direction * (cursor + bar_offset) + Vector3.UP * 0.98)
							panels.append(bar_transform)
							bar_transform.origin -= plot_center
							plot_panels[section_index].append(bar_transform)
						for rail_height in [0.26, 1.66]:
							var rail_transform := Transform3D(panel_basis.scaled(Vector3(panel_width, 0.11, 0.13)), panel_center + Vector3.UP * rail_height)
							details.append(rail_transform)
							rail_transform.origin -= plot_center
							plot_details[section_index].append(rail_transform)
					4:
						var premium_panel := Transform3D(panel_basis.scaled(Vector3(panel_width, 1.62, 0.09)), panel_center + Vector3.UP * 0.98)
						var premium_post_detail := Transform3D(panel_basis.scaled(Vector3(0.07, 1.74, 0.16)), panel_center + Vector3.UP * 0.98)
						var premium_top_detail := Transform3D(panel_basis.scaled(Vector3(panel_width, 0.08, 0.18)), panel_center + Vector3.UP * 1.82)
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
	var post_instance := _create_multimesh_instance("Fence_Level_%02d_Posts" % level, post_mesh, post_material, posts)
	var panel_instance := _create_multimesh_instance("Fence_Level_%02d_Panels" % level, panel_mesh, panel_material, panels)
	var detail_instance := _create_multimesh_instance("Fence_Level_%02d_Details" % level, detail_mesh, detail_material, details)
	post_instance.layers = 2
	panel_instance.layers = 2
	detail_instance.layers = 2

	var visuals_root := _fence_root.get_node_or_null("Fence_Visual_Chunks") as Node3D
	if not is_instance_valid(visuals_root):
		visuals_root = Node3D.new()
		visuals_root.name = "Fence_Visual_Chunks"
		_fence_root.add_child(visuals_root)
	var visual_chunks := {"posts": {}, "panels": {}, "details": {}}
	for section_index in range(16):
		var row_index := floori(float(section_index) / 4.0)
		var column_index := section_index % 4
		var plot_center := Vector3(
			[-300.0, -100.0, 100.0, 300.0][column_index],
			0.0,
			[225.0, 75.0, -75.0, -225.0][row_index]
		)
		visual_chunks["posts"][section_index] = _create_level_plot_chunk(
			visuals_root, "Fence_Level_%02d_Plot_%02d_Posts" % [level, section_index + 1],
			post_mesh, post_material, plot_posts[section_index], plot_center, section_index
		)
		visual_chunks["panels"][section_index] = _create_level_plot_chunk(
			visuals_root, "Fence_Level_%02d_Plot_%02d_Panels" % [level, section_index + 1],
			panel_mesh, panel_material, plot_panels[section_index], plot_center, section_index
		)
		visual_chunks["details"][section_index] = _create_level_plot_chunk(
			visuals_root, "Fence_Level_%02d_Plot_%02d_Details" % [level, section_index + 1],
			detail_mesh, detail_material, plot_details[section_index], plot_center, section_index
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
	section_index: int
) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = local_transforms.size()
	for index in range(local_transforms.size()):
		multi.set_instance_transform(index, local_transforms[index])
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
		var section_index := clampi(int(segment.get("section_index", 0)), 0, 15)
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
				master.multimesh.set_instance_transform(instance_index, instance_transform)
				if is_instance_valid(chunk) and chunk.multimesh != null:
					var local_index := plot_range_start + instance_index - range_start
					if local_index >= 0 and local_index < plot_originals.size():
						var local_transform: Transform3D = plot_originals[local_index] if should_exist else _collapsed_transform(plot_originals[local_index])
						chunk.multimesh.set_instance_transform(local_index, local_transform)
			if is_instance_valid(chunk):
				chunk.visible = should_exist




func _refresh_level_set_scope() -> void:
	for level_value in _level_sets.keys():
		_set_level_set_scope(int(level_value))


func _create_multimesh_instance(node_name: String, mesh: Mesh, material: Material, transforms: Array[Transform3D]) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = transforms.size()
	for index in range(transforms.size()):
		multi.set_instance_transform(index, transforms[index])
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
	var section_index := clampi(int(segment.get("section_index", 0)), 0, 15)
	var range_data: Dictionary = ranges[segment_index]
	var visual_chunks: Dictionary = level_set.get("visual_chunks", {})
	var posts_chunk := (visual_chunks.get("posts", {}) as Dictionary).get(section_index) as MultiMeshInstance3D
	var panels_chunk := (visual_chunks.get("panels", {}) as Dictionary).get(section_index) as MultiMeshInstance3D
	var details_chunk := (visual_chunks.get("details", {}) as Dictionary).get(section_index) as MultiMeshInstance3D
	_set_instance_range(level_set.get("posts_node") as MultiMeshInstance3D, level_set.get("posts", []), int(range_data.get("post_start", 0)), int(range_data.get("post_count", 0)), visible_ratio, posts_chunk, int(range_data.get("post_plot_start", 0)))
	_set_instance_range(level_set.get("panels_node") as MultiMeshInstance3D, level_set.get("panels", []), int(range_data.get("panel_start", 0)), int(range_data.get("panel_count", 0)), visible_ratio, panels_chunk, int(range_data.get("panel_plot_start", 0)))
	_set_instance_range(level_set.get("details_node") as MultiMeshInstance3D, level_set.get("details", []), int(range_data.get("detail_start", 0)), int(range_data.get("detail_count", 0)), visible_ratio, details_chunk, int(range_data.get("detail_plot_start", 0)))




func _set_level_installation_progress(level: int, segment_index: int, segment_progress: float) -> void:
	if not _level_sets.has(level):
		return
	var level_set: Dictionary = _level_sets[level]
	var ranges: Array = level_set.get("ranges", [])
	if segment_index < 0 or segment_index >= ranges.size():
		return
	var range_data: Dictionary = ranges[segment_index]
	var segment: Dictionary = _segments[segment_index]
	var section_index := clampi(int(segment.get("section_index", 0)), 0, 15)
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
		int(range_data.get("post_plot_start", 0))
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
		int(range_data.get("panel_plot_start", 0))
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
		int(range_data.get("detail_plot_start", 0))
	)




func _set_installation_instance_range(
	instance: MultiMeshInstance3D,
	originals: Array,
	range_start: int,
	range_count: int,
	segment_index: int,
	segment_progress: float,
	stage: Vector2,
	render_instance: MultiMeshInstance3D = null,
	render_range_start: int = -1
) -> void:
	if not is_instance_valid(instance) or instance.multimesh == null:
		return
	var safe_start := maxi(range_start, 0)
	var end_index := mini(range_start + range_count, originals.size())
	var safe_progress := clampf(segment_progress, 0.0, 1.0)
	var stage_progress := 0.0
	if safe_progress >= stage.x:
		stage_progress = clampf(inverse_lerp(stage.x, stage.y, safe_progress), 0.0, 1.0)
	for index in range(safe_start, end_index):
		var original: Transform3D = originals[index]
		var next_transform := _collapsed_transform(original)
		if safe_progress >= stage.x:
			next_transform = _get_installation_component_transform(original, segment_index, stage_progress)
		_queue_multimesh_transform(instance, index, next_transform)
		if is_instance_valid(render_instance) and render_range_start >= 0:
			var chunk_transform := next_transform
			chunk_transform.origin -= render_instance.position
			_queue_multimesh_transform(render_instance, render_range_start + index - range_start, chunk_transform)




func _get_installation_component_transform(
	original: Transform3D,
	segment_index: int,
	progress: float
) -> Transform3D:
	if segment_index < 0 or segment_index >= _segments.size():
		return original
	var segment: Dictionary = _segments[segment_index]
	var direction: Vector3 = segment.get("direction", Vector3.RIGHT)
	direction = direction.normalized()
	var inward_normal := Vector3(direction.z, 0.0, -direction.x)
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
		for chunk_value in component_chunks.values():
			var chunk := chunk_value as MultiMeshInstance3D
			if is_instance_valid(chunk):
				chunk.visible = should_be_visible




func _set_all_collisions(should_be_visible: bool) -> void:
	for index in range(_segments.size()):
		_set_collision_group_visible(index, should_be_visible)


func _set_base_wooden_fence_visible(_should_be_visible: bool) -> void:
	# These MultiMesh nodes contain all 16 plots. Never hide them globally;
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

	# The shared wooden MultiMeshes remain visible for every untouched plot.
	_set_base_wooden_fence_visible(true)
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
		_sync_construction_presence()
		return

	var duration_days := maxf(float(_pending.get("duration_days", 30.0)), 1.0)
	var start_date := float(_pending.get("started_at_game_date_unix", _game_date_unix))
	var elapsed_days := maxf((_game_date_unix - start_date) / 86400.0, 0.0)
	_overall_progress = clampf(elapsed_days / duration_days, 0.0, 1.0)
	var target_level := clampi(int(_pending.get("level", _installed_level + 1)), 2, 4)
	_phase = "demolition" if _overall_progress < DEMOLITION_SHARE else ("installation" if _overall_progress < DEMOLITION_SHARE + INSTALLATION_SHARE else "finishing")
	if _installed_level > 1:
		_set_old_group_progress_for_all(0.0)

	if _phase == "demolition":
		_phase_progress = _overall_progress / DEMOLITION_SHARE
		var segment_cursor := _phase_progress * float(active_indices.size())
		for active_position in range(active_indices.size()):
			var index := active_indices[active_position]
			var local_removed := clampf(segment_cursor - float(active_position), 0.0, 1.0)
			_set_old_level_group_progress(index, 1.0 - local_removed)
			_set_collision_group_visible(index, local_removed < 0.98)
			_update_gate_for_segment(index, _installed_level, 1.0 - local_removed, 0, 0.0)
		if target_level > 1:
			_set_level_set_visible(target_level, false)
		_set_crew_visible(true)
		_set_crew_motion_target(segment_cursor, "demolition")
	elif _phase == "installation":
		_phase_progress = (_overall_progress - DEMOLITION_SHARE) / INSTALLATION_SHARE
		_set_old_group_progress_for_all(0.0)
		if _installed_level > 1:
			_set_level_set_visible(_installed_level, false)
		_set_level_set_visible(target_level, true)
		var segment_cursor := _phase_progress * float(active_indices.size())
		for active_position in range(active_indices.size()):
			var index := active_indices[active_position]
			var local_built := clampf(segment_cursor - float(active_position), 0.0, 1.0)
			_set_level_installation_progress(target_level, index, local_built)
			_set_collision_group_visible(index, local_built >= 0.98)
			_update_gate_for_segment(index, 0, 0.0, target_level, local_built)
		_set_crew_visible(true)
		_set_crew_motion_target(segment_cursor, "installation")
	else:
		_phase_progress = (_overall_progress - DEMOLITION_SHARE - INSTALLATION_SHARE) / FINISHING_SHARE
		_set_old_group_progress_for_all(0.0)
		if _installed_level > 1:
			_set_level_set_visible(_installed_level, false)
		_set_level_set_visible(target_level, true)
		for index in active_indices:
			_set_level_group_progress(target_level, index, 1.0)
			_set_collision_group_visible(index, true)
			_update_gate_for_segment(index, 0, 0.0, target_level, 1.0)
		_set_crew_visible(_phase_progress < 1.0)
		_set_crew_exit_target(_phase_progress)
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


func _build_gate_visual_sets() -> void:
	var gates_root := _fence_root.get_node_or_null("Property_Gates") as Node3D
	if not is_instance_valid(gates_root):
		return
	var materials: Dictionary = {}
	for level in [2, 3, 4]:
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.roughness = 0.82
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		if level == 3:
			material.metallic = 0.62
		elif level == 4:
			material.metallic = 0.28
			material.roughness = 0.24
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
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
			match level:
				2:
					_append_visual_box(surface, Vector3(0.30, 1.92, 0.28), Vector3(-3.72, 0.96, 0.0), Color("#AEB4B7"))
					_append_visual_box(surface, Vector3(0.30, 1.92, 0.28), Vector3(3.72, 0.96, 0.0), Color("#AEB4B7"))
					_append_visual_box(surface, Vector3(7.16, 1.42, 0.20), Vector3(0.0, 0.91, 0.0), Color("#C3C8C8"))
					_append_visual_box(surface, Vector3(7.72, 0.15, 0.32), Vector3(0.0, 1.80, 0.0), Color("#858D91"))
				3:
					_append_visual_box(surface, Vector3(0.22, 1.94, 0.22), Vector3(-3.78, 0.97, 0.0), Color("#303A40"))
					_append_visual_box(surface, Vector3(0.22, 1.94, 0.22), Vector3(3.78, 0.97, 0.0), Color("#303A40"))
					_append_visual_box(surface, Vector3(7.72, 0.11, 0.14), Vector3(0.0, 0.22, 0.0), Color("#A6B1B5"))
					_append_visual_box(surface, Vector3(7.72, 0.11, 0.14), Vector3(0.0, 1.72, 0.0), Color("#A6B1B5"))
					for bar_index in range(21):
						var bar_x := lerpf(-3.52, 3.52, float(bar_index) / 20.0)
						_append_visual_box(surface, Vector3(0.095, 1.40, 0.095), Vector3(bar_x, 0.97, 0.0), Color("#667780"))
				4:
					_append_visual_box(surface, Vector3(0.48, 2.05, 0.32), Vector3(-3.74, 1.025, 0.0), Color("#D0C8B7"))
					_append_visual_box(surface, Vector3(0.48, 2.05, 0.32), Vector3(3.74, 1.025, 0.0), Color("#D0C8B7"))
					_append_visual_box(surface, Vector3(7.08, 1.64, 0.10), Vector3(0.0, 1.02, 0.0), Color(0.34, 0.57, 0.61, 0.50))
					_append_visual_box(surface, Vector3(7.72, 0.09, 0.18), Vector3(0.0, 1.84, 0.0), Color("#292F32"))
			surface.generate_normals()
			var visual := MeshInstance3D.new()
			visual.name = "GateStyleMesh"
			visual.mesh = surface.commit()
			visual.material_override = materials[level]
			visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			style_root.add_child(visual)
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
	surface.set_color(color)
	surface.add_vertex(a)
	surface.set_color(color)
	surface.add_vertex(b)
	surface.set_color(color)
	surface.add_vertex(c)
	surface.set_color(color)
	surface.add_vertex(a)
	surface.set_color(color)
	surface.add_vertex(c)
	surface.set_color(color)
	surface.add_vertex(d)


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
	board.text = "FENCE CONSTRUCTION · CREW STANDING BY"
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
	set_meta("worker_model_source", "Grab3D_CC0_rigged_construction_worker")
	set_meta("worker_geometry_style", "complete_rigged_worker_asset_with_integrated_hardhat_and_uniform")
	set_meta("worker_physics_mode", "character_body_respects_fence_and_gate_colliders")
	set_meta("worker_demolition_interaction", "outside_approach_two_hand_grip_timed_pull_sequential_pickets")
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
	_worker_asset_loader = RealisticHumanScene.instantiate() as Node3D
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
	set_meta("worker_asset_status", "downloading_grab3d_construction_worker")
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
	set_meta("worker_asset_status", "asset_download_failed")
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
		# Spawn directly at the active fence work point. Starting every worker at
		# the campus origin made the operation board arrive long before the crew.
		var spawn_target := _get_worker_world_target(worker_index)
		worker.global_position = spawn_target
		worker.visible = not _pending.is_empty() and _phase != "idle"
		worker.reset_physics_interpolation()
		worker.call("set_work_target", spawn_target, _phase, _worker_role_for_index(worker_index, _phase))
		worker.connect("fence_picket_pull_completed", Callable(self, "_on_worker_fence_picket_pull_completed"))
		worker.call("set_work_enabled", not _clock_paused and not _pending.is_empty())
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
	for worker_index in range(_workers.size()):
		var worker := _workers[worker_index]
		if not is_instance_valid(worker):
			continue
		var target := _get_worker_world_target(worker_index)
		worker.global_position = target
		var demolition_spot := _get_worker_demolition_spot(worker_index) if _phase == "demolition" else {}
		worker.call(
			"set_fence_work_target", target, _get_worker_fence_world_target(worker_index),
			_phase, _worker_role_for_index(worker_index, _phase), _get_worker_fence_direction(worker_index),
			int(demolition_spot.get("segment_index", -1))
		)
	if _phase == "demolition":
		_crew_demolition_targets_set = true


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
	var fence_position_local := start + direction * along_distance + Vector3.UP * 0.76
	# The perpendicular points into the plot. Workers stand on its opposite side,
	# outside the fence, with enough clearance for their CharacterBody3D capsule.
	var work_position_local := fence_position_local - Vector3.UP * 0.76 - side_normal * 0.52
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
	fence_point += direction * _worker_along_offset(worker_index) + Vector3.UP * 0.76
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


func _worker_role_for_index(worker_index: int, phase_name: String) -> String:
	var demolition_roles := ["panel_removal", "debris_handling", "measuring", "tool_work", "material_handling"]
	var installation_roles := ["post_alignment", "panel_lifting", "fastening", "level_check", "material_handling"]
	var roles: Array = demolition_roles
	if phase_name == "demolition":
		return "picket_removal"
	if phase_name == "finishing":
		return "inspection_walk"
	if phase_name == "installation":
		roles = installation_roles
	return str(roles[worker_index % roles.size()])


func _worker_along_offset(worker_index: int) -> float:
	var along_offsets := [-8.1, -5.4, -2.6, 0.2, 3.0, 5.8, 8.5, -6.8, -0.9, 4.4]
	return float(along_offsets[worker_index % along_offsets.size()])


func _worker_position_offset(worker_index: int, direction: Vector3, side_normal: Vector3) -> Vector3:
	# A staggered work line avoids a parade-ground formation. Each person has
	# a slightly different reach point and alternates sides of the fence line.
	var side_offsets := [1.05, -1.10, 0.92, -1.18, 1.12, -0.96, 1.20, -0.82, 1.14, -1.04]
	var side_offset := float(side_offsets[worker_index % side_offsets.size()])
	return direction * _worker_along_offset(worker_index) + side_normal * side_offset



func _set_machinery_work_enabled(enabled: bool) -> void:
	var active := enabled and is_instance_valid(_machinery_root)
	if is_instance_valid(_machinery_root):
		_machinery_root.set_meta("work_enabled", active)
		_machinery_root.set_meta("machinery_state", "working_demolition" if active else "parked_idle")
		_machinery_root.set_meta("animation_playback_enabled", active)
	for machine in [_excavator_root, _telehandler_root]:
		if not is_instance_valid(machine):
			continue
		machine.set_meta("work_enabled", active)
		machine.set_meta("construction_state", "working_demolition" if active else "idle_parked")
		machine.set_meta("animation_playback_enabled", active)
	for player in [_excavator_animation_player, _telehandler_animation_player]:
		if not is_instance_valid(player):
			continue
		player.set_process(active)
		player.set_physics_process(active)
		if not active:
			player.stop()


func _update_machinery(delta: float) -> void:
	if not is_instance_valid(_machinery_root) or _machine_route.is_empty() or _machine_route_length <= 0.01:
		return
	var should_work := not _clock_paused and not _pending.is_empty() and _phase == "demolition"
	if not should_work:
		if _machine_phase != "idle":
			_set_machinery_work_enabled(false)
			_machine_phase = "idle"
			set_meta("machinery_state", "parked_idle")
		return
	if _machine_phase != "demolition":
		_machine_phase = "demolition"
		_machine_distance = 0.0
		_telehandler_distance = 0.0
		_set_machinery_work_enabled(true)
	var duration_days := maxf(float(_pending.get("duration_days", 30.0)), 1.0)
	var demolition_seconds := maxf(duration_days * 3.0 * DEMOLITION_SHARE, 1.0)
	var required_speed := _machine_route_length / demolition_seconds
	var target_distance := clampf(_phase_progress, 0.0, 1.0) * _machine_route_length
	_machine_distance = move_toward(_machine_distance, target_distance, required_speed * delta)
	var route_distance := clampf(_machine_distance, 0.0, _machine_route_length)
	# Keep the excavator tight to the outside face of the active fence.
	# A 3.2 m stand-off placed the machine out in the roadway, beyond bucket reach.
	_place_machine_on_route(_excavator_root, _machine_route, route_distance, -EXCAVATOR_FENCE_STANDOFF, _excavator_yaw_offset)
	_update_machine_fence_contact(_excavator_root)
	var telehandler_speed := _telehandler_route_length / demolition_seconds
	var telehandler_target_distance := clampf(_phase_progress, 0.0, 1.0) * _telehandler_route_length
	_telehandler_distance = move_toward(_telehandler_distance, telehandler_target_distance, telehandler_speed * delta)
	_place_machine_on_route(
		_telehandler_root, _telehandler_route,
		clampf(_telehandler_distance, 0.0, _telehandler_route_length),
		TELEHANDLER_FENCE_STANDOFF, _telehandler_yaw_offset
	)
	_update_machine_fence_contact(_telehandler_root)
	_animate_excavator()
	_animate_telehandler()
	set_meta("machinery_state", "working_demolition")
	set_meta("machinery_progress", clampf(route_distance / _machine_route_length, 0.0, 1.0))
	set_meta("machinery_speed_metres_per_second", required_speed)
	set_meta("telehandler_speed_metres_per_second", telehandler_speed)
	set_meta("demolition_time_budget_seconds", demolition_seconds)
	set_meta("machinery_fence_standoff_metres", 2.0)


func _place_machine_on_route(
	machine: Node3D,
	route: Array[Dictionary],
	distance: float,
	side_offset: float,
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
	var travel_direction := -segment_direction if reverse_travel else segment_direction
	var distance_ratio := clampf(local_distance / maxf(float(chosen.get("length", 0.0)), 0.001), 0.0, 1.0)
	if reverse_travel:
		distance_ratio = 1.0 - distance_ratio
	var start: Vector3 = chosen.get("start", Vector3.ZERO)
	var side_normal := Vector3(travel_direction.z, 0.0, -travel_direction.x)
	var fence_line_position := start + segment_direction * (float(chosen.get("length", 0.0)) * distance_ratio)
	var local_position := fence_line_position + side_normal * side_offset
	machine.global_position = _fence_root.to_global(local_position)
	machine.global_rotation.y = atan2(-travel_direction.x, -travel_direction.z) + yaw_offset
	machine.set_meta("fence_contact_point_world", _fence_root.to_global(fence_line_position + Vector3.UP * 0.76))
	machine.set_meta("fence_contact_segment_index", int(chosen.get("segment_index", -1)))


func _update_machine_fence_contact(machine: Node3D) -> void:
	if not is_instance_valid(machine) or not is_instance_valid(_old_collisions):
		return
	var contact_target: Vector3 = machine.get_meta("fence_contact_point_world", machine.global_position)
	var ray_origin := machine.global_position + Vector3.UP * 0.76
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


func _on_worker_fence_picket_pull_completed(worker_index: int, segment_index: int, fence_target: Vector3) -> void:
	if _phase != "demolition" or _installed_level != 1:
		return
	if not is_instance_valid(_old_pickets) or _old_pickets.multimesh == null:
		return
	if segment_index < 0 or segment_index >= _segments.size():
		return
	_queue_contacted_fence_picket(segment_index, fence_target, "worker:%d" % worker_index)
	set_meta("last_worker_removed_by", worker_index)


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
			var pivot := original.origin - Vector3.UP * 0.59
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
		_status_board.text = "FENCE CONSTRUCTION · CREW STANDING BY"


func _move_crew_along_active_segment(segment_cursor: float, phase_name: String) -> void:
	var active_indices := _get_active_segment_indices()
	if active_indices.is_empty():
		return
	if phase_name == "demolition":
		if not _crew_demolition_targets_set:
			_position_workers_at_current_worksite()
		if is_instance_valid(_status_board):
			var first_segment: Dictionary = _segments[active_indices[0]]
			var first_start: Vector3 = first_segment.get("start", Vector3.ZERO)
			_status_board.global_position = _fence_root.to_global(first_start + Vector3(0.0, 4.8, 0.0))
		return
	var active_position := clampi(floori(segment_cursor), 0, active_indices.size() - 1)
	var segment_index := active_indices[active_position]
	var segment: Dictionary = _segments[segment_index]
	var local_progress := clampf(segment_cursor - float(active_position), 0.0, 1.0)
	var start: Vector3 = segment.get("start", Vector3.ZERO)
	var direction: Vector3 = segment.get("direction", Vector3.RIGHT)
	var side_normal := Vector3(direction.z, 0.0, -direction.x)
	var work_position := start + direction * (float(segment.get("length", 0.0)) * local_progress)
	for index in range(_workers.size()):
		var worker := _workers[index]
		if not is_instance_valid(worker):
			continue
		var target := _fence_root.to_global(work_position + _worker_position_offset(index, direction, side_normal))
		var fence_contact := _fence_root.to_global(
			work_position + direction * _worker_along_offset(index) + Vector3.UP * 0.76
		)
		worker.call("set_fence_work_target", target, fence_contact, phase_name, _worker_role_for_index(index, phase_name), direction)
	if is_instance_valid(_status_board):
		_status_board.global_position = _fence_root.to_global(work_position + Vector3(0.0, 4.8, 0.0))
		var stage_title := "DEMOLITION" if phase_name == "demolition" else "INSTALLATION"
		if _worker_assets_loading:
			_status_board.text = "PREPARING 10 REALISTIC WORKERS · %d%%" % roundi(_overall_progress * 100.0)
		else:
			_status_board.text = "%s · %d%% · %d WORKERS" % [stage_title, roundi(_overall_progress * 100.0), _workers.size()]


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
			var side_name := str(segment.get("side", ""))
			var outward := Vector3.BACK
			match side_name:
				"south":
					outward = Vector3.BACK
				"north":
					outward = Vector3.FORWARD
				"east":
					outward = Vector3.RIGHT
				"west":
					outward = Vector3.LEFT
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


func _move_crew_to_exit(exit_progress: float) -> void:
	for index in range(_workers.size()):
		var worker := _workers[index]
		if not is_instance_valid(worker):
			continue
		var target := _get_inspection_worker_target(index, exit_progress)
		worker.call("set_work_target", target, "finishing", "inspection_walk")
	if is_instance_valid(_status_board):
		var board_sample := _get_inspection_route_sample(0.0)
		var board_position: Vector3 = board_sample.get("local_position", Vector3.ZERO)
		_status_board.global_position = _fence_root.to_global(board_position + Vector3(0.0, 4.8, 0.0))
		_status_board.text = "FINAL FENCE INSPECTION · %d WORKERS" % _workers.size()
