extends RefCounted
## Shared room-capacity calculator and floor-plan generator.
## All dimensions are metres. Room dimensions are clear internal dimensions.

const MINIMUM_ROOM_SIZE := Vector2(3.5, 3.5)
const PARTITION_THICKNESS := 0.12
const EXTERIOR_WALL_THICKNESS := 0.24
const CORRIDOR_WIDTH := 2.76
const CIRCULAR_WALL_SEGMENT_COUNT := 64
const CIRCULAR_PORTAL_SEGMENTS := 10
const CIRCULAR_WINDOW_CLEARANCE_METRES := 0.4
const CIRCULAR_WINDOW_WIDTH_METRES := 2.0


static func normalize_layout_type(layout_type: String) -> String:
	var normalized := layout_type.strip_edges().to_upper().replace("_", " ")
	return "NO CORRIDOR" if normalized == "NO CORRIDOR" else "CORRIDOR"


static func calculate_max_rooms(
	width_metres: float,
	depth_metres: float,
	layout_type: String,
	building_shape: String = "SQUARED"
) -> int:
	return int(build_plan(
		width_metres,
		depth_metres,
		layout_type,
		-1,
		building_shape
	).get("max_rooms", 0))


static func build_plan(
	width_metres: float,
	depth_metres: float,
	layout_type: String,
	requested_rooms: int = -1,
	building_shape: String = "SQUARED"
) -> Dictionary:
	var normalized_layout := normalize_layout_type(layout_type)
	var normalized_shape := building_shape.strip_edges().to_upper()
	var inner_width := width_metres - EXTERIOR_WALL_THICKNESS * 2.0
	var inner_depth := depth_metres - EXTERIOR_WALL_THICKNESS * 2.0
	var interior_size := Vector2(maxf(0.0, inner_width), maxf(0.0, inner_depth))
	if inner_width < MINIMUM_ROOM_SIZE.x or inner_depth < MINIMUM_ROOM_SIZE.y:
		return _empty_plan(normalized_layout, interior_size, normalized_shape)

	var full_region := Rect2(
		Vector2(-inner_width * 0.5, -inner_depth * 0.5),
		Vector2(inner_width, inner_depth)
	)
	var regions: Array[Rect2] = []
	var corridors: Array[Rect2] = []
	var region_capacities: Array[int] = []

	if normalized_layout == "CORRIDOR":
		var side_width := (inner_width - CORRIDOR_WIDTH - PARTITION_THICKNESS) * 0.5
		if side_width < MINIMUM_ROOM_SIZE.x:
			return _empty_plan(normalized_layout, interior_size, normalized_shape)
		var left_region := Rect2(
			full_region.position,
			Vector2(side_width, inner_depth)
		)
		var right_region := Rect2(
			Vector2(CORRIDOR_WIDTH * 0.5 + PARTITION_THICKNESS * 0.5, full_region.position.y),
			Vector2(side_width, inner_depth)
		)
		regions.append(left_region)
		regions.append(right_region)
		corridors.append(Rect2(
			Vector2(-CORRIDOR_WIDTH * 0.5, full_region.position.y),
			Vector2(CORRIDOR_WIDTH, inner_depth)
		))
		region_capacities.append(_grid_capacity(left_region))
		region_capacities.append(_grid_capacity(right_region))
	else:
		regions.append(full_region)
		region_capacities.append(_grid_capacity(full_region, true))

	var total_capacity := 0
	for capacity in region_capacities:
		total_capacity += capacity
	if normalized_shape == "CIRCULAR":
		total_capacity = mini(total_capacity, _circular_window_capacity(width_metres, depth_metres))
	if total_capacity <= 0:
		return _empty_plan(normalized_layout, interior_size, normalized_shape)

	var selected_count := total_capacity if requested_rooms < 0 else clampi(requested_rooms, 0, total_capacity)
	var rooms: Array[Rect2] = []
	var grid_columns: Array[int] = []
	var grid_rows: Array[int] = []

	if normalized_layout == "NO CORRIDOR":
		var cells := _make_grid_cells(full_region, selected_count, true)
		for cell in cells:
			rooms.append(cell)
		var dimensions := _grid_dimensions(full_region, selected_count, true)
		grid_columns.append(dimensions.x)
		grid_rows.append(dimensions.y)
	else:
		var left_capacity := region_capacities[0]
		var right_capacity := region_capacities[1]
		var left_count := int(ceil(float(selected_count) * 0.5))
		var right_count := selected_count - left_count
		if left_count > left_capacity:
			right_count += left_count - left_capacity
			left_count = left_capacity
		if right_count > right_capacity:
			left_count += right_count - right_capacity
			right_count = right_capacity
		left_count = clampi(left_count, 0, left_capacity)
		right_count = clampi(right_count, 0, right_capacity)
		for region_index in range(regions.size()):
			var allocation := left_count if region_index == 0 else right_count
			var cells := _make_grid_cells(regions[region_index], allocation)
			for cell in cells:
				rooms.append(cell)
			var dimensions := _grid_dimensions(regions[region_index], allocation)
			grid_columns.append(dimensions.x)
			grid_rows.append(dimensions.y)

	if normalized_shape == "CIRCULAR":
		corridors = _clip_corridors_to_ellipse(
			corridors,
			Vector2(
				width_metres * 0.5 - EXTERIOR_WALL_THICKNESS,
				depth_metres * 0.5 - EXTERIOR_WALL_THICKNESS
			)
		)

	return {
		"layout_type": normalized_layout,
		"corridor_layout": "STRAIGHT" if normalized_layout == "CORRIDOR" else "",
		"minimum_room_size": MINIMUM_ROOM_SIZE,
		"partition_thickness": PARTITION_THICKNESS,
		"corridor_width": CORRIDOR_WIDTH if normalized_layout == "CORRIDOR" and not corridors.is_empty() else 0.0,
		"interior_size": interior_size,
		"regions": regions,
		"corridors": corridors,
		"rooms": rooms,
		"max_rooms": total_capacity,
		"room_count": rooms.size(),
		"room_grid_columns": grid_columns,
		"room_grid_rows": grid_rows,
		"building_shape": normalized_shape,
		"entrance_side": "SOUTH",
		"exit_side": "NORTH",
		"entrance_exit_aligned": true
	}


static func _empty_plan(layout_type: String, interior_size: Vector2, building_shape: String = "SQUARED") -> Dictionary:
	var normalized_layout := normalize_layout_type(layout_type)
	return {
		"layout_type": normalized_layout,
		"corridor_layout": "STRAIGHT" if normalized_layout == "CORRIDOR" else "",
		"minimum_room_size": MINIMUM_ROOM_SIZE,
		"partition_thickness": PARTITION_THICKNESS,
		"corridor_width": 0.0,
		"interior_size": interior_size,
		"regions": [],
		"corridors": [],
		"rooms": [],
		"max_rooms": 0,
		"room_count": 0,
		"room_grid_columns": [],
		"room_grid_rows": [],
		"building_shape": building_shape,
		"entrance_side": "SOUTH",
		"exit_side": "NORTH",
		"entrance_exit_aligned": true
	}


static func _grid_capacity(region: Rect2, preserve_centre_column: bool = false) -> int:
	var dimensions := _grid_dimensions(region, -1, preserve_centre_column)
	return dimensions.x * dimensions.y


static func _grid_dimensions(region: Rect2, requested_count: int, preserve_centre_column: bool = false) -> Vector2i:
	if region.size.x < MINIMUM_ROOM_SIZE.x or region.size.y < MINIMUM_ROOM_SIZE.y:
		return Vector2i.ZERO
	var maximum_columns := maxi(0, int(floor((region.size.x + PARTITION_THICKNESS) / (MINIMUM_ROOM_SIZE.x + PARTITION_THICKNESS))))
	var maximum_rows := maxi(0, int(floor((region.size.y + PARTITION_THICKNESS) / (MINIMUM_ROOM_SIZE.y + PARTITION_THICKNESS))))
	if preserve_centre_column and maximum_columns > 1 and maximum_columns % 2 == 0:
		maximum_columns -= 1
	if maximum_columns <= 0 or maximum_rows <= 0:
		return Vector2i.ZERO
	if requested_count < 0:
		return Vector2i(maximum_columns, maximum_rows)
	if requested_count == 0:
		return Vector2i.ZERO

	var best_dimensions := Vector2i.ZERO
	var best_score := INF
	for candidate_columns in range(1, maximum_columns + 1):
		if candidate_columns > requested_count:
			continue
		if preserve_centre_column and candidate_columns % 2 == 0:
			continue
		var candidate_rows := int(ceil(float(requested_count) / float(candidate_columns)))
		if candidate_rows <= 0 or candidate_rows > maximum_rows:
			continue
		var cell_width := (region.size.x - float(candidate_columns - 1) * PARTITION_THICKNESS) / float(candidate_columns)
		var cell_depth := (region.size.y - float(candidate_rows - 1) * PARTITION_THICKNESS) / float(candidate_rows)
		if cell_width < MINIMUM_ROOM_SIZE.x or cell_depth < MINIMUM_ROOM_SIZE.y:
			continue
		var aspect_penalty := absf(log(cell_width / cell_depth))
		var unused_penalty := float(candidate_columns * candidate_rows - requested_count) * 0.08
		var score := aspect_penalty + unused_penalty
		if score < best_score:
			best_score = score
			best_dimensions = Vector2i(candidate_columns, candidate_rows)
	return best_dimensions


static func _make_grid_cells(region: Rect2, requested_count: int, preserve_centre_column: bool = false) -> Array[Rect2]:
	var cells: Array[Rect2] = []
	if requested_count <= 0:
		return cells
	var dimensions := _grid_dimensions(region, requested_count, preserve_centre_column)
	var columns := dimensions.x
	var rows := dimensions.y
	if columns <= 0 or rows <= 0:
		return cells
	var cell_width := (region.size.x - float(columns - 1) * PARTITION_THICKNESS) / float(columns)
	var cell_depth := (region.size.y - float(rows - 1) * PARTITION_THICKNESS) / float(rows)

	for row in range(rows):
		var first_room_index := row * columns
		if first_room_index >= requested_count:
			break
		var rooms_in_row := mini(columns, requested_count - first_room_index)
		var first_column := int(floor(float(columns - rooms_in_row) * 0.5))
		if preserve_centre_column and columns % 2 == 1:
			var centre_column := int(columns / 2)
			var minimum_start := maxi(0, centre_column - rooms_in_row + 1)
			var maximum_start := mini(centre_column, columns - rooms_in_row)
			first_column = clampi(first_column, minimum_start, maximum_start)
		for column in range(rooms_in_row):
			var origin := region.position + Vector2(
				float(first_column + column) * (cell_width + PARTITION_THICKNESS),
				float(row) * (cell_depth + PARTITION_THICKNESS)
			)
			cells.append(Rect2(origin, Vector2(cell_width, cell_depth)))
	return cells


static func _circular_window_capacity(width_metres: float, depth_metres: float) -> int:
	var radius_x := width_metres * 0.5 - EXTERIOR_WALL_THICKNESS
	var radius_z := depth_metres * 0.5 - EXTERIOR_WALL_THICKNESS
	var minimum_radius := minf(radius_x, radius_z)
	if minimum_radius <= 0.1:
		return 0
	var required_ratio := clampf(
		(CIRCULAR_WINDOW_WIDTH_METRES + CIRCULAR_WINDOW_CLEARANCE_METRES) / (2.0 * minimum_radius),
		0.0,
		0.999
	)
	var required_angle := 2.0 * asin(required_ratio)
	var required_segments := maxi(
		1,
		int(ceil(required_angle / TAU * float(CIRCULAR_WALL_SEGMENT_COUNT)))
	)
	# The two opposite portals split the remaining perimeter into three
	# continuous arcs (11, 22 and 11 segments). Count windows per arc rather
	# than treating all 44 free segments as one continuous strip.
	var free_arc_segment_counts: Array[int] = [11, 22, 11]
	var window_capacity := 0
	for arc_segment_count in free_arc_segment_counts:
		window_capacity += int(floor(float(arc_segment_count) / float(required_segments)))
	return window_capacity


static func _clip_corridors_to_ellipse(corridors: Array[Rect2], radii: Vector2) -> Array[Rect2]:
	var clipped_corridors: Array[Rect2] = []
	for corridor in corridors:
		var segment_count := maxi(1, int(ceil(corridor.size.y / 0.25)))
		for segment_index in range(segment_count):
			var segment := corridor
			segment.size.y = corridor.size.y / float(segment_count)
			segment.position.y = corridor.position.y + segment.size.y * float(segment_index)
			if _rect_inside_ellipse(segment, radii):
				clipped_corridors.append(segment)
	return clipped_corridors


static func _rect_inside_ellipse(rect: Rect2, radii: Vector2) -> bool:
	if radii.x <= 0.0 or radii.y <= 0.0:
		return false
	var corners := [
		rect.position,
		rect.position + Vector2(rect.size.x, 0.0),
		rect.position + Vector2(0.0, rect.size.y),
		rect.end
	]
	for corner_value in corners:
		var corner: Vector2 = corner_value
		var normalized_x: float = corner.x / radii.x
		var normalized_y: float = corner.y / radii.y
		if normalized_x * normalized_x + normalized_y * normalized_y > 0.985:
			return false
	return true
