extends Node3D
## Shared base-human mesh used by the Human Factory and future game characters.
## It is generated once, with anatomy grouped into a compact set of material
## surfaces. Garments remain separate so the body can be dressed later.

const BODY_HEIGHT := 1.94
const SKIN_COLOR := Color("#A96F50")
const SHORTS_COLOR := Color("#283746")
const SHORTS_TRIM_COLOR := Color("#52616C")
const HAIR_COLOR := Color("#211A17")
const EYE_WHITE := Color("#E9E0D3")
const IRIS_COLOR := Color("#4A2D20")
const PUPIL_COLOR := Color("#171312")
const LIP_COLOR := Color("#75483D")
const DETAIL_SHADOW_COLOR := Color("#633F32")

var _surface_tools: Dictionary = {}
var _vertex_counts: Dictionary = {}
var _materials: Dictionary = {}


func _ready() -> void:
	_build_materials()
	_build_body()
	_commit_batched_surfaces()
	add_to_group("human_factory_preview")


func get_body_height() -> float:
	return BODY_HEIGHT


func get_surface_count() -> int:
	return get_child_count()


func get_triangle_count() -> int:
	var total := 0
	for child in get_children():
		if not child is MeshInstance3D:
			continue
		var instance := child as MeshInstance3D
		if instance.mesh == null:
			continue
		for surface_index in range(instance.mesh.get_surface_count()):
			var arrays: Array = instance.mesh.surface_get_arrays(surface_index)
			if arrays.size() > Mesh.ARRAY_INDEX and arrays[Mesh.ARRAY_INDEX] is PackedInt32Array:
				total += floori(float((arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size()) / 3.0)
	return total


func _build_materials() -> void:
	_materials = {
		"skin": _make_material(SKIN_COLOR, 0.62),
		"shorts": _make_material(SHORTS_COLOR, 0.78),
		"shorts_trim": _make_material(SHORTS_TRIM_COLOR, 0.72),
		"hair": _make_material(HAIR_COLOR, 0.84),
		"white": _make_material(EYE_WHITE, 0.38),
		"iris": _make_material(IRIS_COLOR, 0.32),
		"pupil": _make_material(PUPIL_COLOR, 0.26),
		"lips": _make_material(LIP_COLOR, 0.58),
		"detail_shadow": _make_material(DETAIL_SHADOW_COLOR, 0.72)
	}


func _make_material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = 0.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	material.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	return material


func _tool_for(key: String) -> SurfaceTool:
	if not _surface_tools.has(key):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_surface_tools[key] = tool
		_vertex_counts[key] = 0
	return _surface_tools[key] as SurfaceTool


func _append_vertex(key: String, vertex_position: Vector3) -> void:
	var tool := _tool_for(key)
	tool.add_vertex(vertex_position)
	_vertex_counts[key] = int(_vertex_counts.get(key, 0)) + 1


func _append_index(key: String, index: int) -> void:
	_tool_for(key).add_index(index)


func _append_uv_sphere(key: String, center: Vector3, radii: Vector3, segments: int = 20, rings: int = 14) -> void:
	var base := int(_vertex_counts.get(key, 0))
	for ring_index in range(rings + 1):
		var vertical_fraction := float(ring_index) / float(rings)
		var phi := PI * vertical_fraction
		var vertical := cos(phi)
		var radial := sin(phi)
		for segment in range(segments):
			var angle := TAU * float(segment) / float(segments)
			var point := Vector3(cos(angle) * radial, vertical, sin(angle) * radial)
			_append_vertex(key, center + Vector3(point.x * radii.x, point.y * radii.y, point.z * radii.z))
	for ring_index in range(rings):
		for segment in range(segments):
			var next_segment := (segment + 1) % segments
			var a := base + ring_index * segments + segment
			var b := base + (ring_index + 1) * segments + segment
			var c := base + ring_index * segments + next_segment
			var d := base + (ring_index + 1) * segments + next_segment
			_append_index(key, a)
			_append_index(key, c)
			_append_index(key, b)
			_append_index(key, c)
			_append_index(key, d)
			_append_index(key, b)


func _append_loft(key: String, profile: Array[Vector3], segments: int = 32) -> void:
	if profile.size() < 2:
		return
	var base := int(_vertex_counts.get(key, 0))
	for row in range(profile.size()):
		var section: Vector3 = profile[row]
		for segment in range(segments):
			var angle := TAU * float(segment) / float(segments)
			_append_vertex(key, Vector3(cos(angle) * section.y, section.x, sin(angle) * section.z))
	for row in range(profile.size() - 1):
		for segment in range(segments):
			var next_segment := (segment + 1) % segments
			var a := base + row * segments + segment
			var b := base + (row + 1) * segments + segment
			var c := base + row * segments + next_segment
			var d := base + (row + 1) * segments + next_segment
			_append_index(key, a)
			_append_index(key, b)
			_append_index(key, c)
			_append_index(key, c)
			_append_index(key, b)
			_append_index(key, d)


func _catmull_rom(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, weight: float) -> Vector3:
	var weight_squared := weight * weight
	var weight_cubed := weight_squared * weight
	return 0.5 * (
		(2.0 * p1)
		+ (-p0 + p2) * weight
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * weight_squared
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * weight_cubed
	)


func _append_limb_path(key: String, points: Array[Vector3], radii: Array[float], depth_ratio: float = 0.84, segments: int = 18) -> void:
	if points.size() < 2 or points.size() != radii.size():
		return

	# Sample a smooth centerline so elbows and knees do not read as stacked balls.
	var sampled_points: Array[Vector3] = []
	var sampled_radii: Array[float] = []
	const SAMPLES_PER_BONE := 4
	for point_index in range(points.size() - 1):
		var p0: Vector3 = points[maxi(point_index - 1, 0)]
		var p1: Vector3 = points[point_index]
		var p2: Vector3 = points[point_index + 1]
		var p3: Vector3 = points[mini(point_index + 2, points.size() - 1)]
		for sample_index in range(SAMPLES_PER_BONE):
			var weight: float = float(sample_index) / float(SAMPLES_PER_BONE)
			sampled_points.append(_catmull_rom(p0, p1, p2, p3, weight))
			sampled_radii.append(lerpf(radii[point_index], radii[point_index + 1], weight))
	sampled_points.append(points[points.size() - 1])
	sampled_radii.append(radii[radii.size() - 1])

	var base := int(_vertex_counts.get(key, 0))
	for ring_index in range(sampled_points.size()):
		var tangent: Vector3
		if ring_index == 0:
			tangent = sampled_points[1] - sampled_points[0]
		elif ring_index == sampled_points.size() - 1:
			tangent = sampled_points[ring_index] - sampled_points[ring_index - 1]
		else:
			tangent = sampled_points[ring_index + 1] - sampled_points[ring_index - 1]
		tangent = tangent.normalized()
		var reference := Vector3.FORWARD
		if absf(tangent.dot(reference)) > 0.92:
			reference = Vector3.RIGHT
		var axis_x := tangent.cross(reference).normalized()
		var axis_z := tangent.cross(axis_x).normalized()
		var radius: float = sampled_radii[ring_index]
		for segment in range(segments):
			var angle := TAU * float(segment) / float(segments)
			var offset := axis_x * cos(angle) * radius + axis_z * sin(angle) * radius * depth_ratio
			_append_vertex(key, sampled_points[ring_index] + offset)

	for row in range(sampled_points.size() - 1):
		for segment in range(segments):
			var next_segment := (segment + 1) % segments
			var a := base + row * segments + segment
			var b := base + (row + 1) * segments + segment
			var c := base + row * segments + next_segment
			var d := base + (row + 1) * segments + next_segment
			_append_index(key, a)
			_append_index(key, c)
			_append_index(key, b)
			_append_index(key, c)
			_append_index(key, d)
			_append_index(key, b)


func _build_body() -> void:
	# The torso is one continuous silhouette: pelvis, waist, ribcage and shoulders.
	var torso_profile: Array[Vector3] = [
		Vector3(0.875, 0.182, 0.116),
		Vector3(0.930, 0.196, 0.125),
		Vector3(1.000, 0.180, 0.112),
		Vector3(1.090, 0.166, 0.108),
		Vector3(1.180, 0.174, 0.112),
		Vector3(1.275, 0.205, 0.126),
		Vector3(1.360, 0.232, 0.132),
		Vector3(1.430, 0.244, 0.128),
		Vector3(1.485, 0.212, 0.112),
		Vector3(1.535, 0.105, 0.082)
	]
	_append_loft("skin", torso_profile, 44)

	# Neck blends into the upper chest; the arms use continuous curved tubes.
	var neck_points: Array[Vector3] = [
		Vector3(0.0, 1.475, 0.0),
		Vector3(0.0, 1.565, 0.0),
		Vector3(0.0, 1.675, 0.006)
	]
	var neck_radii: Array[float] = [0.079, 0.064, 0.057]
	_append_limb_path("skin", neck_points, neck_radii, 0.92, 22)

	for side in [-1.0, 1.0]:
		var arm_points: Array[Vector3] = [
			Vector3(side * 0.205, 1.455, 0.0),
			Vector3(side * 0.286, 1.405, 0.002),
			Vector3(side * 0.350, 1.175, 0.010),
			Vector3(side * 0.390, 0.990, 0.020),
			Vector3(side * 0.402, 0.875, 0.025)
		]
		var arm_radii: Array[float] = [0.084, 0.076, 0.056, 0.045, 0.034]
		_append_limb_path("skin", arm_points, arm_radii, 0.84, 20)
		_build_hand(side)

	# Shorts remain a separate, removable garment surface.
	var shorts_body: Array[Vector3] = [
		Vector3(0.820, 0.179, 0.119),
		Vector3(0.865, 0.198, 0.128),
		Vector3(0.925, 0.199, 0.128),
		Vector3(0.960, 0.188, 0.119)
	]
	_append_loft("shorts", shorts_body, 36)
	var waistband: Array[Vector3] = [
		Vector3(0.921, 0.201, 0.130),
		Vector3(0.936, 0.202, 0.131),
		Vector3(0.948, 0.197, 0.126)
	]
	_append_loft("shorts_trim", waistband, 36)

	for side in [-1.0, 1.0]:
		var shorts_leg_points: Array[Vector3] = [
			Vector3(side * 0.103, 0.892, 0.0),
			Vector3(side * 0.112, 0.790, 0.004),
			Vector3(side * 0.119, 0.675, 0.008)
		]
		var shorts_leg_radii: Array[float] = [0.108, 0.106, 0.097]
		_append_limb_path("shorts", shorts_leg_points, shorts_leg_radii, 0.94, 22)

		var leg_points: Array[Vector3] = [
			Vector3(side * 0.112, 0.840, 0.0),
			Vector3(side * 0.117, 0.690, 0.004),
			Vector3(side * 0.124, 0.485, 0.010),
			Vector3(side * 0.130, 0.285, 0.005),
			Vector3(side * 0.132, 0.105, 0.0)
		]
		var leg_radii: Array[float] = [0.099, 0.093, 0.070, 0.049, 0.036]
		_append_limb_path("skin", leg_points, leg_radii, 0.92, 22)
		# Feet are tapered forward with a defined heel and toe, not shoe props.
		_append_uv_sphere("skin", Vector3(side * 0.132, 0.061, 0.060), Vector3(0.060, 0.044, 0.126), 20, 12)
		_append_uv_sphere("skin", Vector3(side * 0.132, 0.049, 0.148), Vector3(0.057, 0.034, 0.067), 18, 10)

	_build_head_and_face()


func _build_hand(side: float) -> void:
	var palm_center := Vector3(side * 0.406, 0.825, 0.030)
	_append_uv_sphere("skin", palm_center, Vector3(0.048, 0.064, 0.029), 18, 12)
	# Four gently curved fingers with varied lengths and a separate thumb.
	for finger in range(4):
		var spread: float = float(finger) - 1.5
		var finger_x: float = side * (0.382 + float(finger) * 0.018)
		var finger_length: float = 0.077 - absf(spread) * 0.010
		var finger_points: Array[Vector3] = [
			Vector3(finger_x, 0.790, 0.037),
			Vector3(finger_x + side * spread * 0.003, 0.790 - finger_length * 0.56, 0.043),
			Vector3(finger_x + side * spread * 0.005, 0.790 - finger_length, 0.052)
		]
		var finger_radii: Array[float] = [0.012, 0.010, 0.007]
		_append_limb_path("skin", finger_points, finger_radii, 0.86, 10)
	_append_limb_path(
		"skin",
		[
			Vector3(side * 0.374, 0.842, 0.034),
			Vector3(side * 0.348, 0.812, 0.054),
			Vector3(side * 0.340, 0.780, 0.065)
		],
		[0.019, 0.015, 0.010],
		0.88,
		12
	)


func _build_head_and_face() -> void:
	# The face looks toward +Z. A tapered loft gives a jaw, cheek and forehead profile.
	var head_profile: Array[Vector3] = [
		Vector3(1.665, 0.052, 0.063),
		Vector3(1.685, 0.078, 0.083),
		Vector3(1.715, 0.099, 0.097),
		Vector3(1.750, 0.112, 0.103),
		Vector3(1.790, 0.116, 0.105),
		Vector3(1.830, 0.106, 0.098),
		Vector3(1.868, 0.078, 0.080),
		Vector3(1.895, 0.030, 0.038)
	]
	_append_loft("skin", head_profile, 36)

	# Close-cropped hair cap and small sideburns.
	_append_uv_sphere("hair", Vector3(0.0, 1.858, -0.006), Vector3(0.114, 0.062, 0.101), 28, 16)
	for side in [-1.0, 1.0]:
		_append_uv_sphere("hair", Vector3(side * 0.104, 1.786, -0.006), Vector3(0.016, 0.043, 0.028), 14, 10)
		_append_uv_sphere("skin", Vector3(side * 0.113, 1.755, 0.010), Vector3(0.026, 0.043, 0.025), 18, 12)
		_append_uv_sphere("detail_shadow", Vector3(side * 0.119, 1.755, 0.020), Vector3(0.008, 0.022, 0.009), 12, 8)

	# Eyes sit in the face plane, with dark pupils and upper brow definition.
	for side in [-1.0, 1.0]:
		var eye_x: float = side * 0.043
		_append_uv_sphere("white", Vector3(eye_x, 1.777, 0.098), Vector3(0.023, 0.014, 0.010), 18, 10)
		_append_uv_sphere("iris", Vector3(eye_x, 1.777, 0.107), Vector3(0.010, 0.010, 0.006), 14, 10)
		_append_uv_sphere("pupil", Vector3(eye_x, 1.777, 0.112), Vector3(0.005, 0.007, 0.003), 12, 8)
		_append_uv_sphere("hair", Vector3(eye_x, 1.803, 0.098), Vector3(0.028, 0.006, 0.010), 16, 8)

	# Nose bridge, rounded tip and subtle nostrils.
	_append_uv_sphere("skin", Vector3(0.0, 1.754, 0.108), Vector3(0.016, 0.039, 0.022), 16, 10)
	_append_uv_sphere("skin", Vector3(0.0, 1.727, 0.127), Vector3(0.023, 0.016, 0.020), 16, 10)
	for side in [-1.0, 1.0]:
		_append_uv_sphere("detail_shadow", Vector3(side * 0.014, 1.720, 0.132), Vector3(0.006, 0.004, 0.006), 10, 6)
	# Natural lip line and chin contour.
	_append_uv_sphere("lips", Vector3(0.0, 1.694, 0.103), Vector3(0.028, 0.007, 0.008), 16, 8)
	_append_uv_sphere("skin", Vector3(0.0, 1.681, 0.097), Vector3(0.025, 0.008, 0.007), 14, 8)


func _commit_batched_surfaces() -> void:
	for key in _surface_tools.keys():
		var tool := _surface_tools[key] as SurfaceTool
		tool.generate_normals()
		var mesh := tool.commit()
		if mesh == null:
			continue
		var instance := MeshInstance3D.new()
		instance.name = "BodySurface_%s" % str(key).capitalize()
		instance.mesh = mesh
		instance.material_override = _materials[key] as Material
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(instance)
	_surface_tools.clear()
	_vertex_counts.clear()
