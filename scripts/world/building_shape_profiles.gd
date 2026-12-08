extends RefCounted
## Shared shape catalogue and polygon operations for procedural building generation.

const DEFAULT_SHAPE := "Square"
const SHAPES := ["Square", "Circle"]
const CORRIDOR_HALF_WIDTH := 1.6
const ROOM_EDGE_MARGIN := 0.2
const ROOM_WINDOW_BAY_CLEARANCE := 3.4
const STAIR_ROOM_WIDTH_METRES := 6.8
const STAIR_ROOM_DEPTH_METRES := 5.4
const STAIR_ROOM_MIN_X := -STAIR_ROOM_WIDTH_METRES * 0.5
const STAIR_ROOM_REAR_Z := -CORRIDOR_HALF_WIDTH - STAIR_ROOM_DEPTH_METRES
const STAIR_CLEARANCE := Rect2(
	Vector2(STAIR_ROOM_MIN_X, STAIR_ROOM_REAR_Z),
	Vector2(STAIR_ROOM_WIDTH_METRES, STAIR_ROOM_DEPTH_METRES)
)
const ELEVATOR_CORE_HALF_WIDTH := 4.0
const ELEVATOR_SHAFT_OFFSET := 1.65
const ELEVATOR_SHAFT_DEPTH := 3.15
const ELEVATOR_SHAFT_WIDTH := 4.05
const NO_CORE := Vector2(-9999.0, -9999.0)


static func normalise(value: Variant) -> String:
	var candidate := str(value)
	return candidate if SHAPES.has(candidate) else DEFAULT_SHAPE


static func get_outline(shape: String, width: float, depth: float) -> PackedVector2Array:
	var x := maxf(1.0, width * 0.5)
	var z := maxf(1.0, depth * 0.5)
	match normalise(shape):
		"Square":
			return PackedVector2Array([Vector2(-x, -z), Vector2(x, -z), Vector2(x, z), Vector2(-x, z)])
		"Circle":
			# The Circle shell wraps the complete orthogonal Square plan, so its
			# radius must reach the rectangular footprint corners.
			var radius := Vector2(width * 0.5, depth * 0.5).length()
			return _ellipse_outline(96, radius, radius)
		"Rectangle":
			var bevel := minf(width, depth) * 0.075
			return PackedVector2Array([
				Vector2(-x + bevel, -z), Vector2(x - bevel, -z),
				Vector2(x, -z + bevel), Vector2(x, z - bevel),
				Vector2(x - bevel, z), Vector2(-x + bevel, z),
				Vector2(-x, z - bevel), Vector2(-x, -z + bevel)
			])
		"Oval":
			return _ellipse_outline(64, x, z)
		"Triangle":
			return _regular_polygon(3, x, z)
		"Pentagon":
			return _regular_polygon(5, x, z)
		"Hexagon":
			return _regular_polygon(6, x, z)
		"Heptagon":
			return _regular_polygon(7, x, z)
		"Octagon":
			return _regular_polygon(8, x, z)
		"Decagon":
			return _regular_polygon(10, x, z)
		"Diamond":
			return PackedVector2Array([Vector2(0.0, -z), Vector2(x, 0.0), Vector2(0.0, z), Vector2(-x, 0.0)])
		"Star":
			return _star_outline(5, x, z, 0.43)
		"L-Shape":
			return PackedVector2Array([
				Vector2(-x, -z), Vector2(x, -z), Vector2(x, -z * 0.18),
				Vector2(-x * 0.18, -z * 0.18), Vector2(-x * 0.18, z), Vector2(-x, z)
			])
		"T-Shape":
			return PackedVector2Array([
				Vector2(-x, -z), Vector2(x, -z), Vector2(x, -z * 0.52),
				Vector2(x * 0.22, -z * 0.52), Vector2(x * 0.22, z),
				Vector2(-x * 0.22, z), Vector2(-x * 0.22, -z * 0.52), Vector2(-x, -z * 0.52)
			])
		"U-Shape":
			return PackedVector2Array([
				Vector2(-x, -z), Vector2(-x * 0.56, -z),
				Vector2(-x * 0.56, -z * 0.20), Vector2(x * 0.56, -z * 0.20),
				Vector2(x * 0.56, -z), Vector2(x, -z), Vector2(x, z), Vector2(-x, z)
			])
	return PackedVector2Array()


static func _ellipse_outline(segments: int, radius_x: float, radius_z: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for index in range(segments):
		var angle := -PI * 0.5 + TAU * float(index) / float(segments)
		result.append(Vector2(cos(angle) * radius_x, sin(angle) * radius_z))
	return result


static func _regular_polygon(sides: int, radius_x: float, radius_z: float) -> PackedVector2Array:
	return _ellipse_outline(sides, radius_x, radius_z)


static func _star_outline(points_count: int, radius_x: float, radius_z: float, inner_ratio: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for index in range(points_count * 2):
		var angle := -PI * 0.5 + TAU * float(index) / float(points_count * 2)
		var scale := 1.0 if index % 2 == 0 else inner_ratio
		result.append(Vector2(cos(angle) * radius_x * scale, sin(angle) * radius_z * scale))
	return result


static func rectangle_polygon(rectangle: Rect2) -> PackedVector2Array:
	var finish := rectangle.position + rectangle.size
	return PackedVector2Array([rectangle.position, Vector2(finish.x, rectangle.position.y), finish, Vector2(rectangle.position.x, finish.y)])


static func signed_polygon_area(polygon: PackedVector2Array) -> float:
	if polygon.size() < 3:
		return 0.0
	var sum := 0.0
	for index in range(polygon.size()):
		var a := polygon[index]
		var b := polygon[(index + 1) % polygon.size()]
		sum += a.x * b.y - b.x * a.y
	return sum * 0.5


static func polygon_area(polygon: PackedVector2Array) -> float:
	return absf(signed_polygon_area(polygon))


static func polygon_centroid(polygon: PackedVector2Array) -> Vector2:
	if polygon.is_empty():
		return Vector2.ZERO
	var center := Vector2.ZERO
	for point in polygon:
		center += point
	return center / float(polygon.size())


static func intersect_rectangle(polygon: PackedVector2Array, rectangle: Rect2) -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	if polygon.size() < 3 or rectangle.size.x <= 0.0 or rectangle.size.y <= 0.0:
		return result
	for piece in Geometry2D.intersect_polygons(polygon, rectangle_polygon(rectangle)):
		if piece.size() >= 3 and polygon_area(piece) > 0.01:
			result.append(piece)
	return result


static func subtract_rectangles(regions: Array[PackedVector2Array], cut_rectangles: Array[Rect2]) -> Array[PackedVector2Array]:
	var current: Array[PackedVector2Array] = []
	for region in regions:
		if region.size() >= 3 and polygon_area(region) > 0.01:
			current.append(region)
	for rectangle in cut_rectangles:
		var next_regions: Array[PackedVector2Array] = []
		var cutter := rectangle_polygon(rectangle)
		for region in current:
			for piece in Geometry2D.clip_polygons(region, cutter):
				if piece.size() >= 3 and polygon_area(piece) > 0.01:
					next_regions.append(piece)
		current = next_regions
	return current


static func get_horizontal_intervals(outline: PackedVector2Array, z: float) -> Array[Vector2]:
	var intersections: Array[float] = []
	for index in range(outline.size()):
		var a := outline[index]
		var b := outline[(index + 1) % outline.size()]
		if is_equal_approx(a.y, b.y):
			continue
		if (a.y <= z and b.y > z) or (b.y <= z and a.y > z):
			intersections.append(lerpf(a.x, b.x, (z - a.y) / (b.y - a.y)))
	intersections.sort()
	var result: Array[Vector2] = []
	for index in range(0, intersections.size() - 1, 2):
		if intersections[index + 1] - intersections[index] > 0.5:
			result.append(Vector2(intersections[index], intersections[index + 1]))
	return result


static func get_vertical_intervals(outline: PackedVector2Array, x: float) -> Array[Vector2]:
	var intersections: Array[float] = []
	for index in range(outline.size()):
		var a := outline[index]
		var b := outline[(index + 1) % outline.size()]
		if is_equal_approx(a.x, b.x):
			continue
		if (a.x <= x and b.x > x) or (b.x <= x and a.x > x):
			intersections.append(lerpf(a.y, b.y, (x - a.x) / (b.x - a.x)))
	intersections.sort()
	var result: Array[Vector2] = []
	for index in range(0, intersections.size() - 1, 2):
		if intersections[index + 1] - intersections[index] > 0.5:
			result.append(Vector2(intersections[index], intersections[index + 1]))
	return result


static func get_front_edge_index(outline: PackedVector2Array) -> int:
	if outline.size() < 2:
		return -1
	var best_index := 0
	var best_mid_z := -INF
	var best_length := 0.0
	for index in range(outline.size()):
		var a := outline[index]
		var b := outline[(index + 1) % outline.size()]
		var midpoint_z := (a.y + b.y) * 0.5
		var edge_length := a.distance_to(b)
		if midpoint_z > best_mid_z + 0.001 or (is_equal_approx(midpoint_z, best_mid_z) and edge_length > best_length):
			best_index = index
			best_mid_z = midpoint_z
			best_length = edge_length
	return best_index


static func _row_capacity(outline: PackedVector2Array, partition_z: float, reserve_stair: bool, minimum_room_width: float) -> int:
	var result := 0
	for interval in get_horizontal_intervals(outline, partition_z):
		if not reserve_stair:
			result += maxi(0, floori((interval.y - interval.x - ROOM_EDGE_MARGIN * 2.0) / minimum_room_width))
			continue
		# The stairwell consumes one fixed X interval. Count usable room bays
		# on either side independently; never allow a bay to span through the core.
		var left_finish := minf(interval.y, STAIR_CLEARANCE.position.x)
		var left_width := maxf(0.0, left_finish - interval.x)
		var right_start := maxf(interval.x, STAIR_CLEARANCE.end.x)
		var right_width := maxf(0.0, interval.y - right_start)
		result += maxi(0, floori((left_width - ROOM_EDGE_MARGIN * 2.0) / minimum_room_width))
		result += maxi(0, floori((right_width - ROOM_EDGE_MARGIN * 2.0) / minimum_room_width))
	return result


static func find_elevator_core_center(outline: PackedVector2Array, width: float, depth: float) -> Vector2:
	var pair_offset := ELEVATOR_CORE_HALF_WIDTH + ELEVATOR_SHAFT_OFFSET
	var half_x := ELEVATOR_SHAFT_DEPTH * 0.5
	var half_z := ELEVATOR_SHAFT_WIDTH * 0.5
	var x_limit := width * 0.5 - pair_offset - half_x
	var z_limit := depth * 0.5 - half_z - 0.25
	var best := NO_CORE
	var best_distance := INF
	for z_value in range(-floori(z_limit), floori(z_limit) + 1):
		for x_value in range(-floori(x_limit), floori(x_limit) + 1):
			var candidate := Vector2(float(x_value), float(z_value))
			var left := candidate + Vector2(-pair_offset, 0.0)
			var right := candidate + Vector2(pair_offset, 0.0)
			var left_rect := Rect2(left - Vector2(half_x, half_z), Vector2(half_x * 2.0, half_z * 2.0))
			var right_rect := Rect2(right - Vector2(half_x, half_z), Vector2(half_x * 2.0, half_z * 2.0))
			if left_rect.intersects(STAIR_CLEARANCE) or right_rect.intersects(STAIR_CLEARANCE):
				continue
			if _rect_inside(outline, left_rect) and _rect_inside(outline, right_rect):
				var distance := candidate.length_squared()
				if distance < best_distance:
					best = candidate
					best_distance = distance
	return best


static func _rect_inside(outline: PackedVector2Array, rectangle: Rect2) -> bool:
	for point in rectangle_polygon(rectangle):
		if not Geometry2D.is_point_in_polygon(point, outline):
			return false
	return Geometry2D.is_point_in_polygon(rectangle.get_center(), outline)


static func contains_rectangle(outline: PackedVector2Array, rectangle: Rect2) -> bool:
	return _rect_inside(outline, rectangle)


static func get_max_supported_rooms_per_floor(
	shape: String,
	width: float,
	depth: float,
	minimum_room_width: float = ROOM_WINDOW_BAY_CLEARANCE,
	reserve_stairwell: bool = true
) -> int:
	# Circle changes only the perimeter shell. Room counts and core clearance
	# must therefore match the same orthogonal Square interior configuration.
	if normalise(shape) == "Circle":
		return get_max_supported_rooms_per_floor("Square", width, depth, minimum_room_width, reserve_stairwell)
	var outline := get_outline(shape, width, depth)
	if reserve_stairwell and not _rect_inside(outline, STAIR_CLEARANCE):
		return 0
	var front_capacity := _row_capacity(outline, CORRIDOR_HALF_WIDTH, false, minimum_room_width)
	var rear_capacity := _row_capacity(outline, -CORRIDOR_HALF_WIDTH, reserve_stairwell, minimum_room_width)
	if normalise(shape) == DEFAULT_SHAPE:
		return clampi(front_capacity + rear_capacity, 0, 100)
	if find_elevator_core_center(outline, width, depth) == NO_CORE:
		return 0
	return clampi(front_capacity + rear_capacity, 0, 100)
