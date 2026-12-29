extends Node3D

const BUILDING_SHELL_SCENE: PackedScene = preload("res://scenes/world/building_shell_stage_1.tscn")
const ROOM_LAYOUT_CALCULATOR := preload("res://scripts/world/building_room_layout.gd")
const MINIMUM_BUILDING_DIMENSION_METRES := 5.0
const MINIMUM_ROOM_WIDTH_METRES := ROOM_LAYOUT_CALCULATOR.MINIMUM_ROOM_SIZE.x
const MINIMUM_ROOM_DEPTH_METRES := ROOM_LAYOUT_CALCULATOR.MINIMUM_ROOM_SIZE.y
const PLOT_EDGE_CLEARANCE_METRES := 1.0


func get_minimum_room_dimensions() -> Vector2:
	return Vector2(MINIMUM_ROOM_WIDTH_METRES, MINIMUM_ROOM_DEPTH_METRES)


func is_valid_room_dimensions(width_metres: float, depth_metres: float) -> bool:
	return width_metres >= MINIMUM_ROOM_WIDTH_METRES and depth_metres >= MINIMUM_ROOM_DEPTH_METRES


func place_building_on_plot(
	plot: Node3D,
	width_metres: float,
	depth_metres: float,
	building_shape: String = "SQUARED",
	configuration: Dictionary = {}
) -> Node3D:
	if not is_instance_valid(plot):
		push_warning("[BuildingConstruction] Cannot place a building without a valid plot.")
		return null
	if width_metres < MINIMUM_BUILDING_DIMENSION_METRES or depth_metres < MINIMUM_BUILDING_DIMENSION_METRES:
		push_warning("[BuildingConstruction] Building width and depth must each be at least 5 metres.")
		return null

	var ground := plot.get_node_or_null("PlotGround") as MeshInstance3D
	var ground_plane := ground.mesh as PlaneMesh if is_instance_valid(ground) else null
	if ground_plane == null:
		push_warning("[BuildingConstruction] The target plot has no authored PlotGround plane.")
		return null

	# Plot roots are deliberately scaled to their world dimensions. Measure
	# their real-world footprint, but never parent the building beneath that
	# scaled root: wall dimensions must remain true metres.
	var plot_width_metres := ground_plane.size.x * plot.global_basis.x.length()
	var plot_depth_metres := ground_plane.size.y * plot.global_basis.z.length()
	var available_width := plot_width_metres - PLOT_EDGE_CLEARANCE_METRES * 2.0
	var available_depth := plot_depth_metres - PLOT_EDGE_CLEARANCE_METRES * 2.0
	if width_metres > available_width or depth_metres > available_depth:
		push_warning(
			"[BuildingConstruction] Requested footprint %.1f x %.1f m exceeds the usable plot area %.1f x %.1f m."
			% [width_metres, depth_metres, available_width, available_depth]
		)
		return null

	# Legacy callers (including the earlier stage-one approval path) still
	# receive a valid one-room No Corridor layout. New approvals pass the full
	# Building Worksite configuration through this same engine entry point.
	var build_configuration := configuration.duplicate(true)
	if build_configuration.is_empty():
		build_configuration = {
			"rooms_per_floor": 1,
			"floor_count": 1,
			"corridor_width_metres": ROOM_LAYOUT_CALCULATOR.CORRIDOR_WIDTH
		}
	var layout_settings: Dictionary = build_configuration.get("internal_layout", {})
	var layout_type := ROOM_LAYOUT_CALCULATOR.normalize_layout_type(
		str(layout_settings.get("layout_type", "NO CORRIDOR"))
	)
	var requested_rooms := int(build_configuration.get("rooms_per_floor", 1))
	var requested_floors := clampi(int(build_configuration.get("floor_count", 1)), 1, 30)
	var requested_floor_design_index := clampi(int(build_configuration.get("floor_design_index", 0)), 0, 2)
	var requested_floor_design: String = ["Floor 1", "Floor 2", "Floor 3"][requested_floor_design_index]
	var requested_building_color: Dictionary = build_configuration.get("building_color", {})
	var requested_building_color_mode := str(requested_building_color.get("mode", "PLAIN"))
	var requested_primary_color: Color = requested_building_color.get("primary_color", Color("#D8D1C4"))
	var requested_secondary_color: Color = requested_building_color.get("secondary_color", Color("#657E9B"))
	var room_plan: Dictionary = ROOM_LAYOUT_CALCULATOR.build_plan(
		width_metres,
		depth_metres,
		layout_type,
		requested_rooms,
		building_shape
	)
	var maximum_rooms := int(room_plan.get("max_rooms", 0))
	if requested_rooms < 1 or requested_rooms > maximum_rooms or int(room_plan.get("room_count", 0)) != requested_rooms:
		push_warning(
			"[BuildingConstruction] The selected layout supports %d rooms per floor, not %d, at %.1f x %.1f m."
			% [maximum_rooms, requested_rooms, width_metres, depth_metres]
		)
		return null

	var plot_id := str(plot.get_meta("plot_id", plot.name))
	_remove_existing_building_for_plot(plot_id)

	var building := BUILDING_SHELL_SCENE.instantiate() as Node3D
	if not is_instance_valid(building):
		push_error("[BuildingConstruction] The authored stage-one building shell could not be instantiated.")
		return null

	building.name = "Building_%s_Stage2" % plot.name
	add_child(building)
	building.global_transform = Transform3D(plot.global_basis.orthonormalized(), plot.global_position)
	if not building.has_method("configure_dimensions") or not bool(building.call(
		"configure_dimensions",
		width_metres,
		depth_metres,
		building_shape,
		room_plan,
		requested_floors,
		requested_floor_design_index,
		str(build_configuration.get("door_design", "WOOD")),
		str(build_configuration.get("door_type", "SWING")),
		requested_building_color_mode,
		requested_primary_color,
		requested_secondary_color
	)):
		building.queue_free()
		push_error("[BuildingConstruction] The building wall and room-layout assembly rejected the approved configuration.")
		return null

	building.set_meta("building_plot_id", plot_id)
	building.set_meta("building_plot_node", str(plot.get_path()))
	building.set_meta("construction_stage", 2)
	building.set_meta("building_shape", building_shape.strip_edges().to_upper())
	building.set_meta("building_placement", "dynamic_plot_anchored_world_space")
	building.set_meta("building_internal_layout", layout_type)
	building.set_meta("building_corridor_layout", str(room_plan.get("corridor_layout", "")))
	building.set_meta("rooms_per_floor", requested_rooms)
	building.set_meta("maximum_rooms_per_floor", maximum_rooms)
	building.set_meta("floor_count", requested_floors)
	building.set_meta("building_floor_design_index", requested_floor_design_index)
	building.set_meta("building_floor_design", requested_floor_design)
	building.set_meta("building_door_design", str(build_configuration.get("door_design", "WOOD")).to_upper())
	building.set_meta("building_door_type", str(build_configuration.get("door_type", "SWING")).to_upper())
	building.set_meta("building_color_mode", requested_building_color_mode.strip_edges().to_upper())
	building.set_meta("building_color_primary", requested_primary_color)
	building.set_meta("building_color_secondary", requested_secondary_color)
	building.set_meta("building_color_gradient_direction", "HORIZONTAL_LEFT_TO_RIGHT" if requested_building_color_mode.strip_edges().to_upper() == "GRADIENT" else "NONE")
	building.set_meta("floor_raise_height_metres", 0.12)
	building.set_meta("minimum_room_dimensions_metres", Vector2(MINIMUM_ROOM_WIDTH_METRES, MINIMUM_ROOM_DEPTH_METRES))
	building.set_meta("corridor_width_metres", float(build_configuration.get("corridor_width_metres", ROOM_LAYOUT_CALCULATOR.CORRIDOR_WIDTH)))
	set_meta("last_built_plot_id", plot_id)
	set_meta("last_building_width_metres", width_metres)
	set_meta("last_building_depth_metres", depth_metres)
	set_meta("last_rooms_per_floor", requested_rooms)
	set_meta("last_building_internal_layout", layout_type)
	return building


func _remove_existing_building_for_plot(plot_id: String) -> void:
	for child in get_children():
		if str(child.get_meta("building_plot_id", "")) != plot_id:
			continue
		remove_child(child)
		child.free()
