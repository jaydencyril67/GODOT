extends Node3D

const MINIMUM_FOOTPRINT_METRES := 5.0
const WALL_HEIGHT_METRES := 3.6
const WALL_THICKNESS_METRES := 0.24
const PARTITION_THICKNESS_METRES := 0.12
const DOOR_WIDTH_METRES := 1.5
const DOOR_HEIGHT_METRES := 2.1
const DOOR_EDGE_CLEARANCE_METRES := 0.4
const WINDOW_OPENING_WIDTH_METRES := 2.0
const WINDOW_OPENING_HEIGHT_METRES := 2.0
const WINDOW_SILL_HEIGHT_METRES := 1.0
const WINDOW_EDGE_CLEARANCE_METRES := 0.4
const WINDOW_DOOR_CLEARANCE_METRES := 0.24
const BUILDING_SHAPES: Array[String] = ["SQUARED", "CIRCULAR"]
const CIRCULAR_WALL_SEGMENT_COUNT := 64
const CIRCULAR_ENTRANCE_FIRST_SEGMENT := 11
const CIRCULAR_ENTRANCE_LAST_SEGMENT := 20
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

	# Keep an untouched wall source for every upper storey. Ground-floor doors
	# and windows must never become inherited holes in the next storey's shell.
	var wall_source: Node3D = _squared_walls if selected_shape == "SQUARED" else _circular_wall_segments
	var upper_storey_wall_template := wall_source.duplicate() as Node3D
	if upper_storey_wall_template == null:
		push_error("[BuildingShell] Could not create the clean upper-storey wall template.")
		return false

	_build_ground_floor_entrance(width_metres, depth_metres, selected_shape, room_plan)
	for floor_index in range(1, clampi(floor_count, 1, 30)):
		_build_upper_storey_exterior(
			upper_storey_wall_template,
			width_metres,
			depth_metres,
			selected_shape,
			float(floor_index) * WALL_HEIGHT_METRES,
			room_plan
		)
	upper_storey_wall_template.free()
	_build_floor_plans(width_metres, depth_metres, selected_shape, room_plan, clampi(floor_count, 1, 30))

	# Apply collision state only after doorway and window cuts have hidden their
	# source wall segments. This final deferred sync must win over no earlier
	# "visible wall" updates, so invisible source walls remain non-collidable.
	_set_wall_collision_enabled(_squared_walls, selected_shape == "SQUARED")
	_set_wall_collision_enabled(_circular_wall_segments, selected_shape == "CIRCULAR")

	set_meta("building_width_metres", width_metres)
	set_meta("building_depth_metres", depth_metres)
	set_meta("building_shape", selected_shape)
	set_meta("wall_height_metres", WALL_HEIGHT_METRES)
	set_meta("wall_thickness_metres", WALL_THICKNESS_METRES)
	set_meta("door_opening_width_metres", DOOR_WIDTH_METRES)
	set_meta("window_opening_width_metres", WINDOW_OPENING_WIDTH_METRES)
	set_meta("window_opening_height_metres", WINDOW_OPENING_HEIGHT_METRES)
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
	_generated_exterior_details.set_meta("window_opening_geometry_count", 0)
	_generated_exterior_details.set_meta("window_opening_dimensions_metres", [])
	_generated_exterior_details.set_meta("door_opening_widths_metres", [])
	for wall in _squared_walls.get_children():
		wall.visible = true
		wall.set_meta("opening_replacement_piece_count", 0)
		var wall_collision := wall.get_node_or_null("WallCollisionBody/WallCollisionShape") as CollisionShape3D
		if wall_collision != null:
			wall_collision.disabled = false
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

	_circular_wall_segments.set_meta("circular_window_segment_indices", [])
	_circular_wall_segments.set_meta("circular_exterior_windows_generated", 0)
	_circular_wall_segments.set_meta("circular_entrance_replacement_piece_count", 0)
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
func _build_ground_floor_entrance(width_metres: float, depth_metres: float, selected_shape: String, room_plan: Dictionary) -> void:
	if selected_shape == "SQUARED":
		_build_squared_exterior_storey(_squared_walls, width_metres, depth_metres, 0.0, room_plan, true)
		return

	var entrance_segment_indices: Array[int] = []
	for segment_index in range(CIRCULAR_ENTRANCE_FIRST_SEGMENT, CIRCULAR_ENTRANCE_LAST_SEGMENT + 1):
		var entrance_segment := _circular_wall_segments.get_child(segment_index) as Node3D
		if entrance_segment == null:
			continue
		entrance_segment_indices.append(segment_index)
		entrance_segment.visible = true
		var entrance_collision := entrance_segment.get_node_or_null("WallCollisionBody/WallCollisionShape") as CollisionShape3D
		if entrance_collision != null:
			entrance_collision.set_deferred("disabled", false)

	var radius_x := width_metres * 0.5 - WALL_THICKNESS_METRES * 0.5
	var radius_z := depth_metres * 0.5 - WALL_THICKNESS_METRES * 0.5
	var start_angle := TAU * float(CIRCULAR_ENTRANCE_FIRST_SEGMENT) / float(CIRCULAR_WALL_SEGMENT_COUNT)
	var end_angle := TAU * float(CIRCULAR_ENTRANCE_LAST_SEGMENT + 1) / float(CIRCULAR_WALL_SEGMENT_COUNT)
	var start_point := Vector2(radius_x * cos(start_angle), radius_z * sin(start_angle))
	var end_point := Vector2(radius_x * cos(end_angle), radius_z * sin(end_angle))
	var replacement_start_count := _generated_exterior_details.get_child_count()
	_add_wall_with_doorway(_generated_exterior_details, start_point, end_point, 0.0, DOOR_WIDTH_METRES, WALL_THICKNESS_METRES)
	var replacement_piece_count := _generated_exterior_details.get_child_count() - replacement_start_count
	_circular_wall_segments.set_meta("circular_entrance_replacement_piece_count", replacement_piece_count)

	# If an entrance replacement cannot be built, keep the original perimeter
	# segments visible rather than leaving an unprotected opening in the shell.
	if replacement_piece_count > 0:
		for segment_index in entrance_segment_indices:
			var entrance_segment := _circular_wall_segments.get_child(segment_index) as Node3D
			entrance_segment.visible = false
			var entrance_collision := entrance_segment.get_node_or_null("WallCollisionBody/WallCollisionShape") as CollisionShape3D
			if entrance_collision != null:
				entrance_collision.set_deferred("disabled", true)

	_build_circular_exterior_windows(_circular_wall_segments, width_metres, depth_metres, 0.0, room_plan)
func _build_upper_storey_exterior(
	source_template: Node3D,
	width_metres: float,
	depth_metres: float,
	selected_shape: String,
	floor_y: float,
	room_plan: Dictionary
) -> void:
	var upper_walls := source_template.duplicate() as Node3D
	if upper_walls == null:
		push_error("[BuildingShell] Could not duplicate the clean upper-storey wall template.")
		return
	upper_walls.name = "ExteriorWalls_Storey_%02d" % int(round(floor_y / WALL_HEIGHT_METRES) + 1)
	upper_walls.position.y = floor_y
	upper_walls.visible = true
	_generated_exterior_walls.add_child(upper_walls)

	if selected_shape == "SQUARED":
		_build_squared_exterior_storey(upper_walls, width_metres, depth_metres, floor_y, room_plan, true)
	else:
		var entrance_segment_indices: Array[int] = []
		for segment_index in range(CIRCULAR_ENTRANCE_FIRST_SEGMENT, CIRCULAR_ENTRANCE_LAST_SEGMENT + 1):
			var entrance_segment := upper_walls.get_child(segment_index) as Node3D
			if entrance_segment == null:
				continue
			entrance_segment_indices.append(segment_index)
			entrance_segment.visible = true
			var entrance_collision := entrance_segment.get_node_or_null("WallCollisionBody/WallCollisionShape") as CollisionShape3D
			if entrance_collision != null:
				entrance_collision.set_deferred("disabled", false)

		var radius_x := width_metres * 0.5 - WALL_THICKNESS_METRES * 0.5
		var radius_z := depth_metres * 0.5 - WALL_THICKNESS_METRES * 0.5
		var start_angle := TAU * float(CIRCULAR_ENTRANCE_FIRST_SEGMENT) / float(CIRCULAR_WALL_SEGMENT_COUNT)
		var end_angle := TAU * float(CIRCULAR_ENTRANCE_LAST_SEGMENT + 1) / float(CIRCULAR_WALL_SEGMENT_COUNT)
		var start_point := Vector2(radius_x * cos(start_angle), radius_z * sin(start_angle))
		var end_point := Vector2(radius_x * cos(end_angle), radius_z * sin(end_angle))
		var replacement_start_count := _generated_exterior_details.get_child_count()
		_add_wall_with_doorway(
			_generated_exterior_details,
			start_point,
			end_point,
			floor_y,
			DOOR_WIDTH_METRES,
			WALL_THICKNESS_METRES
		)
		var replacement_piece_count := _generated_exterior_details.get_child_count() - replacement_start_count
		upper_walls.set_meta("circular_entrance_replacement_piece_count", replacement_piece_count)
		if replacement_piece_count > 0:
			for segment_index in entrance_segment_indices:
				var entrance_segment := upper_walls.get_child(segment_index) as Node3D
				entrance_segment.visible = false
				var entrance_collision := entrance_segment.get_node_or_null("WallCollisionBody/WallCollisionShape") as CollisionShape3D
				if entrance_collision != null:
					entrance_collision.set_deferred("disabled", true)

		_build_circular_exterior_windows(upper_walls, width_metres, depth_metres, floor_y, room_plan)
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
			0.0,
			str(room_plan.get("layout_type", "NO CORRIDOR")),
			room_plan.get("corridors", []),
			selected_shape
		)


func _build_room_partitions(
	parent: Node3D,
	room_rectangles: Array,
	interior_width: float,
	interior_depth: float,
	floor_y: float,
	layout_type: String,
	corridor_rectangles: Array,
	building_shape: String
) -> void:
	var half_width := interior_width * 0.5
	var half_depth := interior_depth * 0.5
	var normalized_layout := layout_type.strip_edges().to_upper()
	var room_edges: Array[Dictionary] = _build_room_edges(room_rectangles)
	var selected_window_edges: Dictionary = {}
	if building_shape != "CIRCULAR":
		selected_window_edges = _select_room_window_edges(room_edges, half_width, half_depth)
	var room_window_counts: Array[int] = []
	var room_access_doors_per_room: Array[int] = []
	for _room_index in range(room_rectangles.size()):
		room_window_counts.append(1)
		room_access_doors_per_room.append(0)
	parent.set_meta("window_opening_count", room_window_counts.size())
	parent.set_meta("window_opening_geometry_count", 0)
	parent.set_meta("window_opening_dimensions_metres", [])
	parent.set_meta("door_opening_widths_metres", [])
	parent.set_meta("window_opening_width_metres", WINDOW_OPENING_WIDTH_METRES)
	parent.set_meta("window_opening_height_metres", WINDOW_OPENING_HEIGHT_METRES)
	parent.set_meta("window_sill_height_metres", WINDOW_SILL_HEIGHT_METRES)
	parent.set_meta("room_window_openings_per_room", room_window_counts)
	parent.set_meta("room_access_doors_per_room", room_access_doors_per_room)
	parent.set_meta("room_access_doors_complete", false)
	parent.set_meta("circular_partition_edge_count", 0)
	parent.set_meta("circular_partition_boundary_connection_count", 0)

	# Every room must remain reachable. Corridor-facing walls receive their
	# own openings below; shared room partitions also receive connecting doors
	# so rooms in a deeper grid row are not sealed off from the corridor.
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
			if building_shape == "CIRCULAR":
				var clipped_points := _clip_partition_edge_to_circular_shell(parent, point_a, point_b, half_width, half_depth)
				if clipped_points.size() != 2:
					continue
				point_a = clipped_points[0]
				point_b = clipped_points[1]
			var has_window := selected_window_edges.has(first_index) or selected_window_edges.has(second_index)
			var has_doorway := true
			_add_partition_wall_openings(parent, point_a, point_b, floor_y, PARTITION_THICKNESS_METRES, has_doorway, has_window)
			room_access_doors_per_room[int(first_edge["room"])] += 1
			room_access_doors_per_room[int(second_edge["room"])] += 1
			paired_edges[first_index] = true
			paired_edges[second_index] = true

	# A compact No Corridor circular floor needs one doorway to connect its
	# inward room group to the exterior entrance arc.
	var south_entry_edge_index := -1
	var south_entry_room_index := -1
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
				south_entry_room_index = int(candidate_edge["room"])

	# The exterior entry serves the room directly behind the south-facing
	# door, so even a one-room No Corridor plan has a counted access point.
	if south_entry_room_index >= 0:
		room_access_doors_per_room[south_entry_room_index] += 1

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
		if building_shape == "CIRCULAR":
			var clipped_points := _clip_partition_edge_to_circular_shell(parent, point_a, point_b, half_width, half_depth)
			if clipped_points.size() != 2:
				continue
			point_a = clipped_points[0]
			point_b = clipped_points[1]
		var has_window := selected_window_edges.has(edge_index)
		var has_doorway := edge_index == south_entry_edge_index or _edge_touches_corridor(edge, corridor_rectangles)
		if has_window or has_doorway:
			_add_partition_wall_openings(parent, point_a, point_b, floor_y, PARTITION_THICKNESS_METRES, has_doorway, has_window)
			if has_doorway:
				room_access_doors_per_room[int(edge["room"])] += 1
		else:
			_add_full_wall(parent, point_a, point_b, floor_y, PARTITION_THICKNESS_METRES)




	var doors_complete := room_access_doors_per_room.size() == room_rectangles.size()
	var room_access_door_association_count := 0
	for door_count in room_access_doors_per_room:
		doors_complete = doors_complete and door_count > 0
		room_access_door_association_count += door_count
	parent.set_meta("room_access_doors_per_room", room_access_doors_per_room)
	parent.set_meta("room_access_doors_complete", doors_complete)
	parent.set_meta("room_access_door_association_count", room_access_door_association_count)


func _clip_partition_edge_to_circular_shell(
	parent: Node3D,
	start_point: Vector2,
	end_point: Vector2,
	half_width: float,
	half_depth: float
) -> Array[Vector2]:
	if half_width <= 0.0 or half_depth <= 0.0:
		return []
	var clipped_start := start_point
	var clipped_end := end_point
	var boundary_connections := 0

	if absf(start_point.x - end_point.x) <= 0.001:
		var normalized_x := start_point.x / half_width
		var vertical_remaining := 1.0 - normalized_x * normalized_x
		if vertical_remaining < 0.0:
			return []
		var z_extent := half_depth * sqrt(maxf(0.0, vertical_remaining))
		var vertical_lower := maxf(minf(start_point.y, end_point.y), -z_extent)
		var vertical_upper := minf(maxf(start_point.y, end_point.y), z_extent)
		if vertical_upper - vertical_lower <= 0.08:
			return []
		if start_point.y <= end_point.y:
			clipped_start = Vector2(start_point.x, vertical_lower)
			clipped_end = Vector2(start_point.x, vertical_upper)
		else:
			clipped_start = Vector2(start_point.x, vertical_upper)
			clipped_end = Vector2(start_point.x, vertical_lower)
	else:
		if absf(start_point.y - end_point.y) > 0.001:
			return []
		var normalized_z := start_point.y / half_depth
		var horizontal_remaining := 1.0 - normalized_z * normalized_z
		if horizontal_remaining < 0.0:
			return []
		var x_extent := half_width * sqrt(maxf(0.0, horizontal_remaining))
		var horizontal_lower := maxf(minf(start_point.x, end_point.x), -x_extent)
		var horizontal_upper := minf(maxf(start_point.x, end_point.x), x_extent)
		if horizontal_upper - horizontal_lower <= 0.08:
			return []
		if start_point.x <= end_point.x:
			clipped_start = Vector2(horizontal_lower, start_point.y)
			clipped_end = Vector2(horizontal_upper, start_point.y)
		else:
			clipped_start = Vector2(horizontal_upper, start_point.y)
			clipped_end = Vector2(horizontal_lower, start_point.y)

	var start_radius_squared := pow(clipped_start.x / half_width, 2.0) + pow(clipped_start.y / half_depth, 2.0)
	var end_radius_squared := pow(clipped_end.x / half_width, 2.0) + pow(clipped_end.y / half_depth, 2.0)
	if clipped_start.distance_to(start_point) > 0.04 or start_radius_squared >= 0.985:
		boundary_connections += 1
	if clipped_end.distance_to(end_point) > 0.04 or end_radius_squared >= 0.985:
		boundary_connections += 1
	if boundary_connections > 0:
		parent.set_meta(
			"circular_partition_edge_count",
			int(parent.get_meta("circular_partition_edge_count", 0)) + 1
		)
		parent.set_meta(
			"circular_partition_boundary_connection_count",
			int(parent.get_meta("circular_partition_boundary_connection_count", 0)) + boundary_connections
		)
	return [clipped_start, clipped_end]


func _build_room_edges(room_rectangles: Array) -> Array[Dictionary]:
	var room_edges: Array[Dictionary] = []
	for room_index in range(room_rectangles.size()):
		var room: Rect2 = room_rectangles[room_index]
		room_edges.append({"room": room_index, "horizontal": true, "boundary": room.position.y, "start": room.position.x, "end": room.end.x})
		room_edges.append({"room": room_index, "horizontal": true, "boundary": room.end.y, "start": room.position.x, "end": room.end.x})
		room_edges.append({"room": room_index, "horizontal": false, "boundary": room.position.x, "start": room.position.y, "end": room.end.y})
		room_edges.append({"room": room_index, "horizontal": false, "boundary": room.end.x, "start": room.position.y, "end": room.end.y})
	return room_edges


func _select_room_window_edges(room_edges: Array[Dictionary], half_width: float, half_depth: float) -> Dictionary:
	var best_edge_by_room: Dictionary = {}
	var best_score_by_room: Dictionary = {}
	for edge_index in range(room_edges.size()):
		var edge: Dictionary = room_edges[edge_index]
		var room_index := int(edge["room"])
		var edge_length := float(edge["end"]) - float(edge["start"])
		var exterior_side := _exterior_side_for_edge(edge, half_width, half_depth)
		var score := 100.0 if exterior_side.is_empty() else (200.0 if exterior_side != "SOUTH" else 10.0)
		score += edge_length * 0.01
		if not best_edge_by_room.has(room_index) or score > float(best_score_by_room[room_index]):
			best_edge_by_room[room_index] = edge_index
			best_score_by_room[room_index] = score
	var selected: Dictionary = {}
	for room_index in best_edge_by_room:
		selected[int(best_edge_by_room[room_index])] = true
	return selected


func _exterior_side_for_edge(edge: Dictionary, half_width: float, half_depth: float) -> String:
	var boundary := float(edge["boundary"])
	if bool(edge["horizontal"]):
		if absf(boundary + half_depth) <= 0.03:
			return "NORTH"
		if absf(boundary - half_depth) <= 0.03:
			return "SOUTH"
	else:
		if absf(boundary + half_width) <= 0.03:
			return "WEST"
		if absf(boundary - half_width) <= 0.03:
			return "EAST"
	return ""


func _square_window_dimension(wall_length: float, reserved_width: float = 0.0, clearance: float = WINDOW_EDGE_CLEARANCE_METRES) -> float:
	var available_width := maxf(0.0, wall_length - reserved_width - clearance)
	var available_height := maxf(0.0, WALL_HEIGHT_METRES - WINDOW_SILL_HEIGHT_METRES)
	return minf(
		minf(WINDOW_OPENING_WIDTH_METRES, WINDOW_OPENING_HEIGHT_METRES),
		minf(available_width, available_height)
	)


func _exterior_window_openings(
	room_rectangles: Array,
	interior_width: float,
	interior_depth: float,
	building_width: float,
	building_depth: float,
	side: String
) -> Array[Dictionary]:
	var room_edges := _build_room_edges(room_rectangles)
	var selected_edges := _select_room_window_edges(room_edges, interior_width * 0.5, interior_depth * 0.5)
	var openings: Array[Dictionary] = []
	for edge_index in selected_edges:
		var edge: Dictionary = room_edges[int(edge_index)]
		if _exterior_side_for_edge(edge, interior_width * 0.5, interior_depth * 0.5) != side:
			continue
		var edge_centre := (float(edge["start"]) + float(edge["end"])) * 0.5
		var edge_length := float(edge["end"]) - float(edge["start"])
		var offset := edge_centre + building_width * 0.5 if side == "NORTH" or side == "SOUTH" else edge_centre + building_depth * 0.5 - WALL_THICKNESS_METRES
		var opening_size := _square_window_dimension(edge_length)
		if opening_size < 0.2:
			continue
		openings.append({
			"offset": offset,
			"width": opening_size,
			"bottom": WINDOW_SILL_HEIGHT_METRES,
			"height": opening_size
		})
	return openings


func _build_squared_exterior_storey(
	source_walls: Node3D,
	width_metres: float,
	depth_metres: float,
	floor_y: float,
	room_plan: Dictionary,
	include_entry_door: bool
) -> void:
	var interior_width := width_metres - WALL_THICKNESS_METRES * 2.0
	var interior_depth := depth_metres - WALL_THICKNESS_METRES * 2.0
	var side_names: Array[String] = ["NORTH", "SOUTH", "EAST", "WEST"]
	for side in side_names:
		var wall_node_name := str(side).capitalize() + "Wall"
		var source_wall := source_walls.get_node_or_null(wall_node_name) as Node3D
		if source_wall == null:
			continue
		source_wall.set_meta("opening_replacement_piece_count", 0)
		var start_point := Vector2.ZERO
		var end_point := Vector2.ZERO
		match side:
			"NORTH":
				var z := -(depth_metres * 0.5 - WALL_THICKNESS_METRES * 0.5)
				start_point = Vector2(-width_metres * 0.5, z)
				end_point = Vector2(width_metres * 0.5, z)
			"SOUTH":
				var z := depth_metres * 0.5 - WALL_THICKNESS_METRES * 0.5
				start_point = Vector2(-width_metres * 0.5, z)
				end_point = Vector2(width_metres * 0.5, z)
			"EAST":
				var x := width_metres * 0.5 - WALL_THICKNESS_METRES * 0.5
				start_point = Vector2(x, -depth_metres * 0.5 + WALL_THICKNESS_METRES)
				end_point = Vector2(x, depth_metres * 0.5 - WALL_THICKNESS_METRES)
			"WEST":
				var x := -(width_metres * 0.5 - WALL_THICKNESS_METRES * 0.5)
				start_point = Vector2(x, -depth_metres * 0.5 + WALL_THICKNESS_METRES)
				end_point = Vector2(x, depth_metres * 0.5 - WALL_THICKNESS_METRES)
		var window_openings := _exterior_window_openings(
			room_plan.get("rooms", []),
			interior_width,
			interior_depth,
			width_metres,
			depth_metres,
			str(side)
		)
		var needs_entry_door: bool = include_entry_door and side == "SOUTH"
		if window_openings.is_empty() and not needs_entry_door:
			continue

		var openings := window_openings.duplicate()
		if needs_entry_door:
			openings.append({
				"offset": start_point.distance_to(end_point) * 0.5,
				"width": DOOR_WIDTH_METRES,
				"bottom": 0.0,
				"height": DOOR_HEIGHT_METRES
			})
		var replacement_start_count := _generated_exterior_details.get_child_count()
		_add_wall_with_openings(_generated_exterior_details, start_point, end_point, floor_y, WALL_THICKNESS_METRES, openings)
		var replacement_piece_count := _generated_exterior_details.get_child_count() - replacement_start_count
		source_wall.set_meta("opening_replacement_piece_count", replacement_piece_count)
		if replacement_piece_count <= 0:
			# Leave the authored wall intact when an opening replacement fails.
			source_wall.visible = true
			var source_collision := source_wall.get_node_or_null("WallCollisionBody/WallCollisionShape") as CollisionShape3D
			if source_collision != null:
				source_collision.set_deferred("disabled", false)
			continue

		source_wall.visible = false
		var source_collision := source_wall.get_node_or_null("WallCollisionBody/WallCollisionShape") as CollisionShape3D
		if source_collision != null:
			source_collision.set_deferred("disabled", true)
func _build_circular_exterior_windows(
	source_walls: Node3D,
	width_metres: float,
	depth_metres: float,
	floor_y: float,
	room_plan: Dictionary
) -> int:
	var rooms: Array = room_plan.get("rooms", [])
	var replaced_segment_indices: Array[int] = []
	if rooms.is_empty():
		source_walls.set_meta("circular_window_segment_indices", replaced_segment_indices)
		source_walls.set_meta("circular_exterior_windows_generated", 0)
		return 0
	var radius_x := width_metres * 0.5 - WALL_THICKNESS_METRES * 0.5
	var radius_z := depth_metres * 0.5 - WALL_THICKNESS_METRES * 0.5
	if radius_x <= 0.1 or radius_z <= 0.1:
		source_walls.set_meta("circular_window_segment_indices", replaced_segment_indices)
		source_walls.set_meta("circular_exterior_windows_generated", 0)
		return 0

	# Reserve the entrance first. A candidate window span must also be long
	# enough to build its replacement before any original shell segment is cut.
	var reserved_segments: Dictionary = {}
	for entrance_index in range(CIRCULAR_ENTRANCE_FIRST_SEGMENT, CIRCULAR_ENTRANCE_LAST_SEGMENT + 1):
		reserved_segments[entrance_index] = true
	var available_segments := CIRCULAR_WALL_SEGMENT_COUNT - (CIRCULAR_ENTRANCE_LAST_SEGMENT - CIRCULAR_ENTRANCE_FIRST_SEGMENT + 1)
	var maximum_segments_per_room := maxi(1, int(floor(float(available_segments) / float(rooms.size()))))
	var minimum_radius := minf(radius_x, radius_z)
	var target_wall_length := WINDOW_OPENING_WIDTH_METRES + WINDOW_EDGE_CLEARANCE_METRES
	var target_ratio := clampf(target_wall_length / (2.0 * minimum_radius), 0.0, 0.999)
	var required_window_angle := 2.0 * asin(target_ratio)
	var required_segment_span := maxi(1, ceili(required_window_angle / TAU * float(CIRCULAR_WALL_SEGMENT_COUNT)))
	var segment_span := mini(maximum_segments_per_room, required_segment_span)
	var generated_windows := 0

	for room_value in rooms:
		var room: Rect2 = room_value
		var room_centre := room.get_center()
		var target_angle := atan2(room_centre.y / radius_z, room_centre.x / radius_x)
		var best_start_index := -1
		var best_angle_delta := INF
		for candidate_start in range(CIRCULAR_WALL_SEGMENT_COUNT):
			var candidate_valid := true
			for segment_offset in range(segment_span):
				var candidate_segment := (candidate_start + segment_offset) % CIRCULAR_WALL_SEGMENT_COUNT
				if reserved_segments.has(candidate_segment):
					candidate_valid = false
					break
			if not candidate_valid:
				continue

			# Ellipse segment lengths vary substantially on stretched footprints.
			# Check the real chord length at this location instead of assuming
			# the shortest radius can represent every candidate window span.
			var candidate_start_angle := TAU * float(candidate_start) / float(CIRCULAR_WALL_SEGMENT_COUNT)
			var candidate_end_angle := TAU * (float(candidate_start) + float(segment_span)) / float(CIRCULAR_WALL_SEGMENT_COUNT)
			var candidate_start_point := Vector2(radius_x * cos(candidate_start_angle), radius_z * sin(candidate_start_angle))
			var candidate_end_point := Vector2(radius_x * cos(candidate_end_angle), radius_z * sin(candidate_end_angle))
			var candidate_wall_length := candidate_start_point.distance_to(candidate_end_point)
			if _square_window_dimension(candidate_wall_length) < 0.2:
				continue

			var candidate_centre_angle := TAU * (float(candidate_start) + float(segment_span) * 0.5) / float(CIRCULAR_WALL_SEGMENT_COUNT)
			var angle_delta := absf(wrapf(candidate_centre_angle - target_angle, -PI, PI))
			if angle_delta < best_angle_delta:
				best_angle_delta = angle_delta
				best_start_index = candidate_start

		# No viable span is better than cutting a hole. Keep the perimeter
		# segments solid when this room cannot receive a window on the shell.
		if best_start_index < 0:
			continue

		var selected_segment_indices: Array[int] = []
		var selected_segments_valid := true
		for segment_offset in range(segment_span):
			var selected_segment_index := (best_start_index + segment_offset) % CIRCULAR_WALL_SEGMENT_COUNT
			var selected_segment := source_walls.get_child(selected_segment_index) as Node3D
			if selected_segment == null:
				selected_segments_valid = false
				break
			selected_segment_indices.append(selected_segment_index)
		if not selected_segments_valid:
			continue

		var start_angle := TAU * float(best_start_index) / float(CIRCULAR_WALL_SEGMENT_COUNT)
		var end_angle := TAU * (float(best_start_index) + float(segment_span)) / float(CIRCULAR_WALL_SEGMENT_COUNT)
		var start_point := Vector2(radius_x * cos(start_angle), radius_z * sin(start_angle))
		var end_point := Vector2(radius_x * cos(end_angle), radius_z * sin(end_angle))
		var wall_length := start_point.distance_to(end_point)
		var opening_size := _square_window_dimension(wall_length)
		if opening_size < 0.2:
			continue
		var openings: Array[Dictionary] = [{
			"offset": wall_length * 0.5,
			"width": opening_size,
			"bottom": WINDOW_SILL_HEIGHT_METRES,
			"height": opening_size
		}]

		var replacement_start_count := _generated_exterior_details.get_child_count()
		_add_wall_with_openings(
			_generated_exterior_details,
			start_point,
			end_point,
			floor_y,
			WALL_THICKNESS_METRES,
			openings
		)
		var replacement_piece_count := _generated_exterior_details.get_child_count() - replacement_start_count
		if replacement_piece_count <= 0:
			continue

		# Commit the cut only after the window's complete solid replacement is
		# present in the scene, so every hidden source segment has coverage.
		for selected_segment_index in selected_segment_indices:
			reserved_segments[selected_segment_index] = true
			var selected_segment := source_walls.get_child(selected_segment_index) as Node3D
			selected_segment.visible = false
			var selected_collision := selected_segment.get_node_or_null("WallCollisionBody/WallCollisionShape") as CollisionShape3D
			if selected_collision != null:
				selected_collision.set_deferred("disabled", true)
			replaced_segment_indices.append(selected_segment_index)

		generated_windows += 1

	source_walls.set_meta("circular_window_segment_indices", replaced_segment_indices)
	source_walls.set_meta("circular_exterior_windows_generated", generated_windows)
	return generated_windows
func _add_partition_wall_openings(
	parent: Node3D,
	start_point: Vector2,
	end_point: Vector2,
	floor_y: float,
	thickness: float,
	include_doorway: bool,
	include_window: bool
) -> void:
	var total_length := start_point.distance_to(end_point)
	if total_length <= 0.08:
		return
	var openings: Array[Dictionary] = []
	var door_width := 0.0
	if include_doorway:
		door_width = minf(DOOR_WIDTH_METRES, maxf(0.8, total_length - DOOR_EDGE_CLEARANCE_METRES * 2.0))
		var door_offset := total_length - door_width * 0.5 - 0.02
		openings.append({
			"offset": door_offset,
			"width": door_width,
			"bottom": 0.0,
			"height": DOOR_HEIGHT_METRES
		})
	if include_window:
		var window_size := _square_window_dimension(
			total_length,
			door_width,
			WINDOW_DOOR_CLEARANCE_METRES if include_doorway else WINDOW_EDGE_CLEARANCE_METRES
		)
		if window_size >= 0.2:
			var window_offset := window_size * 0.5 + 0.02 if include_doorway else total_length * 0.5
			openings.append({
				"offset": window_offset,
				"width": window_size,
				"bottom": WINDOW_SILL_HEIGHT_METRES,
				"height": window_size
			})
	_add_wall_with_openings(parent, start_point, end_point, floor_y, thickness, openings)


func _add_wall_with_openings(
	parent: Node3D,
	start_point: Vector2,
	end_point: Vector2,
	floor_y: float,
	thickness: float,
	openings: Array[Dictionary]
) -> void:
	var total_length := start_point.distance_to(end_point)
	if total_length <= 0.08:
		return
	var direction := (end_point - start_point).normalized()
	var valid_openings: Array[Dictionary] = []
	var valid_window_count := 0
	var window_dimensions: Array = parent.get_meta("window_opening_dimensions_metres", [])
	var door_widths: Array = parent.get_meta("door_opening_widths_metres", [])
	var breakpoints: Array[float] = [0.0, total_length]
	for opening in openings:
		var opening_width := minf(float(opening.get("width", 0.0)), total_length)
		var opening_centre := clampf(float(opening.get("offset", total_length * 0.5)), 0.0, total_length)
		var opening_start := clampf(opening_centre - opening_width * 0.5, 0.0, total_length)
		var opening_end := clampf(opening_centre + opening_width * 0.5, 0.0, total_length)
		var opening_bottom := clampf(float(opening.get("bottom", 0.0)), 0.0, WALL_HEIGHT_METRES)
		var opening_top := clampf(opening_bottom + float(opening.get("height", 0.0)), 0.0, WALL_HEIGHT_METRES)
		if opening_end - opening_start < 0.12 or opening_top - opening_bottom < 0.12:
			continue
		valid_openings.append({
			"start": opening_start,
			"end": opening_end,
			"bottom": opening_bottom,
			"top": opening_top
		})
		var actual_opening_width := opening_end - opening_start
		var actual_opening_height := opening_top - opening_bottom
		if opening_bottom >= WINDOW_SILL_HEIGHT_METRES - 0.001:
			valid_window_count += 1
			window_dimensions.append(Vector2(actual_opening_width, actual_opening_height))
		else:
			door_widths.append(actual_opening_width)
		breakpoints.append(opening_start)
		breakpoints.append(opening_end)
	if valid_window_count > 0:
		var existing_window_count := int(parent.get_meta("window_opening_geometry_count", 0))
		parent.set_meta("window_opening_geometry_count", existing_window_count + valid_window_count)
	parent.set_meta("window_opening_dimensions_metres", window_dimensions)
	parent.set_meta("door_opening_widths_metres", door_widths)
	breakpoints.sort()
	var unique_breakpoints: Array[float] = []
	for wall_point in breakpoints:
		if unique_breakpoints.is_empty() or absf(wall_point - unique_breakpoints.back()) > 0.001:
			unique_breakpoints.append(wall_point)
	for breakpoint_index in range(unique_breakpoints.size() - 1):
		var slice_start := unique_breakpoints[breakpoint_index]
		var slice_end := unique_breakpoints[breakpoint_index + 1]
		if slice_end - slice_start <= 0.05:
			continue
		var blocked_heights: Array[Vector2] = []
		for opening in valid_openings:
			if float(opening["start"]) <= slice_start + 0.001 and float(opening["end"]) >= slice_end - 0.001:
				blocked_heights.append(Vector2(float(opening["bottom"]), float(opening["top"])))
		blocked_heights.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
		var solid_start := 0.0
		for blocked in blocked_heights:
			var blocked_start := maxf(solid_start, blocked.x)
			if blocked_start - solid_start > 0.05:
				_add_wall_piece(
					parent,
					start_point + direction * slice_start,
					start_point + direction * slice_end,
					floor_y + solid_start,
					blocked_start - solid_start,
					thickness
				)
			solid_start = maxf(solid_start, blocked.y)
		if WALL_HEIGHT_METRES - solid_start > 0.05:
			_add_wall_piece(
				parent,
				start_point + direction * slice_start,
				start_point + direction * slice_end,
				floor_y + solid_start,
				WALL_HEIGHT_METRES - solid_start,
				thickness
			)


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
	var available_gap := maxf(0.0, total_length - DOOR_EDGE_CLEARANCE_METRES)
	var openings: Array[Dictionary] = [{
		"offset": total_length * 0.5,
		"width": minf(requested_gap, available_gap),
		"bottom": 0.0,
		"height": DOOR_HEIGHT_METRES
	}]
	_add_wall_with_openings(parent, start_point, end_point, floor_y, thickness, openings)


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
