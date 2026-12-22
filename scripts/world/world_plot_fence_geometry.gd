extends Node3D
## Shared, untextured timber fence for the World plot grid.
## Imported bevelled OBJ meshes supply all geometry. Each plot edge has its
## own tight MultiMesh bounds for view-frustum and distance culling.

const REQUIRED_PLOT_COUNT := 30
const SIDES_PER_PLOT := 4
const COMPONENT_BATCHES_PER_SIDE := 4
const PANEL_TARGET_LENGTH := 3.0
const DISTANCE_CULL_END_METRES := 170.0
const POST_HEIGHT := 1.86
const POST_CENTER_Y := POST_HEIGHT * 0.5
const PICKET_HEIGHT := 1.58
const PICKET_CENTER_Y := PICKET_HEIGHT * 0.5
const PICKET_SPACING_TARGET := 0.20
const RAIL_HEIGHTS := [0.38, 0.92, 1.46]
const RAIL_THICKNESS := 0.14
const PICKET_WIDTH_SCALE := 0.18
const PICKET_DEPTH_SCALE := 0.13
const COMPONENT_ORDER := ["Posts", "Rails", "Pickets", "DecorativeBoards"]

const POST_PALETTE: Array[Color] = [
	Color(0.29, 0.16, 0.085), Color(0.34, 0.19, 0.105),
	Color(0.38, 0.22, 0.12), Color(0.32, 0.18, 0.095)
]
const RAIL_PALETTE: Array[Color] = [
	Color(0.37, 0.22, 0.12), Color(0.42, 0.26, 0.15),
	Color(0.34, 0.19, 0.10), Color(0.46, 0.29, 0.17)
]
const PICKET_PALETTE: Array[Color] = [
	Color(0.43, 0.26, 0.15), Color(0.48, 0.30, 0.17),
	Color(0.40, 0.23, 0.12), Color(0.51, 0.33, 0.19),
	Color(0.45, 0.28, 0.16), Color(0.38, 0.22, 0.115)
]
const DECORATIVE_PALETTE: Array[Color] = [
	Color(0.39, 0.23, 0.13), Color(0.45, 0.28, 0.16),
	Color(0.36, 0.20, 0.105)
]

var _source_meshes: Dictionary = {}
var _wood_material: StandardMaterial3D


func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	if not _load_authored_geometry_sources():
		return
	_build_world_fences()


func _load_authored_geometry_sources() -> bool:
	var source_root := get_node_or_null("GeometrySources") as Node3D
	if not is_instance_valid(source_root):
		push_error("[WorldFence] Authored GeometrySources node is missing.")
		return false
	for component in COMPONENT_ORDER:
		var source := source_root.get_node_or_null(component) as MeshInstance3D
		if not is_instance_valid(source) or source.mesh == null:
			push_error("[WorldFence] Imported bevelled timber mesh is missing: " + component)
			return false
		_source_meshes[component] = source.mesh
	_wood_material = _make_wood_material()
	return true


func _build_world_fences() -> void:
	var plots_root := get_parent().get_node_or_null("WorldPlots") as Node3D if is_instance_valid(get_parent()) else null
	if not is_instance_valid(plots_root):
		push_error("[WorldFence] WorldPlots root is missing.")
		return
	if plots_root.get_child_count() != REQUIRED_PLOT_COUNT:
		push_error("[WorldFence] Expected %d authored plots; found %d." % [REQUIRED_PLOT_COUNT, plots_root.get_child_count()])
		return

	var plot_count := 0
	var chunk_count := 0
	var render_batch_count := 0
	var total_instance_count := 0
	var total_source_vertices := 0
	var total_source_triangles := 0

	for plot_index in range(plots_root.get_child_count()):
		var plot := plots_root.get_child(plot_index) as Node3D
		if not is_instance_valid(plot):
			push_error("[WorldFence] Plot %d is not a Node3D." % (plot_index + 1))
			return
		plot_count += 1
		var center := plot.position
		var half_width := absf(plot.scale.x) * 0.5
		var half_depth := absf(plot.scale.z) * 0.5
		var side_specs: Array[Dictionary] = [
			{
				"name": "North",
				"start": Vector3(center.x - half_width, 0.0, center.z - half_depth),
				"direction": Vector3.RIGHT,
				"length": half_width * 2.0,
				"yaw": 0.0
			},
			{
				"name": "South",
				"start": Vector3(center.x - half_width, 0.0, center.z + half_depth),
				"direction": Vector3.RIGHT,
				"length": half_width * 2.0,
				"yaw": 0.0
			},
			{
				"name": "West",
				"start": Vector3(center.x - half_width, 0.0, center.z - half_depth),
				"direction": Vector3.BACK,
				"length": half_depth * 2.0,
				"yaw": -PI * 0.5
			},
			{
				"name": "East",
				"start": Vector3(center.x + half_width, 0.0, center.z - half_depth),
				"direction": Vector3.BACK,
				"length": half_depth * 2.0,
				"yaw": -PI * 0.5
			}
		]
		for side_index in range(side_specs.size()):
			var side_spec: Dictionary = side_specs[side_index]
			var start: Vector3 = side_spec["start"]
			var direction: Vector3 = side_spec["direction"]
			var side_result := _build_plot_side(
				plot_index,
				side_index,
				str(side_spec["name"]),
				start,
				direction,
				float(side_spec["length"]),
				float(side_spec["yaw"])
			)
			if not bool(side_result.get("success", false)):
				push_error("[WorldFence] Failed to create %s fence for Plot_%02d." % [str(side_spec["name"]), plot_index + 1])
				return
			chunk_count += 1
			render_batch_count += int(side_result.get("batch_count", 0))
			total_instance_count += int(side_result.get("instance_count", 0))

	for component in COMPONENT_ORDER:
		var mesh := _source_meshes[component] as Mesh
		for surface_index in range(mesh.get_surface_count()):
			var arrays := mesh.surface_get_arrays(surface_index)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			total_source_vertices += vertices.size()
			total_source_triangles += int(indices.size() / 3) if not indices.is_empty() else int(vertices.size() / 3)

	var expected_chunks := REQUIRED_PLOT_COUNT * SIDES_PER_PLOT
	var expected_batches := expected_chunks * COMPONENT_BATCHES_PER_SIDE
	if plot_count != REQUIRED_PLOT_COUNT or chunk_count != expected_chunks or render_batch_count != expected_batches:
		push_error("[WorldFence] Incomplete timber fence: plots=%d chunks=%d batches=%d." % [plot_count, chunk_count, render_batch_count])
		return

	set_meta("geometry_only", true)
	set_meta("geometry_source", "four_imported_bevelled_OBJ_meshes")
	set_meta("plot_count", plot_count)
	set_meta("chunk_count", chunk_count)
	set_meta("render_batch_count", render_batch_count)
	set_meta("component_batch_count_per_chunk", COMPONENT_BATCHES_PER_SIDE)
	set_meta("instance_count", total_instance_count)
	set_meta("source_mesh_count", _source_meshes.size())
	set_meta("source_vertex_count", total_source_vertices)
	set_meta("source_triangle_count", total_source_triangles)
	set_meta("target_fence_height_metres", 1.86)
	set_meta("corner_posts_deduplicated", true)
	set_meta("distance_culling_enabled", true)
	set_meta("distance_culling_end_metres", DISTANCE_CULL_END_METRES)
	set_meta("distance_culling_origin", "center_of_each_plot_side")
	set_meta("frustum_culling", true)
	set_meta("spatial_chunking", "one_independent_chunk_per_plot_side")
	set_meta("shadow_casting_enabled", false)
	set_meta("gi_enabled", false)
	set_meta("texture_count", 0)
	set_meta("imported_mesh_lod_enabled", true)
	set_meta("runtime_mesh_generation", false)


func _build_plot_side(
	plot_index: int,
	side_index: int,
	side_name: String,
	start: Vector3,
	direction: Vector3,
	side_length: float,
	yaw: float
) -> Dictionary:
	if side_length <= 0.001 or direction.length_squared() <= 0.0001:
		return {"success": false, "batch_count": 0, "instance_count": 0}

	var panel_count := maxi(1, ceili(side_length / PANEL_TARGET_LENGTH))
	var panel_length := side_length / float(panel_count)
	var side_basis := Basis(Vector3.UP, yaw)
	var outward_sign := -1.0 if side_index == 0 or side_index == 3 else 1.0
	var outward_normal := side_basis.z * outward_sign
	var side_end := start + direction * side_length
	var bounds := AABB(
		Vector3(minf(start.x, side_end.x) - 0.55, -0.12, minf(start.z, side_end.z) - 0.55),
		Vector3(absf(side_end.x - start.x) + 1.10, 2.35, absf(side_end.z - start.z) + 1.10)
	)

	var transforms_by_component: Dictionary = {}
	var colors_by_component: Dictionary = {}
	for component in COMPONENT_ORDER:
		transforms_by_component[component] = []
		colors_by_component[component] = []

	var post_start_index := 0 if side_index < 2 else 1
	var post_end_index := panel_count + 1 if side_index < 2 else panel_count
	for post_index in range(post_start_index, post_end_index):
		var post_position := start + direction * panel_length * float(post_index)
		var post_basis := side_basis.scaled(Vector3(0.24, POST_HEIGHT, 0.24))
		var post_transform := Transform3D(post_basis, post_position + Vector3.UP * POST_CENTER_Y)
		_append_instance(
			transforms_by_component, colors_by_component, "Posts", post_transform,
			_palette_color(POST_PALETTE, plot_index * 97 + side_index * 23 + post_index * 7)
		)

	for panel_index in range(panel_count):
		var panel_start := start + direction * panel_length * float(panel_index)
		var panel_center := panel_start + direction * panel_length * 0.5
		var rail_basis := side_basis.scaled(Vector3(panel_length, RAIL_THICKNESS, RAIL_THICKNESS))
		for rail_index in range(RAIL_HEIGHTS.size()):
			var rail_y := float(RAIL_HEIGHTS[rail_index])
			var rail_position := panel_center + Vector3.UP * rail_y
			_append_instance(
				transforms_by_component, colors_by_component, "Rails",
				Transform3D(rail_basis, rail_position),
				_palette_color(RAIL_PALETTE, plot_index * 83 + side_index * 37 + panel_index * 17 + rail_index * 5)
			)

		var picket_count := maxi(10, roundi(panel_length / PICKET_SPACING_TARGET))
		var picket_spacing := panel_length / float(picket_count + 1)
		var picket_basis := side_basis.scaled(Vector3(PICKET_WIDTH_SCALE, PICKET_HEIGHT, PICKET_DEPTH_SCALE))
		var picket_offset := outward_normal * 0.075
		for picket_index in range(picket_count):
			var lateral_offset := picket_spacing * float(picket_index + 1) - panel_length * 0.5
			var picket_position := panel_center + direction * lateral_offset + picket_offset + Vector3.UP * PICKET_CENTER_Y
			var variation_seed := plot_index * 193 + side_index * 71 + panel_index * 29 + picket_index * 13
			_append_instance(
				transforms_by_component, colors_by_component, "Pickets",
				Transform3D(picket_basis, picket_position),
				_palette_color(PICKET_PALETTE, variation_seed)
			)

		var decorative_basis := side_basis.scaled(Vector3(panel_length, 0.14, 0.14))
		var decorative_position := panel_center + outward_normal * 0.075 + Vector3.UP * 0.19
		_append_instance(
			transforms_by_component, colors_by_component, "DecorativeBoards",
			Transform3D(decorative_basis, decorative_position),
			_palette_color(DECORATIVE_PALETTE, plot_index * 109 + side_index * 41 + panel_index * 19)
		)

	var side_root := Node3D.new()
	side_root.name = "Plot_%02d_%s" % [plot_index + 1, side_name]
	side_root.set_meta("fence_side_chunk", true)
	side_root.set_meta("plot_index", plot_index + 1)
	side_root.set_meta("side_name", side_name)
	side_root.set_meta("bounds_center", bounds.get_center())
	side_root.set_meta("bounds_size", bounds.size)
	add_child(side_root)

	var batch_count := 0
	var instance_count := 0
	for component in COMPONENT_ORDER:
		var transforms: Array = transforms_by_component[component]
		var colors: Array = colors_by_component[component]
		var mesh := _source_meshes[component] as Mesh
		var created_instances := _add_multimesh_batch(side_root, mesh, component, transforms, colors, bounds)
		if created_instances <= 0:
			side_root.queue_free()
			return {"success": false, "batch_count": 0, "instance_count": 0}
		batch_count += 1
		instance_count += created_instances

	return {"success": batch_count == COMPONENT_BATCHES_PER_SIDE, "batch_count": batch_count, "instance_count": instance_count}


func _append_instance(
	transforms_by_component: Dictionary,
	colors_by_component: Dictionary,
	component: String,
	transform: Transform3D,
	color: Color
) -> void:
	var transforms: Array = transforms_by_component[component]
	var colors: Array = colors_by_component[component]
	transforms.append(transform)
	colors.append(color)


func _add_multimesh_batch(
	parent_node: Node3D,
	mesh: Mesh,
	component: String,
	transforms: Array,
	colors: Array,
	bounds: AABB
) -> int:
	if mesh == null or transforms.is_empty() or transforms.size() != colors.size():
		return 0
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = false
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	var bounds_center := bounds.get_center()
	multimesh.custom_aabb = AABB(-bounds.size * 0.5, bounds.size)
	for index in range(transforms.size()):
		var instance_transform: Transform3D = transforms[index]
		var instance_color: Color = colors[index]
		instance_transform.origin -= bounds_center
		multimesh.set_instance_transform(index, instance_transform)
		multimesh.set_instance_color(index, instance_color)

	var batch := MultiMeshInstance3D.new()
	batch.name = component
	batch.position = bounds_center
	batch.multimesh = multimesh
	batch.material_override = _wood_material
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	batch.visibility_range_begin = 0.0
	batch.visibility_range_end = DISTANCE_CULL_END_METRES
	batch.visibility_range_end_margin = 0.0
	batch.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	batch.extra_cull_margin = 0.25
	batch.ignore_occlusion_culling = false
	parent_node.add_child(batch)
	return transforms.size()


func _palette_color(palette: Array[Color], seed_value: int) -> Color:
	if palette.is_empty():
		return Color.WHITE
	return palette[posmod(seed_value, palette.size())]


func _make_wood_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.resource_name = "World_Warm_Timber_Untextured"
	material.albedo_color = Color.WHITE
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.92
	material.metallic = 0.0
	material.albedo_texture = null
	material.normal_enabled = false
	material.normal_texture = null
	material.roughness_texture = null
	material.ao_enabled = false
	material.ao_texture = null
	material.metallic_texture = null
	material.cull_mode = BaseMaterial3D.CULL_BACK
	return material
