extends Node3D
## One carried flag is pinned first. The configured width and depth then create
## the remaining three corner flags. Any pinned corner may be picked up again.

signal placement_confirmed(placement: Dictionary)

const FLAG_COLLISION_LAYER := 1 << 3
const FLAG_POLE_HEIGHT_METRES := 1.75
const FLAG_POLE_RADIUS_METRES := 0.035
const FLAG_BANNER_WIDTH_METRES := 0.48
const FLAG_BANNER_HEIGHT_METRES := 0.32
const VALIDATION_REFRESH_INTERVAL := 0.25
const FLAG_PICK_RANGE_METRES := 1.5
const FOOTPRINT_PERIMETER_ORDER := [0, 1, 3, 2]
const FOOTPRINT_GEOMETRY_TOLERANCE_METRES := 0.02

var _campus: Node3D
var _player: CharacterBody3D
var _interaction_manager: Node
var _configuration: Dictionary = {}
var _building_width_metres := 0.0
var _building_depth_metres := 0.0
var _placement_active := false
var _carrying_flag := true
var _anchor_pinned := false
var _confirmed := false
var _carried_flag_index := 0
var _validation_refresh_elapsed := 0.0
var _origin := Vector3.ZERO
var _orientation_yaw := 0.0
var _corners: Array[Vector3] = []
var _flag_bodies: Array[StaticBody3D] = []
var _outline_segments: Array[MeshInstance3D] = []
var _pole_mesh: CylinderMesh
var _banner_mesh: BoxMesh
var _base_mesh: CylinderMesh
var _pole_material: StandardMaterial3D
var _banner_material: StandardMaterial3D
var _base_material: StandardMaterial3D
var _valid_footprint := false
var _validation_result: Dictionary = {}
var _pin_rejection_count := 0


func begin(campus: Node3D, player: CharacterBody3D, _camera: Camera3D, interaction_manager: Node, configuration: Dictionary) -> void:
	_campus = campus
	_player = player
	_interaction_manager = interaction_manager
	_configuration = configuration.duplicate(true)
	_building_width_metres = float(_configuration.get("building_width_metres", 0.0))
	_building_depth_metres = float(_configuration.get("building_depth_metres", 0.0))
	set_meta("placement_profile", "single_carried_flag_four_corner_width_first")
	set_meta("confirmation_stops_before_construction", true)
	set_meta("building_width_metres", _building_width_metres)
	set_meta("building_depth_metres", _building_depth_metres)
	set_meta("flag_count", 4)
	set_meta("layout_hidden_until_first_pin", true)
	set_meta("any_corner_can_be_picked", true)
	set_meta("confirm_requires_green_footprint", true)
	if _building_width_metres < 10.0 or _building_depth_metres < 10.0:
		_campus.call("clear_building_placement_status")
		_campus.call(
			"show_building_placement_alert",
			"BUILDING PLACEMENT UNAVAILABLE",
			"The configured building width and depth are invalid. Return to Building Worksite and correct the dimensions."
		)
		push_error("[CampusPlacement] The Building Worksite supplied invalid footprint dimensions.")
		return
	_build_visual_resources()
	_create_flag_targets()
	_placement_active = true
	_carrying_flag = true
	_anchor_pinned = false
	_confirmed = false
	_carried_flag_index = 0
	_update_carried_flag()
	_apply_forced_pin_action()
	_campus.call("clear_building_placement_status")
	_campus.call(
		"show_building_placement_alert",
		"BUILDING LOCATION REQUIRED",
		"You are carrying one flag. Walk to your chosen building location and press PIN. The other three corner flags and the rectangular footprint will appear only after the first position is accepted."
	)
	set_meta("placement_state", "carrying_first_flag")
	set_process(true)


func _process(delta: float) -> void:
	if not _placement_active or _confirmed:
		_set_confirm_button_visible(false)
		return
	if _carrying_flag:
		_update_carried_flag()
		_set_confirm_button_visible(false)
		return
	_validation_refresh_elapsed += delta
	if _validation_refresh_elapsed >= VALIDATION_REFRESH_INTERVAL:
		_validation_refresh_elapsed = 0.0
		refresh_validation()
	_update_confirm_action_visibility()


func _build_visual_resources() -> void:
	_pole_mesh = CylinderMesh.new()
	_pole_mesh.top_radius = FLAG_POLE_RADIUS_METRES * 0.72
	_pole_mesh.bottom_radius = FLAG_POLE_RADIUS_METRES
	_pole_mesh.height = FLAG_POLE_HEIGHT_METRES
	_pole_mesh.radial_segments = 6
	_pole_mesh.rings = 1
	_banner_mesh = BoxMesh.new()
	_banner_mesh.size = Vector3(FLAG_BANNER_WIDTH_METRES, FLAG_BANNER_HEIGHT_METRES, 0.035)
	_base_mesh = CylinderMesh.new()
	_base_mesh.top_radius = 0.13
	_base_mesh.bottom_radius = 0.16
	_base_mesh.height = 0.08
	_base_mesh.radial_segments = 8
	_base_mesh.rings = 1
	_pole_material = StandardMaterial3D.new()
	_pole_material.albedo_color = Color("#303941")
	_pole_material.roughness = 0.88
	_pole_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_banner_material = StandardMaterial3D.new()
	_banner_material.albedo_color = Color("#E0A33A")
	_banner_material.roughness = 0.85
	_banner_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_base_material = StandardMaterial3D.new()
	_base_material.albedo_color = Color("#48525A")
	_base_material.roughness = 0.9


func _create_flag_targets() -> void:
	for index in range(4):
		var flag := StaticBody3D.new()
		flag.name = "BuildingPlacementFlag_%02d" % (index + 1)
		flag.collision_layer = 0
		flag.collision_mask = 0
		flag.set_meta("interaction_type", "building_placement_flag")
		flag.set_meta("flag_index", index)
		flag.visible = false
		var hit_shape := CollisionShape3D.new()
		hit_shape.name = "FlagInteractionShape"
		var hit_sphere := SphereShape3D.new()
		hit_sphere.radius = 0.58
		hit_shape.shape = hit_sphere
		hit_shape.position.y = 0.88
		flag.add_child(hit_shape)
		_add_flag_visual(flag)
		add_child(flag)
		_flag_bodies.append(flag)
	for index in range(4):
		var segment := MeshInstance3D.new()
		segment.name = "BuildingFootprintEdge_%02d" % (index + 1)
		var mesh := BoxMesh.new()
		mesh.size = Vector3(1.0, 0.055, 0.055)
		segment.mesh = mesh
		segment.material_override = _banner_material
		segment.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		segment.visible = false
		add_child(segment)
		_outline_segments.append(segment)


func _add_flag_visual(parent: Node3D) -> void:
	var pole := MeshInstance3D.new()
	pole.name = "FlagPole"
	pole.mesh = _pole_mesh
	pole.material_override = _pole_material
	pole.position.y = FLAG_POLE_HEIGHT_METRES * 0.5
	pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(pole)
	var banner := MeshInstance3D.new()
	banner.name = "CornerFlag"
	banner.mesh = _banner_mesh
	banner.material_override = _banner_material
	banner.position = Vector3(FLAG_BANNER_WIDTH_METRES * 0.48, FLAG_POLE_HEIGHT_METRES - FLAG_BANNER_HEIGHT_METRES * 0.58, 0.0)
	banner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(banner)
	var base := MeshInstance3D.new()
	base.name = "FlagFoot"
	base.mesh = _base_mesh
	base.material_override = _base_material
	base.position.y = 0.04
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(base)


func _current_ground_position() -> Vector3:
	if is_instance_valid(_campus) and is_instance_valid(_player) and _campus.has_method("sample_building_ground_position"):
		var sampled: Variant = _campus.call("sample_building_ground_position", _player.global_position)
		if sampled is Vector3:
			return sampled
	if is_instance_valid(_player):
		return Vector3(_player.global_position.x, 0.0, _player.global_position.z)
	return Vector3.ZERO


func _current_camera_yaw() -> float:
	if is_instance_valid(_campus) and _campus.has_method("get_camera_yaw"):
		return float(_campus.call("get_camera_yaw"))
	return 0.0


func _update_carried_flag() -> void:
	if _flag_bodies.size() != 4 or _carried_flag_index < 0 or _carried_flag_index >= _flag_bodies.size():
		return
	_corners.clear()
	_valid_footprint = false
	_validation_result.clear()
	var carried_ground_position := _current_ground_position()
	for index in range(4):
		var is_carried := index == _carried_flag_index
		var flag: StaticBody3D = _flag_bodies[index]
		flag.visible = is_carried
		flag.collision_layer = FLAG_COLLISION_LAYER if is_carried else 0
		if is_carried:
			flag.global_position = carried_ground_position
	for line in _outline_segments:
		line.visible = false
	_set_flag_state_material()
	_set_confirm_button_visible(false)
	set_meta("layout_visible", false)
	set_meta("visible_flag_count", 1)
	set_meta("footprint_valid", false)
	set_meta("footprint_geometry_profile", "width_depth_orthogonal_rectangle")


func _corner_offset(flag_index: int, right: Vector3, forward: Vector3) -> Vector3:
	# Width is the forward axis; depth extends sideways to the camera's right.
	match flag_index:
		1:
			return forward * _building_width_metres
		2:
			return right * _building_depth_metres
		3:
			return forward * _building_width_metres + right * _building_depth_metres
	return Vector3.ZERO


func _calculate_footprint(pinned_position: Vector3, orientation_yaw: float, flag_index: int) -> Dictionary:
	var forward := Vector3(sin(orientation_yaw), 0.0, -cos(orientation_yaw)).normalized()
	var right := Vector3(cos(orientation_yaw), 0.0, sin(orientation_yaw)).normalized()
	var candidate_origin := pinned_position - _corner_offset(flag_index, right, forward)
	var candidate_corners: Array[Vector3] = [
		candidate_origin,
		candidate_origin + forward * _building_width_metres,
		candidate_origin + right * _building_depth_metres,
		candidate_origin + forward * _building_width_metres + right * _building_depth_metres
	]
	return {
		"origin": candidate_origin,
		"orientation_yaw": orientation_yaw,
		"corners": candidate_corners
	}


func _apply_footprint(candidate_origin: Vector3, candidate_yaw: float, candidate_corners: Array[Vector3]) -> void:
	_origin = candidate_origin
	_orientation_yaw = candidate_yaw
	_corners = candidate_corners.duplicate()
	for index in range(4):
		var flag: StaticBody3D = _flag_bodies[index]
		flag.global_position = _corners[index]
		flag.visible = true
		flag.collision_layer = FLAG_COLLISION_LAYER

	# Flag indices are width-first [0, 1] (forward) and depth-first [0, 2] (right).
	# Walk the perimeter 0 -> 1 -> 3 -> 2 so the lines cannot cross diagonally.
	for edge_index in range(FOOTPRINT_PERIMETER_ORDER.size()):
		var start_corner_index: int = FOOTPRINT_PERIMETER_ORDER[edge_index]
		var end_corner_index: int = FOOTPRINT_PERIMETER_ORDER[(edge_index + 1) % FOOTPRINT_PERIMETER_ORDER.size()]
		var start_point := _corners[start_corner_index]
		var end_point := _corners[end_corner_index]
		var direction := end_point - start_point
		var line: MeshInstance3D = _outline_segments[edge_index]
		line.global_position = (start_point + end_point) * 0.5 + Vector3.UP * 0.045
		line.rotation.y = atan2(-direction.z, direction.x)
		line.scale = Vector3(maxf(direction.length(), 0.01), 1.0, 1.0)
		line.set_meta("start_corner_index", start_corner_index)
		line.set_meta("end_corner_index", end_corner_index)
		line.visible = true

	_set_flag_state_material()
	set_meta("footprint_edge_order", FOOTPRINT_PERIMETER_ORDER.duplicate())
	set_meta("footprint_geometry_profile", "width_depth_orthogonal_rectangle")
	set_meta("layout_visible", true)
	set_meta("visible_flag_count", 4)
	set_meta("footprint_valid", _valid_footprint)


func _validate_footprint(candidate_corners: Array[Vector3]) -> Dictionary:
	if candidate_corners.size() != 4:
		return {"ok": false, "reason": "A building footprint must have exactly four corners."}
	var width_vector: Vector3 = candidate_corners[1] - candidate_corners[0]
	var depth_vector: Vector3 = candidate_corners[2] - candidate_corners[0]
	if width_vector.length() <= 0.01 or depth_vector.length() <= 0.01:
		return {"ok": false, "reason": "The footprint dimensions are invalid."}
	if absf(width_vector.length() - _building_width_metres) > FOOTPRINT_GEOMETRY_TOLERANCE_METRES:
		return {"ok": false, "reason": "The calculated width does not match the Building Worksite configuration."}
	if absf(depth_vector.length() - _building_depth_metres) > FOOTPRINT_GEOMETRY_TOLERANCE_METRES:
		return {"ok": false, "reason": "The calculated depth does not match the Building Worksite configuration."}
	if absf(width_vector.normalized().dot(depth_vector.normalized())) > 0.001:
		return {"ok": false, "reason": "The footprint axes are not perpendicular; a square or rectangle is required."}
	if absf(width_vector.y) > FOOTPRINT_GEOMETRY_TOLERANCE_METRES or absf(depth_vector.y) > FOOTPRINT_GEOMETRY_TOLERANCE_METRES:
		return {"ok": false, "reason": "The footprint corners do not share one ground elevation."}
	var expected_opposite_corner := candidate_corners[1] + depth_vector
	if candidate_corners[3].distance_to(expected_opposite_corner) > FOOTPRINT_GEOMETRY_TOLERANCE_METRES:
		return {"ok": false, "reason": "The four corners do not form a complete rectangle."}
	if not is_instance_valid(_campus) or not _campus.has_method("validate_building_footprint"):
		return {"ok": false, "reason": "Campus footprint validation is unavailable."}
	return _campus.call("validate_building_footprint", candidate_corners)


func refresh_validation() -> Dictionary:
	if not _anchor_pinned or _carrying_flag or _corners.size() != 4:
		return {"ok": false, "reason": "The four-corner footprint has not been pinned."}
	_validation_result = _validate_footprint(_corners)
	_valid_footprint = bool(_validation_result.get("ok", false))
	_set_flag_state_material()
	set_meta("footprint_valid", _valid_footprint)
	return _validation_result.duplicate(true)


func _set_flag_state_material() -> void:
	if not is_instance_valid(_banner_material):
		return
	if _carrying_flag:
		_banner_material.albedo_color = Color("#E0A33A")
	elif _valid_footprint:
		_banner_material.albedo_color = Color("#55C68A")
	else:
		_banner_material.albedo_color = Color("#D65A54")


func _set_confirm_button_visible(show_button: bool) -> void:
	if is_instance_valid(_campus) and _campus.has_method("set_building_placement_confirm_visible"):
		_campus.call("set_building_placement_confirm_visible", show_button)


func _update_confirm_action_visibility() -> void:
	# CONFIRM belongs to the accepted footprint, not the player's look target.
	# Keep it available for as long as the complete rectangle remains valid.
	_set_confirm_button_visible(can_confirm_placement())


func refresh_confirm_action_visibility() -> void:
	_update_confirm_action_visibility()


func _apply_forced_pin_action() -> void:
	if is_instance_valid(_interaction_manager) and _interaction_manager.has_method("set_forced_action"):
		_interaction_manager.call("set_forced_action", "Pin", _flag_bodies[_carried_flag_index])


func _clear_forced_action() -> void:
	if is_instance_valid(_interaction_manager) and _interaction_manager.has_method("clear_forced_action"):
		_interaction_manager.call("clear_forced_action")


func _is_flag_within_pick_range(flag_index: int) -> bool:
	if not is_instance_valid(_player) or flag_index < 0 or flag_index >= _flag_bodies.size():
		return false
	return _player.global_position.distance_to(_flag_bodies[flag_index].global_position) <= FLAG_PICK_RANGE_METRES


func get_flag_action(flag_index: int) -> String:
	if not _placement_active or _confirmed or flag_index < 0 or flag_index >= _flag_bodies.size():
		return ""
	if _carrying_flag:
		return "Pin" if flag_index == _carried_flag_index else ""
	if not _anchor_pinned:
		return ""
	return "Pick"


func get_secondary_flag_action(flag_index: int) -> String:
	if flag_index < 0 or flag_index >= _flag_bodies.size():
		return ""
	return "Confirm" if can_confirm_placement() else ""


func get_anchor_action() -> String:
	return get_flag_action(_carried_flag_index)


func handle_flag_interaction(flag_index: int) -> bool:
	if not _placement_active or _confirmed:
		return false
	if _carrying_flag:
		return flag_index == _carried_flag_index and pin_anchor()
	if not _anchor_pinned or flag_index < 0 or flag_index >= _flag_bodies.size():
		return false
	return pick_flag(flag_index)


func handle_anchor_interaction() -> bool:
	return handle_flag_interaction(_carried_flag_index)


func pin_anchor() -> bool:
	if not _placement_active or _confirmed or not _carrying_flag or _flag_bodies.size() != 4:
		return false

	# Calculate and validate the full candidate before revealing its other
	# flags and outline or changing the currently carried flag's state.
	var pinned_ground_position := _current_ground_position()
	var candidate_yaw := _current_camera_yaw()
	var candidate: Dictionary = _calculate_footprint(pinned_ground_position, candidate_yaw, _carried_flag_index)
	var candidate_origin: Vector3 = candidate.get("origin", Vector3.ZERO)
	var candidate_corners: Array[Vector3] = candidate.get("corners", [])
	var candidate_validation := _validate_footprint(candidate_corners)
	if not bool(candidate_validation.get("ok", false)):
		_pin_rejection_count += 1
		_carrying_flag = true
		_anchor_pinned = false
		_valid_footprint = false
		_corners.clear()
		_update_carried_flag()
		_validation_result = candidate_validation.duplicate(true)
		set_meta("pin_rejection_count", _pin_rejection_count)
		set_meta("last_pin_rejection_reason", str(candidate_validation.get("reason", "The complete footprint is not valid here.")))
		set_meta("placement_state", "carrying_flag_after_rejected_pin")
		_apply_forced_pin_action()
		_campus.call("clear_building_placement_status")
		_campus.call(
			"show_building_placement_alert",
			"PIN NOT ACCEPTED",
			"The flag cannot be pinned at this location. %s\n\nThe flag remains with you. Move or turn, then try again." % str(candidate_validation.get("reason", "The complete footprint is not valid here."))
		)
		return false

	_carrying_flag = false
	_anchor_pinned = true
	_valid_footprint = true
	_validation_result = candidate_validation.duplicate(true)
	_apply_footprint(candidate_origin, candidate_yaw, candidate_corners)
	_validation_refresh_elapsed = 0.0
	_clear_forced_action()
	set_meta("pin_rejection_count", _pin_rejection_count)
	set_meta("placement_state", "four_corner_footprint_pinned")
	_campus.call(
		"set_building_placement_status",
		"FOOTPRINT PLACED — the complete %s m × %s m rectangle fits inside the plot. Look at any flag to PICK; CONFIRM is available while the outline remains green."
		% [str(_building_width_metres), str(_building_depth_metres)]
	)
	_update_confirm_action_visibility()
	return true


func pick_flag(flag_index: int) -> bool:
	if not _placement_active or _confirmed or _carrying_flag or not _anchor_pinned:
		return false
	if flag_index < 0 or flag_index >= _flag_bodies.size():
		return false
	_carried_flag_index = flag_index
	_carrying_flag = true
	_anchor_pinned = false
	_valid_footprint = false
	_validation_result.clear()
	_update_carried_flag()
	_apply_forced_pin_action()
	set_meta("placement_state", "carrying_picked_corner_flag")
	_campus.call("set_building_placement_status", "FLAG PICKED — only the selected flag remains visible. Walk to its new position and PIN; the other three corners will be recalculated from the configured width and depth.")
	_set_confirm_button_visible(false)
	return true


func _get_looked_at_flag_index() -> int:
	if not is_instance_valid(_interaction_manager):
		return -1
	if _interaction_manager.has_method("refresh_target"):
		_interaction_manager.call("refresh_target")
	if not _interaction_manager.has_method("get_current_target"):
		return -1
	var target: Variant = _interaction_manager.call("get_current_target")
	for index in range(_flag_bodies.size()):
		if target == _flag_bodies[index]:
			return index
	return -1


func can_confirm_placement() -> bool:
	return _placement_active and not _confirmed and not _carrying_flag and _anchor_pinned and _valid_footprint and _corners.size() == 4


func confirm_placement_for_current_target() -> bool:
	# The dedicated right-side Confirm button confirms the current accepted
	# footprint directly. It must not require a placement flag to be targeted.
	if not can_confirm_placement():
		return false
	return confirm_placement(0)


func confirm_placement(flag_index: int = -1) -> bool:
	if not can_confirm_placement() or not is_instance_valid(_player):
		return false
	if flag_index < 0:
		flag_index = _get_looked_at_flag_index()
	if flag_index < 0 or flag_index >= _flag_bodies.size():
		return false
	_validation_result = _validate_footprint(_corners)
	_valid_footprint = bool(_validation_result.get("ok", false))
	_set_flag_state_material()
	set_meta("footprint_valid", _valid_footprint)
	if not _valid_footprint:
		_set_confirm_button_visible(false)
		var reason := str(_validation_result.get("reason", "The building footprint is not valid here."))
		_campus.call("set_building_placement_status", "CANNOT CONFIRM — " + reason + " Pick any flag and reposition it.")
		return false
	_confirmed = true
	_placement_active = false
	_clear_forced_action()
	for flag in _flag_bodies:
		flag.collision_layer = 0
	var placement := {
		"configuration": _configuration.duplicate(true),
		"plot_id": str(_validation_result.get("plot_id", "")),
		"origin": _origin,
		"orientation_yaw": _orientation_yaw,
		"building_width_metres": _building_width_metres,
		"building_depth_metres": _building_depth_metres,
		"corners": _corners.duplicate(),
		"picked_corner_index": _carried_flag_index,
		"status": "placement_confirmed_waiting_for_construction_pipeline",
		"construction_started": false
	}
	set_meta("placement_state", "confirmed_waiting_for_construction_pipeline")
	set_meta("last_confirmed_placement", placement)
	_set_confirm_button_visible(false)
	_campus.call("set_building_placement_status", "PLACEMENT CONFIRMED — construction has not started.")
	placement_confirmed.emit(placement)
	set_process(false)
	return true


func get_corner_positions() -> Array[Vector3]:
	return _corners.duplicate()


func get_flag_positions() -> Array[Vector3]:
	var result: Array[Vector3] = []
	for flag in _flag_bodies:
		result.append(flag.global_position)
	return result


func get_flag_nodes() -> Array[StaticBody3D]:
	return _flag_bodies.duplicate()


func get_flag_count() -> int:
	return _flag_bodies.size()


func is_layout_visible() -> bool:
	return _anchor_pinned and not _carrying_flag and _corners.size() == 4


func is_anchor_pinned() -> bool:
	return _anchor_pinned


func is_carrying_flag() -> bool:
	return _carrying_flag


func is_placement_confirmed() -> bool:
	return _confirmed


func get_validation_result() -> Dictionary:
	return _validation_result.duplicate(true)
