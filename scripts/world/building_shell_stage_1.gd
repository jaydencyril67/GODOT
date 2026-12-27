extends Node3D

const MINIMUM_FOOTPRINT_METRES := 5.0
const WALL_HEIGHT_METRES := 3.6
const WALL_THICKNESS_METRES := 0.24
const BUILDING_SHAPES: Array[String] = ["SQUARED", "CIRCULAR"]
const CIRCULAR_WALL_SEGMENT_COUNT := 64

@onready var _squared_walls: Node3D = $SquaredWalls
@onready var _circular_wall_segments: Node3D = $CircularWallSegments
@onready var _north_wall: Node3D = $SquaredWalls/NorthWall
@onready var _south_wall: Node3D = $SquaredWalls/SouthWall
@onready var _east_wall: Node3D = $SquaredWalls/EastWall
@onready var _west_wall: Node3D = $SquaredWalls/WestWall


func configure_dimensions(width_metres: float, depth_metres: float, building_shape: String = "SQUARED") -> bool:
	if width_metres < MINIMUM_FOOTPRINT_METRES or depth_metres < MINIMUM_FOOTPRINT_METRES:
		return false

	var selected_shape := building_shape.strip_edges().to_upper()
	if not BUILDING_SHAPES.has(selected_shape):
		push_warning("[BuildingShell] Unsupported building shape: " + building_shape)
		return false

	if selected_shape == "SQUARED":
		_configure_squared_walls(width_metres, depth_metres)
	else:
		if not _configure_circular_wall_segments(width_metres, depth_metres):
			return false

	_squared_walls.visible = selected_shape == "SQUARED"
	_circular_wall_segments.visible = selected_shape == "CIRCULAR"
	_set_wall_collision_enabled(_squared_walls, selected_shape == "SQUARED")
	_set_wall_collision_enabled(_circular_wall_segments, selected_shape == "CIRCULAR")

	set_meta("building_width_metres", width_metres)
	set_meta("building_depth_metres", depth_metres)
	set_meta("building_shape", selected_shape)
	set_meta("wall_height_metres", WALL_HEIGHT_METRES)
	set_meta("wall_thickness_metres", WALL_THICKNESS_METRES)
	set_meta("wall_segment_count", 4 if selected_shape == "SQUARED" else _circular_wall_segments.get_child_count())
	set_meta("construction_stage", 1)
	set_meta(
		"building_shell_type",
		"squared_four_wall_scene_authored" if selected_shape == "SQUARED" else "circular_elliptical_64_segment_scene_authored"
	)
	return true


func _configure_squared_walls(width_metres: float, depth_metres: float) -> void:
	var side_wall_length := depth_metres - WALL_THICKNESS_METRES * 2.0

	# North and south walls run along the building's width.
	_north_wall.position = Vector3(0.0, 0.0, -(depth_metres * 0.5 - WALL_THICKNESS_METRES * 0.5))
	_north_wall.rotation = Vector3.ZERO
	_north_wall.scale = Vector3(width_metres, 1.0, 1.0)

	_south_wall.position = Vector3(0.0, 0.0, depth_metres * 0.5 - WALL_THICKNESS_METRES * 0.5)
	_south_wall.rotation = Vector3.ZERO
	_south_wall.scale = Vector3(width_metres, 1.0, 1.0)

	# East and west walls fit between the north/south walls, keeping all
	# four outside faces within the requested width and depth.
	_east_wall.position = Vector3(width_metres * 0.5 - WALL_THICKNESS_METRES * 0.5, 0.0, 0.0)
	_east_wall.rotation = Vector3(0.0, PI * 0.5, 0.0)
	_east_wall.scale = Vector3(side_wall_length, 1.0, 1.0)

	_west_wall.position = Vector3(-(width_metres * 0.5 - WALL_THICKNESS_METRES * 0.5), 0.0, 0.0)
	_west_wall.rotation = Vector3(0.0, PI * 0.5, 0.0)
	_west_wall.scale = Vector3(side_wall_length, 1.0, 1.0)


func _configure_circular_wall_segments(width_metres: float, depth_metres: float) -> bool:
	var segment_count := _circular_wall_segments.get_child_count()
	if segment_count != CIRCULAR_WALL_SEGMENT_COUNT:
		push_error("[BuildingShell] Circular wall scene must keep all 64 authored wall segments.")
		return false

	# Keep the wall's outside footprint aligned to the configured dimensions.
	# Different width/depth values form an ellipse rather than changing either
	# approved measurement.
	var radius_x := width_metres * 0.5 - WALL_THICKNESS_METRES * 0.5
	var radius_z := depth_metres * 0.5 - WALL_THICKNESS_METRES * 0.5

	for index in range(segment_count):
		var start_angle := TAU * float(index) / float(segment_count)
		var end_angle := TAU * float(index + 1) / float(segment_count)
		var start_point := Vector3(radius_x * cos(start_angle), 0.0, radius_z * sin(start_angle))
		var end_point := Vector3(radius_x * cos(end_angle), 0.0, radius_z * sin(end_angle))
		var chord := end_point - start_point
		if chord.length() <= 0.01:
			return false

		var segment := _circular_wall_segments.get_child(index) as Node3D
		if not is_instance_valid(segment):
			return false
		segment.position = (start_point + end_point) * 0.5
		segment.rotation = Vector3(0.0, atan2(-chord.z, chord.x), 0.0)
		segment.scale = Vector3(chord.length(), 1.0, 1.0)

	return true


func _set_wall_collision_enabled(wall_container: Node3D, enabled: bool) -> void:
	for wall_segment in wall_container.get_children():
		var collision_shape := wall_segment.get_node_or_null("WallCollisionBody/WallCollisionShape") as CollisionShape3D
		if collision_shape != null:
			collision_shape.set_deferred("disabled", not enabled)


func get_dimensions() -> Vector2:
	return Vector2(
		float(get_meta("building_width_metres", 0.0)),
		float(get_meta("building_depth_metres", 0.0))
	)


func get_building_shape() -> String:
	return str(get_meta("building_shape", "SQUARED"))
