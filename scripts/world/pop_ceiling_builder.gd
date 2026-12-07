extends RefCounted
## Architectural POP ceiling construction generator.
const MIN_PROFILE_CLEARANCE := 0.28
const GYPSUM_SURFACE_REVEAL := 0.014
const COVE_LIGHT_INSET := 0.36

static func get_profile_name(design_name: String) -> String:
	return "real_world_pop_gypsum_" + design_name.to_lower().replace(" ", "_") + "_stepped_bulkhead_recessed_tray_shadow_reveal"

static func create_room_template(design_name: String, requested_width: float, requested_depth: float) -> ArrayMesh:
	if requested_width <= 1.0 or requested_depth <= 1.0:
		return null
	var geometry := SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	_append_room_profile(geometry, unit_box, design_name, requested_width, requested_depth)
	geometry.generate_normals()
	geometry.index()
	return geometry.commit()

static func append_room_instance(tool: SurfaceTool, template: ArrayMesh, target_bounds: Rect2, ceiling_y: float, design_name: String) -> void:
	if template == null or target_bounds.size.x <= 0.6 or target_bounds.size.y <= 0.6:
		return
	var source := template.get_aabb()
	if source.size.x <= 0.001 or source.size.z <= 0.001:
		return
	var scale_x := target_bounds.size.x / source.size.x
	var scale_z := target_bounds.size.y / source.size.z
	if design_name == "Circular Medallion" or design_name == "Classic Ornamental":
		var uniform_scale := minf(scale_x, scale_z)
		scale_x = uniform_scale
		scale_z = uniform_scale
	var source_center_x := source.position.x + source.size.x * 0.5
	var source_center_z := source.position.z + source.size.z * 0.5
	var target_center_x := target_bounds.position.x + target_bounds.size.x * 0.5
	var target_center_z := target_bounds.position.y + target_bounds.size.y * 0.5
	var basis := Basis.IDENTITY.scaled(Vector3(scale_x, 1.0, scale_z))
	var origin := Vector3(target_center_x - source_center_x * scale_x, ceiling_y, target_center_z - source_center_z * scale_z)
	tool.append_from(template, 0, Transform3D(basis, origin))

static func append_corridor_profile(tool: SurfaceTool, box: BoxMesh, design_name: String, corridor_length: float, corridor_width: float, ceiling_y: float, fixture_centres: Array) -> void:
	var width := maxf(2.2, corridor_length - 0.8)
	var depth := maxf(1.8, corridor_width - 0.12)
	var y := ceiling_y - 0.02
	_append_stepped_perimeter(tool, box, 0.0, 0.0, width, depth, y, 0.20, 0.13)
	match design_name:
		"Layered Rectangle":
			_append_frame(tool, box, 0.0, 0.0, width - 0.38, depth - 0.34, y - 0.13, 0.105, 0.075)
			_append_frame(tool, box, 0.0, 0.0, width - 0.82, depth - 0.68, y - 0.20, 0.052, 0.045)
		"Floating Tray":
			_append_frame(tool, box, 0.0, 0.0, width - 0.52, depth - 0.42, y - 0.14, 0.085, 0.065)
			_append_panel(tool, box, width - 1.0, depth - 0.86, y - 0.18, 0.035)
		"Circular Medallion":
			for centre in fixture_centres:
				_append_medallion(tool, box, float(centre), 0.0, minf(0.50, depth * 0.22), y - 0.04)
		"Wave Cove":
			_append_wave_pair(tool, box, -width * 0.5 + 0.18, width * 0.5 - 0.18, -depth * 0.23, depth * 0.23, y - 0.11, minf(0.18, depth * 0.075), 32)
			_append_wave_pair(tool, box, -width * 0.5 + 0.18, width * 0.5 - 0.18, -depth * 0.08, depth * 0.08, y - 0.16, minf(0.11, depth * 0.045), 32)
		"Geometric Coffers":
			var divisions := maxi(4, int(roundf(width / 4.6)))
			for index in range(1, divisions):
				var x := lerpf(-width * 0.5 + 0.18, width * 0.5 - 0.18, float(index) / float(divisions))
				_append_box(tool, box, Vector3(0.12, 0.11, depth - 0.44), Vector3(x, y - 0.10, 0.0))
			_append_frame(tool, box, 0.0, 0.0, width - 0.45, depth - 0.42, y - 0.16, 0.045, 0.042)
		"Classic Ornamental":
			for centre in fixture_centres:
				_append_medallion(tool, box, float(centre), 0.0, minf(0.56, depth * 0.23), y - 0.04)
				_append_ring(tool, box, float(centre), 0.0, minf(0.68, depth * 0.28), y - 0.09, 0.045, 0.04, 20)
		"Linear Slats":
			for index in range(5):
				var z := (float(index) - 2.0) * minf(0.29, depth * 0.12)
				_append_box(tool, box, Vector3(width - 0.48, 0.085, 0.085), Vector3(0.0, y - 0.11, z))
			_append_frame(tool, box, 0.0, 0.0, width - 0.30, depth - 0.26, y - 0.15, 0.04, 0.04)
		"Diamond Geometry":
			for centre in fixture_centres:
				var size := minf(0.40, depth * 0.18)
				_append_diamond(tool, box, Vector2(float(centre), 0.0), size * 1.7, size, y - 0.10, 0.07, 0.05)
				_append_diamond(tool, box, Vector2(float(centre), 0.0), size, size * 0.58, y - 0.15, 0.04, 0.035)
		"Stepped Perimeter":
			_append_frame(tool, box, 0.0, 0.0, width - 0.45, depth - 0.40, y - 0.14, 0.14, 0.11)
			_append_frame(tool, box, 0.0, 0.0, width - 0.88, depth - 0.72, y - 0.22, 0.065, 0.06)
		"Modern Shadow Reveal":
			_append_frame(tool, box, 0.0, 0.0, width - 0.28, depth - 0.26, y - 0.09, 0.035, 0.025)
			_append_frame(tool, box, 0.0, 0.0, width - 0.74, depth - 0.68, y - 0.17, 0.045, 0.04)

static func append_room_cove_lights(tool: SurfaceTool, box: BoxMesh, bounds: Rect2, ceiling_y: float, _design_name: String) -> int:
	if bounds.size.x <= 1.0 or bounds.size.y <= 1.0:
		return 0
	var horizontal := bounds.size.x - COVE_LIGHT_INSET * 2.0
	var vertical := bounds.size.y - COVE_LIGHT_INSET * 2.0
	if horizontal <= 0.4 or vertical <= 0.4:
		return 0
	var y := ceiling_y - 0.145
	for side in [-1.0, 1.0]:
		var z := bounds.position.y + COVE_LIGHT_INSET if side < 0.0 else bounds.end.y - COVE_LIGHT_INSET
		_append_box(tool, box, Vector3(horizontal, 0.010, 0.018), Vector3(bounds.position.x + bounds.size.x * 0.5, y, z))
		var x := bounds.position.x + COVE_LIGHT_INSET if side < 0.0 else bounds.end.x - COVE_LIGHT_INSET
		_append_box(tool, box, Vector3(0.018, 0.010, vertical), Vector3(x, y, bounds.position.y + bounds.size.y * 0.5))
	return 4

static func append_corridor_cove_lights(tool: SurfaceTool, box: BoxMesh, corridor_length: float, corridor_width: float, ceiling_y: float) -> int:
	var length := corridor_length - 1.0
	if length <= 1.0 or corridor_width <= 1.0:
		return 0
	var offset := corridor_width * 0.5 - 0.34
	var y := ceiling_y - 0.14
	for side in [-1.0, 1.0]:
		_append_box(tool, box, Vector3(length, 0.010, 0.018), Vector3(0.0, y, side * offset))
	return 2

static func _append_room_profile(tool: SurfaceTool, box: BoxMesh, design_name: String, requested_width: float, requested_depth: float) -> void:
	var width := minf(6.55, requested_width - MIN_PROFILE_CLEARANCE * 2.0)
	var depth := clampf(requested_depth - MIN_PROFILE_CLEARANCE * 2.0, 0.8, 25.4)
	if width < 2.2 or depth < 0.8:
		return
	var hw := width * 0.5
	var hd := depth * 0.5
	var top := -GYPSUM_SURFACE_REVEAL
	_append_stepped_perimeter(tool, box, 0.0, 0.0, width, depth, top, 0.30, 0.16)
	match design_name:
		"Layered Rectangle":
			_append_frame(tool, box, 0.0, 0.0, width - 0.42, depth - 0.42, top - 0.13, 0.14, 0.10)
			_append_frame(tool, box, 0.0, 0.0, width - 0.92, depth - 0.88, top - 0.21, 0.052, 0.052)
			_append_panel(tool, box, width - 1.12, depth - 1.08, top - 0.17, 0.035)
			_append_corner_keys(tool, box, hw, hd, top - 0.19)
		"Floating Tray":
			_append_frame(tool, box, 0.0, 0.0, width - 0.70, depth - 0.64, top - 0.15, 0.11, 0.07)
			_append_frame(tool, box, 0.0, 0.0, width - 1.14, depth - 1.04, top - 0.21, 0.045, 0.045)
			_append_panel(tool, box, width - 1.38, depth - 1.28, top - 0.19, 0.045)
			_append_corner_keys(tool, box, hw, hd, top - 0.16)
		"Circular Medallion":
			var radius := minf(1.58, minf(hw * 0.44, hd * 0.32))
			_append_frame(tool, box, 0.0, 0.0, width - 0.48, depth - 0.46, top - 0.15, 0.075, 0.06)
			_append_medallion(tool, box, 0.0, 0.0, radius, top - 0.06)
		"Wave Cove":
			_append_frame(tool, box, 0.0, 0.0, width - 0.40, depth - 0.38, top - 0.14, 0.075, 0.06)
			_append_wave_pair(tool, box, -hw + 0.24, hw - 0.24, -hd * 0.33, hd * 0.33, top - 0.16, minf(0.34, hd * 0.17), 44)
			_append_wave_pair(tool, box, -hw + 0.34, hw - 0.34, -hd * 0.14, hd * 0.14, top - 0.205, minf(0.20, hd * 0.10), 44)
		"Geometric Coffers":
			_append_frame(tool, box, 0.0, 0.0, width - 0.42, depth - 0.42, top - 0.15, 0.12, 0.09)
			var x_divisions := 2
			var z_divisions := 3 if depth > 5.5 else 2
			for i in range(1, x_divisions):
				var x := lerpf(-hw + 0.25, hw - 0.25, float(i) / float(x_divisions))
				_append_box(tool, box, Vector3(0.14, 0.12, depth - 0.88), Vector3(x, top - 0.20, 0.0))
			for j in range(1, z_divisions):
				var z := lerpf(-hd + 0.25, hd - 0.25, float(j) / float(z_divisions))
				_append_box(tool, box, Vector3(width - 0.88, 0.12, 0.14), Vector3(0.0, top - 0.20, z))
			for x_cell in range(x_divisions):
				for z_cell in range(z_divisions):
					var cell_width := width / float(x_divisions) - 0.36
					var cell_depth := depth / float(z_divisions) - 0.36
					var cell_x := -hw + (float(x_cell) + 0.5) * width / float(x_divisions)
					var cell_z := -hd + (float(z_cell) + 0.5) * depth / float(z_divisions)
					_append_frame(tool, box, cell_x, cell_z, cell_width, cell_depth, top - 0.22, 0.052, 0.044)
		"Classic Ornamental":
			_append_frame(tool, box, 0.0, 0.0, width - 0.45, depth - 0.42, top - 0.16, 0.16, 0.11)
			_append_medallion(tool, box, 0.0, 0.0, minf(1.46, minf(hw * 0.40, hd * 0.30)), top - 0.04)
			for xs in [-1.0, 1.0]:
				for zs in [-1.0, 1.0]:
					_append_ring(tool, box, xs * (hw - 0.66), zs * (hd - 0.66), 0.25, top - 0.08, 0.07, 0.05, 16)
					_append_line(tool, box, Vector2(xs * (hw - 0.35), zs * (hd - 0.35)), Vector2(xs * (hw - 1.00), zs * (hd - 0.70)), top - 0.10, 0.075, 0.05)
		"Linear Slats":
			_append_frame(tool, box, 0.0, 0.0, width - 0.44, depth - 0.42, top - 0.14, 0.065, 0.05)
			var count := clampi(roundi(width / 0.72), 5, 9)
			for i in range(count):
				var x := lerpf(-hw + 0.42, hw - 0.42, float(i) / float(count - 1))
				_append_box(tool, box, Vector3(0.105, 0.11, depth - 1.08), Vector3(x, top - 0.205, 0.0))
				_append_box(tool, box, Vector3(0.18, 0.045, depth - 1.28), Vector3(x, top - 0.275, 0.0))
		"Diamond Geometry":
			_append_frame(tool, box, 0.0, 0.0, width - 0.40, depth - 0.40, top - 0.15, 0.08, 0.06)
			_append_diamond(tool, box, Vector2.ZERO, hw - 0.26, hd - 0.26, top - 0.10, 0.13, 0.075)
			_append_diamond(tool, box, Vector2.ZERO, minf(1.35, hw * 0.50), minf(2.45, hd * 0.46), top - 0.19, 0.065, 0.045)
			_append_medallion(tool, box, 0.0, 0.0, minf(0.42, hw * 0.18), top - 0.04)
		"Stepped Perimeter":
			_append_frame(tool, box, 0.0, 0.0, width - 0.46, depth - 0.44, top - 0.14, 0.19, 0.13)
			_append_frame(tool, box, 0.0, 0.0, width - 0.94, depth - 0.88, top - 0.23, 0.11, 0.075)
			_append_frame(tool, box, 0.0, 0.0, width - 1.34, depth - 1.22, top - 0.30, 0.052, 0.04)
			_append_panel(tool, box, width - 1.52, depth - 1.40, top - 0.27, 0.035)
		"Modern Shadow Reveal":
			_append_frame(tool, box, 0.0, 0.0, width - 0.30, depth - 0.30, top - 0.10, 0.045, 0.03)
			_append_frame(tool, box, 0.0, 0.0, width - 0.72, depth - 0.68, top - 0.17, 0.07, 0.055)
			_append_panel(tool, box, width - 1.00, depth - 0.94, top - 0.19, 0.03)
			for xs in [-1.0, 1.0]:
				for zs in [-1.0, 1.0]:
					_append_box(tool, box, Vector3(0.72, 0.09, 0.13), Vector3(xs * (hw - 0.55), top - 0.22, zs * (hd - 0.55)))


static func _append_stepped_perimeter(tool: SurfaceTool, box: BoxMesh, cx: float, cz: float, width: float, depth: float, top: float, rail_width: float, drop: float) -> void:
	_append_frame(tool, box, cx, cz, width, depth, top - drop * 0.5, rail_width, drop)
	_append_frame(tool, box, cx, cz, width - rail_width * 1.65, depth - rail_width * 1.65, top - drop - 0.035, rail_width * 0.48, drop * 0.55)
	_append_frame(tool, box, cx, cz, width - rail_width * 2.45, depth - rail_width * 2.45, top - drop - 0.075, rail_width * 0.20, drop * 0.26)


static func _append_frame(tool: SurfaceTool, box: BoxMesh, cx: float, cz: float, width: float, depth: float, top: float, rail_width: float, height: float) -> void:
	if width <= rail_width * 2.0 + 0.04 or depth <= rail_width * 2.0 + 0.04 or height <= 0.0:
		return
	var y := top - height * 0.5
	var hw := width * 0.5
	var hd := depth * 0.5
	_append_box(tool, box, Vector3(width, height, rail_width), Vector3(cx, y, cz - hd + rail_width * 0.5))
	_append_box(tool, box, Vector3(width, height, rail_width), Vector3(cx, y, cz + hd - rail_width * 0.5))
	_append_box(tool, box, Vector3(rail_width, height, depth - rail_width * 2.0), Vector3(cx - hw + rail_width * 0.5, y, cz))
	_append_box(tool, box, Vector3(rail_width, height, depth - rail_width * 2.0), Vector3(cx + hw - rail_width * 0.5, y, cz))


static func _append_panel(tool: SurfaceTool, box: BoxMesh, width: float, depth: float, top: float, thickness: float) -> void:
	if width <= 0.3 or depth <= 0.3 or thickness <= 0.0:
		return
	_append_box(tool, box, Vector3(width, thickness, depth), Vector3(0.0, top - thickness * 0.5, 0.0))


static func _append_corner_keys(tool: SurfaceTool, box: BoxMesh, half_width: float, half_depth: float, y: float) -> void:
	for xs in [-1.0, 1.0]:
		for zs in [-1.0, 1.0]:
			_append_box(tool, box, Vector3(0.44, 0.065, 0.14), Vector3(xs * (half_width - 0.40), y, zs * (half_depth - 0.40)))
			_append_box(tool, box, Vector3(0.14, 0.065, 0.44), Vector3(xs * (half_width - 0.40), y, zs * (half_depth - 0.40)))


static func _append_medallion(tool: SurfaceTool, box: BoxMesh, cx: float, cz: float, radius: float, top: float) -> void:
	if radius <= 0.18:
		return
	_append_ring(tool, box, cx, cz, radius, top - 0.045, 0.11, 0.075, 28)
	_append_ring(tool, box, cx, cz, radius * 0.78, top - 0.105, 0.060, 0.05, 24)
	_append_ring(tool, box, cx, cz, radius * 0.48, top - 0.04, 0.040, 0.04, 20)
	_append_panel(tool, box, radius * 0.72, radius * 0.72, top - 0.15, 0.025)
	for index in range(12):
		var angle := TAU * float(index) / 12.0
		var inner := Vector2(cx + cos(angle) * radius * 0.78, cz + sin(angle) * radius * 0.78)
		var outer := Vector2(cx + cos(angle) * radius * 0.98, cz + sin(angle) * radius * 0.98)
		_append_line(tool, box, inner, outer, top - 0.08, 0.052, 0.035)


static func _append_ring(tool: SurfaceTool, box: BoxMesh, cx: float, cz: float, radius: float, top: float, rail: float, height: float, segments: int) -> void:
	var previous := Vector2(cx + radius, cz)
	for index in range(1, segments + 1):
		var angle := TAU * float(index) / float(segments)
		var next := Vector2(cx + cos(angle) * radius, cz + sin(angle) * radius)
		_append_line(tool, box, previous, next, top, rail, height)
		previous = next


static func _append_diamond(tool: SurfaceTool, box: BoxMesh, center: Vector2, half_width: float, half_depth: float, top: float, rail: float, height: float) -> void:
	if half_width <= rail or half_depth <= rail:
		return
	var points := PackedVector2Array([Vector2(0.0, -half_depth), Vector2(half_width, 0.0), Vector2(0.0, half_depth), Vector2(-half_width, 0.0)])
	for index in range(points.size()):
		_append_line(tool, box, center + points[index], center + points[(index + 1) % points.size()], top, rail, height)


static func _append_wave_pair(tool: SurfaceTool, box: BoxMesh, start_x: float, end_x: float, first_z: float, second_z: float, top: float, amplitude: float, segments: int) -> void:
	for wave_index in range(2):
		var offset := first_z if wave_index == 0 else second_z
		var previous := Vector2(start_x, offset)
		for index in range(1, segments + 1):
			var fraction := float(index) / float(segments)
			var x := lerpf(start_x, end_x, fraction)
			var z := offset + sin(fraction * TAU * 1.5) * amplitude
			var next := Vector2(x, z)
			_append_line(tool, box, previous, next, top, 0.13, 0.075)
			previous = next


static func _append_line(tool: SurfaceTool, box: BoxMesh, start: Vector2, finish: Vector2, top: float, width: float, height: float) -> void:
	var direction := finish - start
	var length := direction.length()
	if length <= 0.025:
		return
	var center := (start + finish) * 0.5
	var angle := atan2(-direction.y, direction.x)
	var basis := Basis(Vector3.UP, angle).scaled(Vector3(length + width * 0.2, height, width))
	_append_transformed_box(tool, box, basis, Vector3(center.x, top - height * 0.5, center.y))


static func _append_box(tool: SurfaceTool, box: BoxMesh, size: Vector3, center: Vector3) -> void:
	if size.x <= 0.025 or size.y <= 0.0 or size.z <= 0.025:
		return
	_append_transformed_box(tool, box, Basis.IDENTITY.scaled(size), center)


static func _append_transformed_box(tool: SurfaceTool, box: BoxMesh, basis: Basis, origin: Vector3) -> void:
	tool.append_from(box, 0, Transform3D(basis, origin))
