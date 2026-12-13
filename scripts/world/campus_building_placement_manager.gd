extends Node3D
## First-person campus building footprint placement.
## The player carries one anchor flag, pins it at a chosen plot corner,
## and the manager derives the remaining three corners from the Worksite dimensions.

signal placement_confirmed(placement: Dictionary)

const FLAG_COLLISION_LAYER := 1 << 3
const FLAG_PICK_DISTANCE_METRES := 1.4
const FLAG_INTERACTION_DISTANCE_METRES := 2.8
const FLAG_POLE_HEIGHT_METRES := 1.75
const FLAG_POLE_RADIUS_METRES := 0.035
const FLAG_BANNER_WIDTH_METRES := 0.48
const FLAG_BANNER_HEIGHT_METRES := 0.32

var _campus: Node3D
var _player: CharacterBody3D
var _camera: Camera3D
var _interaction_manager: Node
var _configuration: Dictionary = {}
var _building_width_metres := 0.0
var _building_depth_metres := 0.0
var _placement_active := false
var _carrying_flag := true
var _anchor_pinned := false
var _confirmed := false
var _origin := Vector3.ZERO
var _orientation_yaw := 0.0
var _corners: Array[Vector3] = []
var _anchor_body: StaticBody3D
var _corner_markers: Array[Node3D] = []
var _outline_segments: Array[MeshInstance3D] = []
var _pole_mesh: CylinderMesh
var _banner_mesh: BoxMesh
var _base_mesh: CylinderMesh
var _pole_material: StandardMaterial3D
var _banner_material: StandardMaterial3D
var _base_material: StandardMaterial3D
var _valid_footprint := false
var _validation_result: Dictionary = {}


func begin(
	campus: Node3D,
	player: CharacterBody3D,
	camera: Camera3D,
	interaction_manager: Node,
	configuration: Dictionary
) -> void:
	_campus = campus
	_player = player
	_camera = camera
	_interaction_manager = interaction_manager
	_configuration = configuration.duplicate(true)
	_building_width_metres = float(_configuration.get("building_width_metres", 0.0))
	_building_depth_metres = float(_configuration.get("building_depth_metres", 0.0))
	set_meta("placement_profile", "first_person_four_corner_flag_footprint")
	set_meta("confirmation_stops_before_construction", true)
	set_meta("building_width_metres", _building_width_metres)
	set_meta("building_depth_metres", _building_depth_metres)
	if _building_width_metres < 10.0 or _building_depth_metres < 10.0:
		_campus.call("set_building_placement_status", "PLACEMENT UNAVAILABLE — the building dimensions are invalid.")
		push_error("[CampusPlacement] The Building Worksite supplied invalid footprint dimensions.")
		return
	_build_visual_resources()
	_create_flag_targets()
	_placement_active = true
	_carrying_flag = true
	_anchor_pinned = false
	_confirmed = false
	_update_carried_anchor()
	_apply_forced_pin_action()
	_campus.call(
		"set_building_placement_status",
		"WALK TO THE DESIRED CORNER — the four flags preview your configured building footprint. Select PIN to place the first corner."
	)
	set_meta("placement_state", "carrying_anchor_flag")
	set_process(true)


func _process(_delta: float) -> void:
	if not _placement_active or _confirmed or not _carrying_flag:
		return
	_update_carried_anchor()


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
	_anchor_body = StaticBody3D.new()
	_anchor_body.name = "BuildingPlacementFlag_01"
	_anchor_body.collision_layer = FLAG_COLLISION_LAYER
	_anchor_body.collision_mask = 0
	_anchor_body.set_meta("interaction_type", "building_placement_flag")
	_anchor_body.set_meta("flag_index", 0)
	var hit_shape := CollisionShape3D.new()
	hit_shape.name = "FlagInteractionShape"
	var hit_sphere := SphereShape3D.new()
	hit_sphere.radius = 0.58
	hit_shape.shape = hit_sphere
	hit_shape.position.y = 0.88
	_anchor_body.add_child(hit_shape)
	_add_flag_visual(_anchor_body)
	add_child(_anchor_body)

	for index in range(3):
		var marker := Node3D.new()
		marker.name = "BuildingPlacementFlag_%02d" % (index + 2)
		marker.set_meta("flag_index", index + 1)
		_add_flag_visual(marker)
		add_child(marker)
		_corner_markers.append(marker)

	for index in range(4):
		var segment := MeshInstance3D.new()
		segment.name = "BuildingFootprintEdge_%02d" % (index + 1)
		var edge_mesh := BoxMesh.new()
		edge_mesh.size = Vector3(1.0, 0.055, 0.055)
		segment.mesh = edge_mesh
		segment.material_override = _banner_material
		segment.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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


func _update_carried_anchor() -> void:
	_origin = _current_ground_position()
	_orientation_yaw = _current_camera_yaw()
	_anchor_body.global_position = _origin
	_update_footprint()


func _update_footprint() -> void:
	var forward := Vector3(sin(_orientation_yaw), 0.0, -cos(_orientation_yaw))
	var right := Vector3(cos(_orientation_yaw), 0.0, sin(_orientation_yaw))
	_corners = [
		_origin,
		_origin + right * _building_width_metres,
		_origin + forward * _building_depth_metres,
		_origin + right * _building_width_metres + forward * _building_depth_metres
	]
	if _corner_markers.size() == 3:
		for index in range(3):
			_corner_markers[index].global_position = _corners[index + 1]
	for index in range(4):
		var start_point := _corners[index]
		var end_point := _corners[(index + 1) % 4]
		var direction := end_point - start_point
		var segment := _outline_segments[index]
		segment.global_position = (start_point + end_point) * 0.5 + Vector3.UP * 0.045
		segment.rotation.y = atan2(-direction.z, direction.x)
		segment.scale = Vector3(maxf(direction.length(), 0.01), 1.0, 1.0)
		segment.visible = true
	for marker in _corner_markers:
		marker.visible = true
	_validation_result = _validate_footprint()
	_valid_footprint = bool(_validation_result.get("ok", false))
	_set_flag_state_material()


func _validate_footprint() -> Dictionary:
	if not is_instance_valid(_campus) or not _campus.has_method("validate_building_footprint"):
		return {"ok": false, "reason": "Campus footprint validation is unavailable."}
	return _campus.call("validate_building_footprint", _corners)


func _set_flag_state_material() -> void:
	if not is_instance_valid(_banner_material):
		return
	if _carrying_flag:
		_banner_material.albedo_color = Color("#E0A33A")
	elif _valid_footprint:
		_banner_material.albedo_color = Color("#55C68A")
	else:
		_banner_material.albedo_color = Color("#D65A54")


func _apply_forced_pin_action() -> void:
	if is_instance_valid(_interaction_manager) and _interaction_manager.has_method("set_forced_action"):
		_interaction_manager.call("set_forced_action", "Pin", _anchor_body)


func _clear_forced_action() -> void:
	if is_instance_valid(_interaction_manager) and _interaction_manager.has_method("clear_forced_action"):
		_interaction_manager.call("clear_forced_action")


func get_anchor_action() -> String:
	if not _placement_active or _confirmed:
		return ""
	if _carrying_flag:
		return "Pin"
	if not _anchor_pinned or not is_instance_valid(_player):
		return ""
	var distance_to_flag := _player.global_position.distance_to(_origin)
	return "Pick" if distance_to_flag <= FLAG_PICK_DISTANCE_METRES else "Confirm"


func handle_anchor_interaction() -> bool:
	match get_anchor_action():
		"Pin":
			return pin_anchor()
		"Pick":
			return pick_anchor()
		"Confirm":
			return confirm_placement()
	return false


func pin_anchor() -> bool:
	if not _placement_active or _confirmed or not _carrying_flag:
		return false
	_origin = _current_ground_position()
	_orientation_yaw = _current_camera_yaw()
	_carrying_flag = false
	_anchor_pinned = true
	_anchor_body.global_position = _origin
	_update_footprint()
	_clear_forced_action()
	set_meta("placement_state", "anchor_pinned")
	if _valid_footprint:
		_campus.call(
			"set_building_placement_status",
			"FOOTPRINT PLACED — inspect the four corners. Walk close to the first flag and look at it to PICK, or look at it from farther away to CONFIRM."
		)
	else:
		_campus.call(
			"set_building_placement_status",
			"FOOTPRINT OUTSIDE A VALID PLOT — walk close to the first flag, look at it and PICK to reposition."
		)
	return true


func pick_anchor() -> bool:
	if not _placement_active or _confirmed or _carrying_flag or not _anchor_pinned:
		return false
	_carrying_flag = true
	_anchor_pinned = false
	_update_carried_anchor()
	_apply_forced_pin_action()
	set_meta("placement_state", "carrying_anchor_flag")
	_campus.call(
		"set_building_placement_status",
		"FLAG PICKED — walk to the new first-corner position and select PIN to recalculate the other three flags."
	)
	return true


func confirm_placement() -> bool:
	if not _placement_active or _confirmed or _carrying_flag or not _anchor_pinned or not is_instance_valid(_player):
		return false
	var distance_to_flag := _player.global_position.distance_to(_origin)
	if distance_to_flag <= FLAG_PICK_DISTANCE_METRES or distance_to_flag > FLAG_INTERACTION_DISTANCE_METRES:
		return false
	_validation_result = _validate_footprint()
	_valid_footprint = bool(_validation_result.get("ok", false))
	_set_flag_state_material()
	if not _valid_footprint:
		var reason := str(_validation_result.get("reason", "The building footprint is not valid here."))
		_campus.call("set_building_placement_status", "CANNOT CONFIRM — " + reason + " Pick the first flag and reposition it.")
		return false
	_confirmed = true
	_placement_active = false
	_clear_forced_action()
	_anchor_body.collision_layer = 0
	var placement := {
		"configuration": _configuration.duplicate(true),
		"plot_id": str(_validation_result.get("plot_id", "")),
		"origin": _origin,
		"orientation_yaw": _orientation_yaw,
		"building_width_metres": _building_width_metres,
		"building_depth_metres": _building_depth_metres,
		"corners": _corners.duplicate(),
		"status": "placement_confirmed_waiting_for_construction_pipeline",
		"construction_started": false
	}
	set_meta("placement_state", "confirmed_waiting_for_construction_pipeline")
	set_meta("last_confirmed_placement", placement)
	_campus.call("set_building_placement_status", "PLACEMENT CONFIRMED — construction has not started.")
	placement_confirmed.emit(placement)
	set_process(false)
	return true


func get_corner_positions() -> Array[Vector3]:
	return _corners.duplicate()


func is_anchor_pinned() -> bool:
	return _anchor_pinned


func is_carrying_flag() -> bool:
	return _carrying_flag


func is_placement_confirmed() -> bool:
	return _confirmed


func get_validation_result() -> Dictionary:
	return _validation_result.duplicate(true)
