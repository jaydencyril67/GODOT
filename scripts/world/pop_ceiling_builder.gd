extends RefCounted
## Procedural real-world POP gypsum ceiling systems.
## All mouldings are generated as continuous bevelled profile loops rather than
## stacks of cuboid trim bars. Geometry is batched into the building's slab mesh.

const MIN_PROFILE_CLEARANCE := 0.28
const GYPSUM_SURFACE_REVEAL := 0.014
const COVE_LIGHT_INSET := 0.38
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

static func create_room_template(design_name: String, requested_width: float, requested_depth: float) -> ArrayMesh:
	if not ROOM_DESIGNS.has(design_name) or requested_width <= 1.0 or requested_depth <= 1.0:
		return null
	var geometry := SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_room_profile(geometry, design_name, requested_width, requested_depth)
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
	var source_center_x := source.position.x + source.size.x * 0.5
	var source_center_z := source.position.z + source.size.z * 0.5
	var target_center_x := target_bounds.position.x + target_bounds.size.x * 0.5
	var target_center_z := target_bounds.position.y + target_bounds.size.y * 0.5
	var basis := Basis.IDENTITY.scaled(Vector3(scale_x, 1.0, scale_z))
	var origin := Vector3(target_center_x - source_center_x * scale_x, ceiling_y, target_center_z - source_center_z * scale_z)
	tool.append_from(template, 0, Transform3D(basis, origin))

static func append_corridor_profile(tool: SurfaceTool, design_name: String, corridor_length: float, corridor_width: float, ceiling_y: float, fixture_centres: Array) -> void:
	if not ROOM_DESIGNS.has(design_name):
		return
	var width := maxf(2.2, corridor_length - 0.8)
	var depth := maxf(1.8, corridor_width - 0.12)
	var top := ceiling_y - 0.01
	match design_name:
		"Double-Step Cove Tray":
			_append_profiled_frame(tool, Vector2.ZERO, width, depth, top, 0.34, 0.18, 0.055, 0.12)
			_append_profiled_frame(tool, Vector2.ZERO, width - 0.68, depth - 0.46, top - 0.07, 0.22, 0.13, 0.04, 0.09)
			_append_profiled_frame(tool, Vector2.ZERO, width - 1.12, depth - 0.78, top - 0.12, 0.07, 0.09, 0.025, 0.06)
		"Modern Coffered Grid":
			_append_profiled_frame(tool, Vector2.ZERO, width, depth, top, 0.30, 0.16, 0.05, 0.11)
			var bays := 4
			var cell_width := (width - 0.62) / float(bays)
			for index in range(bays):
				var center_x := -width * 0.5 + 0.31 + cell_width * (float(index) + 0.5)
				_append_profiled_frame(tool, Vector2(center_x, 0.0), cell_width - 0.10, depth - 0.48, top - 0.04, 0.16, 0.11, 0.035, 0.07)
				_append_profiled_frame(tool, Vector2(center_x, 0.0), cell_width - 0.28, depth - 0.66, top - 0.13, 0.045, 0.055, 0.018, 0.04)
		"Circular Medallion Feature":
			_append_profiled_frame(tool, Vector2.ZERO, width, depth, top, 0.26, 0.15, 0.045, 0.10)
			for centre_value in fixture_centres:
				var radius := minf(0.42, depth * 0.20)
				_append_beaded_ring(tool, Vector2(float(centre_value), 0.0), radius, top - 0.015, 0.040, 0.038, 36)
				_append_beaded_ring(tool, Vector2(float(centre_value), 0.0), radius * 0.72, top - 0.045, 0.025, 0.026, 32)

static func append_room_cove_lights(tool: SurfaceTool, _box: BoxMesh, bounds: Rect2, ceiling_y: float, design_name: String) -> int:
	if bounds.size.x <= 1.0 or bounds.size.y <= 1.0:
		return 0
	var horizontal := bounds.size.x - COVE_LIGHT_INSET * 2.0
	var vertical := bounds.size.y - COVE_LIGHT_INSET * 2.0
	if horizontal <= 0.4 or vertical <= 0.4:
		return 0
	var y := ceiling_y - 0.145
	var inset_x := bounds.position.x + COVE_LIGHT_INSET
	var inset_z := bounds.position.y + COVE_LIGHT_INSET
	var center_x := bounds.position.x + bounds.size.x * 0.5
	var center_z := bounds.position.y + bounds.size.y * 0.5
	_append_led_channel(tool, Vector3(center_x, y, inset_z), horizontal, true)
	_append_led_channel(tool, Vector3(center_x, y, bounds.end.y - COVE_LIGHT_INSET), horizontal, true)
	_append_led_channel(tool, Vector3(inset_x, y, center_z), vertical, false)
	_append_led_channel(tool, Vector3(bounds.end.x - COVE_LIGHT_INSET, y, center_z), vertical, false)
	return 4

static func append_corridor_cove_lights(tool: SurfaceTool, _box: BoxMesh, corridor_length: float, corridor_width: float, ceiling_y: float) -> int:
	var length := corridor_length - 1.0
	if length <= 1.0 or corridor_width <= 1.0:
		return 0
	var offset := corridor_width * 0.5 - 0.34
	var y := ceiling_y - 0.14
	_append_led_channel(tool, Vector3(0.0, y, -offset), length, true)
	_append_led_channel(tool, Vector3(0.0, y, offset), length, true)
	return 2

static func _append_room_profile(tool: SurfaceTool, design_name: String, requested_width: float, requested_depth: float) -> void:
	var width := minf(10.0, requested_width - MIN_PROFILE_CLEARANCE * 2.0)
	var depth := clampf(requested_depth - MIN_PROFILE_CLEARANCE * 2.0, 0.8, 25.4)
	if width < 2.2 or depth < 0.8:
		return
	var top := -GYPSUM_SURFACE_REVEAL
	match design_name:
		"Double-Step Cove Tray":
			# A true two-level tray: broad perimeter bulkhead, a second bevelled
			# drop, then a crisp recessed centre with a narrow shadow reveal.
			_append_profiled_frame(tool, Vector2.ZERO, width, depth, top, 0.48, 0.25, 0.07, 0.20)
			_append_profiled_frame(tool, Vector2.ZERO, width - 0.78, depth - 0.78, top - 0.085, 0.30, 0.19, 0.055, 0.15)
			_append_profiled_frame(tool, Vector2.ZERO, width - 1.42, depth - 1.42, top - 0.16, 0.085, 0.105, 0.026, 0.09)
			_append_recessed_panel(tool, width - 1.60, depth - 1.60, top - 0.235)
		"Modern Coffered Grid":
			# Six recessed coffers, each with a bevelled perimeter and a fine
			# inner bead. The outer cornice continues around the room as one run.
			_append_profiled_frame(tool, Vector2.ZERO, width, depth, top, 0.34, 0.20, 0.06, 0.16)
			var columns := 2
			var rows := 3 if depth > 5.2 else 2
			var cell_width := (width - 0.60) / float(columns)
			var cell_depth := (depth - 0.60) / float(rows)
			for column in range(columns):
				for row in range(rows):
					var center := Vector2(
						-width * 0.5 + 0.30 + cell_width * (float(column) + 0.5),
						-depth * 0.5 + 0.30 + cell_depth * (float(row) + 0.5)
					)
					_append_profiled_frame(tool, center, cell_width - 0.10, cell_depth - 0.10, top - 0.035, 0.20, 0.13, 0.040, 0.10)
					_append_profiled_frame(tool, center, cell_width - 0.30, cell_depth - 0.30, top - 0.135, 0.050, 0.065, 0.018, 0.045)
					_append_recessed_panel_at(tool, center, cell_width - 0.38, cell_depth - 0.38, top - 0.205)
		"Circular Medallion Feature":
			# Restrained perimeter cornice with a layered circular plaster
			# medallion centred over the principal ceiling light.
			_append_profiled_frame(tool, Vector2.ZERO, width, depth, top, 0.34, 0.19, 0.055, 0.16)
			var radius := minf(1.52, minf(width * 0.29, depth * 0.18))
			_append_beaded_ring(tool, Vector2.ZERO, radius, top - 0.005, 0.105, 0.075, 64)
			_append_beaded_ring(tool, Vector2.ZERO, radius * 0.82, top - 0.055, 0.060, 0.055, 56)
			_append_beaded_ring(tool, Vector2.ZERO, radius * 0.56, top - 0.035, 0.042, 0.042, 48)
			_append_medallion_disc(tool, radius * 0.42, top - 0.11)
			for index in range(12):
				var angle := TAU * float(index) / 12.0
				var inner := radius * 0.58
				var outer := radius * 0.92
				_append_radial_moulding(tool, Vector2(cos(angle), sin(angle)), inner, outer, top - 0.09, 0.055, 0.045)

static func _append_profiled_frame(tool: SurfaceTool, center: Vector2, width: float, depth: float, top: float, rail_width: float, height: float, bevel: float, corner_radius: float) -> void:
	if width <= rail_width * 2.0 + 0.12 or depth <= rail_width * 2.0 + 0.12 or height <= 0.0:
		return
	var outer := _rounded_rect_points(width, depth, corner_radius, top, center)
	var outer_shoulder := _rounded_rect_points(width - bevel * 0.65, depth - bevel * 0.65, maxf(0.015, corner_radius - bevel * 0.3), top - height * 0.22, center)
	var inner_shoulder := _rounded_rect_points(width - rail_width * 2.0 + bevel * 0.65, depth - rail_width * 2.0 + bevel * 0.65, maxf(0.015, corner_radius - rail_width), top - height * 0.22, center)
	var inner := _rounded_rect_points(width - rail_width * 2.0, depth - rail_width * 2.0, maxf(0.015, corner_radius - rail_width - bevel * 0.3), top - height, center)
	_append_loop_band(tool, outer, outer_shoulder)
	_append_loop_band(tool, outer_shoulder, inner_shoulder)
	_append_loop_band(tool, inner_shoulder, inner)

static func _rounded_rect_points(width: float, depth: float, radius: float, y: float, center: Vector2) -> PackedVector3Array:
	var points := PackedVector3Array()
	var half_width := width * 0.5
	var half_depth := depth * 0.5
	var corner_radius := clampf(radius, 0.015, minf(half_width, half_depth) * 0.45)
	var corner_centers: Array[Vector2] = [
		Vector2(half_width - corner_radius, -half_depth + corner_radius),
		Vector2(half_width - corner_radius, half_depth - corner_radius),
		Vector2(-half_width + corner_radius, half_depth - corner_radius),
		Vector2(-half_width + corner_radius, -half_depth + corner_radius)
	]
	var angle_starts := [-PI * 0.5, 0.0, PI * 0.5, PI]
	for corner_index in range(4):
		for segment in range(5):
			var angle := float(angle_starts[corner_index]) + PI * 0.5 * float(segment) / 4.0
			var point := corner_centers[corner_index] + Vector2(cos(angle), sin(angle)) * corner_radius
			points.append(Vector3(center.x + point.x, y, center.y + point.y))
	return points

static func _append_loop_band(tool: SurfaceTool, first: PackedVector3Array, second: PackedVector3Array) -> void:
	if first.size() < 8 or first.size() != second.size():
		return
	for index in range(first.size()):
		var next_index := (index + 1) % first.size()
		var a := first[index]
		var b := first[next_index]
		var c := second[next_index]
		var d := second[index]
		tool.add_vertex(a)
		tool.add_vertex(b)
		tool.add_vertex(c)
		tool.add_vertex(a)
		tool.add_vertex(c)
		tool.add_vertex(d)

static func _append_beaded_ring(tool: SurfaceTool, center: Vector2, radius: float, top: float, bead_width: float, bead_height: float, segments: int) -> void:
	if radius <= bead_width or segments < 12:
		return
	var section_count := 8
	for segment in range(segments):
		var next_segment := (segment + 1) % segments
		var angle_a := TAU * float(segment) / float(segments)
		var angle_b := TAU * float(next_segment) / float(segments)
		for section in range(section_count):
			var next_section := (section + 1) % section_count
			var phi_a := TAU * float(section) / float(section_count)
			var phi_b := TAU * float(next_section) / float(section_count)
			var a := _torus_point(center, radius, bead_width, bead_height, top, angle_a, phi_a)
			var b := _torus_point(center, radius, bead_width, bead_height, top, angle_b, phi_a)
			var c := _torus_point(center, radius, bead_width, bead_height, top, angle_b, phi_b)
			var d := _torus_point(center, radius, bead_width, bead_height, top, angle_a, phi_b)
			tool.add_vertex(a)
			tool.add_vertex(b)
			tool.add_vertex(c)
			tool.add_vertex(a)
			tool.add_vertex(c)
			tool.add_vertex(d)

static func _torus_point(center: Vector2, radius: float, bead_width: float, bead_height: float, top: float, around: float, section: float) -> Vector3:
	var radial := radius + cos(section) * bead_width * 0.5
	var y := top - bead_height * 0.5 + sin(section) * bead_height * 0.5
	return Vector3(center.x + cos(around) * radial, y, center.y + sin(around) * radial)

static func _append_medallion_disc(tool: SurfaceTool, radius: float, top: float) -> void:
	if radius <= 0.10:
		return
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.035
	disc.radial_segments = 48
	disc.rings = 1
	tool.append_from(disc, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, top - 0.0175, 0.0)))

static func _append_radial_moulding(tool: SurfaceTool, axis: Vector2, inner_radius: float, outer_radius: float, top: float, width: float, height: float) -> void:
	var direction := axis.normalized()
	var start := direction * inner_radius
	var finish := direction * outer_radius
	var length := (finish - start).length()
	var angle := atan2(-direction.y, direction.x)
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var basis := Basis(Vector3.UP, angle).scaled(Vector3(length, height, width))
	var center := (start + finish) * 0.5
	tool.append_from(box, 0, Transform3D(basis, Vector3(center.x, top - height * 0.5, center.y)))

static func _append_recessed_panel(tool: SurfaceTool, width: float, depth: float, y: float) -> void:
	_append_recessed_panel_at(tool, Vector2.ZERO, width, depth, y)

static func _append_recessed_panel_at(tool: SurfaceTool, center: Vector2, width: float, depth: float, y: float) -> void:
	if width <= 0.2 or depth <= 0.2:
		return
	var panel := PlaneMesh.new()
	panel.size = Vector2.ONE
	panel.subdivide_width = 1
	panel.subdivide_depth = 1
	var transform := Transform3D(Basis.IDENTITY.scaled(Vector3(width, 1.0, depth)), Vector3(center.x, y, center.y))
	tool.append_from(panel, 0, transform)

static func _append_led_channel(tool: SurfaceTool, center: Vector3, length: float, along_x: bool) -> void:
	if length <= 0.2:
		return
	var channel := BoxMesh.new()
	channel.size = Vector3.ONE
	var dimensions := Vector3(length, 0.012, 0.018) if along_x else Vector3(0.018, 0.012, length)
	tool.append_from(channel, 0, Transform3D(Basis.IDENTITY.scaled(dimensions), center))
