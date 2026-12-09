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
	var total_core_count := safe_elevators + safe_stairs
	if total_core_count <= 0:
		return []

	var total_width := float(safe_elevators) * ELEVATOR_SHAFT_WIDTH_METRES
	total_width += float(safe_stairs) * STAIRCASE_ROOM_WIDTH_METRES
	if total_core_count > 1:
		total_width += float(total_core_count - 1) * CORE_SEPARATOR_METRES

	var elevator_records: Array[Dictionary] = []
	var staircase_records: Array[Dictionary] = []
	var usable_width := building_width_metres - ROOM_EDGE_MARGIN_METRES * 2.0

	# One stair core owns the central corridor section. Lift rooms are split
	# across the remaining left/right sections so their entrances never form
	# an adjacent bank beside the staircase.
	if safe_stairs == 1 and total_width <= usable_width + 0.001:
		var stair_left := -STAIRCASE_ROOM_WIDTH_METRES * 0.5
		var stair_right := STAIRCASE_ROOM_WIDTH_METRES * 0.5
		var stair_top_z := -CORRIDOR_HALF_WIDTH_METRES
		staircase_records.append({
			"kind": "staircase",
			"index": 0,
			"left_x": stair_left,
			"right_x": stair_right,
			"center_x": 0.0,
			"width": STAIRCASE_ROOM_WIDTH_METRES,
			"depth": STAIRCASE_ROOM_DEPTH_METRES,
			"corridor_facing_side": "positive_z",
			"corridor_wall_z": -CORRIDOR_HALF_WIDTH_METRES,
			"bounds_xz": Rect2(
				Vector2(stair_left, stair_top_z - STAIRCASE_ROOM_DEPTH_METRES),
				Vector2(STAIRCASE_ROOM_WIDTH_METRES, STAIRCASE_ROOM_DEPTH_METRES)
			)
		})

		var left_zone_start := -building_width_metres * 0.5 + ROOM_EDGE_MARGIN_METRES
		var left_zone_end := stair_left - CORE_SEPARATOR_METRES
		var right_zone_start := stair_right + CORE_SEPARATOR_METRES
		var right_zone_end := building_width_metres * 0.5 - ROOM_EDGE_MARGIN_METRES
		var left_elevator_count := ceili(float(safe_elevators) * 0.5)
		var right_elevator_count := safe_elevators - left_elevator_count
		var elevator_index := 0

		if left_elevator_count > 0:
			var left_zone_width := left_zone_end - left_zone_start
			var left_gap := maxf(0.0, left_zone_width - float(left_elevator_count) * ELEVATOR_SHAFT_WIDTH_METRES) / float(left_elevator_count + 1)
			var left_cursor_x := left_zone_start + left_gap
			for _slot in range(left_elevator_count):
				var room_left := left_cursor_x
				var room_top_z := -CORRIDOR_HALF_WIDTH_METRES
				elevator_records.append({
					"kind": "elevator",
					"index": elevator_index,
					"left_x": room_left,
					"right_x": room_left + ELEVATOR_SHAFT_WIDTH_METRES,
					"center_x": room_left + ELEVATOR_SHAFT_WIDTH_METRES * 0.5,
					"width": ELEVATOR_SHAFT_WIDTH_METRES,
					"depth": ELEVATOR_SHAFT_DEPTH_METRES,
					"corridor_facing_side": "positive_z",
					"corridor_wall_z": -CORRIDOR_HALF_WIDTH_METRES,
					"bounds_xz": Rect2(
						Vector2(room_left, room_top_z - ELEVATOR_SHAFT_DEPTH_METRES),
						Vector2(ELEVATOR_SHAFT_WIDTH_METRES, ELEVATOR_SHAFT_DEPTH_METRES)
					)
				})
				left_cursor_x += ELEVATOR_SHAFT_WIDTH_METRES + left_gap
				elevator_index += 1

		if right_elevator_count > 0:
			var right_zone_width := right_zone_end - right_zone_start
			var right_gap := maxf(0.0, right_zone_width - float(right_elevator_count) * ELEVATOR_SHAFT_WIDTH_METRES) / float(right_elevator_count + 1)
			var right_cursor_x := right_zone_start + right_gap
			for _slot in range(right_elevator_count):
				var room_left := right_cursor_x
				var room_top_z := -CORRIDOR_HALF_WIDTH_METRES
				elevator_records.append({
					"kind": "elevator",
					"index": elevator_index,
					"left_x": room_left,
					"right_x": room_left + ELEVATOR_SHAFT_WIDTH_METRES,
					"center_x": room_left + ELEVATOR_SHAFT_WIDTH_METRES * 0.5,
					"width": ELEVATOR_SHAFT_WIDTH_METRES,
					"depth": ELEVATOR_SHAFT_DEPTH_METRES,
					"corridor_facing_side": "positive_z",
					"corridor_wall_z": -CORRIDOR_HALF_WIDTH_METRES,
					"bounds_xz": Rect2(
						Vector2(room_left, room_top_z - ELEVATOR_SHAFT_DEPTH_METRES),
						Vector2(ELEVATOR_SHAFT_WIDTH_METRES, ELEVATOR_SHAFT_DEPTH_METRES)
					)
				})
				right_cursor_x += ELEVATOR_SHAFT_WIDTH_METRES + right_gap
				elevator_index += 1
		return elevator_records + staircase_records

	# Preserve the compact legacy plan for small legal footprints where the
	# combined core widths cannot fit without enlarging the requested building.
	var fallback_cursor_x := building_width_metres * 0.5 - ROOM_EDGE_MARGIN_METRES - total_width
	for index in range(safe_elevators):
		var room_width := ELEVATOR_SHAFT_WIDTH_METRES
		var room_depth := ELEVATOR_SHAFT_DEPTH_METRES
		var room_top_z := -CORRIDOR_HALF_WIDTH_METRES
		var room_left := fallback_cursor_x
		elevator_records.append({
			"kind": "elevator",
			"index": index,
			"left_x": room_left,
			"right_x": room_left + room_width,
			"center_x": room_left + room_width * 0.5,
			"width": room_width,
			"depth": room_depth,
			"corridor_facing_side": "positive_z",
			"corridor_wall_z": -CORRIDOR_HALF_WIDTH_METRES,
			"bounds_xz": Rect2(
				Vector2(room_left, room_top_z - room_depth),
				Vector2(room_width, room_depth)
			)
		})
		fallback_cursor_x += room_width + CORE_SEPARATOR_METRES
	for index in range(safe_stairs):
		var room_width := STAIRCASE_ROOM_WIDTH_METRES
		var room_depth := STAIRCASE_ROOM_DEPTH_METRES
		var room_top_z := -CORRIDOR_HALF_WIDTH_METRES
		var room_left := fallback_cursor_x
		staircase_records.append({
			"kind": "staircase",
			"index": index,
			"left_x": room_left,
			"right_x": room_left + room_width,
			"center_x": room_left + room_width * 0.5,
			"width": room_width,
			"depth": room_depth,
			"corridor_facing_side": "positive_z",
			"corridor_wall_z": -CORRIDOR_HALF_WIDTH_METRES,
			"bounds_xz": Rect2(
				Vector2(room_left, room_top_z - room_depth),
				Vector2(room_width, room_depth)
			)
		})
		fallback_cursor_x += room_width + CORE_SEPARATOR_METRES
	return elevator_records + staircase_records

static func get_required_building_width_metres(
	elevator_count: int,
	staircase_count: int,
	_corridor_layout: String
) -> float:
	var safe_elevators := clampi(elevator_count, 0, 3)
	var safe_stairs := clampi(staircase_count, 0, 3)
	if safe_elevators + safe_stairs <= 0:
		return 10.0

	var required_width := 0.0
	if safe_stairs == 1 and safe_elevators > 0:
		# One central stairwell leaves separate left and right lift zones.
		# Elevators are split between those zones, so the larger bank must fit
		# entirely on its side of the stairwell with a separator at each join.
		var elevators_per_side := ceili(float(safe_elevators) * 0.5)
		var side_bank_width := float(elevators_per_side) * ELEVATOR_SHAFT_WIDTH_METRES
		if elevators_per_side > 1:
			side_bank_width += float(elevators_per_side - 1) * CORE_SEPARATOR_METRES
		required_width = (
			STAIRCASE_ROOM_WIDTH_METRES
			+ 2.0 * (ROOM_EDGE_MARGIN_METRES + CORE_SEPARATOR_METRES + side_bank_width)
		)
	else:
		# Multiple stairwells use the linear rear-core arrangement. Validate the
		# combined bank width, not just the larger of the two independent banks.
		var elevator_bank_width := float(safe_elevators) * ELEVATOR_SHAFT_WIDTH_METRES
		var staircase_bank_width := float(safe_stairs) * STAIRCASE_ROOM_WIDTH_METRES
		var core_count := safe_elevators + safe_stairs
		if core_count > 1:
			elevator_bank_width += float(maxi(0, safe_elevators - 1)) * CORE_SEPARATOR_METRES
			staircase_bank_width += float(maxi(0, safe_stairs - 1)) * CORE_SEPARATOR_METRES
			if safe_elevators > 0 and safe_stairs > 0:
				elevator_bank_width += CORE_SEPARATOR_METRES
		required_width = elevator_bank_width + staircase_bank_width + ROOM_EDGE_MARGIN_METRES * 2.0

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
	var branch_start_z := -half_depth
	if layout == "T-shaped":
		# The T stem uses the front side of the corridor. Keep the rear side free
		# for the dedicated staircase and elevator core rooms.
		branch_start_z = CORRIDOR_HALF_WIDTH_METRES
	result.append(Rect2(
		Vector2(branch_left, branch_start_z),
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
	if not is_front_row:
		for core in get_core_room_layout(building_width_metres, elevator_count, staircase_count):
			reserved.append(Vector2(float(core["left_x"]), float(core["right_x"])))
	var layout := normalise_corridor_layout(corridor_layout)
	var reserve_corridor := (layout == "L-shaped" and not is_front_row) or (layout == "T-shaped" and is_front_row)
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
		# Guard exact whole-room boundaries against binary float underflow
		# (for example 47.6 / 3.4 evaluating just below 14.0).
		var usable_width := segment.y - segment.x
		result += maxi(0, floori((usable_width + 0.0001) / maxf(0.1, minimum_room_width)))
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
	# A single contiguous front row owns the merged main entrance lobby.
	# That lobby counts as one room but occupies the width of two standard bays,
	# so reserve one bay in addition to the ordinary minimum-room calculation.
	if front_segments.size() == 1:
		front_capacity = maxi(0, front_capacity - 1)
	return clampi(front_capacity + rear_capacity, 0, 100)
