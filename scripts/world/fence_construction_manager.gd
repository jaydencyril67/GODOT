extends Node3D
## Controls the visible, section-by-section fence demolition and installation.
## Timeline is supplied by the authoritative in-game clock in digitalworld_game.gd.

const DEMOLITION_SHARE := 0.40
const INSTALLATION_SHARE := 0.50
const FINISHING_SHARE := 0.10
const PANEL_LENGTH := 3.0

var _fence_root: Node3D
var _segments: Array = []
var _old_posts: MultiMeshInstance3D
var _old_pickets: MultiMeshInstance3D
var _old_collisions: StaticBody3D
var _old_post_transforms: Array[Transform3D] = []
var _old_picket_transforms: Array[Transform3D] = []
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
var _delivery_truck_wheels: Array[MeshInstance3D] = []
var _workers: Array[Node3D] = []
var _worker_left_legs: Array[Node3D] = []
var _worker_right_legs: Array[Node3D] = []
var _worker_left_arms: Array[Node3D] = []
var _worker_right_arms: Array[Node3D] = []
var _gate_visual_roots: Dictionary = {}
var _excavator: Node3D
var _excavator_boom: Node3D
var _delivery_truck: Node3D
var _status_board: Label3D
var _material_pallet: Node3D


func initialize(fence_root: Node3D, installed_level: int, pending_upgrade: Dictionary, game_date_unix: float) -> void:
	_fence_root = fence_root
	if not is_instance_valid(_fence_root):
		push_error("[FenceConstruction] The campus fence root is missing.")
		return
	_segments = _fence_root.get_meta("construction_segments", [])
	_old_posts = _fence_root.get_node_or_null("Fence_Posts") as MultiMeshInstance3D
	_old_pickets = _fence_root.get_node_or_null("Fence_Vertical_Pickets") as MultiMeshInstance3D
	_old_collisions = _fence_root.get_node_or_null("Fence_Collisions") as StaticBody3D
	_build_gate_visual_sets()
	_old_post_transforms = _capture_transforms(_old_posts)
	_old_picket_transforms = _capture_transforms(_old_pickets)
	set_meta("manager_version", "physical_fence_construction_v1")
	set_meta("construction_segment_count", _segments.size())
	set_meta("demolition_share", DEMOLITION_SHARE)
	set_meta("installation_share", INSTALLATION_SHARE)
	set_meta("finishing_share", FINISHING_SHARE)
	_create_construction_crew()
	configure_state(installed_level, pending_upgrade, game_date_unix)


func configure_state(installed_level: int, pending_upgrade: Dictionary, game_date_unix: float) -> void:
	if not is_instance_valid(_fence_root):
		return
	_installed_level = clampi(installed_level, 1, 4)
	_pending = pending_upgrade.duplicate(true)
	_game_date_unix = game_date_unix
	var target_level := int(_pending.get("level", 0)) if not _pending.is_empty() else _installed_level
	if _installed_level > 1:
		_ensure_level_set(_installed_level)
	if not _pending.is_empty() and target_level > 1:
		_ensure_level_set(target_level)
	_update_construction_visuals()
	_fence_root.set_meta("current_fence_level", _installed_level)
	_fence_root.set_meta("pending_fence_level", target_level if not _pending.is_empty() else 0)


func set_clock_paused(should_pause: bool) -> void:
	set_process(not should_pause)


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
		"target_level": int(_pending.get("level", 0))
	}


func _process(delta: float) -> void:
	_animation_clock += delta
	if _workers.is_empty():
		return
	for index in range(_workers.size()):
		if index < _worker_left_legs.size() and is_instance_valid(_worker_left_legs[index]):
			_worker_left_legs[index].rotation.x = sin(_animation_clock * 6.0 + float(index)) * 0.42 if _phase != "finishing" else 0.0
		if index < _worker_right_legs.size() and is_instance_valid(_worker_right_legs[index]):
			_worker_right_legs[index].rotation.x = -sin(_animation_clock * 6.0 + float(index)) * 0.42 if _phase != "finishing" else 0.0
		if index < _worker_left_arms.size() and is_instance_valid(_worker_left_arms[index]):
			_worker_left_arms[index].rotation.x = -sin(_animation_clock * 6.0 + float(index)) * 0.24 if _phase != "finishing" else 0.0
		if index < _worker_right_arms.size() and is_instance_valid(_worker_right_arms[index]):
			_worker_right_arms[index].rotation.x = sin(_animation_clock * 6.0 + float(index)) * 0.24 if _phase != "finishing" else 0.0
	if _phase == "demolition" or _phase == "installation":
		var duration_days := maxf(float(_pending.get("duration_days", 30.0)), 1.0)
		var phase_share := DEMOLITION_SHARE if _phase == "demolition" else INSTALLATION_SHARE
		var route_speed := float(_segments.size()) / maxf(duration_days * 3.0 * phase_share, 1.0)
		_crew_segment_cursor_display = move_toward(_crew_segment_cursor_display, _crew_segment_cursor_target, delta * route_speed * 1.2)
		_move_crew_along_active_segment(_crew_segment_cursor_display, _phase)
	elif _phase == "finishing":
		var finishing_duration_days := maxf(float(_pending.get("duration_days", 30.0)), 1.0)
		var exit_duration_seconds := maxf(finishing_duration_days * 3.0 * FINISHING_SHARE, 1.0)
		_crew_exit_progress_display = move_toward(_crew_exit_progress_display, _crew_exit_progress_target, delta / exit_duration_seconds * 1.2)
		_move_crew_to_exit(_crew_exit_progress_display)
	for wheel in _delivery_truck_wheels:
		if is_instance_valid(wheel) and wheel.is_visible_in_tree():
			wheel.rotate_object_local(Vector3.UP, delta * 5.5)
	if is_instance_valid(_excavator_boom):
		_excavator_boom.rotation.z = -0.18 + sin(_animation_clock * 1.8) * 0.09 if _phase == "demolition" else -0.42
	if is_instance_valid(_excavator) and _phase == "demolition":
		_excavator.rotation.y += delta * 0.10


func _set_crew_motion_target(segment_cursor: float, phase_name: String) -> void:
	if _crew_motion_phase != phase_name:
		_crew_segment_cursor_display = segment_cursor
	_crew_motion_phase = phase_name
	_crew_segment_cursor_target = segment_cursor


func _set_crew_exit_target(exit_progress: float) -> void:
	if _crew_motion_phase != "finishing":
		_crew_exit_progress_display = exit_progress
	_crew_motion_phase = "finishing"
	_crew_exit_progress_target = exit_progress


func _capture_transforms(instance: MultiMeshInstance3D) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	if not is_instance_valid(instance) or instance.multimesh == null:
		return result
	for index in range(instance.multimesh.instance_count):
		result.append(instance.multimesh.get_instance_transform(index))
	return result


func _collapsed_transform(original: Transform3D) -> Transform3D:
	return Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), original.origin)


func _set_old_group_progress(segment_index: int, visible_ratio: float) -> void:
	if segment_index < 0 or segment_index >= _segments.size():
		return
	var segment: Dictionary = _segments[segment_index]
	_set_instance_range(_old_posts, _old_post_transforms, int(segment.get("post_start", 0)), int(segment.get("post_count", 0)), visible_ratio)
	_set_instance_range(_old_pickets, _old_picket_transforms, int(segment.get("picket_start", 0)), int(segment.get("picket_count", 0)), visible_ratio)


func _set_instance_range(instance: MultiMeshInstance3D, originals: Array[Transform3D], range_start: int, range_count: int, visible_ratio: float) -> void:
	if not is_instance_valid(instance) or instance.multimesh == null:
		return
	var safe_start := maxi(range_start, 0)
	var end_index := mini(range_start + range_count, originals.size())
	var visible_count := clampi(roundi(float(range_count) * clampf(visible_ratio, 0.0, 1.0)), 0, range_count)
	for index in range(safe_start, end_index):
		var local_index := index - range_start
		var instance_transform := originals[index] if local_index < visible_count else _collapsed_transform(originals[index])
		instance.multimesh.set_instance_transform(index, instance_transform)


func _set_collision_group_visible(segment_index: int, should_be_visible: bool) -> void:
	if not is_instance_valid(_old_collisions) or segment_index < 0 or segment_index >= _segments.size():
		return
	var segment: Dictionary = _segments[segment_index]
	var first := int(segment.get("collision_start", 0))
	var count := int(segment.get("collision_count", 0))
	for child_index in range(first, first + count):
		if child_index >= 0 and child_index < _old_collisions.get_child_count():
			var collision := _old_collisions.get_child(child_index) as CollisionShape3D
			if is_instance_valid(collision):
				collision.disabled = not should_be_visible


func _ensure_level_set(level: int) -> void:
	if level <= 1 or _level_sets.has(level):
		return
	var posts: Array[Transform3D] = []
	var panels: Array[Transform3D] = []
	var details: Array[Transform3D] = []
	var ranges: Array[Dictionary] = []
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
		var post_start := posts.size()
		var panel_start := panels.size()
		var detail_start := details.size()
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
				posts.append(Transform3D(panel_basis.scaled(post_scale), start + direction * cursor + Vector3.UP * (post_height * 0.5)))
				posts.append(Transform3D(panel_basis.scaled(post_scale), start + direction * (cursor + panel_span) + Vector3.UP * (post_height * 0.5)))
				match level:
					2:
						panels.append(Transform3D(panel_basis.scaled(Vector3(panel_width, 1.46, 0.25)), panel_center + Vector3.UP * 0.78))
						details.append(Transform3D(panel_basis.scaled(Vector3(panel_width + 0.06, 0.12, 0.34)), panel_center + Vector3.UP * 1.58))
					3:
						var bar_count := maxi(2, ceili(panel_span / 0.42))
						for bar_index in range(bar_count):
							var bar_offset := (float(bar_index) + 0.5) * panel_span / float(bar_count)
							var bar_scale := Vector3(0.105, 1.70, 0.105)
							panels.append(Transform3D(panel_basis.scaled(bar_scale), start + direction * (cursor + bar_offset) + Vector3.UP * 0.98))
						for rail_height in [0.26, 1.66]:
							details.append(Transform3D(panel_basis.scaled(Vector3(panel_width, 0.11, 0.13)), panel_center + Vector3.UP * rail_height))
					4:
						panels.append(Transform3D(panel_basis.scaled(Vector3(panel_width, 1.62, 0.09)), panel_center + Vector3.UP * 0.98))
						details.append(Transform3D(panel_basis.scaled(Vector3(0.07, 1.74, 0.16)), panel_center + Vector3.UP * 0.98))
						details.append(Transform3D(panel_basis.scaled(Vector3(panel_width, 0.08, 0.18)), panel_center + Vector3.UP * 1.82))
				cursor += panel_span
		ranges.append({
			"post_start": post_start, "post_count": posts.size() - post_start,
			"panel_start": panel_start, "panel_count": panels.size() - panel_start,
			"detail_start": detail_start, "detail_count": details.size() - detail_start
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
	var hidden := level != _installed_level
	post_instance.visible = not hidden
	panel_instance.visible = not hidden
	detail_instance.visible = not hidden
	_level_sets[level] = {
		"posts_node": post_instance, "panels_node": panel_instance, "details_node": detail_instance,
		"posts": posts, "panels": panels, "details": details, "ranges": ranges
	}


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
	var range_data: Dictionary = ranges[segment_index]
	_set_instance_range(level_set.get("posts_node") as MultiMeshInstance3D, level_set.get("posts", []), int(range_data.get("post_start", 0)), int(range_data.get("post_count", 0)), visible_ratio)
	_set_instance_range(level_set.get("panels_node") as MultiMeshInstance3D, level_set.get("panels", []), int(range_data.get("panel_start", 0)), int(range_data.get("panel_count", 0)), visible_ratio)
	_set_instance_range(level_set.get("details_node") as MultiMeshInstance3D, level_set.get("details", []), int(range_data.get("detail_start", 0)), int(range_data.get("detail_count", 0)), visible_ratio)


func _set_level_set_visible(level: int, should_be_visible: bool) -> void:
	if not _level_sets.has(level):
		return
	var level_set: Dictionary = _level_sets[level]
	for key in ["posts_node", "panels_node", "details_node"]:
		var node := level_set.get(key) as MultiMeshInstance3D
		if is_instance_valid(node):
			node.visible = should_be_visible


func _set_all_collisions(should_be_visible: bool) -> void:
	for index in range(_segments.size()):
		_set_collision_group_visible(index, should_be_visible)


func _set_base_wooden_fence_visible(should_be_visible: bool) -> void:
	if is_instance_valid(_old_posts):
		_old_posts.visible = should_be_visible
	if is_instance_valid(_old_pickets):
		_old_pickets.visible = should_be_visible


func _set_old_level_group_progress(segment_index: int, visible_ratio: float) -> void:
	if _installed_level == 1:
		_set_old_group_progress(segment_index, visible_ratio)
	else:
		_set_level_group_progress(_installed_level, segment_index, visible_ratio)


func _update_construction_visuals() -> void:
	if _pending.is_empty():
		_phase = "idle"
		_crew_motion_phase = "idle"
		_overall_progress = 1.0
		_phase_progress = 1.0
		if _installed_level == 1:
			_set_base_wooden_fence_visible(true)
			_set_old_group_progress_for_all(1.0)
			for level in _level_sets.keys():
				_set_level_set_visible(int(level), false)
		else:
			_set_base_wooden_fence_visible(false)
			_set_old_group_progress_for_all(0.0)
			_set_level_set_visible(_installed_level, true)
			for level in _level_sets.keys():
				if int(level) != _installed_level:
					_set_level_set_visible(int(level), false)
			for index in range(_segments.size()):
				_set_level_group_progress(_installed_level, index, 1.0)
		_set_all_collisions(true)
		for index in range(_segments.size()):
			_update_gate_for_segment(index, _installed_level, 1.0, 0, 0.0)
		_set_crew_visible(false)
		return

	var duration_days := maxf(float(_pending.get("duration_days", 30.0)), 1.0)
	var start_date := float(_pending.get("started_at_game_date_unix", _game_date_unix))
	var elapsed_days := maxf((_game_date_unix - start_date) / 86400.0, 0.0)
	_overall_progress = clampf(elapsed_days / duration_days, 0.0, 1.0)
	var target_level := clampi(int(_pending.get("level", _installed_level + 1)), 2, 4)
	_phase = "demolition" if _overall_progress < DEMOLITION_SHARE else ("installation" if _overall_progress < DEMOLITION_SHARE + INSTALLATION_SHARE else "finishing")
	if _phase == "demolition":
		_set_base_wooden_fence_visible(_installed_level == 1)
		_phase_progress = _overall_progress / DEMOLITION_SHARE
		var segment_cursor := _phase_progress * float(_segments.size())
		for index in range(_segments.size()):
			var local_removed := clampf(segment_cursor - float(index), 0.0, 1.0)
			_set_old_level_group_progress(index, 1.0 - local_removed)
			_set_collision_group_visible(index, local_removed < 0.98)
			_update_gate_for_segment(index, _installed_level, 1.0 - local_removed, 0, 0.0)
		if target_level > 1:
			_set_level_set_visible(target_level, false)
		_set_crew_visible(true)
		_set_crew_motion_target(segment_cursor, "demolition")
	elif _phase == "installation":
		_set_base_wooden_fence_visible(false)
		_phase_progress = (_overall_progress - DEMOLITION_SHARE) / INSTALLATION_SHARE
		_set_old_group_progress_for_all(0.0)
		if _installed_level > 1:
			_set_level_set_visible(_installed_level, false)
		_set_level_set_visible(target_level, true)
		var segment_cursor := _phase_progress * float(_segments.size())
		for index in range(_segments.size()):
			var local_built := clampf(segment_cursor - float(index), 0.0, 1.0)
			_set_level_group_progress(target_level, index, local_built)
			_set_collision_group_visible(index, local_built >= 0.98)
			_update_gate_for_segment(index, 0, 0.0, target_level, local_built)
		_set_crew_visible(true)
		_set_crew_motion_target(segment_cursor, "installation")
	else:
		_set_base_wooden_fence_visible(false)
		_phase_progress = (_overall_progress - DEMOLITION_SHARE - INSTALLATION_SHARE) / FINISHING_SHARE
		_set_old_group_progress_for_all(0.0)
		if _installed_level > 1:
			_set_level_set_visible(_installed_level, false)
		_set_level_set_visible(target_level, true)
		for index in range(_segments.size()):
			_set_level_group_progress(target_level, index, 1.0)
			_set_collision_group_visible(index, true)
			_update_gate_for_segment(index, 0, 0.0, target_level, 1.0)
		_set_crew_visible(true)
		_set_crew_exit_target(_phase_progress)
	set_meta("construction_phase", _phase)
	set_meta("construction_progress", _overall_progress)
	set_meta("construction_phase_progress", _phase_progress)
	set_meta("construction_target_level", target_level)
	if is_instance_valid(_fence_root):
		_fence_root.set_meta("construction_phase", _phase)
		_fence_root.set_meta("construction_progress", _overall_progress)


func _set_old_group_progress_for_all(visible_ratio: float) -> void:
	for index in range(_segments.size()):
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
	var worker_material := StandardMaterial3D.new()
	worker_material.albedo_color = Color("#D27A27")
	worker_material.roughness = 0.86
	var dark_material := StandardMaterial3D.new()
	dark_material.albedo_color = Color("#273039")
	dark_material.roughness = 0.92
	var skin_material := StandardMaterial3D.new()
	skin_material.albedo_color = Color("#9A6748")
	skin_material.roughness = 0.95
	var helmet_material := StandardMaterial3D.new()
	helmet_material.albedo_color = Color("#E7B84A")
	helmet_material.roughness = 0.82
	for worker_index in range(2):
		var worker := Node3D.new()
		worker.name = "Fence_Construction_Worker_%02d" % (worker_index + 1)
		_add_box(worker, "Boots", Vector3(0.34, 0.16, 0.28), Vector3(0.0, 0.09, 0.0), dark_material)
		var torso := _add_box(worker, "HighVisibilityVest", Vector3(0.52, 0.72, 0.30), Vector3(0.0, 1.10, 0.0), worker_material)
		torso.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add_box(worker, "Head", Vector3(0.28, 0.30, 0.28), Vector3(0.0, 1.66, 0.0), skin_material)
		_add_box(worker, "HardHat", Vector3(0.40, 0.14, 0.40), Vector3(0.0, 1.86, 0.0), helmet_material)
		var left_leg := Node3D.new()
		left_leg.position = Vector3(-0.14, 0.70, 0.0)
		worker.add_child(left_leg)
		_add_box(left_leg, "LeftLeg", Vector3(0.16, 0.58, 0.18), Vector3(0.0, -0.27, 0.0), dark_material)
		var right_leg := Node3D.new()
		right_leg.position = Vector3(0.14, 0.70, 0.0)
		worker.add_child(right_leg)
		_add_box(right_leg, "RightLeg", Vector3(0.16, 0.58, 0.18), Vector3(0.0, -0.27, 0.0), dark_material)
		var reflective_material := StandardMaterial3D.new()
		reflective_material.albedo_color = Color("#E7D8A2")
		reflective_material.metallic = 0.12
		reflective_material.roughness = 0.5
		_add_box(worker, "ReflectiveVestStripe", Vector3(0.44, 0.055, 0.025), Vector3(0.0, 1.25, -0.164), reflective_material)
		_add_box(worker, "ReflectiveVestLowerStripe", Vector3(0.44, 0.055, 0.025), Vector3(0.0, 0.91, -0.164), reflective_material)
		var left_arm := Node3D.new()
		left_arm.name = "LeftArmPivot"
		left_arm.position = Vector3(-0.31, 1.38, 0.0)
		worker.add_child(left_arm)
		_add_box(left_arm, "LeftUpperArm", Vector3(0.17, 0.43, 0.19), Vector3(0.0, -0.20, 0.0), worker_material)
		_add_box(left_arm, "LeftGlove", Vector3(0.19, 0.17, 0.20), Vector3(0.0, -0.47, -0.01), dark_material)
		var right_arm := Node3D.new()
		right_arm.name = "RightArmPivot"
		right_arm.position = Vector3(0.31, 1.38, 0.0)
		worker.add_child(right_arm)
		_add_box(right_arm, "RightUpperArm", Vector3(0.17, 0.43, 0.19), Vector3(0.0, -0.20, 0.0), worker_material)
		_add_box(right_arm, "RightGlove", Vector3(0.19, 0.17, 0.20), Vector3(0.0, -0.47, -0.01), dark_material)
		add_child(worker)
		_workers.append(worker)
		_worker_left_legs.append(left_leg)
		_worker_right_legs.append(right_leg)
		_worker_left_arms.append(left_arm)
		_worker_right_arms.append(right_arm)
	_build_excavator(dark_material, worker_material, helmet_material)
	_build_delivery_truck(dark_material, worker_material)
	var board := Label3D.new()
	board.name = "Fence_Construction_Status"
	board.text = "FENCE CONSTRUCTION"
	board.font_size = 42
	board.pixel_size = 0.012
	board.modulate = Color("#F3E9D8")
	board.outline_size = 7
	board.outline_modulate = Color("#20272A")
	board.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	board.position = Vector3(0.0, 4.6, 0.0)
	add_child(board)
	_status_board = board
	_material_pallet = Node3D.new()
	_material_pallet.name = "Fence_Material_Pallet"
	for stack_index in range(3):
		_add_box(_material_pallet, "MaterialStack_%02d" % stack_index, Vector3(1.2, 0.42, 0.75), Vector3(0.0, 0.24 + float(stack_index) * 0.44, 0.0), worker_material if stack_index == 0 else dark_material)
	add_child(_material_pallet)


func _add_box(parent: Node3D, node_name: String, size: Vector3, local_position: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = local_position
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(instance)
	return instance


func _build_excavator(dark_material: Material, body_material: Material, glass_material: Material) -> void:
	_excavator = Node3D.new()
	_excavator.name = "Fence_Demolition_Excavator"
	_add_box(_excavator, "LeftTrack", Vector3(2.8, 0.48, 0.58), Vector3(0.0, 0.30, -0.62), dark_material)
	_add_box(_excavator, "RightTrack", Vector3(2.8, 0.48, 0.58), Vector3(0.0, 0.30, 0.62), dark_material)
	_add_box(_excavator, "RotatingChassis", Vector3(1.8, 0.46, 1.45), Vector3(0.0, 0.76, 0.0), body_material)
	_add_box(_excavator, "Cab", Vector3(0.92, 1.18, 1.08), Vector3(-0.28, 1.48, 0.0), glass_material)
	_excavator_boom = Node3D.new()
	_excavator_boom.name = "HydraulicBoom"
	_excavator_boom.position = Vector3(0.62, 1.0, 0.0)
	_excavator.add_child(_excavator_boom)
	_add_box(_excavator_boom, "BoomArm", Vector3(2.35, 0.22, 0.28), Vector3(1.0, 0.08, 0.0), body_material)
	_add_box(_excavator_boom, "DipperArm", Vector3(1.65, 0.18, 0.22), Vector3(2.75, -0.42, 0.0), body_material)
	_add_box(_excavator_boom, "DemolitionBucket", Vector3(0.62, 0.38, 0.52), Vector3(3.52, -0.90, 0.0), dark_material)
	add_child(_excavator)


func _build_delivery_truck(dark_material: Material, body_material: Material) -> void:
	_delivery_truck = Node3D.new()
	_delivery_truck.name = "Fence_Material_Delivery_Truck"
	_add_box(_delivery_truck, "TruckChassis", Vector3(3.8, 0.42, 1.48), Vector3(0.0, 0.70, 0.0), dark_material)
	_add_box(_delivery_truck, "Cab", Vector3(1.05, 1.05, 1.38), Vector3(-1.25, 1.28, 0.0), body_material)
	_add_box(_delivery_truck, "MaterialBed", Vector3(2.0, 0.70, 1.42), Vector3(0.95, 1.14, 0.0), body_material)
	for wheel_position in [Vector3(-1.2, 0.30, -0.78), Vector3(-1.2, 0.30, 0.78), Vector3(1.15, 0.30, -0.78), Vector3(1.15, 0.30, 0.78)]:
		var wheel := MeshInstance3D.new()
		var wheel_mesh := CylinderMesh.new()
		wheel_mesh.top_radius = 0.34
		wheel_mesh.bottom_radius = 0.34
		wheel_mesh.height = 0.18
		wheel.mesh = wheel_mesh
		wheel.material_override = dark_material
		wheel.position = wheel_position
		wheel.rotation.x = PI * 0.5
		_delivery_truck.add_child(wheel)
		_delivery_truck_wheels.append(wheel)
	add_child(_delivery_truck)


func _set_crew_visible(should_be_visible: bool) -> void:
	for worker in _workers:
		if is_instance_valid(worker):
			worker.visible = should_be_visible
	if is_instance_valid(_excavator):
		_excavator.visible = should_be_visible and _phase == "demolition"
	if is_instance_valid(_delivery_truck):
		_delivery_truck.visible = should_be_visible
	if is_instance_valid(_status_board):
		_status_board.visible = should_be_visible
	if is_instance_valid(_material_pallet):
		_material_pallet.visible = should_be_visible and _phase == "installation"


func _move_crew_along_active_segment(segment_cursor: float, phase_name: String) -> void:
	if _segments.is_empty():
		return
	var segment_index := clampi(floori(segment_cursor), 0, _segments.size() - 1)
	var segment: Dictionary = _segments[segment_index]
	var local_progress := clampf(segment_cursor - float(segment_index), 0.0, 1.0)
	var start: Vector3 = segment.get("start", Vector3.ZERO)
	var direction: Vector3 = segment.get("direction", Vector3.RIGHT)
	var side_normal := Vector3(direction.z, 0.0, -direction.x)
	var work_position := start + direction * (float(segment.get("length", 0.0)) * local_progress)
	var machine_position := work_position + side_normal * 3.4
	if is_instance_valid(_excavator) and phase_name == "demolition":
		_excavator.position = machine_position
		_excavator.rotation.y = 0.0 if absf(direction.x) > 0.5 else PI * 0.5
	if is_instance_valid(_delivery_truck):
		_delivery_truck.position = work_position - side_normal * 5.0 + Vector3(0.0, 0.0, 0.0)
		_delivery_truck.rotation.y = 0.0 if absf(direction.x) > 0.5 else PI * 0.5
	for index in range(_workers.size()):
		var offset := side_normal * (1.6 if index == 0 else -1.4)
		_workers[index].position = work_position + offset
		_workers[index].rotation.y = 0.0 if absf(direction.x) > 0.5 else PI * 0.5
	if is_instance_valid(_material_pallet):
		_material_pallet.position = work_position + side_normal * 7.0
	if is_instance_valid(_status_board):
		_status_board.position = work_position + Vector3(0.0, 4.8, 0.0)
		var stage_title := "DEMOLITION IN PROGRESS" if phase_name == "demolition" else "INSTALLING NEW FENCE"
		_status_board.text = "%s  •  %d%%" % [stage_title, roundi(_overall_progress * 100.0)]


func _move_crew_to_exit(exit_progress: float) -> void:
	var depot := Vector3(-360.0, 0.0, -260.0)
	var current_segment: Dictionary = _segments[_segments.size() - 1] if not _segments.is_empty() else {}
	var origin: Vector3 = current_segment.get("start", depot)
	var destination := origin.lerp(depot, clampf(exit_progress, 0.0, 1.0))
	for worker in _workers:
		worker.position = destination + Vector3(0.0, 0.0, 2.0)
		worker.rotation.y = PI
	if is_instance_valid(_delivery_truck):
		_delivery_truck.position = destination + Vector3(-5.0, 0.0, 0.0)
		_delivery_truck.rotation.y = PI
	if is_instance_valid(_excavator):
		_excavator.visible = false
	if is_instance_valid(_material_pallet):
		_material_pallet.position = destination + Vector3(3.0, 0.0, 0.0)
		_material_pallet.visible = true
	if is_instance_valid(_status_board):
		_status_board.position = destination + Vector3(0.0, 4.8, 0.0)
		_status_board.text = "FINAL INSPECTION & SITE CLEARANCE"
