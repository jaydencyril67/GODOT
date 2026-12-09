extends RefCounted
## High-rise curtain-wall generator.
## Builds one continuous opaque vision-glass envelope per elevation. All
## panels share a uniform dark navy tint and broad controlled reflections;
## facade rhythm comes from flush aluminium mullions/transoms, never shader-
## drawn window-cell borders or per-cell glass tint changes.

const TILE_PITCH_METRES := 1.35
const JOINT_WIDTH_METRES := 0.016
const MULLION_WIDTH_METRES := 0.022
const MAJOR_MULLION_WIDTH_METRES := 0.046
const MAJOR_TRANSOM_WIDTH_METRES := 0.034
const MAJOR_MEMBER_EVERY_MODULES := 4
const FRAME_DEPTH_METRES := 0.040
const GLAZING_DEPTH_METRES := 0.025
const GLAZING_FACE_OFFSET_METRES := 0.035
const BASE_RAIL_HEIGHT_METRES := 0.30
const CROWN_RAIL_HEIGHT_METRES := 0.36
const CORNER_CAP_WIDTH_METRES := 0.10
const GLASS_SHADER: Shader = preload("res://shaders/skyscraper_curtainwall.gdshader")


const DARK_BLUE_GLASS_BASE_TINT := Color("#18364A")
const DARK_BLUE_GLASS_REFLECTED_SKY_TINT := Color("#5D7F94")

static var _shared_skyscraper_blue_glass_material: ShaderMaterial


static func create_glass_material() -> ShaderMaterial:
	# Backward-compatible entry point: all architectural glass now uses the
	# same blue reflective material resource as the skyscraper curtain wall.
	return create_skyscraper_blue_glass_material()


static func create_vision_glass_material() -> ShaderMaterial:
	# Conventional windows, elevator glazing, balcony guards and balcony sliders
	# intentionally share the exact skyscraper glass. Entrance infills are body panels.
	return create_skyscraper_blue_glass_material()


static func create_skyscraper_blue_glass_material() -> ShaderMaterial:
	# One blue architectural-glass resource is shared by fixed curtain-wall
	# panels and operable awning panes. Graphite mullions remain separate geometry.
	if _shared_skyscraper_blue_glass_material == null:
		var material := ShaderMaterial.new()
		material.shader = GLASS_SHADER
		material.set_shader_parameter("base_tint", DARK_BLUE_GLASS_BASE_TINT)
		material.set_shader_parameter("grid_pitch_metres", TILE_PITCH_METRES)
		material.set_shader_parameter("joint_width_metres", JOINT_WIDTH_METRES)
		material.set_shader_parameter("panel_tint_variation", 0.0)
		material.set_shader_parameter("surface_roughness", 0.22)
		material.set_shader_parameter("surface_metallic", 0.16)
		material.set_shader_parameter("specular_strength", 0.72)
		material.set_shader_parameter("fresnel_strength", 0.30)
		material.set_shader_parameter("reflected_sky_tint", DARK_BLUE_GLASS_REFLECTED_SKY_TINT)
		material.set_shader_parameter("module_grid_enabled", false)
		_shared_skyscraper_blue_glass_material = material
	return _shared_skyscraper_blue_glass_material


static func append_planar_glass_panel(
	tool: SurfaceTool,
	center: Vector3,
	width_axis: Vector3,
	width_metres: float,
	height_metres: float,
	facing_normal: Vector3
) -> void:
	if width_metres <= 0.005 or height_metres <= 0.005:
		return
	var horizontal_axis := width_axis.normalized()
	var vertical_axis := Vector3.UP
	var face_normal := facing_normal.normalized()
	var lower_left := center - horizontal_axis * width_metres * 0.5 - vertical_axis * height_metres * 0.5
	var lower_right := center + horizontal_axis * width_metres * 0.5 - vertical_axis * height_metres * 0.5
	var upper_right := center + horizontal_axis * width_metres * 0.5 + vertical_axis * height_metres * 0.5
	var upper_left := center - horizontal_axis * width_metres * 0.5 + vertical_axis * height_metres * 0.5
	var points: Array[Vector3] = [lower_left, lower_right, upper_right, upper_left]
	var uvs: Array[Vector2] = [
		Vector2(0.0, 0.0),
		Vector2(width_metres, 0.0),
		Vector2(width_metres, height_metres),
		Vector2(0.0, height_metres)
	]
	var triangle_indices: Array[int] = [0, 1, 2, 0, 2, 3]
	# Godot's front-face convention is clockwise. Keep explicit normals outward,
	# so the front-face winding must have the opposite right-hand cross product.
	if horizontal_axis.cross(vertical_axis).dot(face_normal) > 0.0:
		triangle_indices = [0, 2, 1, 0, 3, 2]
	for point_index in triangle_indices:
		tool.set_normal(face_normal)
		tool.set_uv(uvs[point_index])
		tool.add_vertex(points[point_index])


static func append_horizontal_glass_panel(
	tool: SurfaceTool,
	center: Vector3,
	width_metres: float,
	depth_metres: float,
	facing_normal: Vector3 = Vector3.UP
) -> void:
	# Balcony floor tiles use the same planar panel geometry and material path
	# as the skyscraper curtain wall, with a horizontal upward-facing normal.
	if width_metres <= 0.005 or depth_metres <= 0.005:
		return
	var width_axis := Vector3.RIGHT
	var depth_axis := Vector3.BACK
	var face_normal := facing_normal.normalized()
	var back_left := center - width_axis * width_metres * 0.5 - depth_axis * depth_metres * 0.5
	var back_right := center + width_axis * width_metres * 0.5 - depth_axis * depth_metres * 0.5
	var front_right := center + width_axis * width_metres * 0.5 + depth_axis * depth_metres * 0.5
	var front_left := center - width_axis * width_metres * 0.5 + depth_axis * depth_metres * 0.5
	var points: Array[Vector3] = [back_left, back_right, front_right, front_left]
	var uvs: Array[Vector2] = [
		Vector2(0.0, 0.0),
		Vector2(width_metres, 0.0),
		Vector2(width_metres, depth_metres),
		Vector2(0.0, depth_metres)
	]
	var triangle_indices: Array[int] = [0, 1, 2, 0, 2, 3]
	if width_axis.cross(depth_axis).dot(face_normal) > 0.0:
		triangle_indices = [0, 2, 1, 0, 3, 2]
	for point_index in triangle_indices:
		tool.set_normal(face_normal)
		tool.set_uv(uvs[point_index])
		tool.add_vertex(points[point_index])


static func append_facade_body_panel(
	tool: SurfaceTool,
	axis: int,
	fixed_position: float,
	start: float,
	finish: float,
	bottom_y: float,
	top_y: float
) -> void:
	# Entrance infills are part of the continuous curtain wall, not standalone
	# glass quads. Reuse the facade plane offset and building-local UVs verbatim.
	if finish - start <= 0.005 or top_y - bottom_y <= 0.005:
		return
	_append_planar_quad(tool, axis, fixed_position, start, finish, bottom_y, top_y)


static func append_facade_panel_grid_members(
	frame_tool: SurfaceTool,
	unit_box: BoxMesh,
	axis: int,
	fixed_position: float,
	facade_start: float,
	facade_finish: float,
	total_height: float,
	panel_start: float,
	panel_finish: float,
	panel_bottom_y: float,
	panel_top_y: float
) -> int:
	# Keep infills beside openings aligned to the same full-elevation glass grid.
	if (
		facade_finish - facade_start <= 0.1
		or total_height <= 0.1
		or panel_finish - panel_start <= 0.05
		or panel_top_y - panel_bottom_y <= 0.05
	):
		return 0
	var facade_width := facade_finish - facade_start
	var column_count := maxi(1, roundi(facade_width / TILE_PITCH_METRES))
	var row_count := maxi(1, roundi(total_height / TILE_PITCH_METRES))
	var tile_width := facade_width / float(column_count)
	var tile_height := total_height / float(row_count)
	var frame_face_offset := GLAZING_FACE_OFFSET_METRES + (GLAZING_DEPTH_METRES - FRAME_DEPTH_METRES) * 0.5
	var frame_position := fixed_position + signf(fixed_position) * frame_face_offset
	var appended_member_count := 0

	for column_index in range(1, column_count):
		var along_position := facade_start + float(column_index) * tile_width
		if along_position <= panel_start + 0.025 or along_position >= panel_finish - 0.025:
			continue
		var member_width := MULLION_WIDTH_METRES
		if column_index % MAJOR_MEMBER_EVERY_MODULES == 0:
			member_width = MAJOR_MULLION_WIDTH_METRES
		_append_vertical_member(
			frame_tool, unit_box, axis, frame_position, along_position,
			panel_bottom_y, panel_top_y, member_width, FRAME_DEPTH_METRES
		)
		appended_member_count += 1

	for row_index in range(1, row_count):
		var grid_y := float(row_index) * tile_height
		if grid_y <= panel_bottom_y + 0.025 or grid_y >= panel_top_y - 0.025:
			continue
		var transom_width := MULLION_WIDTH_METRES
		if row_index % MAJOR_MEMBER_EVERY_MODULES == 0:
			transom_width = MAJOR_TRANSOM_WIDTH_METRES
		_append_horizontal_member(
			frame_tool, unit_box, axis, frame_position, grid_y,
			panel_start, panel_finish, transom_width, FRAME_DEPTH_METRES
		)
		appended_member_count += 1

	return appended_member_count


static func append_facade(
	glass_tool: SurfaceTool,
	frame_tool: SurfaceTool,
	unit_box: BoxMesh,
	building_size: Vector2,
	total_height: float,
	elevations: Array
) -> void:
	for elevation_value in elevations:
		var elevation: Dictionary = elevation_value
		_append_elevation(
			glass_tool,
			frame_tool,
			unit_box,
			int(elevation.get("axis", 0)),
			float(elevation.get("fixed_position", 0.0)),
			float(elevation.get("start", 0.0)),
			float(elevation.get("finish", 0.0)),
			total_height,
			elevation.get("openings", [])
		)
	_append_corner_closures(frame_tool, unit_box, building_size, total_height)


static func _append_elevation(
	glass_tool: SurfaceTool,
	frame_tool: SurfaceTool,
	unit_box: BoxMesh,
	axis: int,
	fixed_position: float,
	start: float,
	finish: float,
	total_height: float,
	openings: Array
) -> void:
	var facade_width := finish - start
	if facade_width <= 0.1 or total_height <= 0.1:
		return
	_append_continuous_glazing(glass_tool, axis, fixed_position, start, finish, total_height, openings)

	# Operable modules replace only the glass. Preserve the facade's normal
	# mullion/transom grid across those cells; only doors interrupt framing.
	var frame_openings: Array[Dictionary] = []
	for opening_value in openings:
		var opening: Dictionary = opening_value
		if str(opening.get("kind", "")) == "operable_curtainwall_grid_module":
			continue
		frame_openings.append(opening)

	var column_count := maxi(1, roundi(facade_width / TILE_PITCH_METRES))
	var row_count := maxi(1, roundi(total_height / TILE_PITCH_METRES))
	var tile_width := facade_width / float(column_count)
	var tile_height := total_height / float(row_count)
	var frame_face_offset := GLAZING_FACE_OFFSET_METRES + (GLAZING_DEPTH_METRES - FRAME_DEPTH_METRES) * 0.5
	var frame_position := fixed_position + signf(fixed_position) * frame_face_offset

	# Vertical mullions run continuously, except at actual door openings.
	for column_index in range(column_count + 1):
		var along_position := start + float(column_index) * tile_width
		var blocked_vertical: Array[Dictionary] = []
		for opening in frame_openings:
			if along_position >= float(opening.get("start", start)) - JOINT_WIDTH_METRES and along_position <= float(opening.get("finish", finish)) + JOINT_WIDTH_METRES:
				blocked_vertical.append({
					"start": float(opening.get("bottom", 0.0)),
					"finish": float(opening.get("top", 0.0))
				})
		var member_width := MULLION_WIDTH_METRES
		if column_index == 0 or column_index == column_count or column_index % MAJOR_MEMBER_EVERY_MODULES == 0:
			member_width = MAJOR_MULLION_WIDTH_METRES
		for span in _frame_spans(0.0, total_height, blocked_vertical):
			_append_vertical_member(
				frame_tool, unit_box, axis, frame_position, along_position,
				span.x, span.y, member_width, FRAME_DEPTH_METRES
			)

	# Fine transoms follow a square architectural module, never individual
	# floor-slab positions. A slightly stronger member appears every fourth bay.
	for row_index in range(row_count + 1):
		var grid_y := float(row_index) * tile_height
		var blocked_horizontal: Array[Dictionary] = []
		for opening in frame_openings:
			if grid_y > float(opening.get("bottom", 0.0)) + 0.005 and grid_y < float(opening.get("top", 0.0)) - 0.005:
				blocked_horizontal.append({
					"start": float(opening.get("start", start)),
					"finish": float(opening.get("finish", finish))
				})
		var transom_width := MULLION_WIDTH_METRES
		if row_index == 0 or row_index == row_count or row_index % MAJOR_MEMBER_EVERY_MODULES == 0:
			transom_width = MAJOR_TRANSOM_WIDTH_METRES
		for span in _frame_spans(start, finish, blocked_horizontal):
			_append_horizontal_member(
				frame_tool, unit_box, axis, frame_position, grid_y,
				span.x, span.y, transom_width, FRAME_DEPTH_METRES
			)

	# Real base and crown rails give the curtain wall a proper termination.
	# They are segmented around the entrance, balcony sliders and lift doors.
	_append_horizontal_band(
		frame_tool, unit_box, axis, frame_position, start, finish,
		BASE_RAIL_HEIGHT_METRES, frame_openings
	)
	_append_horizontal_band(
		frame_tool, unit_box, axis, frame_position, start, finish,
		CROWN_RAIL_HEIGHT_METRES, frame_openings, total_height - CROWN_RAIL_HEIGHT_METRES
	)


static func _append_continuous_glazing(
	tool: SurfaceTool,
	axis: int,
	fixed_position: float,
	start: float,
	finish: float,
	total_height: float,
	openings: Array
) -> void:
	var fragments: Array[Rect2] = [
		Rect2(Vector2(start, 0.0), Vector2(finish - start, total_height))
	]
	for opening in openings:
		var cut_left := clampf(float(opening.get("start", start)), start, finish)
		var cut_right := clampf(float(opening.get("finish", finish)), start, finish)
		var cut_bottom := clampf(float(opening.get("bottom", 0.0)), 0.0, total_height)
		var cut_top := clampf(float(opening.get("top", total_height)), 0.0, total_height)
		if cut_right - cut_left <= 0.005 or cut_top - cut_bottom <= 0.005:
			continue
		var next_fragments: Array[Rect2] = []
		for fragment in fragments:
			var left := fragment.position.x
			var right := fragment.position.x + fragment.size.x
			var lower := fragment.position.y
			var upper := fragment.position.y + fragment.size.y
			var overlap_left := maxf(left, cut_left)
			var overlap_right := minf(right, cut_right)
			var overlap_bottom := maxf(lower, cut_bottom)
			var overlap_top := minf(upper, cut_top)
			if overlap_right - overlap_left <= 0.005 or overlap_top - overlap_bottom <= 0.005:
				next_fragments.append(fragment)
				continue
			if overlap_left > left + 0.005:
				next_fragments.append(Rect2(Vector2(left, lower), Vector2(overlap_left - left, upper - lower)))
			if overlap_right < right - 0.005:
				next_fragments.append(Rect2(Vector2(overlap_right, lower), Vector2(right - overlap_right, upper - lower)))
			if overlap_bottom > lower + 0.005:
				next_fragments.append(Rect2(Vector2(overlap_left, lower), Vector2(overlap_right - overlap_left, overlap_bottom - lower)))
			if overlap_top < upper - 0.005:
				next_fragments.append(Rect2(Vector2(overlap_left, overlap_top), Vector2(overlap_right - overlap_left, upper - overlap_top)))
		fragments = next_fragments
		if fragments.is_empty():
			return

	for fragment in fragments:
		if fragment.size.x < 0.05 or fragment.size.y < 0.05:
			continue
		_append_planar_quad(
			tool, axis, fixed_position,
			fragment.position.x, fragment.position.x + fragment.size.x,
			fragment.position.y, fragment.position.y + fragment.size.y
		)


static func _append_planar_quad(
	tool: SurfaceTool,
	axis: int,
	fixed_position: float,
	start: float,
	finish: float,
	bottom_y: float,
	top_y: float
) -> void:
	var normal := Vector3(0.0, 0.0, signf(fixed_position)) if axis == 0 else Vector3(signf(fixed_position), 0.0, 0.0)
	var points: Array[Vector3]
	var uvs: Array[Vector2]
	if axis == 0:
		var face_z := fixed_position + signf(fixed_position) * GLAZING_FACE_OFFSET_METRES
		points = [
			Vector3(start, bottom_y, face_z),
			Vector3(finish, bottom_y, face_z),
			Vector3(finish, top_y, face_z),
			Vector3(start, bottom_y, face_z),
			Vector3(finish, top_y, face_z),
			Vector3(start, top_y, face_z)
		]
		uvs = [
			Vector2(start, bottom_y), Vector2(finish, bottom_y), Vector2(finish, top_y),
			Vector2(start, bottom_y), Vector2(finish, top_y), Vector2(start, top_y)
		]
	else:
		var face_x := fixed_position + signf(fixed_position) * GLAZING_FACE_OFFSET_METRES
		points = [
			Vector3(face_x, bottom_y, start),
			Vector3(face_x, bottom_y, finish),
			Vector3(face_x, top_y, finish),
			Vector3(face_x, bottom_y, start),
			Vector3(face_x, top_y, finish),
			Vector3(face_x, top_y, start)
		]
		uvs = [
			Vector2(start, bottom_y), Vector2(finish, bottom_y), Vector2(finish, top_y),
			Vector2(start, bottom_y), Vector2(finish, top_y), Vector2(start, top_y)
		]
	# Keep triangle winding aligned with the requested exterior-facing normal
	# on every elevation. The same point order faces +Z on both Z elevations
	# and -X on both X elevations unless corrected here.
	var triangle_indices: Array[int] = [0, 1, 2, 3, 4, 5]
	var first_face_normal := (points[1] - points[0]).cross(points[2] - points[0]).normalized()
	if first_face_normal.dot(normal) > 0.0:
		triangle_indices = [0, 2, 1, 3, 5, 4]
	for vertex_index in triangle_indices:
		tool.set_normal(normal)
		tool.set_uv(uvs[vertex_index])
		tool.add_vertex(points[vertex_index])


static func _append_vertical_member(
	tool: SurfaceTool,
	unit_box: BoxMesh,
	axis: int,
	frame_position: float,
	along: float,
	bottom: float,
	top: float,
	width: float,
	depth: float
) -> void:
	if top - bottom <= 0.025:
		return
	var centre_y := (bottom + top) * 0.5
	if axis == 0:
		_append_box(tool, unit_box, Vector3(width, top - bottom, depth), Vector3(along, centre_y, frame_position))
	else:
		_append_box(tool, unit_box, Vector3(depth, top - bottom, width), Vector3(frame_position, centre_y, along))


static func _append_horizontal_member(
	tool: SurfaceTool,
	unit_box: BoxMesh,
	axis: int,
	frame_position: float,
	y: float,
	start: float,
	finish: float,
	width: float,
	depth: float
) -> void:
	if finish - start <= 0.025:
		return
	var centre_along := (start + finish) * 0.5
	if axis == 0:
		_append_box(tool, unit_box, Vector3(finish - start, width, depth), Vector3(centre_along, y, frame_position))
	else:
		_append_box(tool, unit_box, Vector3(depth, width, finish - start), Vector3(frame_position, y, centre_along))


static func _append_horizontal_band(
	tool: SurfaceTool,
	unit_box: BoxMesh,
	axis: int,
	frame_position: float,
	start: float,
	finish: float,
	height: float,
	openings: Array,
	bottom_y: float = 0.0
) -> void:
	var blocked: Array[Dictionary] = []
	var band_top := bottom_y + height
	for opening in openings:
		if float(opening.get("bottom", 0.0)) < band_top and float(opening.get("top", 0.0)) > bottom_y:
			blocked.append({
				"start": float(opening.get("start", start)),
				"finish": float(opening.get("finish", finish))
			})
	for span in _frame_spans(start, finish, blocked):
		_append_horizontal_member(
			tool, unit_box, axis, frame_position,
			bottom_y + height * 0.5, span.x, span.y, height, FRAME_DEPTH_METRES
		)


static func _append_corner_closures(
	tool: SurfaceTool,
	unit_box: BoxMesh,
	building_size: Vector2,
	total_height: float
) -> void:
	var half_width := building_size.x * 0.5
	var half_depth := building_size.y * 0.5
	var frame_face_offset := GLAZING_FACE_OFFSET_METRES + (GLAZING_DEPTH_METRES - FRAME_DEPTH_METRES) * 0.5
	var corner_offset := frame_face_offset + (FRAME_DEPTH_METRES - CORNER_CAP_WIDTH_METRES) * 0.5
	for x_sign in [-1.0, 1.0]:
		for z_sign in [-1.0, 1.0]:
			_append_box(
				tool, unit_box,
				Vector3(CORNER_CAP_WIDTH_METRES, total_height, CORNER_CAP_WIDTH_METRES),
				Vector3(
					x_sign * (half_width + corner_offset),
					total_height * 0.5,
					z_sign * (half_depth + corner_offset)
				)
			)


static func _frame_spans(start: float, finish: float, blocked: Array) -> Array[Vector2]:
	var spans: Array[Vector2] = []
	var sorted_blocked := blocked.duplicate()
	sorted_blocked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("start", start)) < float(b.get("start", start))
	)
	var cursor := start
	for item in sorted_blocked:
		var blocked_start := clampf(float(item.get("start", start)), start, finish)
		var blocked_finish := clampf(float(item.get("finish", finish)), start, finish)
		if blocked_start > cursor + 0.025:
			spans.append(Vector2(cursor, blocked_start))
		cursor = maxf(cursor, blocked_finish)
	if cursor < finish - 0.025:
		spans.append(Vector2(cursor, finish))
	return spans


static func _append_box(tool: SurfaceTool, unit_box: BoxMesh, dimensions: Vector3, position: Vector3) -> void:
	tool.append_from(unit_box, 0, Transform3D(Basis.IDENTITY.scaled(dimensions), position))
