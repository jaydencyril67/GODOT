extends Node3D
## One shared MultiMesh fence batch built from optimized Tencent geometry.
const FENCE_ASSET := "res://Geometry/Fence-v1-optimized.glb"
const TARGET_HEIGHT_METRES := 1.65
const NEUTRAL_GREY := Color(0.68, 0.70, 0.72, 1.0)

func _ready() -> void:
	_build_world_fences()

func _build_world_fences() -> void:
	var plots_root := get_parent().get_node_or_null("WorldPlots") as Node3D if is_instance_valid(get_parent()) else null
	if not is_instance_valid(plots_root):
		push_error("[WorldFence] WorldPlots root is missing.")
		return
	var packed_asset := load(FENCE_ASSET) as PackedScene
	if packed_asset == null:
		push_error("[WorldFence] Optimized Tencent GLB failed to load: " + FENCE_ASSET)
		return
	var source_root := packed_asset.instantiate()
	var source_instance := _find_mesh_instance(source_root)
	if not is_instance_valid(source_instance) or source_instance.mesh == null:
		push_error("[WorldFence] Tencent GLB contains no usable MeshInstance3D.")
		source_root.free()
		return
	var source_mesh := source_instance.mesh
	var bounds := source_mesh.get_aabb()
	if bounds.size.y <= 0.0001 or bounds.size.z <= 0.0001:
		push_error("[WorldFence] Tencent mesh dimensions are invalid: " + str(bounds.size))
		source_root.free()
		return
	var uniform_scale := TARGET_HEIGHT_METRES / bounds.size.y
	var source_length := bounds.size.z
	var nominal_length := source_length * uniform_scale
	var transforms: Array[Transform3D] = []
	var plot_count := 0
	for value in plots_root.get_children():
		var plot := value as Node3D
		if not is_instance_valid(plot):
			continue
		plot_count += 1
		var half_width := absf(plot.scale.x) * 0.5
		var half_depth := absf(plot.scale.z) * 0.5
		var center := plot.position
		_add_side(transforms, Vector3(center.x, 0.0, center.z - half_depth), absf(plot.scale.x), nominal_length, source_length, uniform_scale, PI * 0.5, true)
		_add_side(transforms, Vector3(center.x, 0.0, center.z + half_depth), absf(plot.scale.x), nominal_length, source_length, uniform_scale, PI * 0.5, true)
		_add_side(transforms, Vector3(center.x - half_width, 0.0, center.z), absf(plot.scale.z), nominal_length, source_length, uniform_scale, 0.0, false)
		_add_side(transforms, Vector3(center.x + half_width, 0.0, center.z), absf(plot.scale.z), nominal_length, source_length, uniform_scale, 0.0, false)
	source_root.free()
	if plot_count != 30 or transforms.is_empty():
		push_error("[WorldFence] Expected 30 plots; found %d and %d fence panels." % [plot_count, transforms.size()])
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = false
	multimesh.use_custom_data = false
	multimesh.mesh = source_mesh
	multimesh.instance_count = transforms.size()
	for index in range(transforms.size()):
		multimesh.set_instance_transform(index, transforms[index])
	multimesh.custom_aabb = AABB(Vector3(-370.0, -0.1, -370.0), Vector3(740.0, 4.0, 740.0))
	var batch := MultiMeshInstance3D.new()
	batch.name = "TencentFence_MultiMesh"
	batch.multimesh = multimesh
	batch.material_override = _make_material()
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(batch)
	var arrays := source_mesh.surface_get_arrays(0) if source_mesh.get_surface_count() > 0 else []
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] if arrays.size() > Mesh.ARRAY_VERTEX else PackedVector3Array()
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays.size() > Mesh.ARRAY_INDEX else PackedInt32Array()
	var triangles := int(indices.size() / 3) if not indices.is_empty() else int(vertices.size() / 3)
	set_meta("geometry_only", true)
	set_meta("plot_count", plot_count)
	set_meta("render_batch_count", 1)
	set_meta("asset_path", FENCE_ASSET)
	set_meta("instance_count", transforms.size())
	set_meta("vertex_count", vertices.size())
	set_meta("triangle_count", triangles)
	set_meta("target_fence_height_metres", TARGET_HEIGHT_METRES)
	set_meta("mesh_lod_enabled", true)
	set_meta("texture_count", 0)

func _add_side(transforms: Array[Transform3D], side_center: Vector3, side_length: float, nominal_length: float, source_length: float, uniform_scale: float, rotation_y: float, along_x: bool) -> void:
	if side_length <= 0.001 or nominal_length <= 0.001:
		return
	var count := maxi(1, roundi(side_length / nominal_length))
	var panel_length := side_length / float(count)
	var basis := Basis(Vector3.UP, rotation_y).scaled(Vector3(uniform_scale, uniform_scale, panel_length / source_length))
	for i in range(count):
		var offset := (float(i) + 0.5) * panel_length - side_length * 0.5
		var origin := side_center + (Vector3(offset, 0.001, 0.0) if along_x else Vector3(0.0, 0.001, offset))
		transforms.append(Transform3D(basis, origin))

func _find_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child in node.get_children():
		var found := _find_mesh_instance(child)
		if is_instance_valid(found):
			return found
	return null

func _make_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.resource_name = "Tencent_Fence_Untextured_Grey"
	material.albedo_color = NEUTRAL_GREY
	material.roughness = 0.82
	return material
