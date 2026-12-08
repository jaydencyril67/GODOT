extends RefCounted
## Parametric suspended POP gypsum ceiling skins.
## The visible gypsum skin is lowered beneath the structural floor slab. Its
## vertices are merged into the floor render batch for mobile-friendly drawing,
## while the structural slab remains above it and the concealed cavity stays hidden.

const SURFACE_INSET_METRES := 0.012
const SUSPENDED_DROP_METRES := 0.18
const PERIMETER_RECESS_DEPTH_METRES := 0.22
## Slightly coarser tessellation keeps the full ten-floor POP skin within a mobile-friendly mesh budget.
const MAX_GRID_SPACING_METRES := 0.25
const ROOM_DESIGNS := [
	"Double-Step Cove Tray",
	"Modern Coffered Grid",
	"Circular Medallion Feature"
]

static func get_profile_name(design_name: String) -> String:
	match design_name:
		"Double-Step Cove Tray":
			return "real_world_pop_gypsum_double_step_tray_recessed_shadow_gap_concealed_cove"
		"Modern Coffered Grid":
			return "real_world_pop_gypsum_modern_coffered_grid_bevelled_recessed_panels"
		"Circular Medallion Feature":
			return "real_world_pop_gypsum_circular_medallion_concentric_beaded_moulding"
	return ""


static func append_room_ceiling_base_surface(
	tool: SurfaceTool,
	design_name: String,
	target_bounds: Rect2,
	ceiling_y: float
) -> void:
	if not ROOM_DESIGNS.has(design_name) or target_bounds.size.x <= 0.6 or target_bounds.size.y <= 0.6:
		return
	var center := target_bounds.position + target_bounds.size * 0.5
	var medallion_centres: Array[Vector2] = [Vector2.ZERO]
	_append_deformed_rect_surface(
		tool, design_name, target_bounds.size.x, target_bounds.size.y,
		center, ceiling_y, medallion_centres
	)


static func append_room_ceiling_surface(
	tool: SurfaceTool,
	design_name: String,
	target_bounds: Rect2,
	ceiling_y: float
) -> void:
	if not ROOM_DESIGNS.has(design_name) or target_bounds.size.x <= 0.6 or target_bounds.size.y <= 0.6:
		return
	var center := target_bounds.position + target_bounds.size * 0.5
	var medallion_centres: Array[Vector2] = [Vector2.ZERO]
	append_room_ceiling_base_surface(tool, design_name, target_bounds, ceiling_y)
	_append_room_design_mouldings(tool, design_name, target_bounds, center, ceiling_y, medallion_centres)


static func append_corridor_ceiling_surface(
	tool: SurfaceTool,
	design_name: String,
	corridor_length: float,
	corridor_width: float,
	ceiling_y: float,
	fixture_centres: Array
) -> void:
	if not ROOM_DESIGNS.has(design_name) or corridor_length <= 1.0 or corridor_width <= 1.0:
		return
	var medallion_centres: Array[Vector2] = []
	for centre_value in fixture_centres:
		medallion_centres.append(Vector2(float(centre_value), 0.0))
	if medallion_centres.is_empty():
		medallion_centres.append(Vector2.ZERO)
	var corridor_bounds := Rect2(
		Vector2(-corridor_length * 0.5, -corridor_width * 0.5),
		Vector2(corridor_length, corridor_width)
	)
	_append_deformed_rect_surface(
		tool, design_name, corridor_length, corridor_width,
		Vector2.ZERO, ceiling_y, medallion_centres
	)
	_append_room_design_mouldings(tool, design_name, corridor_bounds, Vector2.ZERO, ceiling_y, medallion_centres)


static func append_room_cove_lights(
	tool: SurfaceTool,
	_box: BoxMesh,
	bounds: Rect2,
	ceiling_y: float,
	_design_name: String
) -> int:
	if bounds.size.x <= 1.0 or bounds.size.y <= 1.0:
		return 0
	var horizontal := bounds.size.x - 0.76
	var vertical := bounds.size.y - 0.76
	if horizontal <= 0.4 or vertical <= 0.4:
		return 0
	var y := ceiling_y - 0.145
	var inset_x := bounds.position.x + 0.38
	var inset_z := bounds.position.y + 0.38
	var center_x := bounds.position.x + bounds.size.x * 0.5
	var center_z := bounds.position.y + bounds.size.y * 0.5
	_append_led_channel(tool, Vector3(center_x, y, inset_z), horizontal, true)
	_append_led_channel(tool, Vector3(center_x, y, bounds.end.y - 0.38), horizontal, true)
	_append_led_channel(tool, Vector3(inset_x, y, center_z), vertical, false)
	_append_led_channel(tool, Vector3(bounds.end.x - 0.38, y, center_z), vertical, false)
	return 4


static func append_corridor_cove_lights(
	tool: SurfaceTool,
	_box: BoxMesh,
	corridor_length: float,
	corridor_width: float,
	ceiling_y: float
) -> int:
	var length := corridor_length - 1.0
	if length <= 1.0 or corridor_width <= 1.0:
		return 0
	var offset := corridor_width * 0.5 - 0.34
	var y := ceiling_y - 0.14
	_append_led_channel(tool, Vector3(0.0, y, -offset), length, true)
	_append_led_channel(tool, Vector3(0.0, y, offset), length, true)
	return 2



## Add physical gypsum mouldings to the same underside mesh.  These remain
## inside each room/corridor footprint, so they cannot bridge the stair void or
## spill across partitions.  Box and ring details are deliberately low-poly.
static func _append_room_design_mouldings(
	tool: SurfaceTool,
	design_name: String,
	bounds: Rect2,
	center: Vector2,
	ceiling_y: float,
	medallion_centres: Array[Vector2]
) -> void:
	if bounds.size.x <= 1.2 or bounds.size.y <= 1.2:
		return
	match design_name:
		"Double-Step Cove Tray":
			_append_double_step_mouldings(tool, bounds, ceiling_y)
		"Modern Coffered Grid":
			_append_coffered_mouldings(tool, bounds, ceiling_y)
		"Circular Medallion Feature":
			_append_medallion_mouldings(tool, bounds, center, ceiling_y, medallion_centres)


static func _append_double_step_mouldings(tool: SurfaceTool, bounds: Rect2, ceiling_y: float) -> void:
	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	# Three true plaster returns create the characteristic stepped tray edge.
	_append_box_ring(tool, unit_box, bounds, 0.045, 0.18, 0.070, ceiling_y - 0.220)
	_append_box_ring(tool, unit_box, bounds, 0.275, 0.105, 0.052, ceiling_y - 0.175)
	_append_box_ring(tool, unit_box, bounds, 0.485, 0.045, 0.034, ceiling_y - 0.145)


static func _append_coffered_mouldings(tool: SurfaceTool, bounds: Rect2, ceiling_y: float) -> void:
	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	var beam_width := 0.17
	var beam_height := 0.078
	var center_x := bounds.position.x + bounds.size.x * 0.5
	var center_z := bounds.position.y + bounds.size.y * 0.5
	# Continuous perimeter cornice and the three-by-two structural-looking ribs.
	_append_box_ring(tool, unit_box, bounds, 0.045, 0.13, 0.065, ceiling_y - 0.190)
	_append_box_run(
		tool, unit_box,
		Vector3(beam_width, beam_height, bounds.size.y - 0.22),
		Vector3(center_x, ceiling_y - 0.235, center_z)
	)
	for row in range(1, 3):
		var row_z := bounds.position.y + bounds.size.y * float(row) / 3.0
		_append_box_run(
			tool, unit_box,
			Vector3(bounds.size.x - 0.22, beam_height, beam_width),
			Vector3(center_x, ceiling_y - 0.235, row_z)
		)
	# Fine, inset moulding around every recessed panel gives each coffer a
	# finished plaster edge instead of leaving six plain rectangular holes.
	var column_pitch := bounds.size.x * 0.5
	var row_pitch := bounds.size.y / 3.0
	for column in range(2):
		for row in range(3):
			var left_inset := 0.075 if column == 0 else beam_width * 0.5 + 0.075
			var top_inset := 0.075 if row == 0 else beam_width * 0.5 + 0.075
			var cell_bounds := Rect2(
				Vector2(
					bounds.position.x + float(column) * column_pitch + left_inset,
					bounds.position.y + float(row) * row_pitch + top_inset
				),
				Vector2(
					column_pitch - beam_width * 0.5 - 0.15,
					row_pitch - beam_width * 0.5 - 0.15
				)
			)
			if cell_bounds.size.x > 0.65 and cell_bounds.size.y > 0.55:
				_append_box_ring(tool, unit_box, cell_bounds, 0.035, 0.032, 0.026, ceiling_y - 0.052)


static func _append_medallion_mouldings(
	tool: SurfaceTool,
	bounds: Rect2,
	center: Vector2,
	ceiling_y: float,
	medallion_centres: Array[Vector2]
) -> void:
	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	_append_box_ring(tool, unit_box, bounds, 0.045, 0.12, 0.060, ceiling_y - 0.185)
	_append_box_ring(tool, unit_box, bounds, 0.265, 0.045, 0.032, ceiling_y - 0.125)
	for local_centre in medallion_centres:
		var medallion_centre := center + local_centre
		var radius := minf(1.25, minf(bounds.size.x * 0.27, bounds.size.y * 0.18))
		if radius < 0.28:
			continue
		_append_medallion_moulding(tool, medallion_centre, ceiling_y, radius * 0.84, 0.090, 0.225)
		_append_medallion_moulding(tool, medallion_centre, ceiling_y, radius * 0.60, 0.070, 0.175)
		_append_medallion_moulding(tool, medallion_centre, ceiling_y, radius * 0.36, 0.052, 0.130)
		# A shallow central plaster boss and eight short radial flutes finish the rosette.
		var central_boss := CylinderMesh.new()
		central_boss.top_radius = radius * 0.245
		central_boss.bottom_radius = radius * 0.245
		central_boss.height = 0.12
		central_boss.radial_segments = 24
		tool.append_from(
			central_boss, 0,
			Transform3D(Basis.IDENTITY, Vector3(medallion_centre.x, ceiling_y - SURFACE_INSET_METRES - 0.060, medallion_centre.y))
		)
		for flute_index in range(8):
			var angle := TAU * float(flute_index) / 8.0
			var flute_basis := Basis(Vector3.UP, angle).scaled(Vector3(radius * 0.18, 0.018, 0.026))
			var flute_position := Vector3(
				medallion_centre.x + cos(angle) * radius * 0.105,
				ceiling_y - 0.112,
				medallion_centre.y + sin(angle) * radius * 0.105
			)
			tool.append_from(unit_box, 0, Transform3D(flute_basis, flute_position))


static func _append_medallion_moulding(
	tool: SurfaceTool,
	center: Vector2,
	ceiling_y: float,
	radius: float,
	band_width: float,
	drop: float
) -> void:
	var profile: Array[Vector2] = [
		Vector2(-band_width * 0.5, -drop * 0.56),
		Vector2(-band_width * 0.25, -drop),
		Vector2(band_width * 0.25, -drop),
		Vector2(band_width * 0.5, -drop * 0.56)
	]
	var segments := 36
	for segment in range(segments):
		var angle_a := TAU * float(segment) / float(segments)
		var angle_b := TAU * float(segment + 1) / float(segments)
		for profile_index in range(profile.size() - 1):
			var point_a := profile[profile_index]
			var point_b := profile[profile_index + 1]
			var a := _get_medallion_ring_point(center, radius, angle_a, ceiling_y, point_a)
			var b := _get_medallion_ring_point(center, radius, angle_b, ceiling_y, point_a)
			var c := _get_medallion_ring_point(center, radius, angle_b, ceiling_y, point_b)
			var d := _get_medallion_ring_point(center, radius, angle_a, ceiling_y, point_b)
			tool.add_vertex(a)
			tool.add_vertex(b)
			tool.add_vertex(c)
			tool.add_vertex(a)
			tool.add_vertex(c)
			tool.add_vertex(d)


static func _get_medallion_ring_point(
	center: Vector2,
	radius: float,
	angle: float,
	ceiling_y: float,
	profile_point: Vector2
) -> Vector3:
	var ring_radius := radius + profile_point.x
	return Vector3(
		center.x + cos(angle) * ring_radius,
		ceiling_y + profile_point.y,
		center.y + sin(angle) * ring_radius
	)


static func _append_box_ring(
	tool: SurfaceTool,
	unit_box: BoxMesh,
	bounds: Rect2,
	inset: float,
	band_width: float,
	height: float,
	center_y: float
) -> void:
	var edge_center := inset + band_width * 0.5
	var run_x := bounds.size.x - edge_center * 2.0
	var run_z := bounds.size.y - edge_center * 2.0
	if run_x <= 0.5 or run_z <= 0.5:
		return
	var x_center := bounds.position.x + bounds.size.x * 0.5
	var z_center := bounds.position.y + bounds.size.y * 0.5
	var near_x := bounds.position.x + edge_center
	var far_x := bounds.end.x - edge_center
	var near_z := bounds.position.y + edge_center
	var far_z := bounds.end.y - edge_center
	_append_box_run(tool, unit_box, Vector3(run_x, height, band_width), Vector3(x_center, center_y, near_z))
	_append_box_run(tool, unit_box, Vector3(run_x, height, band_width), Vector3(x_center, center_y, far_z))
	_append_box_run(tool, unit_box, Vector3(band_width, height, run_z), Vector3(near_x, center_y, z_center))
	_append_box_run(tool, unit_box, Vector3(band_width, height, run_z), Vector3(far_x, center_y, z_center))


static func _append_box_run(tool: SurfaceTool, unit_box: BoxMesh, dimensions: Vector3, center: Vector3) -> void:
	if dimensions.x <= 0.0 or dimensions.y <= 0.0 or dimensions.z <= 0.0:
		return
	tool.append_from(unit_box, 0, Transform3D(Basis.IDENTITY.scaled(dimensions), center))


static func _append_deformed_rect_surface(
	tool: SurfaceTool,
	design_name: String,
	width: float,
	depth: float,
	center: Vector2,
	ceiling_y: float,
	medallion_centres: Array[Vector2]
) -> void:
	var columns := clampi(ceili(width / MAX_GRID_SPACING_METRES), 8, 256)
	var rows := clampi(ceili(depth / MAX_GRID_SPACING_METRES), 8, 64)
	var half_width := width * 0.5
	var half_depth := depth * 0.5
	var base_y := ceiling_y - SURFACE_INSET_METRES

	for column in range(columns):
		var x0 := -half_width + width * float(column) / float(columns)
		var x1 := -half_width + width * float(column + 1) / float(columns)
		for row in range(rows):
			var z0 := -half_depth + depth * float(row) / float(rows)
			var z1 := -half_depth + depth * float(row + 1) / float(rows)
			var local_a := Vector2(x0, z0)
			var local_b := Vector2(x1, z0)
			var local_c := Vector2(x1, z1)
			var local_d := Vector2(x0, z1)
			var a := Vector3(center.x + x0, base_y + _get_surface_offset(design_name, local_a, width, depth, medallion_centres), center.y + z0)
			var b := Vector3(center.x + x1, base_y + _get_surface_offset(design_name, local_b, width, depth, medallion_centres), center.y + z0)
			var c := Vector3(center.x + x1, base_y + _get_surface_offset(design_name, local_c, width, depth, medallion_centres), center.y + z1)
			var d := Vector3(center.x + x0, base_y + _get_surface_offset(design_name, local_d, width, depth, medallion_centres), center.y + z1)
			# Reverse the top-face winding so the underside normals point down into the room.
			tool.add_vertex(a)
			tool.add_vertex(c)
			tool.add_vertex(b)
			tool.add_vertex(a)
			tool.add_vertex(d)
			tool.add_vertex(c)


static func _get_surface_offset(
	design_name: String,
	point: Vector2,
	width: float,
	depth: float,
	medallion_centres: Array[Vector2]
) -> float:
	var edge_distance := minf(
		minf(point.x + width * 0.5, width * 0.5 - point.x),
		minf(point.y + depth * 0.5, depth * 0.5 - point.y)
	)
	match design_name:
		"Double-Step Cove Tray":
			return _double_step_offset(edge_distance)
		"Modern Coffered Grid":
			return _coffer_offset(point, width, depth, edge_distance)
		"Circular Medallion Feature":
			return _medallion_offset(point, width, depth, edge_distance, medallion_centres)
	return 0.0


static func _double_step_offset(edge_distance: float) -> float:
	if edge_distance <= 0.24:
		return -PERIMETER_RECESS_DEPTH_METRES
	if edge_distance < 0.40:
		return lerpf(-PERIMETER_RECESS_DEPTH_METRES, -0.14, _smooth_transition(0.24, 0.40, edge_distance))
	if edge_distance <= 0.56:
		return -0.14
	if edge_distance < 0.78:
		return lerpf(-0.14, 0.0, _smooth_transition(0.56, 0.78, edge_distance))
	return 0.0


static func _coffer_offset(point: Vector2, width: float, depth: float, edge_distance: float) -> float:
	var column_pitch := width / 2.0
	var row_pitch := depth / 3.0
	var nearest_x_line := absf(point.x - roundf(point.x / column_pitch) * column_pitch)
	var nearest_z_line := absf(point.y - roundf(point.y / row_pitch) * row_pitch)
	var beam_distance := minf(edge_distance, minf(nearest_x_line, nearest_z_line))
	if beam_distance <= 0.12:
		return -PERIMETER_RECESS_DEPTH_METRES
	if beam_distance < 0.30:
		return lerpf(-PERIMETER_RECESS_DEPTH_METRES, 0.0, _smooth_transition(0.12, 0.30, beam_distance))
	return 0.0


static func _medallion_offset(
	point: Vector2,
	width: float,
	depth: float,
	edge_distance: float,
	medallion_centres: Array[Vector2]
) -> float:
	var offset := -PERIMETER_RECESS_DEPTH_METRES if edge_distance <= 0.18 else 0.0
	if edge_distance > 0.18 and edge_distance < 0.44:
		offset = lerpf(-PERIMETER_RECESS_DEPTH_METRES, 0.0, _smooth_transition(0.18, 0.44, edge_distance))
	var radius := minf(1.25, minf(width * 0.27, depth * 0.18))
	for centre in medallion_centres:
		var radial_distance := point.distance_to(centre)
		var outer_ring_distance := absf(radial_distance - radius * 0.84)
		var inner_ring_distance := absf(radial_distance - radius * 0.60)
		var outer_ring_offset := -0.16 if outer_ring_distance <= 0.12 else 0.0
		if outer_ring_distance > 0.12 and outer_ring_distance < 0.28:
			outer_ring_offset = lerpf(-0.16, 0.0, _smooth_transition(0.12, 0.28, outer_ring_distance))
		var inner_ring_offset := -0.09 if inner_ring_distance <= 0.09 else 0.0
		if inner_ring_distance > 0.09 and inner_ring_distance < 0.22:
			inner_ring_offset = lerpf(-0.09, 0.0, _smooth_transition(0.09, 0.22, inner_ring_distance))
		offset = minf(offset, minf(outer_ring_offset, inner_ring_offset))
	return offset


static func _smooth_transition(start_value: float, end_value: float, current_value: float) -> float:
	var weight := clampf((current_value - start_value) / maxf(0.0001, end_value - start_value), 0.0, 1.0)
	return weight * weight * (3.0 - 2.0 * weight)


static func _append_led_channel(tool: SurfaceTool, center: Vector3, length: float, along_x: bool) -> void:
	if length <= 0.2:
		return
	var channel := BoxMesh.new()
	channel.size = Vector3.ONE
	var dimensions := Vector3(length, 0.012, 0.018) if along_x else Vector3(0.018, 0.012, length)
	tool.append_from(channel, 0, Transform3D(Basis.IDENTITY.scaled(dimensions), center))
