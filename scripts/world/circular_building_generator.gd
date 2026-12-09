extends RefCounted
## Circle-only geometry strategy: curved perimeter mesh is constructed directly
## from ring coordinates. Shared room/corridor layout stays orthogonal.

const SEGMENT_LENGTH := 0.45
const RING_SEGMENTS := 96

static func get_shell_radius(footprint: Vector2) -> float:
	return Vector2(footprint.x * 0.5, footprint.y * 0.5).length()

static func _angle(axis: int, fixed: float, along: float) -> float:
	var angle := atan2(along if axis == 0 else fixed, fixed if axis == 0 else along)
	# Keep the rear (-Z) elevation on the rear half of the circle. atan2 wraps
	# positive-X rear points to +PI; unwrap them so the arc follows -PI instead
	# of incorrectly crossing the front half of the building.
	if axis == 0 and fixed < 0.0 and angle > 0.0:
		angle -= TAU
	return angle

static func _coord(axis: int, angle: float, radius: float) -> float:
	return radius * (sin(angle) if axis == 0 else cos(angle))

static func _point(radius: float, angle: float, y: float) -> Vector3:
	return Vector3(sin(angle) * radius, y, cos(angle) * radius)

static func get_arc_distance(axis: int, fixed: float, a: float, b: float, footprint: Vector2) -> float:
	return absf(_angle(axis, fixed, b) - _angle(axis, fixed, a)) * get_shell_radius(footprint)

static func map_perimeter_point(point: Vector3, footprint: Vector2) -> Vector3:
	# Only calculate a runtime component's native circular placement; never warp a mesh.
	var hx := footprint.x * 0.5
	var hz := footprint.y * 0.5
	var radius := get_shell_radius(footprint)
	var front_back := absf(absf(point.z) - hz)
	var side := absf(absf(point.x) - hx)
	if minf(front_back, side) > 2.0:
		return point
	if front_back <= side:
		var z := sqrt(maxf(0.0, radius * radius - point.x * point.x))
		return Vector3(point.x, point.y, signf(point.z) * (z + absf(point.z) - hz))
	var x := sqrt(maxf(0.0, radius * radius - point.z * point.z))
	return Vector3(signf(point.x) * (x + absf(point.x) - hx), point.y, point.z)

static func _tri(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	tool.add_vertex(a)
	tool.add_vertex(b)
	tool.add_vertex(c)

static func _floor_tri(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	tool.set_uv(Vector2(a.x, a.z))
	tool.add_vertex(a)
	tool.set_uv(Vector2(b.x, b.z))
	tool.add_vertex(b)
	tool.set_uv(Vector2(c.x, c.z))
	tool.add_vertex(c)

static func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_tri(tool, a, b, c)
	_tri(tool, a, c, d)

static func _wall_span(tool: SurfaceTool, footprint: Vector2, axis: int, fixed: float, start: float, finish: float, base_y: float, height: float, thickness: float) -> void:
	if finish <= start + 0.001 or height <= 0.001:
		return
	var radius := get_shell_radius(footprint)
	var inner := radius - thickness
	var a0 := _angle(axis, fixed, start)
	var a1 := _angle(axis, fixed, finish)
	var angle_increases: bool = a1 > a0
	var count := maxi(1, ceili(absf(a1 - a0) * radius / SEGMENT_LENGTH))
	for index in range(count):
		var t0 := lerpf(a0, a1, float(index) / float(count))
		var t1 := lerpf(a0, a1, float(index + 1) / float(count))
		var ob0 := _point(radius, t0, base_y)
		var ob1 := _point(radius, t1, base_y)
		var ot1 := _point(radius, t1, base_y + height)
		var ot0 := _point(radius, t0, base_y + height)
		var ib0 := _point(inner, t0, base_y)
		var ib1 := _point(inner, t1, base_y)
		var it1 := _point(inner, t1, base_y + height)
		var it0 := _point(inner, t0, base_y + height)
		if angle_increases:
			_quad(tool, ob0, ob1, ot1, ot0)
			_quad(tool, ib1, ib0, it0, it1)
			_quad(tool, ot0, ot1, it1, it0)
			_quad(tool, ib0, ib1, ob1, ob0)
		else:
			# Reverse winding on rear/clockwise spans so outer, inner, top and
			# bottom faces keep their outward/inward/up/down normals consistent.
			_quad(tool, ob0, ot0, ot1, ob1)
			_quad(tool, ib1, it1, it0, ib0)
			_quad(tool, ot0, it0, it1, ot1)
			_quad(tool, ib0, ob0, ob1, ib1)
	var start_outer_bottom := _point(radius, a0, base_y)
	var start_inner_bottom := _point(inner, a0, base_y)
	var start_inner_top := _point(inner, a0, base_y + height)
	var start_outer_top := _point(radius, a0, base_y + height)
	var end_outer_bottom := _point(radius, a1, base_y)
	var end_inner_bottom := _point(inner, a1, base_y)
	var end_inner_top := _point(inner, a1, base_y + height)
	var end_outer_top := _point(radius, a1, base_y + height)
	if angle_increases:
		_quad(tool, start_outer_bottom, start_outer_top, start_inner_top, start_inner_bottom)
		_quad(tool, end_inner_bottom, end_inner_top, end_outer_top, end_outer_bottom)
	else:
		_quad(tool, start_outer_bottom, start_inner_bottom, start_inner_top, start_outer_top)
		_quad(tool, end_inner_bottom, end_outer_bottom, end_outer_top, end_inner_top)

static func _inner_span(tool: SurfaceTool, footprint: Vector2, axis: int, fixed: float, start: float, finish: float, base_y: float, height: float, wall_thickness: float, cladding: float) -> void:
	if finish <= start + 0.001 or height <= 0.001:
		return
	var radius := get_shell_radius(footprint) - wall_thickness - cladding * 0.5
	var a0 := _angle(axis, fixed, start)
	var a1 := _angle(axis, fixed, finish)
	var count := maxi(1, ceili(absf(a1 - a0) * radius / SEGMENT_LENGTH))
	for i in range(count):
		var t0 := lerpf(a0, a1, float(i) / count)
		var t1 := lerpf(a0, a1, float(i + 1) / count)
		_quad(tool, _point(radius, t0, base_y), _point(radius, t0, base_y + height), _point(radius, t1, base_y + height), _point(radius, t1, base_y))

static func _opening_interval(axis: int, fixed: float, center: float, width: float, footprint: Vector2) -> Vector2:
	var radius := get_shell_radius(footprint)
	var theta := _angle(axis, fixed, center)
	var half := maxf(0.02, width) * 0.5 / radius
	var a := _coord(axis, theta - half, radius)
	var b := _coord(axis, theta + half, radius)
	return Vector2(minf(a, b), maxf(a, b))

static func _openings(owner: Node, axis: int, fixed: float, start: float, finish: float, windows: Array, entry: bool, entry_center: float, floor_y: float, balcony: Array, footprint: Vector2, cfg: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var floor_index := roundi(floor_y / float(cfg["floor_height"]))
	for center_value in windows:
		var center := float(center_value)
		var interval := _opening_interval(axis, fixed, center, float(owner.call("_get_window_opening_width", axis, floor_index, center)), footprint)
		result.append({"start": interval.x, "finish": interval.y, "kind": "window", "priority": 3})
	if entry:
		var interval := _opening_interval(axis, fixed, entry_center, float(owner.call("_get_front_entry_door_width")), footprint)
		result.append({"start": interval.x, "finish": interval.y, "kind": "door", "priority": 0})
	for center_value in balcony:
		var interval := _opening_interval(axis, fixed, float(center_value), float(cfg["balcony_door_width"]), footprint)
		result.append({"start": interval.x, "finish": interval.y, "kind": "balcony", "priority": 2})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["priority"]) != int(b["priority"]):
			return int(a["priority"]) < int(b["priority"])
		return float(a["start"]) < float(b["start"])
	)
	var accepted: Array[Dictionary] = []
	for item in result:
		var first := maxf(start, float(item["start"]))
		var last := minf(finish, float(item["finish"]))
		if last - first < 0.02:
			continue
		var overlap := false
		for existing in accepted:
			if first < float(existing["finish"]) + 0.03 and last > float(existing["start"]) - 0.03:
				overlap = true
				break
		if not overlap:
			var record := item.duplicate()
			record["start"] = first
			record["finish"] = last
			accepted.append(record)
	accepted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["start"]) < float(b["start"]))
	return accepted

static func append_opening_wall(owner: Node, tool: SurfaceTool, axis: int, fixed: float, start: float, finish: float, windows: Array, entry: bool, entry_center: float, wall_height: float, floor_y: float, _elevator: bool, balcony: Array, _stair: bool, cfg: Dictionary) -> void:
	var footprint: Vector2 = owner.get("building_size")
	var openings := _openings(owner, axis, fixed, start, finish, windows, entry, entry_center, floor_y, balcony, footprint, cfg)
	var cursor := start
	for opening in openings:
		var first := float(opening["start"])
		var last := float(opening["finish"])
		if first > cursor:
			_wall_span(tool, footprint, axis, fixed, cursor, first, floor_y, wall_height, float(cfg["wall_thickness"]))
		var kind := str(opening["kind"])
		if kind == "window":
			var sill := float(cfg["window_bottom"])
			var win_height := float(cfg["window_height"])
			_wall_span(tool, footprint, axis, fixed, first, last, floor_y, sill, float(cfg["wall_thickness"]))
			if wall_height > sill + win_height:
				_wall_span(tool, footprint, axis, fixed, first, last, floor_y + sill + win_height, wall_height - sill - win_height, float(cfg["wall_thickness"]))
		else:
			var door_height := float(cfg["balcony_door_height"]) if kind == "balcony" else float(cfg["door_height"])
			if wall_height > door_height:
				_wall_span(tool, footprint, axis, fixed, first, last, floor_y + door_height, wall_height - door_height, float(cfg["wall_thickness"]))
		cursor = maxf(cursor, last)
	if cursor < finish:
		_wall_span(tool, footprint, axis, fixed, cursor, finish, floor_y, wall_height, float(cfg["wall_thickness"]))

static func append_inner_cladding(owner: Node, tool: SurfaceTool, axis: int, fixed: float, start: float, finish: float, windows: Array, entry: bool, entry_center: float, floor_y: float, balcony: Array, cfg: Dictionary) -> int:
	var footprint: Vector2 = owner.get("building_size")
	var wall_height := float(cfg["wall_height"])
	var wall_thickness := float(cfg["wall_thickness"])
	var cladding := float(cfg["cladding_thickness"])
	var base_y := floor_y - float(cfg["floor_embed"])
	var openings := _openings(owner, axis, fixed, start, finish, windows, entry, entry_center, floor_y, balcony, footprint, cfg)
	var cursor := start
	var panel_count := 0
	for opening in openings:
		var first := float(opening["start"])
		var last := float(opening["finish"])
		if first > cursor:
			_inner_span(tool, footprint, axis, fixed, cursor, first, base_y, wall_height, wall_thickness, cladding)
			panel_count += 1
		var kind := str(opening["kind"])
		if kind == "window":
			var sill := float(cfg["window_bottom"])
			var win_height := float(cfg["window_height"])
			_inner_span(tool, footprint, axis, fixed, first, last, base_y, sill, wall_thickness, cladding)
			_inner_span(tool, footprint, axis, fixed, first, last, base_y + sill + win_height, wall_height - sill - win_height, wall_thickness, cladding)
			panel_count += 2
		else:
			var door_height := float(cfg["balcony_door_height"]) if kind == "balcony" else float(cfg["door_height"])
			_inner_span(tool, footprint, axis, fixed, first, last, base_y + door_height, wall_height - door_height, wall_thickness, cladding)
			panel_count += 1
		cursor = maxf(cursor, last)
	if cursor < finish:
		_inner_span(tool, footprint, axis, fixed, cursor, finish, base_y, wall_height, wall_thickness, cladding)
		panel_count += 1
	return panel_count

static func _oriented_box(tool: SurfaceTool, box: BoxMesh, size: Vector3, center: Vector3, basis: Basis) -> void:
	tool.append_from(box, 0, Transform3D(basis.scaled(size), center))

static func append_window_frames(owner: Node, tool: SurfaceTool, box: BoxMesh, axis: int, fixed: float, centers: Array, floor_y: float, cfg: Dictionary) -> void:
	var footprint: Vector2 = owner.get("building_size")
	var radius := get_shell_radius(footprint)
	var floor_index := roundi(floor_y / float(cfg["floor_height"]))
	var elevation := "rear" if axis == 0 and fixed < 0.0 else "front" if axis == 0 else "left" if fixed < 0.0 else "right"
	var center_y := floor_y + float(cfg["window_bottom"]) + float(cfg["window_height"]) * 0.5
	var frame_width := float(cfg["frame_width"])
	for i in range(centers.size()):
		var center := float(centers[i])
		var width := float(owner.call("_get_window_opening_width", axis, floor_index, center))
		if not bool(owner.call("_is_window_opening_room_owned", axis, floor_index, elevation, center)):
			continue
		var room_id := str(owner.call("_get_window_adjacent_room_id", axis, floor_index, fixed, center))
		if room_id.is_empty():
			continue
		var angle := _angle(axis, fixed, center)
		var outward := Basis(Vector3.UP, angle)
		var inward := Basis(Vector3.UP, angle + PI)
		var frame_center := _point(radius + 0.015, angle, center_y)
		var pane_center := _point(radius - 0.07, angle, center_y)
		var glass_width := width - frame_width * 2.0 - 0.04
		var glass_height := float(cfg["window_height"]) - frame_width * 2.0 - 0.04
		var records: Array = owner.get("window_data")
		records.append({
			"window_id": "F%02d-%s-%02d" % [floor_index + 1, elevation.to_upper(), i + 1],
			"floor_index": floor_index, "elevation": elevation, "axis": axis,
			"fixed_wall_position": fixed, "center_along_wall": center, "adjacent_room_id": room_id,
			"frame_center": frame_center, "pane_center": pane_center,
			"frame_normal_position": radius + 0.015, "glass_normal_position": radius - 0.07,
			"glass_width": glass_width, "opening_width": width, "glass_height": glass_height,
			"base_basis": inward, "sliding_panel_width": glass_width * 0.5,
			"horizontal_axis": inward * Vector3.RIGHT
		})
		for side in [-1.0, 1.0]:
			_oriented_box(tool, box, Vector3(frame_width, float(cfg["window_height"]), float(cfg["frame_depth"])),
				frame_center + outward.x * side * (width * 0.5 - frame_width * 0.5), outward)
			_oriented_box(tool, box, Vector3(width, frame_width, float(cfg["frame_depth"])),
				frame_center + Vector3.UP * side * (float(cfg["window_height"]) * 0.5 - frame_width * 0.5), outward)

static func append_window_details(owner: Node, tool: SurfaceTool, box: BoxMesh, axis: int, fixed: float, centers: Array, floor_y: float, cfg: Dictionary) -> void:
	var radius := get_shell_radius(owner.get("building_size"))
	var floor_index := roundi(floor_y / float(cfg["floor_height"]))
	var frame_width := float(cfg["frame_width"])
	var center_y := floor_y + float(cfg["window_bottom"]) + float(cfg["window_height"]) * 0.5
	var glass_height := float(cfg["window_height"]) - frame_width * 2.0 - 0.04
	for value in centers:
		var center := float(value)
		var width := float(owner.call("_get_window_opening_width", axis, floor_index, center))
		var glass_width := width - frame_width * 2.0 - 0.04
		var angle := _angle(axis, fixed, center)
		var basis := Basis(Vector3.UP, angle)
		for side_value in [-1.0, 1.0]:
			var side: float = float(side_value)
			var track_y: float = center_y + side * (glass_height * 0.5 - float(cfg["track_height"]) * 0.5)
			_oriented_box(tool, box, Vector3(glass_width, float(cfg["track_height"]), float(cfg["track_depth"])), _point(radius - 0.015, angle, track_y), basis)
			var seal_offset := glass_width * 0.5 - float(cfg["seal_width"]) * 0.5
			_oriented_box(tool, box, Vector3(float(cfg["seal_width"]), glass_height - float(cfg["track_height"]) * 2.0, float(cfg["seal_depth"])),
				_point(radius - 0.088, angle, center_y) + basis.x * side * seal_offset, basis)
		var sill_y := center_y - float(cfg["window_height"]) * 0.5 + float(cfg["sill_height"]) * 0.5
		_oriented_box(tool, box, Vector3(width - 0.10, float(cfg["sill_height"]), float(cfg["sill_depth"])), _point(radius + 0.04, angle, sill_y), basis)

static func append_balcony_visuals(owner: Node, deck: SurfaceTool, metal: SurfaceTool, glass: SurfaceTool, collision: SurfaceTool, box: BoxMesh, cfg: Dictionary) -> void:
	var footprint: Vector2 = owner.get("building_size")
	var radius := get_shell_radius(footprint)
	for balcony in owner.get("balcony_data"):
		var floor_y := float(balcony.get("floor_y", 0.0))
		var fixed := float(balcony.get("fixed_wall_position", footprint.y * 0.5))
		var center := float(balcony.get("center_along_wall", 0.0))
		var angle := _angle(0, fixed, center)
		var basis := Basis(Vector3.UP, angle)
		var width := float(cfg["balcony_width"])
		var depth := float(cfg["balcony_depth"])
		var slab := float(cfg["balcony_slab"])
		var outer := radius + depth - 0.08
		var slab_center := _point(radius + depth * 0.5 - 0.015, angle, floor_y - slab * 0.5)
		_oriented_box(deck, box, Vector3(width, slab, depth), slab_center, basis)
		_oriented_box(collision, box, Vector3(width, slab, depth), slab_center, basis)
		var fascia_center := _point(outer, angle, floor_y - 0.10)
		_oriented_box(deck, box, Vector3(width, 0.20, 0.11), fascia_center, basis)
		_oriented_box(collision, box, Vector3(width, 0.20, 0.11), fascia_center, basis)
		var rail_height := float(cfg["balcony_rail"])
		var glass_height := float(cfg["balcony_glass_height"])
		var glass_y := floor_y + float(cfg["balcony_glass_bottom"]) + glass_height * 0.5
		var panel_width := (width - 0.28) * 0.5
		for side_value in [-1.0, 1.0]:
			var side: float = float(side_value)
			var panel_center: Vector3 = _point(outer, angle, glass_y) + basis.x * side * (panel_width * 0.5 + 0.035)
			_oriented_box(glass, box, Vector3(panel_width, glass_height, 0.045), panel_center, basis)
			_oriented_box(collision, box, Vector3(panel_width, glass_height, 0.045), panel_center, basis)
			var side_center: Vector3 = _point(radius + depth * 0.5 - 0.04, angle, glass_y) + basis.x * side * (width * 0.5 - 0.045)
			_oriented_box(glass, box, Vector3(0.045, glass_height, depth - 0.20), side_center, basis)
			_oriented_box(collision, box, Vector3(0.045, glass_height, depth - 0.20), side_center, basis)
		var rail_center := _point(outer, angle, floor_y + rail_height)
		_oriented_box(metal, box, Vector3(width + 0.10, 0.075, 0.085), rail_center, basis)
		_oriented_box(collision, box, Vector3(width + 0.10, 0.075, 0.085), rail_center, basis)

static func append_room_floor_extension(owner: Node, tool: SurfaceTool, floor_y: float, left_x: float, right_x: float, is_front_row: bool, finish_only: bool, cfg: Dictionary) -> void:
	if right_x <= left_x + 0.001:
		return
	var footprint: Vector2 = owner.get("building_size")
	var radius := get_shell_radius(footprint)
	var half_depth := footprint.y * 0.5
	var side_sign := 1.0 if is_front_row else -1.0
	var inner_z := side_sign * half_depth
	var segment_count := maxi(2, ceili((right_x - left_x) / 1.0))
	for segment_index in range(segment_count):
		var x0 := lerpf(left_x, right_x, float(segment_index) / float(segment_count))
		var x1 := lerpf(left_x, right_x, float(segment_index + 1) / float(segment_count))
		var boundary0 := sqrt(maxf(0.0, radius * radius - x0 * x0))
		var boundary1 := sqrt(maxf(0.0, radius * radius - x1 * x1))
		var outer_z0 := side_sign * maxf(half_depth, boundary0 - float(cfg["wall_thickness"]) * 0.5)
		var outer_z1 := side_sign * maxf(half_depth, boundary1 - float(cfg["wall_thickness"]) * 0.5)
		if absf(outer_z0 - inner_z) <= 0.001 and absf(outer_z1 - inner_z) <= 0.001:
			continue
		var top_y := floor_y + (float(cfg["floor_finish_offset"]) if finish_only else 0.0)
		var p0 := Vector3(x0, top_y, inner_z)
		var p1 := Vector3(x0, top_y, outer_z0)
		var p2 := Vector3(x1, top_y, outer_z1)
		var p3 := Vector3(x1, top_y, inner_z)
		if is_front_row:
			_floor_tri(tool, p0, p1, p2)
			_floor_tri(tool, p0, p2, p3)
		else:
			_floor_tri(tool, p0, p2, p1)
			_floor_tri(tool, p0, p3, p2)
		if finish_only:
			continue
		var bottom_y := floor_y - float(cfg["floor_slab"])
		var q0 := Vector3(x0, bottom_y, inner_z)
		var q1 := Vector3(x0, bottom_y, outer_z0)
		var q2 := Vector3(x1, bottom_y, outer_z1)
		var q3 := Vector3(x1, bottom_y, inner_z)
		if is_front_row:
			_floor_tri(tool, q0, q2, q1)
			_floor_tri(tool, q0, q3, q2)
			_floor_tri(tool, p1, q1, q2)
			_floor_tri(tool, p1, q2, p2)
		else:
			_floor_tri(tool, q0, q1, q2)
			_floor_tri(tool, q0, q2, q3)
			_floor_tri(tool, p1, q2, q1)
			_floor_tri(tool, p1, p2, q2)


static func append_room_flat_ceiling_extension(owner: Node, tool: SurfaceTool, ceiling_y: float, left_x: float, right_x: float, is_front_row: bool, cfg: Dictionary) -> void:
	if right_x <= left_x + 0.001:
		return
	var footprint: Vector2 = owner.get("building_size")
	var radius := get_shell_radius(footprint)
	var half_depth := footprint.y * 0.5
	var side_sign := 1.0 if is_front_row else -1.0
	var join_overlap := float(cfg["ceiling_join_overlap"])
	var inner_z := side_sign * (half_depth - join_overlap)
	var wall_half := float(cfg["wall_thickness"]) * 0.5
	var segment_count := maxi(2, ceili((right_x - left_x) / 1.0))
	for segment_index in range(segment_count):
		var x0 := lerpf(left_x, right_x, float(segment_index) / float(segment_count))
		var x1 := lerpf(left_x, right_x, float(segment_index + 1) / float(segment_count))
		var boundary0 := sqrt(maxf(0.0, radius * radius - x0 * x0))
		var boundary1 := sqrt(maxf(0.0, radius * radius - x1 * x1))
		var outer_z0 := side_sign * maxf(absf(inner_z), boundary0 - wall_half - join_overlap)
		var outer_z1 := side_sign * maxf(absf(inner_z), boundary1 - wall_half - join_overlap)
		if absf(outer_z0 - inner_z) <= 0.001 and absf(outer_z1 - inner_z) <= 0.001:
			continue
		var p0 := Vector3(x0, ceiling_y, inner_z)
		var p1 := Vector3(x0, ceiling_y, outer_z0)
		var p2 := Vector3(x1, ceiling_y, outer_z1)
		var p3 := Vector3(x1, ceiling_y, inner_z)
		if is_front_row:
			_floor_tri(tool, p0, p2, p1)
			_floor_tri(tool, p0, p3, p2)
		else:
			_floor_tri(tool, p0, p1, p2)
			_floor_tri(tool, p0, p2, p3)


static func append_room_side_floor_extension(owner: Node, tool: SurfaceTool, floor_y: float, start_z: float, finish_z: float, is_right_side: bool, finish_only: bool, cfg: Dictionary) -> void:
	if finish_z <= start_z + 0.001:
		return
	var footprint: Vector2 = owner.get("building_size")
	var radius := get_shell_radius(footprint)
	var half_width := footprint.x * 0.5
	var side_sign := 1.0 if is_right_side else -1.0
	var inner_x := side_sign * half_width
	var segment_count := maxi(2, ceili((finish_z - start_z) / 1.0))
	for segment_index in range(segment_count):
		var z0 := lerpf(start_z, finish_z, float(segment_index) / float(segment_count))
		var z1 := lerpf(start_z, finish_z, float(segment_index + 1) / float(segment_count))
		var boundary0 := sqrt(maxf(0.0, radius * radius - z0 * z0))
		var boundary1 := sqrt(maxf(0.0, radius * radius - z1 * z1))
		var outer_x0 := side_sign * maxf(half_width, boundary0 - float(cfg["wall_thickness"]) * 0.5)
		var outer_x1 := side_sign * maxf(half_width, boundary1 - float(cfg["wall_thickness"]) * 0.5)
		if absf(outer_x0 - inner_x) <= 0.001 and absf(outer_x1 - inner_x) <= 0.001:
			continue
		var top_y := floor_y + (float(cfg["floor_finish_offset"]) if finish_only else 0.0)
		var p0 := Vector3(inner_x, top_y, z0)
		var p1 := Vector3(outer_x0, top_y, z0)
		var p2 := Vector3(outer_x1, top_y, z1)
		var p3 := Vector3(inner_x, top_y, z1)
		if is_right_side:
			_floor_tri(tool, p0, p2, p1)
			_floor_tri(tool, p0, p3, p2)
		else:
			_floor_tri(tool, p0, p1, p2)
			_floor_tri(tool, p0, p2, p3)
		if finish_only:
			continue
		var bottom_y := floor_y - float(cfg["floor_slab"])
		var q0 := Vector3(inner_x, bottom_y, z0)
		var q1 := Vector3(outer_x0, bottom_y, z0)
		var q2 := Vector3(outer_x1, bottom_y, z1)
		var q3 := Vector3(inner_x, bottom_y, z1)
		if is_right_side:
			_floor_tri(tool, q0, q1, q2)
			_floor_tri(tool, q0, q2, q3)
			_floor_tri(tool, p1, p2, q2)
			_floor_tri(tool, p1, q2, q1)
		else:
			_floor_tri(tool, q0, q2, q1)
			_floor_tri(tool, q0, q3, q2)
			_floor_tri(tool, p1, q2, p2)
			_floor_tri(tool, p1, q1, q2)


static func append_room_side_flat_ceiling_extension(owner: Node, tool: SurfaceTool, ceiling_y: float, start_z: float, finish_z: float, is_right_side: bool, cfg: Dictionary) -> void:
	if finish_z <= start_z + 0.001:
		return
	var footprint: Vector2 = owner.get("building_size")
	var radius := get_shell_radius(footprint)
	var half_width := footprint.x * 0.5
	var side_sign := 1.0 if is_right_side else -1.0
	var join_overlap := float(cfg["ceiling_join_overlap"])
	var wall_half := float(cfg["wall_thickness"]) * 0.5
	var inner_x := side_sign * (half_width - join_overlap)
	var segment_count := maxi(2, ceili((finish_z - start_z) / 1.0))
	for segment_index in range(segment_count):
		var z0 := lerpf(start_z, finish_z, float(segment_index) / float(segment_count))
		var z1 := lerpf(start_z, finish_z, float(segment_index + 1) / float(segment_count))
		var boundary0 := sqrt(maxf(0.0, radius * radius - z0 * z0))
		var boundary1 := sqrt(maxf(0.0, radius * radius - z1 * z1))
		var outer_x0 := side_sign * maxf(absf(inner_x), boundary0 - wall_half - join_overlap)
		var outer_x1 := side_sign * maxf(absf(inner_x), boundary1 - wall_half - join_overlap)
		if absf(outer_x0 - inner_x) <= 0.001 and absf(outer_x1 - inner_x) <= 0.001:
			continue
		var p0 := Vector3(inner_x, ceiling_y, z0)
		var p1 := Vector3(outer_x0, ceiling_y, z0)
		var p2 := Vector3(outer_x1, ceiling_y, z1)
		var p3 := Vector3(inner_x, ceiling_y, z1)
		if is_right_side:
			_floor_tri(tool, p0, p1, p2)
			_floor_tri(tool, p0, p2, p3)
		else:
			_floor_tri(tool, p0, p2, p1)
			_floor_tri(tool, p0, p3, p2)


static func _append_full_circle_band(tool: SurfaceTool, footprint: Vector2, y: float, height: float, outer_offset: float, radial_thickness: float) -> void:
	var outer_radius := get_shell_radius(footprint) + outer_offset
	var inner_radius := outer_radius - radial_thickness
	for index in range(RING_SEGMENTS):
		var a0 := TAU * float(index) / float(RING_SEGMENTS)
		var a1 := TAU * float(index + 1) / float(RING_SEGMENTS)
		_quad(tool, _point(outer_radius, a0, y), _point(outer_radius, a1, y), _point(outer_radius, a1, y + height), _point(outer_radius, a0, y + height))
		_quad(tool, _point(inner_radius, a1, y), _point(inner_radius, a0, y), _point(inner_radius, a0, y + height), _point(inner_radius, a1, y + height))
		_quad(tool, _point(outer_radius, a0, y + height), _point(outer_radius, a1, y + height), _point(inner_radius, a1, y + height), _point(inner_radius, a0, y + height))
		_quad(tool, _point(inner_radius, a0, y), _point(inner_radius, a1, y), _point(outer_radius, a1, y), _point(outer_radius, a0, y))


static func append_architectural_identity(owner: Node, tool: SurfaceTool, unit_box: BoxMesh, cfg: Dictionary) -> void:
	var footprint: Vector2 = owner.get("building_size")
	var pier_height := float(owner.get("building_total_height")) - float(cfg["floor_slab"])
	var pier_center_y := pier_height * 0.5 - float(cfg["floor_embed"])
	var front_piers: Array = owner.call("_get_long_facade_pier_x_centers", true)
	var rear_piers: Array = owner.call("_get_long_facade_pier_x_centers", false)
	var short_piers: Array = owner.call("_get_short_facade_pier_z_centers")
	for fixed_position in [-footprint.y * 0.5 - 0.26, footprint.y * 0.5 + 0.26]:
		var centres: Array = front_piers if fixed_position > 0.0 else rear_piers
		for along_value in centres:
			var perimeter_point := map_perimeter_point(Vector3(float(along_value), 0.0, fixed_position), footprint)
			var angle := atan2(perimeter_point.x, perimeter_point.z)
			var basis := Basis(Vector3.UP, angle)
			_oriented_box(tool, unit_box,
				Vector3(float(cfg["long_pier_width"]), pier_height, 0.58),
				Vector3(perimeter_point.x, pier_center_y, perimeter_point.z), basis)
	for fixed_position in [-footprint.x * 0.5 - 0.26, footprint.x * 0.5 + 0.26]:
		for along_value in short_piers:
			var perimeter_point := map_perimeter_point(Vector3(fixed_position, 0.0, float(along_value)), footprint)
			var angle := atan2(perimeter_point.x, perimeter_point.z)
			var basis := Basis(Vector3.UP, angle)
			_oriented_box(tool, unit_box,
				Vector3(0.64, pier_height, 0.58),
				Vector3(perimeter_point.x, pier_center_y, perimeter_point.z), basis)
	var floors := int(owner.get("floor_count"))
	for floor_index in range(1, floors):
		_append_full_circle_band(tool, footprint,
			float(floor_index) * float(cfg["floor_height"]) - 0.08, 0.20, 0.18, 0.46)
	if floors <= 4:
		_append_full_circle_band(tool, footprint,
			float(owner.get("building_total_height")) - 0.34, 0.32, 0.20, 0.64)


static func append_circular_roof(owner: Node, building: Node3D) -> void:
	var footprint: Vector2 = owner.get("building_size")
	var radius := get_shell_radius(footprint) + 0.65
	var rise := clampf(minf(footprint.x, footprint.y) * 0.18, 3.8, 5.5)
	var cap_radius := 0.45
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(RING_SEGMENTS):
		var a0 := TAU * float(i) / RING_SEGMENTS
		var a1 := TAU * float(i + 1) / RING_SEGMENTS
		var p0 := _point(radius, a0, 0.0)
		var p1 := _point(radius, a1, 0.0)
		var q0 := _point(cap_radius, a0, rise)
		var q1 := _point(cap_radius, a1, rise)
		_quad(tool, p0, p1, q1, q0)
		_tri(tool, Vector3(0.0, rise, 0.0), q0, q1)
	tool.generate_normals()
	tool.index()
	var mesh := tool.commit()
	if mesh == null or mesh.get_surface_count() != 1:
		push_error("[CircularBuildingGenerator] Circular hip roof could not be generated.")
		return
	var root := Node3D.new()
	root.name = "AutomaticHipRoof"
	root.position.y = float(owner.get("building_total_height"))
	var visual := MeshInstance3D.new()
	visual.name = "AutomaticHipRoofMesh"
	visual.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#34383B")
	mat.roughness = 0.78
	mat.metallic = 0.08
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	visual.material_override = mat
	root.add_child(visual)
	visual.create_trimesh_collision()
	building.add_child(root)
	building.set_meta("roof_generated", true)
	building.set_meta("roof_profile", "circular_hip_roof")
	building.set_meta("roof_material_profile", "dark_charcoal_matte")
	building.set_meta("roof_drainage_profile", "continuous_circular_sloped_runoff")

static func configure_building(building: Node3D, footprint: Vector2) -> void:
	var radius := get_shell_radius(footprint)
	building.set_meta("building_shape", "Circle")
	building.set_meta("building_shape_generator", "CircularBuildingGenerator")
	building.set_meta("building_shape_generator_version", 1)
	building.set_meta("building_shape_geometry_profile", "native_circular_perimeter_with_orthogonal_shared_interior")
	building.set_meta("circular_footprint_enabled", true)
	building.set_meta("circular_central_void", false)
	building.set_meta("circular_radius_metres", radius)
	building.set_meta("circular_diameter_metres", radius * 2.0)
	building.set_meta("circular_floor_surface_is_solid", true)
	building.set_meta("circular_shell_outer_face_curved", true)
	building.set_meta("circular_shell_inner_face_curved", true)
	building.set_meta("circular_room_and_corridor_geometry_warped", false)
	building.set_meta("circular_internal_partition_geometry_preserved", true)
	building.set_meta("circular_room_doors_preserved", true)
	building.set_meta("circular_geometry_generated_natively", true)

static func configure_factory(owner: Node, footprint: Vector2) -> void:
	var radius := get_shell_radius(footprint)
	owner.set_meta("circular_building_geometry_generated", true)
	owner.set_meta("circular_building_diameter_metres", radius * 2.0)
	owner.set_meta("circular_building_shell_radius_metres", radius)
