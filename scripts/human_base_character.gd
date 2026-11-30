extends Node3D
## Reusable, lightweight base-human prototype for the Human Factory.
## Geometry is generated once per instance and batched by material into a small
## number of surfaces so later clothing variants can reuse the same body design.

const BODY_HEIGHT := 1.90
const SKIN_COLOR := Color("#A66E50")
const SHORTS_COLOR := Color("#303C49")
const HAIR_COLOR := Color("#211A17")
const EYE_WHITE := Color("#E8E2D8")
const IRIS_COLOR := Color("#4A2D20")
const PUPIL_COLOR := Color("#171312")
const LIP_COLOR := Color("#75483D")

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


func _build_materials() -> void:
	_materials = {
		"skin": _make_material(SKIN_COLOR, 0.68),
		"shorts": _make_material(SHORTS_COLOR, 0.78),
		"hair": _make_material(HAIR_COLOR, 0.82),
		"white": _make_material(EYE_WHITE, 0.42),
		"iris": _make_material(IRIS_COLOR, 0.34),
		"pupil": _make_material(PUPIL_COLOR, 0.28),
		"lips": _make_material(LIP_COLOR, 0.55)
	}


func _make_material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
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
	for ring in range(rings + 1):
		var v := float(ring) / float(rings)
		var phi := PI * v
		var y := cos(phi)
		var radial := sin(phi)
		for segment in range(segments):
			var angle := TAU * float(segment) / float(segments)
			var point := Vector3(cos(angle) * radial, y, sin(angle) * radial)
			_append_vertex(key, center + Vector3(point.x * radii.x, point.y * radii.y, point.z * radii.z))
	for ring in range(rings):
		for segment in range(segments):
			var next_segment := (segment + 1) % segments
			var a := base + ring * segments + segment
			var b := base + (ring + 1) * segments + segment
			var c := base + ring * segments + next_segment
			var d := base + (ring + 1) * segments + next_segment
			# Reverse the UV sphere winding so its generated normals face outward.
			_append_index(key, a)
			_append_index(key, c)
			_append_index(key, b)
			_append_index(key, c)
			_append_index(key, d)
			_append_index(key, b)


func _append_loft(key: String, profile: Array[Vector3], segments: int = 28) -> void:
	if profile.size() < 2:
		return
	var base := int(_vertex_counts.get(key, 0))
	for row in range(profile.size()):
		var section := profile[row]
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


func _append_tapered_limb(key: String, start: Vector3, finish: Vector3, radius_start: float, radius_finish: float, depth_ratio: float = 0.82, segments: int = 16) -> void:
	var direction := (finish - start).normalized()
	var reference := Vector3.FORWARD
	if absf(direction.dot(reference)) > 0.92:
		reference = Vector3.RIGHT
	var axis_x := direction.cross(reference).normalized()
	var axis_z := direction.cross(axis_x).normalized()
	var shape: Array[Vector2] = [
		Vector2(0.00, 0.62),
		Vector2(0.12, 0.91),
		Vector2(0.34, 1.00),
		Vector2(0.66, 0.88),
		Vector2(0.88, 0.65),
		Vector2(1.00, 0.42)
	]
	var base := int(_vertex_counts.get(key, 0))
	for section_value in shape:
		var section: Vector2 = section_value
		var t: float = section.x
		var radius: float = lerpf(radius_start, radius_finish, t) * section.y
		var center := start.lerp(finish, t)
		for segment in range(segments):
			var angle := TAU * float(segment) / float(segments)
			var offset := axis_x * cos(angle) * radius + axis_z * sin(angle) * radius * depth_ratio
			_append_vertex(key, center + offset)
	for row in range(shape.size() - 1):
		for segment in range(segments):
			var next_segment := (segment + 1) % segments
			var a := base + row * segments + segment
			var b := base + (row + 1) * segments + segment
			var c := base + row * segments + next_segment
			var d := base + (row + 1) * segments + next_segment
			# The tube axis can point either up or down; this winding is outward for
			# the basis built above and the material is double-sided as a safety net.
			_append_index(key, a)
			_append_index(key, c)
			_append_index(key, b)
			_append_index(key, c)
			_append_index(key, d)
			_append_index(key, b)


func _build_body() -> void:
	# Central silhouette: narrow waist, defined chest and natural shoulder slope.
	_append_loft("skin", [
		Vector3(0.94, 0.185, 0.112),
		Vector3(1.00, 0.190, 0.116),
		Vector3(1.10, 0.158, 0.104),
		Vector3(1.20, 0.166, 0.112),
		Vector3(1.31, 0.205, 0.132),
		Vector3(1.41, 0.235, 0.137),
		Vector3(1.49, 0.248, 0.124),
		Vector3(1.54, 0.202, 0.105)
	], 36)

	# Neck and shoulder transitions.
	_append_tapered_limb("skin", Vector3(0.0, 1.48, 0.0), Vector3(0.0, 1.665, 0.0), 0.069, 0.058, 0.92, 20)
	for side in [-1.0, 1.0]:
		_append_uv_sphere("skin", Vector3(side * 0.247, 1.465, 0.0), Vector3(0.122, 0.112, 0.119), 20, 14)
		# Subtle chest volume, blended visually into the torso silhouette.
		_append_uv_sphere("skin", Vector3(side * 0.111, 1.385, 0.112), Vector3(0.112, 0.075, 0.042), 20, 12)

	# Arms are slightly relaxed away from the torso, with visible elbow and wrist joints.
	for side in [-1.0, 1.0]:
		var shoulder := Vector3(side * 0.305, 1.445, 0.0)
		var elbow := Vector3(side * 0.365, 1.155, 0.012)
		var wrist := Vector3(side * 0.405, 0.895, 0.018)
		_append_tapered_limb("skin", shoulder, elbow, 0.078, 0.061, 0.88)
		_append_uv_sphere("skin", elbow, Vector3(0.061, 0.061, 0.058), 16, 12)
		_append_tapered_limb("skin", elbow, wrist, 0.061, 0.043, 0.84)
		_append_uv_sphere("skin", wrist, Vector3(0.044, 0.035, 0.039), 16, 12)

		var palm_center := Vector3(side * 0.411, 0.824, 0.025)
		_append_uv_sphere("skin", palm_center, Vector3(0.052, 0.071, 0.027), 18, 12)
		# Four separated fingers and a naturally splayed thumb on each hand.
		for finger in range(4):
			var finger_x: float = side * (0.378 + float(finger) * 0.022)
			var length := 0.078 - absf(float(finger) - 1.2) * 0.008
			var finger_start := Vector3(finger_x, 0.795, 0.027)
			var finger_end := Vector3(finger_x + side * (float(finger) - 1.3) * 0.006, 0.795 - length, 0.034)
			_append_tapered_limb("skin", finger_start, finger_end, 0.014, 0.010, 0.9, 10)
		_append_tapered_limb(
			"skin",
			Vector3(side * 0.372, 0.842, 0.026),
			Vector3(side * 0.337, 0.785, 0.055),
			0.020, 0.013, 0.9, 12
		)

	# Pelvis and thighs are continuous in silhouette; dark shorts sit over the hips.
	_append_uv_sphere("skin", Vector3(0.0, 0.905, 0.0), Vector3(0.198, 0.125, 0.126), 24, 16)
	_append_loft("shorts", [
		Vector3(0.805, 0.178, 0.122),
		Vector3(0.845, 0.200, 0.132),
		Vector3(0.925, 0.205, 0.132),
		Vector3(0.985, 0.192, 0.119)
	], 32)
	for side in [-1.0, 1.0]:
		_append_tapered_limb("shorts", Vector3(side * 0.105, 0.895, 0.0), Vector3(side * 0.118, 0.690, 0.006), 0.112, 0.101, 0.94, 20)
		var hip := Vector3(side * 0.118, 0.875, 0.0)
		var knee := Vector3(side * 0.128, 0.495, 0.008)
		var ankle := Vector3(side * 0.132, 0.105, 0.0)
		_append_tapered_limb("skin", hip, knee, 0.109, 0.076, 0.91, 20)
		_append_uv_sphere("skin", knee, Vector3(0.077, 0.078, 0.079), 18, 12)
		_append_tapered_limb("skin", knee, ankle, 0.076, 0.045, 0.94, 18)
		_append_uv_sphere("skin", Vector3(side * 0.132, 0.092, 0.0), Vector3(0.050, 0.055, 0.053), 16, 12)
		# Feet point forward (+Z), with a visible heel and rounded toe box.
		_append_uv_sphere("skin", Vector3(side * 0.132, 0.052, 0.068), Vector3(0.067, 0.043, 0.132), 20, 12)
		_append_uv_sphere("skin", Vector3(side * 0.132, 0.048, 0.157), Vector3(0.061, 0.036, 0.064), 18, 12)

	_build_head_and_face()


func _build_head_and_face() -> void:
	# Face points toward +Z. The head is an oval rather than a featureless sphere.
	_append_uv_sphere("skin", Vector3(0.0, 1.735, 0.012), Vector3(0.112, 0.145, 0.105), 32, 22)
	_append_uv_sphere("hair", Vector3(0.0, 1.842, -0.003), Vector3(0.112, 0.058, 0.108), 28, 16)
	# Ears and inset inner-ear forms.
	for side in [-1.0, 1.0]:
		_append_uv_sphere("skin", Vector3(side * 0.108, 1.729, 0.002), Vector3(0.027, 0.050, 0.027), 16, 12)
		_append_uv_sphere("lips", Vector3(side * 0.112, 1.731, 0.022), Vector3(0.009, 0.026, 0.009), 12, 10)

	# Eye whites, warm irises, pupils and brow ridges.
	for side in [-1.0, 1.0]:
		var eye_x: float = side * 0.043
		_append_uv_sphere("white", Vector3(eye_x, 1.758, 0.101), Vector3(0.022, 0.015, 0.010), 20, 12)
		_append_uv_sphere("iris", Vector3(eye_x, 1.758, 0.110), Vector3(0.010, 0.011, 0.006), 16, 10)
		_append_uv_sphere("pupil", Vector3(eye_x, 1.758, 0.115), Vector3(0.005, 0.007, 0.003), 12, 8)
		_append_uv_sphere("hair", Vector3(eye_x, 1.785, 0.100), Vector3(0.027, 0.008, 0.010), 16, 10)

	# Nose bridge, tip, nostril wings and a restrained lip shape.
	_append_uv_sphere("skin", Vector3(0.0, 1.724, 0.112), Vector3(0.018, 0.045, 0.024), 18, 12)
	_append_uv_sphere("skin", Vector3(0.0, 1.694, 0.132), Vector3(0.025, 0.018, 0.022), 18, 12)
	for side in [-1.0, 1.0]:
		_append_uv_sphere("skin", Vector3(side * 0.018, 1.690, 0.128), Vector3(0.012, 0.010, 0.014), 12, 8)
	_append_uv_sphere("lips", Vector3(0.0, 1.661, 0.105), Vector3(0.030, 0.009, 0.009), 18, 10)
	_append_uv_sphere("skin", Vector3(0.0, 1.649, 0.102), Vector3(0.027, 0.008, 0.007), 16, 10)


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
