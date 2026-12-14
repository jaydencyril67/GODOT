extends Node3D
## Reusable physics-synchronised passenger lift for generated buildings.

const FLOOR_COUNT := 10
const FLOOR_HEIGHT := 3.8
const BUILDING_HALF_LENGTH := 24.0
const MIN_BUILDING_WIDTH_METRES := 10.0
const SHAFT_OFFSET := 1.65
const SHAFT_DEPTH := 3.15
const SHAFT_WIDTH := 4.05
const CABIN_DEPTH := 2.82
const CABIN_WIDTH := 3.78
const CABIN_HEIGHT := 2.72
const DOOR_WIDTH := 1.8
const CABIN_PORTAL_FRAME_DEPTH := 0.12
const CABIN_PORTAL_SIDE_RETURN_WIDTH := (CABIN_WIDTH - DOOR_WIDTH) * 0.5
const CABIN_PORTAL_SIDE_RETURN_CENTER_Z := DOOR_WIDTH * 0.5 + CABIN_PORTAL_SIDE_RETURN_WIDTH * 0.5
const DOOR_HEIGHT := 2.52
const CABIN_PORTAL_HEADER_HEIGHT := CABIN_HEIGHT - DOOR_HEIGHT
const DOOR_PANEL_WIDTH := DOOR_WIDTH * 0.5
const DOOR_PANEL_TRAVEL := 0.85
const DOOR_DURATION := 0.92
const DOOR_HOLD_SECONDS := 4.0
const CABIN_FLOOR_FINISH_RISE := 0.04
const TRAVEL_SPEED := 2.4
const TRAVEL_ACCELERATION := 1.1
const MINIMUM_TRAVEL_DURATION := 1.4
const INTERACTION_RADIUS := 2.85
const WORLD_INTERACTION_COLLISION_LAYER := 1 << 3
const SHAFT_SIGNS := [-1.0]
const CABIN_GRAPHITE_COLOR := Color("#343A3D")
const CABIN_GRAPHITE_ROUGHNESS := 0.62
const CABIN_GRAPHITE_METALLIC := 0.22
const FLOOR_SELECTOR_SCALE := 0.75
const FLOOR_SELECTOR_ACTIVE_COLOR := Color("#28745F")
const FLOOR_SELECTOR_IDLE_COLOR := Color("#173B42")
const FLOOR_SELECTOR_ACTIVE_EMISSION := Color("#3EC39D")

var floor_count := FLOOR_COUNT
var _player: CharacterBody3D
var _building_half_length := BUILDING_HALF_LENGTH
var _internal_core_mode := false
var _states: Array[Dictionary] = []
var _landing_door_body: AnimatableBody3D
var _landing_door_shapes: Array[CollisionShape3D] = []
var _landing_doors_visual: MultiMeshInstance3D
var _cabin_bodies: Array[AnimatableBody3D] = []
var _cabin_door_visuals: Array[MultiMeshInstance3D] = []
var _cabin_door_shapes: Array = []
var _floor_panels: Array[Node3D] = []
var _floor_statuses: Array[Label3D] = []
var _landing_door_interaction_areas: Array[Area3D] = []
var _floor_button_visuals: Array[MeshInstance3D] = []
var _floor_button_materials: Array[StandardMaterial3D] = []
var _active_cabin := -1


func initialize(player: CharacterBody3D, building_width_metres: float = 48.0, internal_core: bool = false) -> void:
	_player = player
	_internal_core_mode = internal_core

	# The lift is a child of the generated building. Prefer the live parent
	# footprint over a caller-supplied/default width so every shaft, landing,
	# hall station and cabin is anchored to the same current building edge.
	var resolved_building_width := building_width_metres
	var attached_building := get_parent() as Node3D
	if is_instance_valid(attached_building):
		var parent_footprint: Vector2 = attached_building.get_meta("footprint_metres", Vector2.ZERO)
		if parent_footprint.x >= MIN_BUILDING_WIDTH_METRES:
			resolved_building_width = parent_footprint.x
	resolved_building_width = maxf(MIN_BUILDING_WIDTH_METRES, resolved_building_width)
	_building_half_length = resolved_building_width * 0.5
	set_meta("building_width_metres", resolved_building_width)
	set_meta("internal_core_room", _internal_core_mode)
	set_meta("shaft_mounting_mode", "internal_vertical_core" if _internal_core_mode else "external_facade_attachment")
	set_meta("building_half_length_metres", _building_half_length)
	set_meta("building_edge_offset_metres", SHAFT_OFFSET)
	set_meta("building_attachment_mode", "internal_shaft_room" if _internal_core_mode else "parented_to_building_local_footprint")
	set_meta("attached_building_id", str(attached_building.get_meta("building_id", "")) if is_instance_valid(attached_building) else "")
	_build_shafts()
	_build_hall_call_stations()
	_build_landing_doors()
	for elevator_index in range(SHAFT_SIGNS.size()):
		_build_cabin(elevator_index)
	set_meta("elevator_count", SHAFT_SIGNS.size())
	set_meta("floor_count", floor_count)
	set_meta("landing_count", floor_count * SHAFT_SIGNS.size())
	set_meta("landing_door_leaf_count", floor_count * SHAFT_SIGNS.size() * 2)
	set_meta("clear_door_opening_width_metres", DOOR_PANEL_TRAVEL * 2.0)
	set_meta("landing_door_collision_shape_count", _landing_door_shapes.size())
	set_meta("cabin_count", _cabin_bodies.size())
	set_meta("cabin_door_leaf_count", _cabin_bodies.size() * 2)
	set_meta("cabin_door_collision_shape_count", _cabin_bodies.size() * 2)
	set_meta("door_leaf_count_total", _landing_door_shapes.size() + _cabin_bodies.size() * 2)
	set_meta("moving_platform_count", _cabin_bodies.size())
	set_meta("shaft_collision_body_count", 1)
	set_meta("landing_door_body_count", 1)
	set_meta("landing_door_interaction_target_count", _landing_door_interaction_areas.size())
	set_meta("render_batch_count", 18)
	set_meta("floor_display_count", _cabin_bodies.size())
	set_meta("floor_selector_button_count", floor_count * _cabin_bodies.size())
	set_meta("floor_selector_panel_count", _floor_panels.size())
	set_meta("floor_selector_world_space", true)
	set_meta("hall_call_button_count", floor_count * SHAFT_SIGNS.size() * 2)
	set_meta("door_handle_interaction_count", 0)
	set_meta("landing_interaction_mode", "camera_aimed_landing_door_surface")
	set_meta("cabin_interaction_mode", "gaze_activated_full_floor_selection_overlay")
	set_meta("floor_selector_physical_scale", FLOOR_SELECTOR_SCALE)
	set_meta("floor_selector_live_floor_display", true)
	set_meta("floor_selector_highlights_destination", false)
	set_meta("floor_selector_highlight_profile", "single_live_car_floor_nearest_landing_during_travel")
	set_meta("movement_profile", "physics_synced_quintic_smoothstep_passenger_car")
	set_meta("door_finish_profile", "matte_graphite_powder_coated_center_opening_panel_leaves")
	set_meta("hall_call_station_count", floor_count * SHAFT_SIGNS.size())
	set_meta("hall_call_station_profile", "recessed_brushed_metal_display_dual_tactile_buttons_and_braille")
	set_meta("cabin_finish_profile", "matte_graphite_wall_like_powder_coated_handrails_recessed_led_and_dark_stone_floor")
	set_meta("cabin_floor_finish_rise_metres", CABIN_FLOOR_FINISH_RISE)
	set_meta("floor_selector_style_profile", "matching_dark_teal_round_action_button_palette")
	set_meta("door_profile", "interlocked_center_opening_landing_and_cabin_doors")
	set_meta("floor_selection_profile", "configurable_floor_count_interactive_in_cabin_panel")
	set_meta("door_obstruction_protection", true)
	set_meta("doors_interlocked_with_car_movement", true)
	set_meta("travel_speed_metres_per_second", TRAVEL_SPEED)
	set_meta("travel_acceleration_metres_per_second_squared", TRAVEL_ACCELERATION)
	set_meta("travel_curve_profile", "quintic_low_jerk_acceleration_and_deceleration")
	set_meta("texture_count", 0)
	set_meta("shaft_wall_finish_profile", "matte_painted_interior_plaster")
	set_meta("shaft_wall_panel_count", 3)
	set_meta("shaft_glazing_removed_for_internal_core", true)
	set_meta("internal_landing_facing_profile", "open_local_positive_x_to_corridor")


func _get_shaft_center_x(side_sign: float) -> float:
	return 0.0 if _internal_core_mode else side_sign * (_building_half_length + SHAFT_OFFSET)


func _get_shaft_portal_x(side_sign: float) -> float:
	return SHAFT_DEPTH * 0.5 if _internal_core_mode else side_sign * (_building_half_length + 0.02)


func _get_door_interaction_x(side_sign: float) -> float:
	return SHAFT_DEPTH * 0.5 + 0.10 if _internal_core_mode else side_sign * (_building_half_length - 0.06)


func _get_hall_call_x(side_sign: float) -> float:
	return SHAFT_DEPTH * 0.5 + 0.26 if _internal_core_mode else side_sign * (_building_half_length - 0.42)


func _get_door_target_x(side_sign: float) -> float:
	return SHAFT_DEPTH * 0.5 if _internal_core_mode else side_sign * _building_half_length


func _build_shafts() -> void:
	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	var frame_tool := SurfaceTool.new()
	frame_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wall_tool := SurfaceTool.new()
	wall_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shaft_collision := StaticBody3D.new()
	shaft_collision.name = "ElevatorShaftCollision"
	shaft_collision.collision_layer = 1
	shaft_collision.collision_mask = 1

	for elevator_index in range(SHAFT_SIGNS.size()):
		var side_sign := float(SHAFT_SIGNS[elevator_index])
		var center_x := _get_shaft_center_x(side_sign)
		var shaft_center_y := FLOOR_HEIGHT * (floor_count - 1) * 0.5
		var shaft_height := FLOOR_HEIGHT * floor_count + 0.5
		for z_offset in [-SHAFT_WIDTH * 0.5, SHAFT_WIDTH * 0.5]:
			_append_box(frame_tool, unit_box, Vector3(SHAFT_DEPTH, 0.11, 0.14),
				Vector3(center_x, shaft_center_y, z_offset))
		for x_offset in [-SHAFT_DEPTH * 0.5, SHAFT_DEPTH * 0.5]:
			_append_box(frame_tool, unit_box, Vector3(0.14, shaft_height, 0.14),
				Vector3(center_x + x_offset, shaft_center_y, -SHAFT_WIDTH * 0.5))
			_append_box(frame_tool, unit_box, Vector3(0.14, shaft_height, 0.14),
				Vector3(center_x + x_offset, shaft_center_y, SHAFT_WIDTH * 0.5))

		# Keep the continuous vertical guide rails, but do not draw horizontal
		# graphite floor bands across the glazed shaft. Those bands read as stacked
		# black floor plates as the passenger car passes each landing.
		for guide_x in [-0.95, 0.95]:
			_append_box(frame_tool, unit_box, Vector3(0.075, FLOOR_HEIGHT * floor_count - 0.2, 0.075),
				Vector3(center_x + guide_x, shaft_center_y, -1.52))
		for floor_index in range(floor_count):
			var floor_y := float(floor_index) * FLOOR_HEIGHT
			var portal_x := _get_shaft_portal_x(side_sign)
			for jamb_side in [-1.0, 1.0]:
				_append_box(frame_tool, unit_box, Vector3(0.12, DOOR_HEIGHT + 0.18, 0.12),
					Vector3(portal_x, floor_y + (DOOR_HEIGHT + 0.18) * 0.5,
						jamb_side * (DOOR_WIDTH * 0.5 + 0.07)))
			_append_box(frame_tool, unit_box, Vector3(0.12, 0.13, DOOR_WIDTH + 0.24),
				Vector3(portal_x, floor_y + DOOR_HEIGHT + 0.065, 0.0))


		# The elevator core is enclosed by opaque interior wall panels. The landing
		# remains open at the corridor-facing side; matching physics walls provide
		# solid containment around the moving car.
		_append_box(wall_tool, unit_box, Vector3(SHAFT_DEPTH - 0.16, FLOOR_HEIGHT * floor_count, 0.045),
			Vector3(center_x, shaft_center_y, -SHAFT_WIDTH * 0.5 + 0.02))
		_append_box(wall_tool, unit_box, Vector3(SHAFT_DEPTH - 0.16, FLOOR_HEIGHT * floor_count, 0.045),
			Vector3(center_x, shaft_center_y, SHAFT_WIDTH * 0.5 - 0.02))
		_append_box(wall_tool, unit_box, Vector3(0.045, FLOOR_HEIGHT * floor_count, SHAFT_WIDTH - 0.16),
			Vector3(center_x + side_sign * (SHAFT_DEPTH * 0.5 - 0.02), shaft_center_y, 0.0))

		for z_side in [-1.0, 1.0]:
			_add_static_box(shaft_collision, Vector3(SHAFT_DEPTH, shaft_height, 0.12),
				Vector3(center_x, shaft_center_y, z_side * (SHAFT_WIDTH * 0.5)))
		_add_static_box(shaft_collision, Vector3(0.12, shaft_height, SHAFT_WIDTH),
			Vector3(center_x + side_sign * (SHAFT_DEPTH * 0.5), shaft_center_y, 0.0))
		_add_static_box(shaft_collision, Vector3(SHAFT_DEPTH, 0.3, SHAFT_WIDTH),
			Vector3(center_x, -0.46, 0.0))
		_add_static_box(shaft_collision, Vector3(SHAFT_DEPTH, 0.20, SHAFT_WIDTH),
			Vector3(center_x, FLOOR_HEIGHT * floor_count + 0.28, 0.0))

	frame_tool.generate_normals()
	frame_tool.index()
	var frame_mesh := frame_tool.commit()
	if frame_mesh != null:
		var frame_visual := MeshInstance3D.new()
		frame_visual.name = "ElevatorShaftFramesAndLandingSurrounds"
		frame_visual.mesh = frame_mesh
		var frame_material := StandardMaterial3D.new()
		frame_material.albedo_color = Color("#343B40")
		frame_material.roughness = 0.58
		frame_material.metallic = 0.28
		frame_visual.material_override = frame_material
		frame_visual.set_meta("horizontal_floor_band_count", 0)
		frame_visual.set_meta("vertical_guide_rail_count", 4)
		frame_visual.set_meta("stacked_floor_plate_visuals_removed", true)
		frame_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		frame_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(frame_visual)

	wall_tool.generate_normals()
	wall_tool.index()
	var wall_mesh := wall_tool.commit()
	if wall_mesh != null:
		var wall_visual := MeshInstance3D.new()
		wall_visual.name = "ElevatorShaftOpaqueWallPanels"
		wall_visual.mesh = wall_mesh
		var wall_material := StandardMaterial3D.new()
		wall_material.albedo_color = Color("#E5E1D8")
		wall_material.roughness = 0.84
		wall_material.metallic = 0.0
		wall_material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		wall_visual.material_override = wall_material
		wall_visual.set_meta("shaft_wall_finish_profile", "matte_painted_interior_plaster")
		wall_visual.set_meta("shaft_wall_color", "#E5E1D8")
		wall_visual.set_meta("shaft_wall_panel_count", 3)
		wall_visual.set_meta("opaque_interior_wall_surface", true)
		wall_visual.set_meta("glazing_replaced", true)
		wall_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wall_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(wall_visual)
	add_child(shaft_collision)


func _build_landing_doors() -> void:
	var door_mesh := _build_detailed_door_leaf_mesh()
	var door_collision_size := Vector3(0.075, DOOR_HEIGHT, DOOR_PANEL_WIDTH)
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = door_mesh
	multimesh.instance_count = floor_count * SHAFT_SIGNS.size() * 2
	_landing_doors_visual = MultiMeshInstance3D.new()
	_landing_doors_visual.name = "AllElevatorLandingDoorLeaves"
	_landing_doors_visual.multimesh = multimesh
	_landing_doors_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_landing_doors_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_landing_doors_visual.set_meta("landing_count", floor_count * SHAFT_SIGNS.size())
	_landing_doors_visual.set_meta("door_leaf_count", floor_count * SHAFT_SIGNS.size() * 2)
	_landing_doors_visual.set_meta("two_panel_center_opening", true)
	add_child(_landing_doors_visual)

	_landing_door_body = AnimatableBody3D.new()
	_landing_door_body.name = "ElevatorLandingDoorCollision"
	_landing_door_body.collision_layer = 1
	_landing_door_body.collision_mask = 1
	_landing_door_body.sync_to_physics = true
	_landing_door_body.set_meta("collision_policy", "landing_leaf_colliders_follow_visible_door_panels")
	for elevator_index in range(SHAFT_SIGNS.size()):
		for floor_index in range(floor_count):
			for leaf_index in range(2):
				var shape := CollisionShape3D.new()
				shape.name = "LandingDoorLeaf_%d_F%02d_%d" % [elevator_index + 1, floor_index + 1, leaf_index + 1]
				var box := BoxShape3D.new()
				box.size = door_collision_size
				shape.shape = box
				var panel_transform := _landing_panel_transform(elevator_index, floor_index, leaf_index, 0.0)
				shape.position = panel_transform.origin
				_landing_door_body.add_child(shape)
				_landing_door_shapes.append(shape)
				multimesh.set_instance_transform(_landing_door_index(elevator_index, floor_index, leaf_index), panel_transform)
	add_child(_landing_door_body)

	# One camera-aimed hit surface follows each actual landing-door opening.
	# Hall-call hardware remains decorative; the door itself is the target.
	for elevator_index in range(SHAFT_SIGNS.size()):
		var side_sign := float(SHAFT_SIGNS[elevator_index])
		for floor_index in range(floor_count):
			var door_target := Area3D.new()
			door_target.name = "ElevatorLandingDoorInteraction_%d_F%02d" % [elevator_index + 1, floor_index + 1]
			door_target.position = Vector3(
				_get_door_interaction_x(side_sign),
				float(floor_index) * FLOOR_HEIGHT + DOOR_HEIGHT * 0.5,
				0.0
			)
			door_target.collision_layer = WORLD_INTERACTION_COLLISION_LAYER
			door_target.collision_mask = 0
			door_target.monitoring = false
			door_target.monitorable = true
			door_target.set_meta("interaction_type", "elevator_landing_door")
			door_target.set_meta("elevator_index", elevator_index)
			door_target.set_meta("floor_index", floor_index)
			var target_shape := CollisionShape3D.new()
			target_shape.name = "ElevatorLandingDoorInteractionHitShape"
			var target_box := BoxShape3D.new()
			target_box.size = Vector3(0.16, DOOR_HEIGHT, DOOR_WIDTH)
			target_shape.shape = target_box
			door_target.add_child(target_shape)
			add_child(door_target)
			_landing_door_interaction_areas.append(door_target)


func _build_cabin(elevator_index: int) -> void:
	var side_sign := float(SHAFT_SIGNS[elevator_index])
	var center_x := _get_shaft_center_x(side_sign)
	var car := AnimatableBody3D.new()
	car.name = "ElevatorCabinBody_%s" % ("West" if side_sign < 0.0 else "East")
	car.set_meta("front_portal_clear_opening_width_metres", DOOR_WIDTH)
	car.set_meta("front_portal_side_return_count", 2)
	car.set_meta("front_portal_header_panel_count", 1)
	car.set_meta("front_portal_opaque_occlusion", true)
	var cabin_portal_x := -side_sign * (CABIN_DEPTH * 0.5 - CABIN_PORTAL_FRAME_DEPTH * 0.5)
	car.position = Vector3(center_x, 0.0, 0.0)
	car.collision_layer = 1
	car.collision_mask = 1
	car.sync_to_physics = true
	car.set_meta("is_moving_platform", true)
	car.set_meta("platform_collision_policy", "physics_synced_animatable_body")
	_cabin_bodies.append(car)

	_add_car_collision(car, Vector3(CABIN_DEPTH, 0.16, CABIN_WIDTH), Vector3(0.0, CABIN_FLOOR_FINISH_RISE - 0.08, 0.0), "CabinFloor")
	for z_side in [-1.0, 1.0]:
		_add_car_collision(car, Vector3(CABIN_DEPTH, CABIN_HEIGHT, 0.12),
			Vector3(0.0, CABIN_HEIGHT * 0.5, z_side * (CABIN_WIDTH * 0.5 - 0.06)), "CabinSideWall")
	_add_car_collision(car, Vector3(0.12, CABIN_HEIGHT, CABIN_WIDTH),
		Vector3(side_sign * (CABIN_DEPTH * 0.5 - 0.06), CABIN_HEIGHT * 0.5, 0.0), "CabinRearWall")
	# The moving centre-opening doors cover only the 1.8 m passage. Close the
	# remaining left/right portal reveals with fixed opaque returns so the
	# building's exterior graphite floor bands and shaft structure cannot be seen
	# through the sides of the cabin doorway while the passenger car travels.
	for return_side in [-1.0, 1.0]:
		_add_car_collision(car,
			Vector3(CABIN_PORTAL_FRAME_DEPTH, DOOR_HEIGHT, CABIN_PORTAL_SIDE_RETURN_WIDTH),
			Vector3(cabin_portal_x, DOOR_HEIGHT * 0.5,
				return_side * CABIN_PORTAL_SIDE_RETURN_CENTER_Z),
			"CabinPortalSideReturnCollision_%s" % ("Left" if return_side < 0.0 else "Right"))
	_add_car_collision(car,
		Vector3(CABIN_PORTAL_FRAME_DEPTH, CABIN_PORTAL_HEADER_HEIGHT, CABIN_WIDTH),
		Vector3(cabin_portal_x, DOOR_HEIGHT + CABIN_PORTAL_HEADER_HEIGHT * 0.5, 0.0),
		"CabinPortalHeaderCollision")
	_add_car_collision(car, Vector3(CABIN_DEPTH, 0.12, CABIN_WIDTH),
		Vector3(0.0, CABIN_HEIGHT - 0.06, 0.0), "CabinCeiling")

	var cabin_tool := SurfaceTool.new()
	cabin_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	_append_box(cabin_tool, unit_box, Vector3(CABIN_DEPTH, 0.12, CABIN_WIDTH), Vector3(0.0, -0.06, 0.0))
	for z_side in [-1.0, 1.0]:
		_append_box(cabin_tool, unit_box, Vector3(CABIN_DEPTH, CABIN_HEIGHT, 0.12),
			Vector3(0.0, CABIN_HEIGHT * 0.5, z_side * (CABIN_WIDTH * 0.5 - 0.06)))
	_append_box(cabin_tool, unit_box, Vector3(0.12, CABIN_HEIGHT, CABIN_WIDTH),
		Vector3(side_sign * (CABIN_DEPTH * 0.5 - 0.06), CABIN_HEIGHT * 0.5, 0.0))
	# These fixed wall returns occupy the unused width beside the moving doors.
	# They are part of the cabin's existing combined wall mesh, so the fix adds
	# no render batch and preserves the independent sliding-door animation.
	for return_side in [-1.0, 1.0]:
		_append_box(cabin_tool, unit_box,
			Vector3(CABIN_PORTAL_FRAME_DEPTH, DOOR_HEIGHT, CABIN_PORTAL_SIDE_RETURN_WIDTH),
			Vector3(cabin_portal_x, DOOR_HEIGHT * 0.5,
				return_side * CABIN_PORTAL_SIDE_RETURN_CENTER_Z))
	_append_box(cabin_tool, unit_box,
		Vector3(CABIN_PORTAL_FRAME_DEPTH, CABIN_PORTAL_HEADER_HEIGHT, CABIN_WIDTH),
		Vector3(cabin_portal_x, DOOR_HEIGHT + CABIN_PORTAL_HEADER_HEIGHT * 0.5, 0.0))
	_append_box(cabin_tool, unit_box, Vector3(CABIN_DEPTH, 0.10, CABIN_WIDTH),
		Vector3(0.0, CABIN_HEIGHT - 0.05, 0.0))
	cabin_tool.generate_normals()
	cabin_tool.index()
	var cabin_mesh := cabin_tool.commit()
	var cabin_visual := MeshInstance3D.new()
	cabin_visual.name = "ElevatorCabinInterior"
	cabin_visual.mesh = cabin_mesh
	var cabin_material := StandardMaterial3D.new()
	cabin_material.albedo_color = CABIN_GRAPHITE_COLOR
	cabin_material.roughness = CABIN_GRAPHITE_ROUGHNESS
	cabin_material.metallic = CABIN_GRAPHITE_METALLIC
	cabin_material.clearcoat_enabled = false
	cabin_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	cabin_visual.material_override = cabin_material
	cabin_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cabin_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	cabin_visual.set_meta("finish_profile", "matte_graphite_powder_coated_wall_finish")
	cabin_visual.set_meta("finish_color", CABIN_GRAPHITE_COLOR)
	cabin_visual.set_meta("finish_roughness", CABIN_GRAPHITE_ROUGHNESS)
	cabin_visual.set_meta("finish_metallic", CABIN_GRAPHITE_METALLIC)
	cabin_visual.set_meta("front_portal_side_return_count", 2)
	cabin_visual.set_meta("front_portal_header_panel_count", 1)
	cabin_visual.set_meta("front_portal_clear_opening_width_metres", DOOR_WIDTH)
	cabin_visual.set_meta("front_portal_occlusion_profile", "opaque_fixed_side_returns_and_full_width_header_around_interlocked_moving_doors")
	cabin_visual.set_meta("combined_cabin_shell_surface_count", cabin_mesh.get_surface_count())
	car.add_child(cabin_visual)
	_build_cabin_floor_finish(car)
	_build_cabin_finishes(car, side_sign)

	var door_mesh := _build_detailed_door_leaf_mesh()
	var door_collision_size := Vector3(0.075, DOOR_HEIGHT, DOOR_PANEL_WIDTH)
	var door_multimesh := MultiMesh.new()
	door_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	door_multimesh.mesh = door_mesh
	door_multimesh.instance_count = 2
	var door_visual := MultiMeshInstance3D.new()
	door_visual.name = "ElevatorCabinDoorLeaves"
	door_visual.multimesh = door_multimesh
	door_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	door_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	car.add_child(door_visual)
	_cabin_door_visuals.append(door_visual)

	var cabin_shapes: Array[CollisionShape3D] = []
	for leaf_index in range(2):
		var shape := CollisionShape3D.new()
		shape.name = "CabinDoorLeafCollision_%d" % (leaf_index + 1)
		var box := BoxShape3D.new()
		box.size = door_collision_size
		shape.shape = box
		shape.position = _cabin_panel_transform(elevator_index, leaf_index, 0.0).origin
		car.add_child(shape)
		cabin_shapes.append(shape)
		door_multimesh.set_instance_transform(leaf_index, _cabin_panel_transform(elevator_index, leaf_index, 0.0))
	_cabin_door_shapes.append(cabin_shapes)

	var floor_display := Label3D.new()
	floor_display.name = "ElevatorCabinFloorDisplay"
	floor_display.text = "G"
	floor_display.font_size = 64
	floor_display.pixel_size = 0.0025
	floor_display.modulate = Color("#B8E4E5")
	floor_display.outline_size = 8
	floor_display.outline_modulate = Color("#263238")
	floor_display.position = Vector3(side_sign * (CABIN_DEPTH * 0.5 - 0.23), 2.22, 0.0)
	floor_display.set_meta("display_profile", "illuminated_floor_and_direction_status")
	floor_display.rotation.y = -side_sign * PI * 0.5
	car.add_child(floor_display)
	_build_cabin_floor_selector(elevator_index, car, side_sign)

	add_child(car)
	_states.append({
		"side_sign": side_sign,
		"current_floor": 0,
		"target_floor": 0,
		"queued_floor": -1,
		"travel_start_y": 0.0,
		"travel_elapsed": 0.0,
		"travel_duration": 0.0,
		"travel_velocity": 0.0,
		"moving": false,
		"door_state": "closed",
		"door_progress": 0.0,
		"door_timer": 0.0,
		"car": car,
		"floor_display": floor_display
	})
	_set_door_progress(elevator_index, 0.0)



func _build_cabin_floor_selector(elevator_index: int, car: AnimatableBody3D, side_sign: float) -> void:
	# A real wall-mounted destination fixture moves with the cabin. The complete
	# fixture is the gaze target; its tactile floor markings remain 3D visuals,
	# while one full floor chooser appears on screen when the panel is viewed.
	var wall_sign := -side_sign
	var panel := Node3D.new()
	panel.name = "ElevatorDestinationPanel3D"
	panel.position = Vector3(0.28, 0.0, wall_sign * (CABIN_WIDTH * 0.5 - 0.16))
	panel.scale = Vector3.ONE * FLOOR_SELECTOR_SCALE
	panel.set_meta("controller_button_palette", true)
	panel.set_meta("world_space_control", true)
	panel.set_meta("elevator_index", elevator_index)
	car.add_child(panel)
	_floor_panels.append(panel)

	var selector_target := Area3D.new()
	selector_target.name = "ElevatorDestinationPanelInteractionTarget"
	selector_target.position = Vector3(0.0, 1.42, -wall_sign * 0.12)
	selector_target.collision_layer = WORLD_INTERACTION_COLLISION_LAYER
	selector_target.collision_mask = 0
	selector_target.monitoring = false
	selector_target.monitorable = true
	selector_target.set_meta("interaction_type", "elevator_floor_selector")
	selector_target.set_meta("interaction_overlay_only", true)
	selector_target.set_meta("elevator_index", elevator_index)
	var selector_hit_shape := CollisionShape3D.new()
	selector_hit_shape.name = "ElevatorDestinationPanelInteractionHitShape"
	var selector_hit_box := BoxShape3D.new()
	selector_hit_box.size = Vector3(0.86, 1.98, 0.16)
	selector_hit_shape.shape = selector_hit_box
	selector_target.add_child(selector_hit_shape)
	panel.add_child(selector_target)

	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	var backplate := MeshInstance3D.new()
	backplate.name = "ElevatorDestinationPanelBackplate"
	var backplate_mesh := BoxMesh.new()
	backplate_mesh.size = Vector3(0.76, 1.92, 0.075)
	backplate.mesh = backplate_mesh
	backplate.position = Vector3(0.0, 1.42, 0.0)
	var backplate_material := StandardMaterial3D.new()
	backplate_material.albedo_color = Color("#101B20")
	backplate_material.roughness = 0.62
	backplate_material.metallic = 0.12
	backplate_material.clearcoat_enabled = false
	backplate.material_override = backplate_material
	backplate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	backplate.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	panel.add_child(backplate)

	var trim := MeshInstance3D.new()
	trim.name = "ElevatorDestinationPanelTrim"
	var trim_mesh := BoxMesh.new()
	trim_mesh.size = Vector3(0.80, 1.96, 0.035)
	trim.mesh = trim_mesh
	trim.position = Vector3(0.0, 1.42, -wall_sign * 0.045)
	var trim_material := StandardMaterial3D.new()
	trim_material.albedo_color = CABIN_GRAPHITE_COLOR
	trim_material.roughness = CABIN_GRAPHITE_ROUGHNESS
	trim_material.metallic = CABIN_GRAPHITE_METALLIC
	trim.material_override = trim_material
	trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trim.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	panel.add_child(trim)

	var heading := Label3D.new()
	heading.name = "ElevatorDestinationHeading"
	heading.text = "DESTINATION"
	heading.font_size = 32
	heading.pixel_size = 0.003
	heading.modulate = Color("#E7F1F0")
	heading.outline_size = 5
	heading.outline_modulate = Color("#101B20")
	heading.position = Vector3(0.0, 2.22, -wall_sign * 0.085)
	heading.rotation.y = PI if wall_sign > 0.0 else 0.0
	panel.add_child(heading)

	var status := Label3D.new()
	status.name = "ElevatorFloorStatus3D"
	status.text = "CURRENT FLOOR  G"
	status.font_size = 22
	status.pixel_size = 0.003
	status.modulate = Color("#9FE3D6")
	status.outline_size = 4
	status.outline_modulate = Color("#101B20")
	status.position = Vector3(0.0, 2.06, -wall_sign * 0.085)
	status.rotation.y = PI if wall_sign > 0.0 else 0.0
	panel.add_child(status)
	_floor_statuses.append(status)

	var column_count := 2 if floor_count <= 10 else (3 if floor_count <= 20 else (4 if floor_count <= 40 else 5))
	var row_count := ceili(float(floor_count) / float(column_count))
	var horizontal_pitch := 0.30 if floor_count <= 10 else (0.23 if column_count == 3 else (0.18 if column_count == 4 else 0.145))
	var vertical_pitch := 0.30 if floor_count <= 10 else 1.28 / maxf(1.0, float(row_count - 1))
	var button_width := 0.22 if floor_count <= 10 else (0.18 if column_count == 3 else (0.15 if column_count == 4 else 0.12))
	var button_height := 0.21 if floor_count <= 10 else (0.15 if column_count == 3 else (0.10 if column_count == 4 else 0.065))
	var button_font_size := 34 if floor_count <= 10 else (25 if column_count == 3 else (20 if column_count == 4 else 16))
	var button_pixel_size := 0.0028 if floor_count <= 10 else (0.0024 if column_count == 3 else (0.0021 if column_count == 4 else 0.0017))
	for floor_index in range(floor_count):
		var row: int = floori(float(floor_index) / float(column_count))
		var column := floor_index % column_count
		var button := Node3D.new()
		button.name = "ElevatorDestinationButton_%02d" % (floor_index + 1)
		button.position = Vector3((float(column) - float(column_count - 1) * 0.5) * horizontal_pitch,
			1.84 - float(row) * vertical_pitch, -wall_sign * 0.082)
		button.set_meta("floor_index", floor_index)
		button.set_meta("visual_only", true)

		var button_visual := MeshInstance3D.new()
		button_visual.name = "ElevatorDestinationButtonFace"
		var face_mesh := BoxMesh.new()
		face_mesh.size = Vector3(button_width, button_height, 0.055)
		button_visual.mesh = face_mesh
		var button_material := StandardMaterial3D.new()
		button_material.albedo_color = Color("#173B42")
		button_material.roughness = 0.30
		button_material.metallic = 0.24
		button_material.clearcoat_enabled = true
		button_material.clearcoat = 0.16
		button_visual.material_override = button_material
		button_visual.set_meta("floor_index", floor_index)
		button_visual.set_meta("live_current_floor_highlighted", false)
		button_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		button_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		button.add_child(button_visual)

		var button_label := Label3D.new()
		button_label.name = "ElevatorDestinationButtonLabel"
		button_label.text = _floor_name(floor_index)
		button_label.font_size = button_font_size
		button_label.pixel_size = button_pixel_size
		button_label.modulate = Color("#E9F4F2")
		button_label.outline_size = 4
		button_label.outline_modulate = Color("#173B42")
		button_label.position = Vector3(0.0, 0.0, -wall_sign * 0.034)
		button_label.rotation.y = PI if wall_sign > 0.0 else 0.0
		button.add_child(button_label)
		panel.add_child(button)

		_floor_button_visuals.append(button_visual)
		_floor_button_materials.append(button_material)

	panel.set_meta("button_count", floor_count)
	panel.set_meta("two_column_layout", column_count == 2)
	panel.set_meta("column_count", column_count)
	panel.set_meta("adaptive_compact_layout_for_high_floor_counts", true)
	panel.set_meta("surface_style", "matte_graphite_wall_panel_with_tactile_illuminated_buttons")
	panel.set_meta("live_floor_display_enabled", true)
	panel.set_meta("destination_button_highlight_enabled", false)
	panel.set_meta("button_highlight_profile", "single_real_time_nearest_current_floor")
	panel.set_meta("trim_finish_profile", "matching_stair_rail_matte_graphite")
	panel.set_meta("interaction_profile", "single_panel_hit_target_opens_all_floor_choices")
func _process(_delta: float) -> void:
	_update_floor_selector()


func _physics_process(delta: float) -> void:
	for elevator_index in range(_states.size()):
		_update_elevator(elevator_index, delta)


func _update_elevator(elevator_index: int, delta: float) -> void:
	var state: Dictionary = _states[elevator_index]
	var car := state["car"] as AnimatableBody3D
	if not is_instance_valid(car):
		return
	if bool(state["moving"]):
		var target_y := float(state["target_floor"]) * FLOOR_HEIGHT
		var previous_y := car.position.y
		state["travel_elapsed"] = minf(float(state["travel_elapsed"]) + delta, float(state["travel_duration"]))
		var travel_progress := clampf(float(state["travel_elapsed"]) / maxf(float(state["travel_duration"]), 0.001), 0.0, 1.0)
		# Quintic smootherstep gives the car a gradual start and controlled, low-jerk stop.
		var eased_progress := travel_progress * travel_progress * travel_progress * (travel_progress * (travel_progress * 6.0 - 15.0) + 10.0)
		car.position.y = lerpf(float(state["travel_start_y"]), target_y, eased_progress)
		state["travel_velocity"] = (car.position.y - previous_y) / maxf(delta, 0.001)
		var travel_arrow := "UP" if target_y > float(state["travel_start_y"]) else "DOWN"
		var displayed_floor := roundi(lerpf(float(state["current_floor"]), float(state["target_floor"]), eased_progress))
		(state["floor_display"] as Label3D).text = "%s  %s" % [_floor_name(displayed_floor), travel_arrow]
		if travel_progress >= 1.0:
			car.position.y = target_y
			state["travel_velocity"] = 0.0
			state["current_floor"] = int(state["target_floor"])
			state["moving"] = false
			state["door_state"] = "opening"
			state["door_timer"] = 0.0
			state["floor_display"].text = _floor_name(int(state["current_floor"]))
	elif str(state["door_state"]) == "opening":
		var progress := minf(float(state["door_progress"]) + delta / DOOR_DURATION, 1.0)
		state["door_progress"] = progress
		_set_door_progress(elevator_index, progress)
		if progress >= 1.0:
			state["door_state"] = "open"
			state["door_timer"] = DOOR_HOLD_SECONDS
	elif str(state["door_state"]) == "open":
		state["door_timer"] = float(state["door_timer"]) - delta
		if float(state["door_timer"]) <= 0.0:
			if _is_doorway_obstructed(elevator_index):
				state["door_timer"] = 0.65
			else:
				state["door_state"] = "closing"
	elif str(state["door_state"]) == "closing":
		if _is_doorway_obstructed(elevator_index):
			state["door_state"] = "opening"
		else:
			var progress := maxf(float(state["door_progress"]) - delta / DOOR_DURATION, 0.0)
			state["door_progress"] = progress
			_set_door_progress(elevator_index, progress)
			if progress <= 0.0:
				state["door_state"] = "closed"
				if int(state["target_floor"]) != int(state["current_floor"]):
					_configure_travel(state, car)
				elif int(state["queued_floor"]) >= 0 and int(state["queued_floor"]) != int(state["current_floor"]):
					state["target_floor"] = int(state["queued_floor"])
					state["queued_floor"] = -1
					_configure_travel(state, car)
	_states[elevator_index] = state


func _configure_travel(state: Dictionary, car: AnimatableBody3D) -> void:
	var target_y := float(state["target_floor"]) * FLOOR_HEIGHT
	var distance := absf(target_y - car.position.y)
	state["travel_start_y"] = car.position.y
	state["travel_elapsed"] = 0.0
	var speed_limited_duration := distance / TRAVEL_SPEED * 1.875
	var acceleration_limited_duration := sqrt(5.78 * distance / TRAVEL_ACCELERATION) if distance > 0.001 else MINIMUM_TRAVEL_DURATION
	state["travel_duration"] = maxf(MINIMUM_TRAVEL_DURATION, maxf(speed_limited_duration, acceleration_limited_duration))
	state["travel_velocity"] = 0.0
	state["moving"] = distance > 0.001


func request_floor(elevator_index: int, requested_floor: int, from_inside_cabin: bool = false) -> void:
	if elevator_index < 0 or elevator_index >= _states.size():
		return
	if requested_floor < 0 or requested_floor >= floor_count:
		return
	var state: Dictionary = _states[elevator_index]
	if bool(state["moving"]):
		if from_inside_cabin:
			state["target_floor"] = requested_floor
			state["queued_floor"] = -1
			_configure_travel(state, state["car"] as AnimatableBody3D)
		elif requested_floor != int(state["target_floor"]):
			state["queued_floor"] = requested_floor
		_states[elevator_index] = state
		return

	var door_state := str(state["door_state"])
	if door_state == "open":
		if requested_floor == int(state["current_floor"]):
			state["door_timer"] = DOOR_HOLD_SECONDS
		else:
			state["target_floor"] = requested_floor
			state["queued_floor"] = -1
			state["door_state"] = "closing"
	elif door_state == "opening":
		if requested_floor != int(state["current_floor"]):
			state["target_floor"] = requested_floor
			state["door_state"] = "closing"
	elif door_state == "closed":
		state["target_floor"] = requested_floor
		state["queued_floor"] = -1
		if requested_floor == int(state["current_floor"]):
			state["door_state"] = "opening"
		else:
			_configure_travel(state, state["car"] as AnimatableBody3D)
	elif door_state == "closing":
		state["target_floor"] = requested_floor
		state["queued_floor"] = -1
	_states[elevator_index] = state


func get_nearby_target(player_position: Vector3) -> Dictionary:
	var nearest: Dictionary = {}
	var nearest_distance := INTERACTION_RADIUS
	var local_player_position := to_local(player_position) if _internal_core_mode else player_position
	var floor_index := clampi(roundi(local_player_position.y / FLOOR_HEIGHT), 0, floor_count - 1)
	for elevator_index in range(SHAFT_SIGNS.size()):
		var side_sign := float(SHAFT_SIGNS[elevator_index])
		var door_point := Vector3(_get_door_target_x(side_sign), float(floor_index) * FLOOR_HEIGHT + 1.2, 0.0)
		var distance := local_player_position.distance_to(door_point)
		if distance <= nearest_distance:
			nearest_distance = distance
			nearest = {
				"elevator_index": elevator_index,
				"floor_index": floor_index,
				"distance": distance
			}
	return nearest


func get_interaction_state(elevator_index: int, floor_index: int) -> Dictionary:
	if elevator_index < 0 or elevator_index >= _states.size() or floor_index < 0 or floor_index >= floor_count:
		return {"label": "Call"}
	var state: Dictionary = _states[elevator_index]
	if int(state["current_floor"]) == floor_index and str(state["door_state"]) == "open":
		return {"label": "Enter"}
	return {"label": "Call"}


func get_elevator_state(elevator_index: int) -> Dictionary:
	if elevator_index < 0 or elevator_index >= _states.size():
		return {}
	var state: Dictionary = _states[elevator_index]
	return {
		"current_floor": int(state["current_floor"]),
		"target_floor": int(state["target_floor"]),
		"queued_floor": int(state["queued_floor"]),
		"travel_velocity": float(state["travel_velocity"]),
		"moving": bool(state["moving"]),
		"door_state": str(state["door_state"]),
		"door_progress": float(state["door_progress"]),
		"car_position": (state["car"] as Node3D).position,
		"live_display_floor": _get_live_display_floor(state),
		"floor_display_text": (state["floor_display"] as Label3D).text
	}


func _get_live_display_floor(state: Dictionary) -> int:
	var fallback_floor := clampi(int(state.get("current_floor", 0)), 0, floor_count - 1)
	if not bool(state.get("moving", false)):
		return fallback_floor
	var car := state.get("car") as Node3D
	if not is_instance_valid(car):
		return fallback_floor
	return clampi(roundi(car.position.y / FLOOR_HEIGHT), 0, floor_count - 1)


func handle_world_interaction(collider: Node) -> bool:
	if collider == null or not is_instance_valid(collider):
		return false
	if str(collider.get_meta("interaction_type", "")) != "elevator_landing_door":
		return false
	var elevator_index := int(collider.get_meta("elevator_index", -1))
	var floor_index := int(collider.get_meta("floor_index", -1))
	if elevator_index < 0 or elevator_index >= _states.size():
		return false
	if floor_index < 0 or floor_index >= floor_count:
		return false
	request_floor(elevator_index, floor_index, false)
	return true

func _update_floor_selector() -> void:
	_active_cabin = -1
	if not is_instance_valid(_player):
		return
	for elevator_index in range(_cabin_bodies.size()):
		var car := _cabin_bodies[elevator_index]
		var relative := _player.global_position - car.global_position
		var inside_cabin := (
			absf(relative.x) <= CABIN_DEPTH * 0.5 - 0.10
			and absf(relative.z) <= CABIN_WIDTH * 0.5 - 0.12
			and relative.y >= -0.10 and relative.y <= CABIN_HEIGHT - 0.08
		)
		if inside_cabin:
			_active_cabin = elevator_index

		var state: Dictionary = _states[elevator_index]
		var live_floor_index := _get_live_display_floor(state)
		var selector_panel := _floor_panels[elevator_index]
		var status := _floor_statuses[elevator_index]
		var direction_marker := ""
		if bool(state["moving"]):
			var target_y := float(state["target_floor"]) * FLOOR_HEIGHT
			direction_marker = "↑" if target_y > car.position.y else "↓"
			status.text = "CURRENT FLOOR  %s  %s" % [_floor_name(live_floor_index), direction_marker]
		else:
			status.text = "CURRENT FLOOR  %s" % _floor_name(live_floor_index)
		selector_panel.set_meta("live_display_floor_index", live_floor_index)
		selector_panel.set_meta("live_display_floor_label", _floor_name(live_floor_index))
		selector_panel.set_meta("live_display_direction", direction_marker)
		for floor_index in range(floor_count):
			var button_index := elevator_index * floor_count + floor_index
			var highlighted := floor_index == live_floor_index
			var material := _floor_button_materials[button_index]
			material.albedo_color = FLOOR_SELECTOR_ACTIVE_COLOR if highlighted else FLOOR_SELECTOR_IDLE_COLOR
			material.emission_enabled = highlighted
			material.emission = FLOOR_SELECTOR_ACTIVE_EMISSION if highlighted else FLOOR_SELECTOR_IDLE_COLOR
			material.emission_energy_multiplier = 0.34 if highlighted else 0.0
			_floor_button_visuals[button_index].set_meta("live_current_floor_highlighted", highlighted)
func _is_doorway_obstructed(elevator_index: int) -> bool:
	if not is_instance_valid(_player):
		return false
	var side_sign := float(SHAFT_SIGNS[elevator_index])
	var state: Dictionary = _states[elevator_index]
	var floor_y := float(state["current_floor"]) * FLOOR_HEIGHT
	var player_position := to_local(_player.global_position) if _internal_core_mode else _player.global_position
	return (
		absf(player_position.x - _get_door_target_x(side_sign)) < 0.88
		and absf(player_position.y - floor_y) < 2.30
		and absf(player_position.z) < 0.94
	)


func _set_door_progress(elevator_index: int, progress: float) -> void:
	var state: Dictionary = _states[elevator_index]
	var floor_index := int(state["current_floor"])
	var eased_progress := progress * progress * (3.0 - 2.0 * progress)
	for leaf_index in range(2):
		var landing_index := _landing_door_index(elevator_index, floor_index, leaf_index)
		var landing_transform := _landing_panel_transform(elevator_index, floor_index, leaf_index, eased_progress)
		_landing_doors_visual.multimesh.set_instance_transform(landing_index, landing_transform)
		_landing_door_shapes[landing_index].position = landing_transform.origin
		var cabin_transform := _cabin_panel_transform(elevator_index, leaf_index, eased_progress)
		_cabin_door_visuals[elevator_index].multimesh.set_instance_transform(leaf_index, cabin_transform)
		var cabin_shapes: Array = _cabin_door_shapes[elevator_index]
		(cabin_shapes[leaf_index] as CollisionShape3D).position = cabin_transform.origin


func _landing_panel_transform(elevator_index: int, floor_index: int, leaf_index: int, progress: float) -> Transform3D:
	var side_sign := float(SHAFT_SIGNS[elevator_index])
	var panel_side := -1.0 if leaf_index == 0 else 1.0
	var z_position := panel_side * (DOOR_PANEL_WIDTH * 0.5 + DOOR_PANEL_TRAVEL * progress)
	var panel_x := _get_shaft_portal_x(side_sign) + (0.035 if not _internal_core_mode else 0.0)
	var panel_origin := Vector3(panel_x,
		float(floor_index) * FLOOR_HEIGHT + DOOR_HEIGHT * 0.5, z_position)
	return Transform3D(Basis.IDENTITY, panel_origin)


func _cabin_panel_transform(elevator_index: int, leaf_index: int, progress: float) -> Transform3D:
	var side_sign := float(SHAFT_SIGNS[elevator_index])
	var panel_side := -1.0 if leaf_index == 0 else 1.0
	var z_position := panel_side * (DOOR_PANEL_WIDTH * 0.5 + DOOR_PANEL_TRAVEL * progress)
	var panel_origin := Vector3(-side_sign * (CABIN_DEPTH * 0.5 - 0.035), DOOR_HEIGHT * 0.5, z_position)
	return Transform3D(Basis.IDENTITY, panel_origin)


func _landing_door_index(elevator_index: int, floor_index: int, leaf_index: int) -> int:
	return (elevator_index * floor_count + floor_index) * 2 + leaf_index


func _floor_name(floor_index: int) -> String:
	return "G" if floor_index == 0 else "%02d" % (floor_index + 1)



func _build_cabin_floor_finish(car: AnimatableBody3D) -> void:
	var floor_mesh := BoxMesh.new()
	floor_mesh.size = Vector3(CABIN_DEPTH - 0.04, 0.08, CABIN_WIDTH - 0.04)
	var floor_visual := MeshInstance3D.new()
	floor_visual.name = "ElevatorCabinFloorFinish"
	floor_visual.mesh = floor_mesh
	floor_visual.position.y = 0.0
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color("#343B40")
	floor_material.roughness = 0.38
	floor_material.metallic = 0.16
	floor_visual.material_override = floor_material
	floor_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	floor_visual.set_meta("finish_profile", "dark_matte_large_format_porcelain")
	floor_visual.set_meta("surface_top_height_metres", CABIN_FLOOR_FINISH_RISE)
	car.add_child(floor_visual)


func _build_cabin_finishes(car: AnimatableBody3D, side_sign: float) -> void:
	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	var detail_tool := SurfaceTool.new()
	detail_tool.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Full-height rear mirror and continuous passenger handrails.
	_append_box(detail_tool, unit_box, Vector3(0.018, 2.12, 2.78),
		Vector3(side_sign * (CABIN_DEPTH * 0.5 - 0.135), 1.48, 0.0))
	var rail_mesh := CylinderMesh.new()
	rail_mesh.top_radius = 0.027
	rail_mesh.bottom_radius = 0.027
	rail_mesh.height = CABIN_DEPTH - 0.56
	rail_mesh.radial_segments = 12
	var rail_basis := Basis(Vector3.FORWARD, PI * 0.5)
	for z_side in [-1.0, 1.0]:
		detail_tool.append_from(rail_mesh, 0, Transform3D(rail_basis,
			Vector3(0.0, 0.96, z_side * (CABIN_WIDTH * 0.5 - 0.20))))
		for rail_x in [-0.72, 0.72]:
			_append_box(detail_tool, unit_box, Vector3(0.065, 0.095, 0.075),
				Vector3(rail_x, 0.96, z_side * (CABIN_WIDTH * 0.5 - 0.20)))

	# Rear handrail return.
	var rear_rail := CylinderMesh.new()
	rear_rail.top_radius = 0.027
	rear_rail.bottom_radius = 0.027
	rear_rail.height = CABIN_WIDTH - 0.62
	rear_rail.radial_segments = 12
	var rear_rail_basis := Basis(Vector3.RIGHT, PI * 0.5)
	detail_tool.append_from(rear_rail, 0, Transform3D(rear_rail_basis,
		Vector3(side_sign * (CABIN_DEPTH * 0.5 - 0.20), 0.96, 0.0)))

	# Stainless threshold aligned to the raised cabin floor.
	_append_box(detail_tool, unit_box, Vector3(0.045, 0.018, DOOR_WIDTH),
		Vector3(-side_sign * (CABIN_DEPTH * 0.5 - 0.13), CABIN_FLOOR_FINISH_RISE + 0.009, 0.0))
	detail_tool.generate_normals()
	detail_tool.index()
	var detail_mesh := detail_tool.commit()
	var detail_visual := MeshInstance3D.new()
	detail_visual.name = "ElevatorCabinInteriorFinishDetails"
	detail_visual.mesh = detail_mesh
	var detail_material := StandardMaterial3D.new()
	detail_material.albedo_color = CABIN_GRAPHITE_COLOR
	detail_material.roughness = CABIN_GRAPHITE_ROUGHNESS
	detail_material.metallic = CABIN_GRAPHITE_METALLIC
	detail_material.clearcoat_enabled = false
	detail_visual.material_override = detail_material
	detail_visual.set_meta("finish_profile", "matching_matte_graphite_powder_coat")
	detail_visual.set_meta("finish_color", CABIN_GRAPHITE_COLOR)
	detail_visual.set_meta("finish_roughness", CABIN_GRAPHITE_ROUGHNESS)
	detail_visual.set_meta("finish_metallic", CABIN_GRAPHITE_METALLIC)
	detail_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	detail_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	car.add_child(detail_visual)

	# Emissive LED ceiling strips without adding dynamic lights on mobile.
	var light_tool := SurfaceTool.new()
	light_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for light_x in [-0.72, 0.72]:
		_append_box(light_tool, unit_box, Vector3(0.035, 0.014, 2.45),
			Vector3(light_x, CABIN_HEIGHT - 0.13, 0.0))
	light_tool.generate_normals()
	light_tool.index()
	var light_mesh := light_tool.commit()
	var light_visual := MeshInstance3D.new()
	light_visual.name = "ElevatorCabinCeilingLighting"
	light_visual.mesh = light_mesh
	var light_material := StandardMaterial3D.new()
	light_material.albedo_color = Color("#DFF9F5")
	light_material.emission_enabled = true
	light_material.emission = Color("#C9F7EF")
	light_material.emission_energy_multiplier = 0.82
	light_visual.material_override = light_material
	light_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	light_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	car.add_child(light_visual)

	# Dark inset panel behind the floor and travel-direction indicator.
	var display_mesh := BoxMesh.new()
	display_mesh.size = Vector3(0.026, 0.42, 0.78)
	var display_visual := MeshInstance3D.new()
	display_visual.name = "ElevatorCabinFloorDisplayScreen"
	display_visual.mesh = display_mesh
	display_visual.position = Vector3(side_sign * (CABIN_DEPTH * 0.5 - 0.18), 2.22, 0.0)
	var display_material := StandardMaterial3D.new()
	display_material.albedo_color = Color("#07151B")
	display_material.roughness = 0.22
	display_material.metallic = 0.32
	display_visual.material_override = display_material
	display_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	display_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	car.add_child(display_visual)



func _build_hall_call_stations() -> void:
	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	var metal_tool := SurfaceTool.new()
	metal_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var screen_tool := SurfaceTool.new()
	screen_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var indicator_tool := SurfaceTool.new()
	indicator_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var call_button_mesh := CylinderMesh.new()
	call_button_mesh.top_radius = 0.052
	call_button_mesh.bottom_radius = 0.052
	call_button_mesh.height = 0.022
	call_button_mesh.radial_segments = 16
	var braille_dot_mesh := SphereMesh.new()
	braille_dot_mesh.radius = 0.008
	braille_dot_mesh.height = 0.016
	braille_dot_mesh.radial_segments = 6
	braille_dot_mesh.rings = 3
	for elevator_index in range(SHAFT_SIGNS.size()):
		var side_sign := float(SHAFT_SIGNS[elevator_index])
		var button_basis := Basis(Vector3.FORWARD, side_sign * PI * 0.5)
		for floor_index in range(floor_count):
			var floor_y := float(floor_index) * FLOOR_HEIGHT
			var call_x := _get_hall_call_x(side_sign)
			var call_z := 1.26
			var front_x := call_x - side_sign * 0.044
			_append_box(metal_tool, unit_box, Vector3(0.075, 0.50, 0.30),
				Vector3(call_x, floor_y + 1.36, call_z))
			_append_box(metal_tool, unit_box, Vector3(0.012, 0.145, 0.244),
				Vector3(front_x, floor_y + 1.515, call_z))
			_append_box(screen_tool, unit_box, Vector3(0.008, 0.112, 0.210),
				Vector3(front_x - side_sign * 0.008, floor_y + 1.515, call_z))
			var indicator_x := front_x - side_sign * 0.014
			for segment in range(3):
				_append_box(indicator_tool, unit_box, Vector3(0.006, 0.012, 0.052),
					Vector3(indicator_x, floor_y + 1.515, call_z - 0.055 + float(segment) * 0.055))

			for button_index in range(2):
				var button_y := floor_y + (1.325 if button_index == 0 else 1.175)
				var button_x := front_x - side_sign * 0.014
				var hall_call_area := Area3D.new()
				hall_call_area.name = "ElevatorHallCallButton_%d_F%02d_%s" % [elevator_index + 1, floor_index + 1, "UP" if button_index == 0 else "DOWN"]
				hall_call_area.position = Vector3(button_x - side_sign * 0.014, button_y, call_z - 0.035)
				hall_call_area.collision_layer = 0
				hall_call_area.collision_mask = 0
				hall_call_area.monitoring = false
				hall_call_area.monitorable = false
				hall_call_area.set_meta("interaction_type", "elevator_hall_call")
				hall_call_area.set_meta("elevator_index", elevator_index)
				hall_call_area.set_meta("floor_index", floor_index)
				hall_call_area.set_meta("call_direction", "up" if button_index == 0 else "down")
				var hall_hit_shape := CollisionShape3D.new()
				hall_hit_shape.name = "ElevatorHallCallHitShape"
				var hall_hit_box := BoxShape3D.new()
				hall_hit_box.size = Vector3(0.14, 0.14, 0.14)
				hall_hit_shape.shape = hall_hit_box
				hall_call_area.add_child(hall_hit_shape)
				add_child(hall_call_area)
				metal_tool.append_from(call_button_mesh, 0,
					Transform3D(button_basis, Vector3(button_x, button_y, call_z - 0.035)))
				for dot_row in range(3):
					for dot_column in range(2):
						var dot_position := Vector3(button_x - side_sign * 0.014,
							button_y + (float(dot_row) - 1.0) * 0.014,
							call_z + 0.085 + float(dot_column) * 0.014)
						metal_tool.append_from(braille_dot_mesh, 0,
							Transform3D(Basis.IDENTITY, dot_position))

				var arrow_direction := 1.0 if button_index == 0 else -1.0
				var arrow_center := Vector3(button_x - side_sign * 0.014, button_y, call_z - 0.035)
				var arrow_tip := arrow_center + Vector3(0.0, arrow_direction * 0.026, 0.0)
				var arrow_left := arrow_center + Vector3(0.0, -arrow_direction * 0.004, -0.021)
				var arrow_right := arrow_center + Vector3(0.0, -arrow_direction * 0.004, 0.021)
				var arrow_vertices: Array[Vector3] = [arrow_left, arrow_right, arrow_tip]
				if side_sign < 0.0:
					arrow_vertices = [arrow_right, arrow_left, arrow_tip]
				for arrow_vertex in arrow_vertices:
					indicator_tool.set_normal(Vector3(-side_sign, 0.0, 0.0))
					indicator_tool.add_vertex(arrow_vertex)

	metal_tool.generate_normals()
	metal_tool.index()
	var metal_mesh := metal_tool.commit()
	var metal_visual := MeshInstance3D.new()
	metal_visual.name = "ElevatorHallCallStationMetal"
	metal_visual.mesh = metal_mesh
	var metal_material := StandardMaterial3D.new()
	metal_material.albedo_color = Color("#718087")
	metal_material.roughness = 0.27
	metal_material.metallic = 0.82
	metal_material.clearcoat_enabled = true
	metal_material.clearcoat = 0.12
	metal_visual.material_override = metal_material
	metal_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	metal_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	metal_visual.set_meta("station_count", floor_count * SHAFT_SIGNS.size())
	metal_visual.set_meta("finish_profile", "brushed_stainless_housings_and_tactile_buttons")
	add_child(metal_visual)

	screen_tool.generate_normals()
	screen_tool.index()
	var screen_visual := MeshInstance3D.new()
	screen_visual.name = "ElevatorHallCallStationDisplays"
	screen_visual.mesh = screen_tool.commit()
	var screen_material := StandardMaterial3D.new()
	screen_material.albedo_color = Color("#061116")
	screen_material.roughness = 0.22
	screen_material.metallic = 0.32
	screen_visual.material_override = screen_material
	screen_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	screen_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(screen_visual)

	indicator_tool.generate_normals()
	indicator_tool.index()
	var indicator_visual := MeshInstance3D.new()
	indicator_visual.name = "ElevatorHallCallStationIndicators"
	indicator_visual.mesh = indicator_tool.commit()
	var indicator_material := StandardMaterial3D.new()
	indicator_material.albedo_color = Color("#9CEBE0")
	indicator_material.emission_enabled = true
	indicator_material.emission = Color("#6FE2D2")
	indicator_material.emission_energy_multiplier = 0.65
	indicator_visual.material_override = indicator_material
	indicator_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	indicator_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	indicator_visual.set_meta("direction_arrow_count", floor_count * 2)
	indicator_visual.set_meta("arrow_profile", "emissive_up_and_down_triangles_on_hall_call_buttons")
	add_child(indicator_visual)


func _build_detailed_door_leaf_mesh() -> ArrayMesh:
	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	var mesh := ArrayMesh.new()
	var base_tool := SurfaceTool.new()
	base_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_box(base_tool, unit_box, Vector3(0.075, DOOR_HEIGHT, DOOR_PANEL_WIDTH), Vector3.ZERO)
	base_tool.generate_normals()
	base_tool.index()
	base_tool.set_material(_make_door_material())
	base_tool.commit(mesh)

	var detail_tool := SurfaceTool.new()
	detail_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face_sign in [-1.0, 1.0]:
		var face_x: float = float(face_sign) * 0.043
		_append_box(detail_tool, unit_box, Vector3(0.009, 2.18, 0.72), Vector3(face_x, DOOR_HEIGHT * 0.5, 0.0))
		_append_box(detail_tool, unit_box, Vector3(0.010, 2.25, 0.018), Vector3(face_x, DOOR_HEIGHT * 0.5, -0.405))
		_append_box(detail_tool, unit_box, Vector3(0.010, 2.25, 0.018), Vector3(face_x, DOOR_HEIGHT * 0.5, 0.405))
		_append_box(detail_tool, unit_box, Vector3(0.010, 0.020, 0.78), Vector3(face_x, 0.15, 0.0))
		_append_box(detail_tool, unit_box, Vector3(0.010, 0.020, 0.78), Vector3(face_x, DOOR_HEIGHT - 0.15, 0.0))
	detail_tool.generate_normals()
	detail_tool.index()
	detail_tool.set_material(_make_door_detail_material())
	detail_tool.commit(mesh)
	return mesh


func _make_controller_button_style(background_color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background_color
	style.border_color = Color("#A9C7C7")
	style.set_border_width_all(2)
	style.set_corner_radius_all(16)
	style.content_margin_left = 6.0
	style.content_margin_right = 6.0
	style.content_margin_top = 5.0
	style.content_margin_bottom = 5.0
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.25)
	style.shadow_size = 3
	return style


func _make_door_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = CABIN_GRAPHITE_COLOR
	material.roughness = CABIN_GRAPHITE_ROUGHNESS
	material.metallic = CABIN_GRAPHITE_METALLIC
	material.clearcoat_enabled = false
	return material


func _make_door_detail_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = CABIN_GRAPHITE_COLOR
	material.roughness = CABIN_GRAPHITE_ROUGHNESS
	material.metallic = CABIN_GRAPHITE_METALLIC
	material.clearcoat_enabled = false
	return material


func _add_static_box(body: StaticBody3D, size: Vector3, local_origin: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = local_origin
	body.add_child(shape)


func _add_car_collision(body: AnimatableBody3D, size: Vector3, local_origin: Vector3, label: String) -> void:
	var shape := CollisionShape3D.new()
	shape.name = label
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = local_origin
	body.add_child(shape)


func _append_box(tool: SurfaceTool, unit_box: BoxMesh, size: Vector3, center: Vector3) -> void:
	tool.append_from(unit_box, 0, Transform3D(Basis.from_scale(size), center))
