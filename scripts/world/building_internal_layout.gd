extends RefCounted
## Shared room, core and corridor layout calculations for the procedural building system.

const CORRIDOR_HALF_WIDTH_METRES := 1.6
const ROOM_EDGE_MARGIN_METRES := 0.2
const MIN_ROOM_WIDTH_METRES := 3.4
const ELEVATOR_SHAFT_WIDTH_METRES := 4.05
const ELEVATOR_SHAFT_DEPTH_METRES := 3.15
const STAIRCASE_ROOM_WIDTH_METRES := 6.8
const STAIRCASE_ROOM_DEPTH_METRES := 5.4
const CORE_SEPARATOR_METRES := 0.30
const VALID_CORRIDOR_LAYOUTS := ["Straight", "L-shaped", "T-shaped", "Cross-shaped"]


static func normalise_corridor_layout(value: Variant) -> String:
	var candidate := str(value)
	return candidate if VALID_CORRIDOR_LAYOUTS.has(candidate) else "Straight"


static func get_core_room_layout(
	building_width_metres: float,
	elevator_count: int,
	staircase_count: int
) -> Array[Dictionary]:
	var safe_elevators := clampi(elevator_count, 0, 3)
	var safe_stairs := clampi(staircase_count, 0, 3)
	var total_width := float(safe_elevators) * ELEVATOR_SHAFT_WIDTH_METRES
	total_width += float(safe_stairs) * STAIRCASE_ROOM_WIDTH_METRES
	var total_core_count := safe_elevators + safe_stairs
	if total_core_count > 1:
		total_width += float(total_core_count - 1) * CORE_SEPARATOR_METRES
	var cursor_x := building_width_metres * 0.5 - ROOM_EDGE_MARGIN_METRES - total_width
	var result: Array[Dictionary] = []
	for index in range(safe_elevators):
		var room_left := cursor_x
		var room_width := ELEVATOR_SHAFT_WIDTH_METRES
		var room_depth := ELEVATOR_SHAFT_DEPTH_METRES
		var room_top_z := -CORRIDOR_HALF_WIDTH_METRES
		result.append({
			"kind": "elevator",
			"index": index,
			"left_x": room_left,
			"right_x": room_left + room_width,
			"center_x": room_left + room_width * 0.5,
			"width": room_width,
			"depth": room_depth,
			"bounds_xz": Rect2(
				Vector2(room_left, room_top_z - room_depth),
				Vector2(room_width, room_depth)
			)
		})
		cursor_x += room_width + CORE_SEPARATOR_METRES
	for index in range(safe_stairs):
		var room_left := cursor_x
		var room_width := STAIRCASE_ROOM_WIDTH_METRES
		var room_depth := STAIRCASE_ROOM_DEPTH_METRES
		var room_top_z := -CORRIDOR_HALF_WIDTH_METRES
		result.append({
			"kind": "staircase",
			"index": index,
			"left_x": room_left,
			"right_x": room_left + room_width,
			"center_x": room_left + room_width * 0.5,
			"width": room_width,
			"depth": room_depth,
			"bounds_xz": Rect2(
				Vector2(room_left, room_top_z - room_depth),
				Vector2(room_width, room_depth)
			)
		})
		cursor_x += room_width + CORE_SEPARATOR_METRES
	return result


static func get_required_building_width_metres(
	elevator_count: int,
	staircase_count: int,
	corridor_layout: String
) -> float:
	var total_width := float(clampi(elevator_count, 0, 3)) * ELEVATOR_SHAFT_WIDTH_METRES
	total_width += float(clampi(staircase_count, 0, 3)) * STAIRCASE_ROOM_WIDTH_METRES
	var total_core_count := clampi(elevator_count, 0, 3) + clampi(staircase_count, 0, 3)
	if total_core_count > 1:
		total_width += float(total_core_count - 1) * CORE_SEPARATOR_METRES
	if total_core_count <= 0:
		return 10.0
	match normalise_corridor_layout(corridor_layout):
		"T-shaped", "Cross-shaped":
			return maxf(10.0, (total_width + CORRIDOR_HALF_WIDTH_METRES + 0.4) * 2.0)
		"L-shaped":
			return maxf(10.0, total_width + CORRIDOR_HALF_WIDTH_METRES * 2.0 + 0.8)
		_:
			return maxf(10.0, total_width + 0.8)


static func get_required_building_depth_metres(staircase_count: int, elevator_count: int) -> float:
	if staircase_count > 0:
		return (CORRIDOR_HALF_WIDTH_METRES + STAIRCASE_ROOM_DEPTH_METRES + ROOM_EDGE_MARGIN_METRES) * 2.0
	if elevator_count > 0:
		return (CORRIDOR_HALF_WIDTH_METRES + ELEVATOR_SHAFT_DEPTH_METRES + ROOM_EDGE_MARGIN_METRES) * 2.0
	return 10.0


static func get_corridor_branch_rectangles(
	corridor_layout: String,
	building_width_metres: float,
	building_depth_metres: float,
	include_front_branch: bool = true
) -> Array[Rect2]:
	var result: Array[Rect2] = []
	var layout := normalise_corridor_layout(corridor_layout)
	if layout == "Straight":
		return result
	var branch_center_x := 0.0
	if layout == "L-shaped":
		branch_center_x = -building_width_metres * 0.5 + CORRIDOR_HALF_WIDTH_METRES + ROOM_EDGE_MARGIN_METRES
	var branch_left := branch_center_x - CORRIDOR_HALF_WIDTH_METRES
	var branch_width := CORRIDOR_HALF_WIDTH_METRES * 2.0
	var half_depth := building_depth_metres * 0.5
	result.append(Rect2(
		Vector2(branch_left, -half_depth),
		Vector2(branch_width, maxf(0.0, half_depth - CORRIDOR_HALF_WIDTH_METRES))
	))
	if layout == "Cross-shaped" and include_front_branch:
		result.append(Rect2(
			Vector2(branch_left, CORRIDOR_HALF_WIDTH_METRES),
			Vector2(branch_width, maxf(0.0, half_depth - CORRIDOR_HALF_WIDTH_METRES))
		))
	return result


static func get_room_row_segments(
	building_width_metres: float,
	building_depth_metres: float,
	elevator_count: int,
	staircase_count: int,
	corridor_layout: String,
	is_front_row: bool,
	include_front_branch: bool = true
) -> Array[Vector2]:
	var left_edge := -building_width_metres * 0.5 + ROOM_EDGE_MARGIN_METRES
	var right_edge := building_width_metres * 0.5 - ROOM_EDGE_MARGIN_METRES
	var reserved: Array[Vector2] = []
	if not is_front_row:
		for core in get_core_room_layout(building_width_metres, elevator_count, staircase_count):
			reserved.append(Vector2(float(core["left_x"]), float(core["right_x"])))
	var layout := normalise_corridor_layout(corridor_layout)
	var reserve_corridor := not is_front_row and layout != "Straight"
	reserve_corridor = reserve_corridor or (is_front_row and layout == "Cross-shaped" and include_front_branch)
	if reserve_corridor:
		var branch_center_x := 0.0
		if layout == "L-shaped":
			branch_center_x = -building_width_metres * 0.5 + CORRIDOR_HALF_WIDTH_METRES + ROOM_EDGE_MARGIN_METRES
		reserved.append(Vector2(
			branch_center_x - CORRIDOR_HALF_WIDTH_METRES,
			branch_center_x + CORRIDOR_HALF_WIDTH_METRES
		))
	reserved.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var segments: Array[Vector2] = []
	var cursor := left_edge
	for interval in reserved:
		var reserve_start := clampf(interval.x, left_edge, right_edge)
		var reserve_finish := clampf(interval.y, left_edge, right_edge)
		if reserve_start > cursor + 0.001:
			segments.append(Vector2(cursor, reserve_start))
		cursor = maxf(cursor, reserve_finish)
	if cursor < right_edge - 0.001:
		segments.append(Vector2(cursor, right_edge))
	return segments


static func get_row_capacity(segments: Array[Vector2], minimum_room_width: float = MIN_ROOM_WIDTH_METRES) -> int:
	var result := 0
	for segment in segments:
		result += maxi(0, floori((segment.y - segment.x) / maxf(0.1, minimum_room_width)))
	return result


static func get_max_supported_rooms_per_floor(
	building_width_metres: float,
	building_depth_metres: float,
	elevator_count: int,
	staircase_count: int,
	corridor_layout: String,
	minimum_room_width: float = MIN_ROOM_WIDTH_METRES
) -> int:
	if building_width_metres < get_required_building_width_metres(elevator_count, staircase_count, corridor_layout):
		return 0
	if building_depth_metres + 0.001 < get_required_building_depth_metres(staircase_count, elevator_count):
		return 0
	var front_segments := get_room_row_segments(
		building_width_metres, building_depth_metres, elevator_count, staircase_count,
		corridor_layout, true, false
	)
	var rear_segments := get_room_row_segments(
		building_width_metres, building_depth_metres, elevator_count, staircase_count,
		corridor_layout, false, false
	)
	var front_capacity := get_row_capacity(front_segments, minimum_room_width)
	var rear_capacity := get_row_capacity(rear_segments, minimum_room_width)
	return clampi(front_capacity + rear_capacity, 0, 100)
