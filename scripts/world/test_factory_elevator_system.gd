extends Node3D
## Paired, physics-synchronised passenger lifts for the Test Factory.

const FLOOR_COUNT := 10
const FLOOR_HEIGHT := 3.6
const BUILDING_HALF_LENGTH := 24.0
const SHAFT_OFFSET := 1.65
const SHAFT_DEPTH := 3.15
const SHAFT_WIDTH := 4.05
const CABIN_DEPTH := 2.82
const CABIN_WIDTH := 3.78
const CABIN_HEIGHT := 2.72
const DOOR_WIDTH := 1.8
const DOOR_HEIGHT := 2.52
const DOOR_PANEL_WIDTH := DOOR_WIDTH * 0.5
const DOOR_PANEL_TRAVEL := 0.85
const DOOR_DURATION := 0.92
const DOOR_HOLD_SECONDS := 4.0
const CABIN_FLOOR_FINISH_RISE := 0.04
const TRAVEL_SPEED := 2.4
const TRAVEL_ACCELERATION := 1.1
const MINIMUM_TRAVEL_DURATION := 1.4
const INTERACTION_RADIUS := 2.85
const SHAFT_SIGNS := [-1.0, 1.0]

var _player: CharacterBody3D
var _states: Array[Dictionary] = []
var _landing_door_body: AnimatableBody3D
var _landing_door_shapes: Array[CollisionShape3D] = []
var _landing_doors_visual: MultiMeshInstance3D
var _cabin_bodies: Array[AnimatableBody3D] = []
var _cabin_door_visuals: Array[MultiMeshInstance3D] = []
var _cabin_door_shapes: Array = []
var _floor_panel: PanelContainer
var _floor_status: Label
var _floor_buttons: Array[Button] = []
var _active_cabin := -1


func initialize(player: CharacterBody3D) -> void:
	_player = player
	_build_shafts()
	_build_hall_call_stations()
	_build_landing_doors()
	for elevator_index in range(2):
		_build_cabin(elevator_index)
	_build_floor_selector()
	set_meta("elevator_count", 2)
	set_meta("floor_count", FLOOR_COUNT)
	set_meta("landing_count", FLOOR_COUNT * 2)
	set_meta("landing_door_leaf_count", FLOOR_COUNT * 2 * 2)
	set_meta("clear_door_opening_width_metres", DOOR_PANEL_TRAVEL * 2.0)
	set_meta("landing_door_collision_shape_count", _landing_door_shapes.size())
	set_meta("cabin_count", _cabin_bodies.size())
	set_meta("cabin_door_leaf_count", _cabin_bodies.size() * 2)
	set_meta("cabin_door_collision_shape_count", _cabin_bodies.size() * 2)
	set_meta("door_leaf_count_total", _landing_door_shapes.size() + _cabin_bodies.size() * 2)
	set_meta("moving_platform_count", _cabin_bodies.size())
	set_meta("shaft_collision_body_count", 1)
	set_meta("landing_door_body_count", 1)
	set_meta("render_batch_count", 18)
	set_meta("floor_display_count", _cabin_bodies.size())
	set_meta("floor_selector_button_count", FLOOR_COUNT)
	set_meta("movement_profile", "physics_synced_quintic_smoothstep_passenger_car")
	set_meta("door_finish_profile", "brushed_stainless_center_opening_inset_panel_leaves")
	set_meta("hall_call_station_count", FLOOR_COUNT * 2)
	set_meta("hall_call_station_profile", "recessed_brushed_metal_display_dual_tactile_buttons_and_braille")
	set_meta("cabin_finish_profile", "satin_stainless_mirror_handrails_recessed_led_and_dark_stone_floor")
	set_meta("cabin_floor_finish_rise_metres", CABIN_FLOOR_FINISH_RISE)
	set_meta("floor_selector_style_profile", "matching_dark_teal_round_action_button_palette")
	set_meta("door_profile", "interlocked_center_opening_landing_and_cabin_doors")
	set_meta("floor_selection_profile", "ten_floor_interactive_in_cabin_panel")
	set_meta("door_obstruction_protection", true)
	set_meta("doors_interlocked_with_car_movement", true)
	set_meta("travel_speed_metres_per_second", TRAVEL_SPEED)
	set_meta("travel_acceleration_metres_per_second_squared", TRAVEL_ACCELERATION)
	set_meta("travel_curve_profile", "quintic_low_jerk_acceleration_and_deceleration")
	set_meta("texture_count", 0)


func _build_shafts() -> void:
	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	var frame_tool := SurfaceTool.new()
	frame_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glass_tool := SurfaceTool.new()
	glass_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shaft_collision := StaticBody3D.new()
	shaft_collision.name = "ElevatorShaftCollision"
	shaft_collision.collision_layer = 1
	shaft_collision.collision_mask = 1

	for elevator_index in range(2):
		var side_sign := float(SHAFT_SIGNS[elevator_index])
		var center_x := side_sign * (BUILDING_HALF_LENGTH + SHAFT_OFFSET)
		var shaft_center_y := FLOOR_HEIGHT * (FLOOR_COUNT - 1) * 0.5
		var shaft_height := FLOOR_HEIGHT * FLOOR_COUNT + 0.5
		for z_offset in [-SHAFT_WIDTH * 0.5, SHAFT_WIDTH * 0.5]:
			_append_box(frame_tool, unit_box, Vector3(SHAFT_DEPTH, 0.11, 0.14),
				Vector3(center_x, shaft_center_y, z_offset))
		for x_offset in [-SHAFT_DEPTH * 0.5, SHAFT_DEPTH * 0.5]:
			_append_box(frame_tool, unit_box, Vector3(0.14, shaft_height, 0.14),
				Vector3(center_x + x_offset, shaft_center_y, -SHAFT_WIDTH * 0.5))
			_append_box(frame_tool, unit_box, Vector3(0.14, shaft_height, 0.14),
				Vector3(center_x + x_offset, shaft_center_y, SHAFT_WIDTH * 0.5))

		# Strong graphite floor bands, guide rails and the glazed shaft enclosure.
		for floor_index in range(FLOOR_COUNT + 1):
			var datum_y := float(floor_index) * FLOOR_HEIGHT
			_append_box(frame_tool, unit_box, Vector3(SHAFT_DEPTH, 0.075, 0.12),
				Vector3(center_x, datum_y, -SHAFT_WIDTH * 0.5 + 0.02))
			_append_box(frame_tool, unit_box, Vector3(SHAFT_DEPTH, 0.075, 0.12),
				Vector3(center_x, datum_y, SHAFT_WIDTH * 0.5 - 0.02))
		for guide_x in [-0.95, 0.95]:
			_append_box(frame_tool, unit_box, Vector3(0.075, FLOOR_HEIGHT * FLOOR_COUNT - 0.2, 0.075),
				Vector3(center_x + guide_x, shaft_center_y, -1.52))
		for floor_index in range(FLOOR_COUNT):
			var floor_y := float(floor_index) * FLOOR_HEIGHT
			var portal_x := side_sign * (BUILDING_HALF_LENGTH + 0.02)
			for jamb_side in [-1.0, 1.0]:
				_append_box(frame_tool, unit_box, Vector3(0.12, DOOR_HEIGHT + 0.18, 0.12),
					Vector3(portal_x, floor_y + (DOOR_HEIGHT + 0.18) * 0.5,
						jamb_side * (DOOR_WIDTH * 0.5 + 0.07)))
			_append_box(frame_tool, unit_box, Vector3(0.12, 0.13, DOOR_WIDTH + 0.24),
				Vector3(portal_x, floor_y + DOOR_HEIGHT + 0.065, 0.0))


		# Transparent shaft faces are decorative only; the matching physics walls
		# below provide solid containment around the moving car.
		_append_box(glass_tool, unit_box, Vector3(SHAFT_DEPTH - 0.16, FLOOR_HEIGHT * FLOOR_COUNT, 0.045),
			Vector3(center_x, shaft_center_y, -SHAFT_WIDTH * 0.5 + 0.02))
		_append_box(glass_tool, unit_box, Vector3(SHAFT_DEPTH - 0.16, FLOOR_HEIGHT * FLOOR_COUNT, 0.045),
			Vector3(center_x, shaft_center_y, SHAFT_WIDTH * 0.5 - 0.02))
		_append_box(glass_tool, unit_box, Vector3(0.045, FLOOR_HEIGHT * FLOOR_COUNT, SHAFT_WIDTH - 0.16),
			Vector3(center_x + side_sign * (SHAFT_DEPTH * 0.5 - 0.02), shaft_center_y, 0.0))

		for z_side in [-1.0, 1.0]:
			_add_static_box(shaft_collision, Vector3(SHAFT_DEPTH, shaft_height, 0.12),
				Vector3(center_x, shaft_center_y, z_side * (SHAFT_WIDTH * 0.5)))
		_add_static_box(shaft_collision, Vector3(0.12, shaft_height, SHAFT_WIDTH),
			Vector3(center_x + side_sign * (SHAFT_DEPTH * 0.5), shaft_center_y, 0.0))
		_add_static_box(shaft_collision, Vector3(SHAFT_DEPTH, 0.3, SHAFT_WIDTH),
			Vector3(center_x, -0.46, 0.0))
		_add_static_box(shaft_collision, Vector3(SHAFT_DEPTH, 0.20, SHAFT_WIDTH),
			Vector3(center_x, FLOOR_HEIGHT * FLOOR_COUNT + 0.28, 0.0))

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
		frame_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		frame_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(frame_visual)

	glass_tool.generate_normals()
	glass_tool.index()
	var glass_mesh := glass_tool.commit()
	if glass_mesh != null:
		var glass_visual := MeshInstance3D.new()
		glass_visual.name = "ElevatorShaftLowReflectionGlazing"
		glass_visual.mesh = glass_mesh
		var glass_material := StandardMaterial3D.new()
		glass_material.albedo_color = Color(0.46, 0.58, 0.65, 0.24)
		glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass_material.roughness = 0.34
		glass_material.metallic = 0.08
		glass_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		glass_visual.material_override = glass_material
		glass_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glass_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(glass_visual)
	add_child(shaft_collision)


func _build_landing_doors() -> void:
	var door_mesh := _build_detailed_door_leaf_mesh()
	var door_collision_size := Vector3(0.075, DOOR_HEIGHT, DOOR_PANEL_WIDTH)
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = door_mesh
	multimesh.instance_count = FLOOR_COUNT * 2 * 2
	_landing_doors_visual = MultiMeshInstance3D.new()
	_landing_doors_visual.name = "AllElevatorLandingDoorLeaves"
	_landing_doors_visual.multimesh = multimesh
	_landing_doors_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_landing_doors_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_landing_doors_visual.set_meta("landing_count", FLOOR_COUNT * 2)
	_landing_doors_visual.set_meta("door_leaf_count", FLOOR_COUNT * 2 * 2)
	_landing_doors_visual.set_meta("two_panel_center_opening", true)
	add_child(_landing_doors_visual)

	_landing_door_body = AnimatableBody3D.new()
	_landing_door_body.name = "ElevatorLandingDoorCollision"
	_landing_door_body.collision_layer = 1
	_landing_door_body.collision_mask = 1
	_landing_door_body.sync_to_physics = true
	_landing_door_body.set_meta("collision_policy", "landing_leaf_colliders_follow_visible_door_panels")
	for elevator_index in range(2):
		for floor_index in range(FLOOR_COUNT):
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


func _build_cabin(elevator_index: int) -> void:
	var side_sign := float(SHAFT_SIGNS[elevator_index])
	var center_x := side_sign * (BUILDING_HALF_LENGTH + SHAFT_OFFSET)
	var car := AnimatableBody3D.new()
	car.name = "ElevatorCabinBody_%s" % ("West" if side_sign < 0.0 else "East")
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
	_append_box(cabin_tool, unit_box, Vector3(CABIN_DEPTH, 0.10, CABIN_WIDTH),
		Vector3(0.0, CABIN_HEIGHT - 0.05, 0.0))
	cabin_tool.generate_normals()
	cabin_tool.index()
	var cabin_mesh := cabin_tool.commit()
	var cabin_visual := MeshInstance3D.new()
	cabin_visual.name = "ElevatorCabinInterior"
	cabin_visual.mesh = cabin_mesh
	var cabin_material := StandardMaterial3D.new()
	cabin_material.albedo_color = Color("#89969A")
	cabin_material.roughness = 0.30
	cabin_material.metallic = 0.68
	cabin_material.clearcoat_enabled = true
	cabin_material.clearcoat = 0.12
	cabin_material.clearcoat_roughness = 0.30
	cabin_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	cabin_visual.material_override = cabin_material
	cabin_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cabin_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	cabin_visual.set_meta("finish_profile", "satin_brushed_stainless_steel")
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



func _build_floor_selector() -> void:
	var layer := CanvasLayer.new()
	layer.name = "ElevatorFloorSelectionLayer"
	layer.layer = 34
	add_child(layer)

	_floor_panel = PanelContainer.new()
	_floor_panel.name = "ElevatorFloorSelectionPanel"
	_floor_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_floor_panel.offset_left = -198.0
	_floor_panel.offset_top = 74.0
	_floor_panel.offset_right = -12.0
	_floor_panel.offset_bottom = 448.0
	_floor_panel.custom_minimum_size = Vector2(186.0, 374.0)
	_floor_panel.visible = false
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#101B20")
	panel_style.border_color = Color("#6F888B")
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(14)
	panel_style.content_margin_left = 10.0
	panel_style.content_margin_right = 10.0
	panel_style.content_margin_top = 10.0
	panel_style.content_margin_bottom = 10.0
	panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	panel_style.shadow_size = 9
	_floor_panel.add_theme_stylebox_override("panel", panel_style)
	_floor_panel.set_meta("controller_button_palette", true)
	layer.add_child(_floor_panel)

	var column := VBoxContainer.new()
	column.name = "ElevatorSelectorContent"
	column.add_theme_constant_override("separation", 9)
	_floor_panel.add_child(column)

	var heading := Label.new()
	heading.text = "DESTINATION"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 12)
	heading.add_theme_color_override("font_color", Color("#E7F1F0"))
	column.add_child(heading)

	_floor_status = Label.new()
	_floor_status.name = "ElevatorFloorStatus"
	_floor_status.text = "CURRENT FLOOR  G"
	_floor_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_floor_status.add_theme_font_size_override("font_size", 10)
	_floor_status.add_theme_color_override("font_color", Color("#9FE3D6"))
	column.add_child(_floor_status)

	var divider := HSeparator.new()
	divider.add_theme_color_override("font_color", Color("#38545A"))
	column.add_child(divider)

	var grid := GridContainer.new()
	grid.name = "ElevatorDestinationGrid"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 7)
	grid.add_theme_constant_override("v_separation", 7)
	column.add_child(grid)

	for floor_index in range(FLOOR_COUNT):
		var button := Button.new()
		button.name = "ElevatorFloorButton_%02d" % (floor_index + 1)
		button.text = _floor_name(floor_index)
		button.custom_minimum_size = Vector2(76.0, 40.0)
		button.focus_mode = Control.FOCUS_NONE
		button.toggle_mode = true
		button.tooltip_text = "Select floor %s" % _floor_name(floor_index)
		button.set_meta("controller_button_palette", true)
		button.add_theme_font_size_override("font_size", 12)
		button.add_theme_color_override("font_color", Color.WHITE)
		button.add_theme_color_override("font_hover_color", Color.WHITE)
		button.add_theme_color_override("font_pressed_color", Color.WHITE)
		button.add_theme_color_override("font_disabled_color", Color("#7D8B8F"))
		button.add_theme_stylebox_override("normal", _make_controller_button_style(Color("#173B42")))
		button.add_theme_stylebox_override("hover", _make_controller_button_style(Color("#24515A")))
		button.add_theme_stylebox_override("pressed", _make_controller_button_style(Color("#28745F")))
		button.add_theme_stylebox_override("disabled", _make_controller_button_style(Color("#263238")))
		button.add_theme_stylebox_override("focus", _make_controller_button_style(Color("#24515A")))
		button.pressed.connect(_on_floor_button_pressed.bind(floor_index))
		grid.add_child(button)
		_floor_buttons.append(button)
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
	if requested_floor < 0 or requested_floor >= FLOOR_COUNT:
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
	var floor_index := clampi(roundi(player_position.y / FLOOR_HEIGHT), 0, FLOOR_COUNT - 1)
	for elevator_index in range(2):
		var side_sign := float(SHAFT_SIGNS[elevator_index])
		var door_point := Vector3(side_sign * BUILDING_HALF_LENGTH, float(floor_index) * FLOOR_HEIGHT + 1.2, 0.0)
		var distance := player_position.distance_to(door_point)
		if distance <= nearest_distance:
			nearest_distance = distance
			nearest = {
				"elevator_index": elevator_index,
				"floor_index": floor_index,
				"distance": distance
			}
	return nearest


func get_interaction_state(elevator_index: int, floor_index: int) -> Dictionary:
	if elevator_index < 0 or elevator_index >= _states.size():
		return {"label": "CALL LIFT"}
	var state: Dictionary = _states[elevator_index]
	if int(state["current_floor"]) == floor_index:
		if str(state["door_state"]) == "open":
			return {"label": "ENTER LIFT"}
		if str(state["door_state"]) == "opening":
			return {"label": "LIFT ARRIVING"}
		if str(state["door_state"]) == "closing":
			return {"label": "LIFT CLOSING"}
	if bool(state["moving"]) and (int(state["target_floor"]) == floor_index or int(state["queued_floor"]) == floor_index):
		return {"label": "LIFT ARRIVING"}
	return {"label": "CALL LIFT"}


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
		"floor_display_text": (state["floor_display"] as Label3D).text
	}


func _on_floor_button_pressed(floor_index: int) -> void:
	if _active_cabin >= 0:
		request_floor(_active_cabin, floor_index, true)


func _update_floor_selector() -> void:
	if not is_instance_valid(_player):
		_floor_panel.visible = false
		_active_cabin = -1
		return
	var found_cabin := -1
	for elevator_index in range(_cabin_bodies.size()):
		var car := _cabin_bodies[elevator_index]
		var relative := _player.global_position - car.global_position
		var inside_cabin := (
			absf(relative.x) <= CABIN_DEPTH * 0.5 - 0.10
			and absf(relative.z) <= CABIN_WIDTH * 0.5 - 0.12
			and relative.y >= -0.10 and relative.y <= CABIN_HEIGHT - 0.08
		)
		if inside_cabin:
			found_cabin = elevator_index
			break
	_active_cabin = found_cabin
	_floor_panel.visible = found_cabin >= 0
	if found_cabin < 0:
		return
	var state: Dictionary = _states[found_cabin]
	if bool(state["moving"]):
		var travel_arrow := "UP" if int(state["target_floor"]) > int(state["current_floor"]) else "DOWN"
		_floor_status.text = "TRAVELLING %s  %s" % [travel_arrow, _floor_name(int(state["target_floor"]))]
	else:
		_floor_status.text = "CURRENT FLOOR  %s" % _floor_name(int(state["current_floor"]))
	for floor_index in range(_floor_buttons.size()):
		var button := _floor_buttons[floor_index]
		button.disabled = floor_index == int(state["current_floor"]) and str(state["door_state"]) == "open"
		button.set_pressed_no_signal(floor_index == int(state["target_floor"]) or (not bool(state["moving"]) and floor_index == int(state["current_floor"])))


func _is_doorway_obstructed(elevator_index: int) -> bool:
	if not is_instance_valid(_player):
		return false
	var side_sign := float(SHAFT_SIGNS[elevator_index])
	var state: Dictionary = _states[elevator_index]
	var floor_y := float(state["current_floor"]) * FLOOR_HEIGHT
	var player_position := _player.global_position
	return (
		absf(player_position.x - side_sign * BUILDING_HALF_LENGTH) < 0.88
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
	var panel_origin := Vector3(side_sign * (BUILDING_HALF_LENGTH + 0.035),
		float(floor_index) * FLOOR_HEIGHT + DOOR_HEIGHT * 0.5, z_position)
	return Transform3D(Basis.IDENTITY, panel_origin)


func _cabin_panel_transform(elevator_index: int, leaf_index: int, progress: float) -> Transform3D:
	var side_sign := float(SHAFT_SIGNS[elevator_index])
	var panel_side := -1.0 if leaf_index == 0 else 1.0
	var z_position := panel_side * (DOOR_PANEL_WIDTH * 0.5 + DOOR_PANEL_TRAVEL * progress)
	var panel_origin := Vector3(-side_sign * (CABIN_DEPTH * 0.5 - 0.035), DOOR_HEIGHT * 0.5, z_position)
	return Transform3D(Basis.IDENTITY, panel_origin)


func _landing_door_index(elevator_index: int, floor_index: int, leaf_index: int) -> int:
	return (elevator_index * FLOOR_COUNT + floor_index) * 2 + leaf_index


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
	detail_material.albedo_color = Color("#BAC2C4")
	detail_material.roughness = 0.22
	detail_material.metallic = 0.84
	detail_material.clearcoat_enabled = true
	detail_material.clearcoat = 0.18
	detail_visual.material_override = detail_material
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
	for elevator_index in range(2):
		var side_sign := float(SHAFT_SIGNS[elevator_index])
		var button_basis := Basis(Vector3.FORWARD, side_sign * PI * 0.5)
		for floor_index in range(FLOOR_COUNT):
			var floor_y := float(floor_index) * FLOOR_HEIGHT
			var call_x := side_sign * (BUILDING_HALF_LENGTH - 0.42)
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
	metal_visual.set_meta("station_count", FLOOR_COUNT * 2)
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
	indicator_visual.set_meta("direction_arrow_count", FLOOR_COUNT * 4)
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
	material.albedo_color = Color("#66767C")
	material.roughness = 0.27
	material.metallic = 0.76
	material.clearcoat_enabled = true
	material.clearcoat = 0.15
	material.clearcoat_roughness = 0.26
	return material


func _make_door_detail_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#3E4A50")
	material.roughness = 0.30
	material.metallic = 0.72
	material.clearcoat_enabled = true
	material.clearcoat = 0.12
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
