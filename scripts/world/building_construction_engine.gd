extends Node3D

const BUILDING_SHELL_SCENE: PackedScene = preload("res://scenes/world/building_shell_stage_1.tscn")
const MINIMUM_BUILDING_DIMENSION_METRES := 5.0
const MINIMUM_ROOM_WIDTH_METRES := 2.5
const MINIMUM_ROOM_DEPTH_METRES := 2.5
const PLOT_EDGE_CLEARANCE_METRES := 1.0


func get_minimum_room_dimensions() -> Vector2:
	return Vector2(MINIMUM_ROOM_WIDTH_METRES, MINIMUM_ROOM_DEPTH_METRES)


func is_valid_room_dimensions(width_metres: float, depth_metres: float) -> bool:
	return width_metres >= MINIMUM_ROOM_WIDTH_METRES and depth_metres >= MINIMUM_ROOM_DEPTH_METRES


func place_building_on_plot(plot: Node3D, width_metres: float, depth_metres: float, building_shape: String = "SQUARED") -> Node3D:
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

	var plot_id := str(plot.get_meta("plot_id", plot.name))
	_remove_existing_building_for_plot(plot_id)

	var building := BUILDING_SHELL_SCENE.instantiate() as Node3D
	if not is_instance_valid(building):
		push_error("[BuildingConstruction] The authored stage-one building shell could not be instantiated.")
		return null

	building.name = "Building_%s_Stage1" % plot.name
	add_child(building)
	building.global_transform = Transform3D(plot.global_basis.orthonormalized(), plot.global_position)
	if not building.has_method("configure_dimensions") or not bool(building.call("configure_dimensions", width_metres, depth_metres, building_shape)):
		building.queue_free()
		push_error("[BuildingConstruction] The stage-one wall assembly rejected the requested dimensions.")
		return null

	building.set_meta("building_plot_id", plot_id)
	building.set_meta("building_plot_node", str(plot.get_path()))
	building.set_meta("construction_stage", 1)
	building.set_meta("building_shape", building_shape.strip_edges().to_upper())
	building.set_meta("building_placement", "dynamic_plot_anchored_world_space")
	set_meta("last_built_plot_id", plot_id)
	set_meta("last_building_width_metres", width_metres)
	set_meta("last_building_depth_metres", depth_metres)
	return building


func _remove_existing_building_for_plot(plot_id: String) -> void:
	for child in get_children():
		if str(child.get_meta("building_plot_id", "")) != plot_id:
			continue
		remove_child(child)
		child.free()
