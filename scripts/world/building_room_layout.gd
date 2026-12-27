extends RefCounted
## Shared room-capacity calculator and floor-plan generator.
## All dimensions are metres. Room dimensions are clear internal dimensions.

const MINIMUM_ROOM_SIZE := Vector2(2.5, 2.5)
const PARTITION_THICKNESS := 0.12
const EXTERIOR_WALL_THICKNESS := 0.24
const CORRIDOR_WIDTH := 2.76


static func calculate_max_rooms(
	width_metres: float,
	depth_metres: float,
	layout_type: String,
	corridor_layout: String,
	building_shape: String = "SQUARED"
) -> int:
	return int(build_plan(
		width_metres,
		depth_metres,
		layout_type,
		corridor_layout,
		-1,
		building_shape
	).get("max_rooms", 0))


static func build_plan(
	width_metres: float,
	depth_metres: float,
	layout_type: String,
	corridor_layout: String,
	requested_rooms: int = -1,
	building_shape: String = "SQUARED"
) -> Dictionary:
	var inner_width := width_metres - EXTERIOR_WALL_THICKNESS * 2.0
	var inner_depth := depth_metres - EXTERIOR_WALL_THICKNESS * 2.0
	if inner_width < MINIMUM_ROOM_SIZE.x or inner_depth < MINIMUM_ROOM_SIZE.y:
		return _empty_plan(layout_type, corridor_layout, Vector2(maxf(0.0, inner_width), maxf(0.0, inner_depth)))

	var full_region := Rect2(
		Vector2(-inner_width * 0.5, -inner_depth * 0.5),
		Vector2(inner_width, inner_depth)
	)
	var normalized_layout := layout_type.strip_edges().to_upper()
	var normalized_corridor := corridor_layout.strip_edges().to_upper().replace("-", "_")
	var normalized_shape := building_shape.strip_edges().to_upper()
	if normalized_corridor.is_empty() and normalized_layout != "NO CORRIDOR" and normalized_layout != "NO_CORRIDOR":
		normalized_corridor = "STRAIGHT"
	var regions: Array[Rect2] = []
	var corridors: Array[Rect2] = []

	match normalized_layout:
		"NO CORRIDOR", "NO_CORRIDOR":
			regions.append(full_region)
		"MIXED":
			_add_mixed_regions(full_region, regions, corridors, normalized_corridor)
		_:
			match normalized_corridor:
				"CROSS":
					_add_cross_regions(full_region, regions, corridors)
				"L_SHAPE", "L":
					_add_l_regions(full_region, regions, corridors)
				"T_SHAPE", "T":
					_add_t_regions(full_region, regions, corridors)
				_:
					_add_straight_regions(full_region, regions, corridors)

	var region_max_cells: Array = []
	var room_regions: Array[Rect2] = []
	var total_capacity := 0
	var ellipse_radii := Vector2(
		width_metres * 0.5 - EXTERIOR_WALL_THICKNESS,
		depth_metres * 0.5 - EXTERIOR_WALL_THICKNESS
	)
	if normalized_shape == "CIRCULAR":
		corridors = _clip_corridors_to_ellipse(corridors, ellipse_radii)
	for region in regions:
		# A circular building keeps the same straight, orthogonal room grid.
		# Its curved shell is the outer room boundary, so do not inset rooms
		# into a smaller square or discard the perimeter cells.
		var room_region: Rect2 = region
		room_regions.append(room_region)
		var cells := _make_region_cells(room_region, -1)
		region_max_cells.append(cells)
		total_capacity += cells.size()

	var selected_count := total_capacity if requested_rooms < 0 else clampi(requested_rooms, 0, total_capacity)
	var rooms: Array[Rect2] = []
	if selected_count > 0 and not region_max_cells.is_empty():
		var allocations: Array[int] = []
		for _region_cells in region_max_cells:
			allocations.append(0)
		var remaining := selected_count
		while remaining > 0:
			var made_progress := false
			for region_index in range(region_max_cells.size()):
				if remaining <= 0:
					break
				if allocations[region_index] >= region_max_cells[region_index].size():
					continue
				allocations[region_index] += 1
				remaining -= 1
				made_progress = true
			if not made_progress:
				break

		for region_index in range(regions.size()):
			var allocation := allocations[region_index]
			if allocation <= 0:
				continue
			var region_cells: Array = (
				_make_circular_region_cells(room_regions[region_index], allocation)
				if normalized_shape == "CIRCULAR"
				else _make_region_cells(room_regions[region_index], allocation)
			)
			if region_cells.size() < allocation:
				var fallback_cells: Array = region_max_cells[region_index]
				region_cells = fallback_cells.slice(0, allocation)
			for cell in region_cells:
				rooms.append(cell)

	return {
		"layout_type": normalized_layout,
		"corridor_layout": normalized_corridor.replace("_", "-") if normalized_layout != "NO CORRIDOR" and normalized_layout != "NO_CORRIDOR" else "",
		"minimum_room_size": MINIMUM_ROOM_SIZE,
		"partition_thickness": PARTITION_THICKNESS,
		"corridor_width": CORRIDOR_WIDTH if not corridors.is_empty() else 0.0,
		"interior_size": Vector2(inner_width, inner_depth),
		"regions": regions,
		"corridors": corridors,
		"rooms": rooms,
		"max_rooms": total_capacity,
		"room_count": rooms.size(),
		"building_shape": normalized_shape
	}


static func _empty_plan(layout_type: String, corridor_layout: String, interior_size: Vector2) -> Dictionary:
	return {
		"layout_type": layout_type.strip_edges().to_upper(),
		"corridor_layout": corridor_layout.strip_edges().to_upper(),
		"minimum_room_size": MINIMUM_ROOM_SIZE,
		"partition_thickness": PARTITION_THICKNESS,
		"corridor_width": 0.0,
		"interior_size": interior_size,
		"regions": [],
		"corridors": [],
		"rooms": [],
		"max_rooms": 0,
		"room_count": 0
	}


static func _add_straight_regions(full: Rect2, regions: Array[Rect2], corridors: Array[Rect2]) -> void:
	var width := full.size.x
	var depth := full.size.y
	var corridor := minf(CORRIDOR_WIDTH, minf(width, depth) - PARTITION_THICKNESS)
	if width >= depth:
		if depth - corridor - PARTITION_THICKNESS >= MINIMUM_ROOM_SIZE.y * 2.0:
			corridors.append(Rect2(Vector2(full.position.x, -corridor * 0.5), Vector2(width, corridor)))
			var band_depth := (depth - corridor - PARTITION_THICKNESS) * 0.5
			regions.append(Rect2(Vector2(full.position.x, -depth * 0.5), Vector2(width, band_depth)))
			regions.append(Rect2(Vector2(full.position.x, corridor * 0.5 + PARTITION_THICKNESS), Vector2(width, band_depth)))
		elif depth - corridor - PARTITION_THICKNESS >= MINIMUM_ROOM_SIZE.y:
			corridors.append(Rect2(Vector2(full.position.x, depth * 0.5 - corridor), Vector2(width, corridor)))
			regions.append(Rect2(full.position, Vector2(width, depth - corridor - PARTITION_THICKNESS)))
	else:
		if width - corridor - PARTITION_THICKNESS >= MINIMUM_ROOM_SIZE.x * 2.0:
			corridors.append(Rect2(Vector2(-corridor * 0.5, full.position.y), Vector2(corridor, depth)))
			var band_width := (width - corridor - PARTITION_THICKNESS) * 0.5
			regions.append(Rect2(Vector2(full.position.x, full.position.y), Vector2(band_width, depth)))
			regions.append(Rect2(Vector2(corridor * 0.5 + PARTITION_THICKNESS, full.position.y), Vector2(band_width, depth)))
		elif width - corridor - PARTITION_THICKNESS >= MINIMUM_ROOM_SIZE.x:
			corridors.append(Rect2(Vector2(full.position.x, full.position.y), Vector2(corridor, depth)))
			regions.append(Rect2(Vector2(full.position.x + corridor + PARTITION_THICKNESS, full.position.y), Vector2(width - corridor - PARTITION_THICKNESS, depth)))

	# A short authored-plan connector takes the entrance to a crosswise main hall.
	if width >= depth and not corridors.is_empty():
		var main_lane := corridors[0]
		if main_lane.position.y < 0.0 and main_lane.position.y + main_lane.size.y < depth * 0.5 - 0.01:
			corridors.append(Rect2(Vector2(-CORRIDOR_WIDTH * 0.5, main_lane.end.y), Vector2(CORRIDOR_WIDTH, depth * 0.5 - main_lane.end.y)))


static func _add_cross_regions(full: Rect2, regions: Array[Rect2], corridors: Array[Rect2]) -> void:
	var width := full.size.x
	var depth := full.size.y
	var lane_width := CORRIDOR_WIDTH
	corridors.append(Rect2(Vector2(-lane_width * 0.5, full.position.y), Vector2(lane_width, depth)))
	corridors.append(Rect2(Vector2(full.position.x, -lane_width * 0.5), Vector2(width, lane_width)))
	var region_width := (width - lane_width - PARTITION_THICKNESS) * 0.5
	var region_depth := (depth - lane_width - PARTITION_THICKNESS) * 0.5
	if region_width < MINIMUM_ROOM_SIZE.x or region_depth < MINIMUM_ROOM_SIZE.y:
		return
	regions.append(Rect2(Vector2(full.position.x, full.position.y), Vector2(region_width, region_depth)))
	regions.append(Rect2(Vector2(lane_width * 0.5 + PARTITION_THICKNESS, full.position.y), Vector2(region_width, region_depth)))
	regions.append(Rect2(Vector2(full.position.x, lane_width * 0.5 + PARTITION_THICKNESS), Vector2(region_width, region_depth)))
	regions.append(Rect2(Vector2(lane_width * 0.5 + PARTITION_THICKNESS, lane_width * 0.5 + PARTITION_THICKNESS), Vector2(region_width, region_depth)))


static func _add_l_regions(full: Rect2, regions: Array[Rect2], corridors: Array[Rect2]) -> void:
	var width := full.size.x
	var depth := full.size.y
	var lane_width := minf(CORRIDOR_WIDTH, minf(width, depth) - PARTITION_THICKNESS)
	# An L-shaped perimeter route runs along the south and east sides. The
	# remaining north-west room block can be subdivided without invading the
	# 2.76 m circulation path.
	corridors.append(Rect2(
		Vector2(full.position.x, full.end.y - lane_width),
		Vector2(width, lane_width)
	))
	corridors.append(Rect2(
		Vector2(full.end.x - lane_width, full.position.y),
		Vector2(lane_width, depth - lane_width)
	))
	var room_width := width - lane_width - PARTITION_THICKNESS
	var room_depth := depth - lane_width - PARTITION_THICKNESS
	if room_width >= MINIMUM_ROOM_SIZE.x and room_depth >= MINIMUM_ROOM_SIZE.y:
		regions.append(Rect2(full.position, Vector2(room_width, room_depth)))


static func _add_t_regions(full: Rect2, regions: Array[Rect2], corridors: Array[Rect2]) -> void:
	var width := full.size.x
	var depth := full.size.y
	var lane_width := minf(CORRIDOR_WIDTH, minf(width, depth) - PARTITION_THICKNESS)
	var half_depth := depth * 0.5
	var top_region_depth := half_depth - lane_width * 0.5 - PARTITION_THICKNESS
	var lower_region_depth := half_depth - lane_width * 0.5 - PARTITION_THICKNESS
	var lower_region_width := (width - lane_width) * 0.5 - PARTITION_THICKNESS
	if top_region_depth >= MINIMUM_ROOM_SIZE.y:
		regions.append(Rect2(full.position, Vector2(width, top_region_depth)))
	if lower_region_width >= MINIMUM_ROOM_SIZE.x and lower_region_depth >= MINIMUM_ROOM_SIZE.y:
		regions.append(Rect2(
			Vector2(full.position.x, lane_width * 0.5 + PARTITION_THICKNESS),
			Vector2(lower_region_width, lower_region_depth)
		))
		regions.append(Rect2(
			Vector2(lane_width * 0.5 + PARTITION_THICKNESS, lane_width * 0.5 + PARTITION_THICKNESS),
			Vector2(lower_region_width, lower_region_depth)
		))
	# The T head spans the building width; its stem joins the head and runs
	# to the southern edge. The three remaining room regions all open onto
	# one of those corridor faces.
	corridors.append(Rect2(
		Vector2(full.position.x, -lane_width * 0.5),
		Vector2(width, lane_width)
	))
	corridors.append(Rect2(
		Vector2(-lane_width * 0.5, lane_width * 0.5),
		Vector2(lane_width, depth * 0.5 - lane_width * 0.5)
	))


static func _add_mixed_regions(
	full: Rect2,
	regions: Array[Rect2],
	corridors: Array[Rect2],
	corridor_layout: String
) -> void:
	# Mixed keeps the selected corridor geometry and also allows doors
	# between neighbouring rooms, while corridor floor area is reserved.
	match corridor_layout:
		"CROSS":
			_add_cross_regions(full, regions, corridors)
		"L_SHAPE", "L":
			_add_l_regions(full, regions, corridors)
		"T_SHAPE", "T":
			_add_t_regions(full, regions, corridors)
		_:
			_add_straight_regions(full, regions, corridors)


static func _make_circular_region_cells(region: Rect2, requested_count: int) -> Array[Rect2]:
	if requested_count <= 0:
		return []
	# Keep circular-building rooms on one axis where the footprint permits.
	# The resulting straight shared partitions cross the longest diameter and
	# are clipped at both ends to meet the curved shell.
	var use_horizontal_partitions := region.size.x >= region.size.y
	var columns := 1 if use_horizontal_partitions else requested_count
	var rows := requested_count if use_horizontal_partitions else 1
	var cell_width := (region.size.x - float(columns - 1) * PARTITION_THICKNESS) / float(columns)
	var cell_depth := (region.size.y - float(rows - 1) * PARTITION_THICKNESS) / float(rows)
	if cell_width < MINIMUM_ROOM_SIZE.x or cell_depth < MINIMUM_ROOM_SIZE.y:
		return _make_region_cells(region, requested_count)
	var cells: Array[Rect2] = []
	for room_index in range(requested_count):
		var column := room_index % columns
		var row := int(room_index / columns)
		var origin := region.position + Vector2(
			float(column) * (cell_width + PARTITION_THICKNESS),
			float(row) * (cell_depth + PARTITION_THICKNESS)
		)
		cells.append(Rect2(origin, Vector2(cell_width, cell_depth)))
	return cells


static func _make_region_cells(region: Rect2, requested_count: int) -> Array[Rect2]:
	var cells: Array[Rect2] = []
	if region.size.x < MINIMUM_ROOM_SIZE.x or region.size.y < MINIMUM_ROOM_SIZE.y:
		return cells
	var maximum_columns := maxi(0, int(floor((region.size.x + PARTITION_THICKNESS) / (MINIMUM_ROOM_SIZE.x + PARTITION_THICKNESS))))
	var maximum_rows := maxi(0, int(floor((region.size.y + PARTITION_THICKNESS) / (MINIMUM_ROOM_SIZE.y + PARTITION_THICKNESS))))
	if maximum_columns <= 0 or maximum_rows <= 0:
		return cells

	var columns := maximum_columns
	var rows := maximum_rows
	var room_count := columns * rows
	if requested_count >= 0:
		room_count = clampi(requested_count, 0, maximum_columns * maximum_rows)
		if room_count <= 0:
			return cells
		if room_count == 1:
			# One requested room owns the whole region. Do not place a single
			# room into one cell of a larger virtual grid and strand the rest
			# of the floor simply to make that room more square.
			columns = 1
			rows = 1
		else:
			var best_score := INF
			for candidate_columns in range(1, maximum_columns + 1):
				for candidate_rows in range(1, maximum_rows + 1):
					if candidate_columns * candidate_rows < room_count:
						continue
					var candidate_width := (region.size.x - float(candidate_columns - 1) * PARTITION_THICKNESS) / float(candidate_columns)
					var candidate_depth := (region.size.y - float(candidate_rows - 1) * PARTITION_THICKNESS) / float(candidate_rows)
					if candidate_width < MINIMUM_ROOM_SIZE.x or candidate_depth < MINIMUM_ROOM_SIZE.y:
						continue
					var aspect_penalty := absf(log(candidate_width / candidate_depth))
					var unused_penalty := float(candidate_columns * candidate_rows - room_count) * 0.015
					var score := aspect_penalty + unused_penalty
					if score < best_score:
						best_score = score
						columns = candidate_columns
						rows = candidate_rows

	var cell_width := (region.size.x - float(columns - 1) * PARTITION_THICKNESS) / float(columns)
	var cell_depth := (region.size.y - float(rows - 1) * PARTITION_THICKNESS) / float(rows)
	var slots := columns * rows
	for room_index in range(room_count):
		var slot_index := room_index if room_count == slots else int(floor((float(room_index) + 0.5) * float(slots) / float(room_count)))
		slot_index = clampi(slot_index, 0, slots - 1)
		var column := slot_index % columns
		var row := int(slot_index / columns)
		var origin := region.position + Vector2(
			float(column) * (cell_width + PARTITION_THICKNESS),
			float(row) * (cell_depth + PARTITION_THICKNESS)
		)
		cells.append(Rect2(origin, Vector2(cell_width, cell_depth)))
	return cells


static func _clip_corridors_to_ellipse(corridors: Array[Rect2], radii: Vector2) -> Array[Rect2]:
	var clipped_corridors: Array[Rect2] = []
	for corridor in corridors:
		var split_horizontally := corridor.size.x >= corridor.size.y
		var axis_length := corridor.size.x if split_horizontally else corridor.size.y
		var segment_count := maxi(1, int(ceil(axis_length / 0.35)))
		for segment_index in range(segment_count):
			var segment := corridor
			if split_horizontally:
				segment.size.x = corridor.size.x / float(segment_count)
				segment.position.x = corridor.position.x + segment.size.x * float(segment_index)
			else:
				segment.size.y = corridor.size.y / float(segment_count)
				segment.position.y = corridor.position.y + segment.size.y * float(segment_index)
			if _rect_inside_ellipse(segment, radii):
				clipped_corridors.append(segment)
	return clipped_corridors


static func _filter_cells_to_ellipse(cells: Array[Rect2], radii: Vector2) -> Array[Rect2]:
	var valid_cells: Array[Rect2] = []
	for cell in cells:
		if _rect_inside_ellipse(cell, radii):
			valid_cells.append(cell)
	return valid_cells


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
