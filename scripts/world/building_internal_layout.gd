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
const VALID_CORRIDOR_LAYOUTS := ["Straight", "L-shaped", "T-shaped"]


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
	var result: Array[Dictionary] = []
	var elevator_total_width := float(safe_elevators) * ELEVATOR_SHAFT_WIDTH_METRES
	if safe_elevators > 1:
		elevator_total_width += float(safe_elevators - 1) * CORE_SEPARATOR_METRES
	var stair_total_width := float(safe_stairs) * STAIRCASE_ROOM_WIDTH_METRES
	if safe_stairs > 1:
		stair_total_width += float(safe_stairs - 1) * CORE_SEPARATOR_METRES
	var total_core_width := elevator_total_width + stair_total_width
	if safe_elevators + safe_stairs > 1:
		total_core_width += CORE_SEPARATOR_METRES
	var split_across_corridor := total_core_width > building_width_metres - ROOM_EDGE_MARGIN_METRES * 2.0
	if split_across_corridor:
		# Compact footprints place the elevator bank on the front side and the
		# enclosed stairwell on the rear side of the corridor.
		var elevator_left := -elevator_total_width * 0.5
		for index in range(safe_elevators):
			var room_left := elevator_left + float(index) * (ELEVATOR_SHAFT_WIDTH_METRES + CORE_SEPARATOR_METRES)
			var room_top_z := CORRIDOR_HALF_WIDTH_METRES
			result.append({
				"kind": "elevator", "index": index, "row": "front",
				"left_x": room_left, "right_x": room_left + ELEVATOR_SHAFT_WIDTH_METRES,
				"center_x": room_left + ELEVATOR_SHAFT_WIDTH_METRES * 0.5,
				"center_z": room_top_z + ELEVATOR_SHAFT_DEPTH_METRES * 0.5,
				"width": ELEVATOR_SHAFT_WIDTH_METRES, "depth": ELEVATOR_SHAFT_DEPTH_METRES,
				"bounds_xz": Rect2(Vector2(room_left, room_top_z), Vector2(ELEVATOR_SHAFT_WIDTH_METRES, ELEVATOR_SHAFT_DEPTH_METRES))
			})
		var stair_left := -stair_total_width * 0.5
		for index in range(safe_stairs):
			var room_left := stair_left + float(index) * (STAIRCASE_ROOM_WIDTH_METRES + CORE_SEPARATOR_METRES)
			var room_top_z := -CORRIDOR_HALF_WIDTH_METRES
			result.append({
				"kind": "staircase", "index": index, "row": "rear",
				"left_x": room_left, "right_x": room_left + STAIRCASE_ROOM_WIDTH_METRES,
				"center_x": room_left + STAIRCASE_ROOM_WIDTH_METRES * 0.5,
				"center_z": room_top_z - STAIRCASE_ROOM_DEPTH_METRES * 0.5,
				"width": STAIRCASE_ROOM_WIDTH_METRES, "depth": STAIRCASE_ROOM_DEPTH_METRES,
				"bounds_xz": Rect2(Vector2(room_left, room_top_z - STAIRCASE_ROOM_DEPTH_METRES), Vector2(STAIRCASE_ROOM_WIDTH_METRES, STAIRCASE_ROOM_DEPTH_METRES))
			})
	else:
		# Spacious buildings retain the established right-aligned rear core
		# arrangement, preserving facade, collision and room-capacity geometry.
		var total_width := elevator_total_width + stair_total_width
		if safe_elevators + safe_stairs > 1:
			total_width += CORE_SEPARATOR_METRES
		var cursor_x := building_width_metres * 0.5 - ROOM_EDGE_MARGIN_METRES - total_width
		for index in range(safe_elevators):
			var room_left := cursor_x
			var room_top_z := -CORRIDOR_HALF_WIDTH_METRES
			result.append({
				"kind": "elevator", "index": index, "row": "rear",
				"left_x": room_left, "right_x": room_left + ELEVATOR_SHAFT_WIDTH_METRES,
				"center_x": room_left + ELEVATOR_SHAFT_WIDTH_METRES * 0.5,
				"center_z": room_top_z - ELEVATOR_SHAFT_DEPTH_METRES * 0.5,
				"width": ELEVATOR_SHAFT_WIDTH_METRES, "depth": ELEVATOR_SHAFT_DEPTH_METRES,
				"bounds_xz": Rect2(Vector2(room_left, room_top_z - ELEVATOR_SHAFT_DEPTH_METRES), Vector2(ELEVATOR_SHAFT_WIDTH_METRES, ELEVATOR_SHAFT_DEPTH_METRES))
			})
			cursor_x += ELEVATOR_SHAFT_WIDTH_METRES + CORE_SEPARATOR_METRES
		for index in range(safe_stairs):
			var room_left := cursor_x
			var room_top_z := -CORRIDOR_HALF_WIDTH_METRES
			result.append({
				"kind": "staircase", "index": index, "row": "rear",
				"left_x": room_left, "right_x": room_left + STAIRCASE_ROOM_WIDTH_METRES,
				"center_x": room_left + STAIRCASE_ROOM_WIDTH_METRES * 0.5,
				"center_z": room_top_z - STAIRCASE_ROOM_DEPTH_METRES * 0.5,
				"width": STAIRCASE_ROOM_WIDTH_METRES, "depth": STAIRCASE_ROOM_DEPTH_METRES,
				"bounds_xz": Rect2(Vector2(room_left, room_top_z - STAIRCASE_ROOM_DEPTH_METRES), Vector2(STAIRCASE_ROOM_WIDTH_METRES, STAIRCASE_ROOM_DEPTH_METRES))
			})
			cursor_x += STAIRCASE_ROOM_WIDTH_METRES + CORE_SEPARATOR_METRES
	return result


static func get_required_building_width_metres(
	elevator_count: int,
	staircase_count: int,
	_corridor_layout: String
) -> float:
	var safe_elevators := clampi(elevator_count, 0, 3)
	var safe_stairs := clampi(staircase_count, 0, 3)
	var elevator_width := float(safe_elevators) * ELEVATOR_SHAFT_WIDTH_METRES
	if safe_elevators > 1:
		elevator_width += float(safe_elevators - 1) * CORE_SEPARATOR_METRES
	var stair_width := float(safe_stairs) * STAIRCASE_ROOM_WIDTH_METRES
	var required_width := maxf(elevator_width, stair_width) + ROOM_EDGE_MARGIN_METRES * 2.0
	if safe_elevators + safe_stairs <= 0:
		return 10.0
	return maxf(10.0, ceilf(required_width / 2.0) * 2.0)


static func get_required_building_depth_metres(staircase_count: int, elevator_count: int) -> float:
	if staircase_count > 0:
		return (CORRIDOR_HALF_WIDTH_METRES + STAIRCASE_ROOM_DEPTH_METRES + ROOM_EDGE_MARGIN_METRES) * 2.0
	if elevator_count > 0:
		return (CORRIDOR_HALF_WIDTH_METRES + ELEVATOR_SHAFT_DEPTH_METRES + ROOM_EDGE_MARGIN_METRES) * 2.0
	return 10.0


static func get_corridor_branch_rectangles(
	corridor_layout: String,
	building_width_metres: float,
	building_depth_metres: float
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
	return result


static func get_room_row_segments(
	building_width_metres: float,
	_building_depth_metres: float,
	elevator_count: int,
	staircase_count: int,
	corridor_layout: String,
	is_front_row: bool
) -> Array[Vector2]:
	var left_edge := -building_width_metres * 0.5 + ROOM_EDGE_MARGIN_METRES
	var right_edge := building_width_metres * 0.5 - ROOM_EDGE_MARGIN_METRES
	var reserved: Array[Vector2] = []
	for core in get_core_room_layout(building_width_metres, elevator_count, staircase_count):
		var core_is_front := str(core.get("row", "rear")) == "front"
		if core_is_front == is_front_row:
			reserved.append(Vector2(float(core["left_x"]), float(core["right_x"])))
	var layout := normalise_corridor_layout(corridor_layout)
	var reserve_corridor := not is_front_row and layout != "Straight"
	if reserve_corridor:
		var branch_center_x := 0.0
		if layout == "L-shaped":
			branch_center_x = -building_width_metres * 0.5 + CORRIDOR_HALF_WIDTH_METRES + ROOM_EDGE_MARGIN_METRES
		reserved.append(Vector2(branch_center_x - CORRIDOR_HALF_WIDTH_METRES, branch_center_x + CORRIDOR_HALF_WIDTH_METRES))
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
		corridor_layout, true
	)
	var rear_segments := get_room_row_segments(
		building_width_metres, building_depth_metres, elevator_count, staircase_count,
		corridor_layout, false
	)
	var front_capacity := get_row_capacity(front_segments, minimum_room_width)
	var rear_capacity := get_row_capacity(rear_segments, minimum_room_width)
	return clampi(front_capacity + rear_capacity, 0, 100)
