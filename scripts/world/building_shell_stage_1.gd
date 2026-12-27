extends Node3D

const MINIMUM_FOOTPRINT_METRES := 5.0
const WALL_HEIGHT_METRES := 3.6
const WALL_THICKNESS_METRES := 0.24
const PARTITION_THICKNESS_METRES := 0.12
const DOOR_WIDTH_METRES := 0.9
const DOOR_HEIGHT_METRES := 2.1
const BUILDING_SHAPES: Array[String] = ["SQUARED", "CIRCULAR"]
const CIRCULAR_WALL_SEGMENT_COUNT := 64
const CIRCULAR_ENTRANCE_FIRST_SEGMENT := 14
const CIRCULAR_ENTRANCE_LAST_SEGMENT := 18
const WALL_SEGMENT_SCENE: PackedScene = preload("res://scenes/world/building_wall_segment_step_1.tscn")
const ROOM_LAYOUT_CALCULATOR := preload("res://scripts/world/building_room_layout.gd")

@onready var _squared_walls: Node3D = $SquaredWalls
@onready var _circular_wall_segments: Node3D = $CircularWallSegments
@onready var _north_wall: Node3D = $SquaredWalls/NorthWall
@onready var _south_wall: Node3D = $SquaredWalls/SouthWall
@onready var _east_wall: Node3D = $SquaredWalls/EastWall
@onready var _west_wall: Node3D = $SquaredWalls/WestWall
@onready var _generated_floors: Node3D = $GeneratedFloors
@onready var _generated_exterior_walls: Node3D = $GeneratedExteriorWalls
@onready var _generated_exterior_details: Node3D = $GeneratedExteriorDetails
@onready var _floor_template: Node3D = $FloorTemplates/FloorTemplate


func configure_dimensions(
	width_metres: float,
	depth_metres: float,
	building_shape: String = "SQUARED",
	room_plan: Dictionary = {},
	floor_count: int = 1
) -> bool:
	if width_metres < MINIMUM_FOOTPRINT_METRES or depth_metres < MINIMUM_FOOTPRINT_METRES:
		return false

	var selected_shape := building_shape.strip_edges().to_upper()
	if not BUILDING_SHAPES.has(selected_shape):
		push_warning("[BuildingShell] Unsupported building shape: " + building_shape)
		return false

	_clear_generated_geometry()
	if selected_shape == "SQUARED":
		_configure_squared_walls(width_metres, depth_metres)
	else:
		if not _configure_circular_wall_segments(width_metres, depth_metres):
			return false

	_squared_walls.visible = selected_shape == "SQUARED"
	_circular_wall_segments.visible = selected_shape == "CIRCULAR"
	_set_wall_collision_enabled(_squared_walls, selected_shape == "SQUARED")
	_set_wall_collision_enabled(_circular_wall_segments, selected_shape == "CIRCULAR")

	if room_plan.is_empty():
		room_plan = ROOM_LAYOUT_CALCULATOR.build_plan(
			width_metres,
			depth_metres,
			"NO CORRIDOR",
			"",
			1,
			selected_shape
		)
	if int(room_plan.get("room_count", 0)) <= 0:
		push_warning("[BuildingShell] The approved room plan contains no valid rooms.")
		return false

	_build_ground_floor_entrance(width_metres, depth_metres, selected_shape)
	for floor_index in range(1, clampi(floor_count, 1, 30)):
		_build_upper_storey_exterior(width_metres, depth_metres, selected_shape, float(floor_index) * WALL_HEIGHT_METRES)
	_build_floor_plans(width_metres, depth_metres, selected_shape, room_plan, clampi(floor_count, 1, 30))

	set_meta("building_width_metres", width_metres)
	set_meta("building_depth_metres", depth_metres)
	set_meta("building_shape", selected_shape)
	set_meta("wall_height_metres", WALL_HEIGHT_METRES)
	set_meta("wall_thickness_metres", WALL_THICKNESS_METRES)
	set_meta("wall_segment_count", 4 if selected_shape == "SQUARED" else _circular_wall_segments.get_child_count())
	set_meta("floor_count", clampi(floor_count, 1, 30))
	set_meta("rooms_per_floor", int(room_plan.get("room_count", 0)))
	set_meta("maximum_rooms_per_floor", int(room_plan.get("max_rooms", 0)))
	set_meta("minimum_room_dimensions_metres", ROOM_LAYOUT_CALCULATOR.MINIMUM_ROOM_SIZE)
	set_meta("internal_layout", str(room_plan.get("layout_type", "NO CORRIDOR")))
	set_meta("corridor_layout", str(room_plan.get("corridor_layout", "")))
	set_meta("corridor_width_metres", float(room_plan.get("corridor_width", 0.0)))
	set_meta("construction_stage", 2)
	set_meta(
		"building_shell_type",
		"squared_exterior_with_generated_floor_plans" if selected_shape == "SQUARED" else "elliptical_exterior_with_generated_floor_plans"
	)
	return true


func _clear_generated_geometry() -> void:
	for container in [_generated_floors, _generated_exterior_walls, _generated_exterior_details]:
		for child in container.get_children():
			container.remove_child(child)
			child.free()
	_south_wall.visible = true
	_circular_wall_segments.visible = false
	for segment in _circular_wall_segments.get_children():
		segment.visible = true
		var collision := segment.get_node_or_null("WallCollisionBody/WallCollisionShape") as CollisionShape3D
		if collision != null:
			collision.disabled = false


func _configure_squared_walls(width_metres: float, depth_metres: float) -> void:
	var side_wall_length := depth_metres - WALL_THICKNESS_METRES * 2.0
	_north_wall.position = Vector3(0.0, 0.0, -(depth_metres * 0.5 - WALL_THICKNESS_METRES * 0.5))
	_north_wall.rotation = Vector3.ZERO
	_north_wall.scale = Vector3(width_metres, 1.0, 1.0)
	_south_wall.position = Vector3(0.0, 0.0, depth_metres * 0.5 - WALL_THICKNESS_METRES * 0.5)
	_south_wall.rotation = Vector3.ZERO
	_south_wall.scale = Vector3(width_metres, 1.0, 1.0)
	_east_wall.position = Vector3(width_metres * 0.5 - WALL_THICKNESS_METRES * 0.5, 0.0, 0.0)
	_east_wall.rotation = Vector3(0.0, PI * 0.5, 0.0)
	_east_wall.scale = Vector3(side_wall_length, 1.0, 1.0)
	_west_wall.position = Vector3(-(width_metres * 0.5 - WALL_THICKNESS_METRES * 0.5), 0.0, 0.0)
	_west_wall.rotation = Vector3(0.0, PI * 0.5, 0.0)
	_west_wall.scale = Vector3(side_wall_length, 1.0, 1.0)


func _configure_circular_wall_segments(width_metres: float, depth_metres: float) -> bool:
	if _circular_wall_segments.get_child_count() != CIRCULAR_WALL_SEGMENT_COUNT:
		push_error("[BuildingShell] Circular wall scene must keep all 64 authored wall segments.")
		return false

	var radius_x := width_metres * 0.5 - WALL_THICKNESS_METRES * 0.5
	var radius_z := depth_metres * 0.5 - WALL_THICKNESS_METRES * 0.5
	for index in range(CIRCULAR_WALL_SEGMENT_COUNT):
		var start_angle := TAU * float(index) / float(CIRCULAR_WALL_SEGMENT_COUNT)
		var end_angle := TAU * float(index + 1) / float(CIRCULAR_WALL_SEGMENT_COUNT)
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
		segment.visible = not (index >= CIRCULAR_ENTRANCE_FIRST_SEGMENT and index <= CIRCULAR_ENTRANCE_LAST_SEGMENT)
		var collision := segment.get_node_or_null("WallCollisionBody/WallCollisionShape") as CollisionShape3D
		if collision != null:
			collision.disabled = not segment.visible
	return true


func _build_ground_floor_entrance(width_metres: float, depth_metres: float, selected_shape: String) -> void:
	if selected_shape == "SQUARED":
		_south_wall.visible = false
		var collision := _south_wall.get_node_or_null("WallCollisionBody/WallCollisionShape") as CollisionShape3D
		if collision != null:
			collision.set_deferred("disabled", true)
		var z := depth_metres * 0.5 - WALL_THICKNESS_METRES * 0.5
		_add_wall_with_doorway(_generated_exterior_details, Vector2(-width_metres * 0.5, z), Vector2(width_metres * 0.5, z), 0.0, DOOR_WIDTH_METRES, WALL_THICKNESS_METRES)
	else:
		for segment_index in range(CIRCULAR_ENTRANCE_FIRST_SEGMENT, CIRCULAR_ENTRANCE_LAST_SEGMENT + 1):
			var entrance_segment := _circular_wall_segments.get_child(segment_index) as Node3D
			entrance_segment.visible = false
			var entrance_collision := entrance_segment.get_node_or_null("WallCollisionBody/WallCollisionShape") as CollisionShape3D
			if entrance_collision != null:
				entrance_collision.set_deferred("disabled", true)
		var radius_x := width_metres * 0.5 - WALL_THICKNESS_METRES * 0.5
		var radius_z := depth_metres * 0.5 - WALL_THICKNESS_METRES * 0.5
		var start_angle := TAU * float(CIRCULAR_ENTRANCE_FIRST_SEGMENT) / float(CIRCULAR_WALL_SEGMENT_COUNT)
		var end_angle := TAU * float(CIRCULAR_ENTRANCE_LAST_SEGMENT + 1) / float(CIRCULAR_WALL_SEGMENT_COUNT)
		var start_point := Vector2(radius_x * cos(start_angle), radius_z * sin(start_angle))
		var end_point := Vector2(radius_x * cos(end_angle), radius_z * sin(end_angle))
		_add_wall_with_doorway(_generated_exterior_details, start_point, end_point, 0.0, DOOR_WIDTH_METRES, WALL_THICKNESS_METRES)


func _build_upper_storey_exterior(width_metres: float, depth_metres: float, selected_shape: String, floor_y: float) -> void:
	var source: Node3D = _squared_walls if selected_shape == "SQUARED" else _circular_wall_segments
	var upper_walls := source.duplicate() as Node3D
	upper_walls.name = "ExteriorWalls_Storey_%02d" % int(round(floor_y / WALL_HEIGHT_METRES) + 1)
	upper_walls.position.y = floor_y
	upper_walls.visible = true
	_generated_exterior_walls.add_child(upper_walls)

	if selected_shape == "SQUARED":
		var south := upper_walls.get_node_or_null("SouthWall") as Node3D
		if south != null:
			south.visible = false
			var collision := south.get_node_or_null("WallCollisionBody/WallCollisionShape") as CollisionShape3D
			if collision != null:
				collision.disabled = true
		var z := depth_metres * 0.5 - WALL_THICKNESS_METRES * 0.5
		_add_wall_with_doorway(_generated_exterior_details, Vector2(-width_metres * 0.5, z), Vector2(width_metres * 0.5, z), floor_y, DOOR_WIDTH_METRES, WALL_THICKNESS_METRES)
	else:
		for segment_index in range(CIRCULAR_ENTRANCE_FIRST_SEGMENT, CIRCULAR_ENTRANCE_LAST_SEGMENT + 1):
			var entrance_segment := upper_walls.get_child(segment_index) as Node3D
			entrance_segment.visible = false
			var entrance_collision := entrance_segment.get_node_or_null("WallCollisionBody/WallCollisionShape") as CollisionShape3D
			if entrance_collision != null:
				entrance_collision.disabled = true
		var radius_x := width_metres * 0.5 - WALL_THICKNESS_METRES * 0.5
		var radius_z := depth_metres * 0.5 - WALL_THICKNESS_METRES * 0.5
		var start_angle := TAU * float(CIRCULAR_ENTRANCE_FIRST_SEGMENT) / float(CIRCULAR_WALL_SEGMENT_COUNT)
		var end_angle := TAU * float(CIRCULAR_ENTRANCE_LAST_SEGMENT + 1) / float(CIRCULAR_WALL_SEGMENT_COUNT)
		_add_wall_with_doorway(
			_generated_exterior_details,
			Vector2(radius_x * cos(start_angle), radius_z * sin(start_angle)),
			Vector2(radius_x * cos(end_angle), radius_z * sin(end_angle)),
			floor_y,
			DOOR_WIDTH_METRES,
			WALL_THICKNESS_METRES
		)


func _build_floor_plans(width_metres: float, depth_metres: float, selected_shape: String, room_plan: Dictionary, floor_count: int) -> void:
	var interior_width := width_metres - WALL_THICKNESS_METRES * 2.0
	var interior_depth := depth_metres - WALL_THICKNESS_METRES * 2.0
	for floor_index in range(floor_count):
		var floor_root := _floor_template.duplicate() as Node3D
		floor_root.name = "FloorPlan_%02d" % (floor_index + 1)
		floor_root.visible = true
		floor_root.position.y = float(floor_index) * WALL_HEIGHT_METRES
		_generated_floors.add_child(floor_root)

		var square_surface := floor_root.get_node("FloorSurfaceSquare") as MeshInstance3D
		var circular_surface := floor_root.get_node("FloorSurfaceCircular") as MeshInstance3D
		square_surface.visible = selected_shape == "SQUARED"
		circular_surface.visible = selected_shape == "CIRCULAR"
		var floor_size := Vector3(interior_width, 1.0, interior_depth)
		square_surface.scale = floor_size
		circular_surface.scale = floor_size

		# Match the active collision footprint to the selected floor surface.
		# Both collision shapes stay disabled on the hidden authored template,
		# so no stray 1 m collider exists at the world origin.
		var square_floor_collision := floor_root.get_node("FloorCollisionBody/SquareFloorCollision") as CollisionShape3D
		var circular_floor_collision := floor_root.get_node("FloorCollisionBody/CircularFloorCollision") as CollisionShape3D
		square_floor_collision.scale = floor_size
		circular_floor_collision.scale = floor_size
		square_floor_collision.set_deferred("disabled", selected_shape != "SQUARED")
		circular_floor_collision.set_deferred("disabled", selected_shape != "CIRCULAR")

		var corridor_container := floor_root.get_node("CorridorSurfaces") as Node3D
		var partition_container := floor_root.get_node("RoomPartitions") as Node3D
		var corridor_template := floor_root.get_node("CorridorSurfaceTemplate") as MeshInstance3D
		var corridor_index := 0
		for corridor_value in room_plan.get("corridors", []):
			var corridor: Rect2 = corridor_value
			var corridor_surface := corridor_template.duplicate() as MeshInstance3D
			corridor_surface.name = "CorridorSurface_%02d" % corridor_index
			corridor_surface.visible = true
			corridor_surface.position = Vector3(corridor.position.x + corridor.size.x * 0.5, corridor_template.position.y, corridor.position.y + corridor.size.y * 0.5)
			corridor_surface.scale = Vector3(corridor.size.x, 1.0, corridor.size.y)
			corridor_container.add_child(corridor_surface)
			corridor_index += 1

		_build_room_partitions(
			partition_container,
			room_plan.get("rooms", []),
			interior_width,
			interior_depth,
			float(floor_index) * WALL_HEIGHT_METRES,
			str(room_plan.get("layout_type", "NO CORRIDOR")),
			room_plan.get("corridors", [])
		)


func _build_room_partitions(
	parent: Node3D,
	room_rectangles: Array,
	interior_width: float,
	interior_depth: float,
	floor_y: float,
	layout_type: String,
	corridor_rectangles: Array
) -> void:
	var half_width := interior_width * 0.5
	var half_depth := interior_depth * 0.5
	var normalized_layout := layout_type.strip_edges().to_upper()
	var room_edges: Array[Dictionary] = []

	for room_index in range(room_rectangles.size()):
		var room: Rect2 = room_rectangles[room_index]
		room_edges.append({"room": room_index, "horizontal": true, "boundary": room.position.y, "start": room.position.x, "end": room.end.x})
		room_edges.append({"room": room_index, "horizontal": true, "boundary": room.end.y, "start": room.position.x, "end": room.end.x})
		room_edges.append({"room": room_index, "horizontal": false, "boundary": room.position.x, "start": room.position.y, "end": room.end.y})
		room_edges.append({"room": room_index, "horizontal": false, "boundary": room.end.x, "start": room.position.y, "end": room.end.y})

	# Corridor rooms remain separated. No Corridor and Mixed let rooms
	# communicate directly through their own door openings.
	var paired_edges: Dictionary = {}
	for first_index in range(room_edges.size()):
		var first_edge: Dictionary = room_edges[first_index]
		for second_index in range(first_index + 1, room_edges.size()):
			var second_edge: Dictionary = room_edges[second_index]
			if int(first_edge["room"]) == int(second_edge["room"]):
				continue
			if bool(first_edge["horizontal"]) != bool(second_edge["horizontal"]):
				continue
			var boundary_delta := absf(float(first_edge["boundary"]) - float(second_edge["boundary"]))
			if boundary_delta > PARTITION_THICKNESS_METRES + 0.02:
				continue
			var overlap_start := maxf(float(first_edge["start"]), float(second_edge["start"]))
			var overlap_end := minf(float(first_edge["end"]), float(second_edge["end"]))
			if overlap_end - overlap_start < 0.2:
				continue
			var middle_boundary := (float(first_edge["boundary"]) + float(second_edge["boundary"])) * 0.5
			var horizontal := bool(first_edge["horizontal"])
			var point_a := Vector2(overlap_start, middle_boundary) if horizontal else Vector2(middle_boundary, overlap_start)
			var point_b := Vector2(overlap_end, middle_boundary) if horizontal else Vector2(middle_boundary, overlap_end)
			if normalized_layout == "CORRIDOR":
				_add_full_wall(parent, point_a, point_b, floor_y, PARTITION_THICKNESS_METRES)
			else:
				_add_wall_with_doorway(parent, point_a, point_b, floor_y, DOOR_WIDTH_METRES, PARTITION_THICKNESS_METRES)
			paired_edges[first_index] = true
			paired_edges[second_index] = true

	# A compact No Corridor circular floor needs one doorway to connect its
	# inward room group to the exterior entrance arc.
	var south_entry_edge_index := -1
	if normalized_layout == "NO CORRIDOR" or normalized_layout == "NO_CORRIDOR":
		var southmost_boundary := -INF
		var centre_distance := INF
		for edge_index in range(room_edges.size()):
			var candidate_edge: Dictionary = room_edges[edge_index]
			if not bool(candidate_edge["horizontal"]):
				continue
			var candidate_room: Rect2 = room_rectangles[int(candidate_edge["room"])]
			if not is_equal_approx(float(candidate_edge["boundary"]), candidate_room.end.y):
				continue
			var candidate_boundary := float(candidate_edge["boundary"])
			var candidate_centre_distance := absf((float(candidate_edge["start"]) + float(candidate_edge["end"])) * 0.5)
			if candidate_boundary > southmost_boundary + 0.02 or (
				absf(candidate_boundary - southmost_boundary) <= 0.02
				and candidate_centre_distance < centre_distance
			):
				southmost_boundary = candidate_boundary
				centre_distance = candidate_centre_distance
				south_entry_edge_index = edge_index

	for edge_index in range(room_edges.size()):
		if paired_edges.has(edge_index):
			continue
		var edge: Dictionary = room_edges[edge_index]
		var horizontal := bool(edge["horizontal"])
		var boundary := float(edge["boundary"])
		var touches_exterior := (
			(horizontal and (absf(boundary + half_depth) <= 0.03 or absf(boundary - half_depth) <= 0.03))
			or (not horizontal and (absf(boundary + half_width) <= 0.03 or absf(boundary - half_width) <= 0.03))
		)
		if touches_exterior:
			continue
		var edge_start := float(edge["start"])
		var edge_end := float(edge["end"])
		var point_a := Vector2(edge_start, boundary) if horizontal else Vector2(boundary, edge_start)
		var point_b := Vector2(edge_end, boundary) if horizontal else Vector2(boundary, edge_end)
		if edge_index == south_entry_edge_index or _edge_touches_corridor(edge, corridor_rectangles):
			_add_wall_with_doorway(parent, point_a, point_b, floor_y, DOOR_WIDTH_METRES, PARTITION_THICKNESS_METRES)
		else:
			_add_full_wall(parent, point_a, point_b, floor_y, PARTITION_THICKNESS_METRES)


func _edge_touches_corridor(edge: Dictionary, corridor_rectangles: Array) -> bool:
	var horizontal := bool(edge["horizontal"])
	var boundary := float(edge["boundary"])
	var edge_start := float(edge["start"])
	var edge_end := float(edge["end"])
	var tolerance := PARTITION_THICKNESS_METRES + 0.025
	for corridor_value in corridor_rectangles:
		var corridor: Rect2 = corridor_value
		var overlap: float
		var touches_lane: bool
		if horizontal:
			overlap = minf(edge_end, corridor.end.x) - maxf(edge_start, corridor.position.x)
			touches_lane = absf(boundary - corridor.position.y) <= tolerance or absf(boundary - corridor.end.y) <= tolerance
		else:
			overlap = minf(edge_end, corridor.end.y) - maxf(edge_start, corridor.position.y)
			touches_lane = absf(boundary - corridor.position.x) <= tolerance or absf(boundary - corridor.end.x) <= tolerance
		if touches_lane and overlap > 0.2:
			return true
	return false


func _add_full_wall(
	parent: Node3D,
	start_point: Vector2,
	end_point: Vector2,
	floor_y: float,
	thickness: float
) -> void:
	if start_point.distance_to(end_point) <= 0.08:
		return
	_add_wall_piece(parent, start_point, end_point, floor_y, WALL_HEIGHT_METRES, thickness)


func _add_wall_with_doorway(
	parent: Node3D,
	start_point: Vector2,
	end_point: Vector2,
	floor_y: float,
	requested_gap: float,
	thickness: float
) -> void:
	var total_length := start_point.distance_to(end_point)
	if total_length <= 0.08:
		return
	var gap := minf(requested_gap, total_length * 0.42)
	var side_length := (total_length - gap) * 0.5
	var direction := (end_point - start_point).normalized()
	if side_length > 0.06:
		var left_end := start_point + direction * side_length
		var right_start := end_point - direction * side_length
		_add_wall_piece(parent, start_point, left_end, floor_y, WALL_HEIGHT_METRES, thickness)
		_add_wall_piece(parent, right_start, end_point, floor_y, WALL_HEIGHT_METRES, thickness)
	if WALL_HEIGHT_METRES - DOOR_HEIGHT_METRES > 0.05:
		var opening_start := start_point + direction * side_length
		var opening_end := end_point - direction * side_length
		_add_wall_piece(parent, opening_start, opening_end, floor_y + DOOR_HEIGHT_METRES, WALL_HEIGHT_METRES - DOOR_HEIGHT_METRES, thickness)


func _add_wall_piece(
	parent: Node3D,
	start_point: Vector2,
	end_point: Vector2,
	bottom_y: float,
	height: float,
	thickness: float
) -> void:
	var length := start_point.distance_to(end_point)
	if length <= 0.05 or height <= 0.05:
		return
	var segment := WALL_SEGMENT_SCENE.instantiate() as Node3D
	if segment == null:
		push_error("[BuildingShell] Could not instance an authored wall segment.")
		return
	segment.position = Vector3(
		(start_point.x + end_point.x) * 0.5,
		bottom_y,
		(start_point.y + end_point.y) * 0.5
	)
	var direction := end_point - start_point
	segment.rotation.y = atan2(-direction.y, direction.x)
	segment.scale = Vector3(
		length,
		height / WALL_HEIGHT_METRES,
		thickness / WALL_THICKNESS_METRES
	)
	parent.add_child(segment)


func _set_wall_collision_enabled(wall_container: Node3D, enabled: bool) -> void:
	for wall_segment in wall_container.get_children():
		var collision_shape := wall_segment.get_node_or_null("WallCollisionBody/WallCollisionShape") as CollisionShape3D
		if collision_shape != null:
			collision_shape.set_deferred("disabled", not enabled or not wall_segment.visible)


func get_dimensions() -> Vector2:
	return Vector2(
		float(get_meta("building_width_metres", 0.0)),
		float(get_meta("building_depth_metres", 0.0))
	)


func get_building_shape() -> String:
	return str(get_meta("building_shape", "SQUARED"))


func get_room_count() -> int:
	return int(get_meta("rooms_per_floor", 0))
