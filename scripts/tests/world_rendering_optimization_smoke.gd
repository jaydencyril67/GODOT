extends SceneTree

const WORLD := "res://scenes/World.tscn"
const SIDE := 707.1067811865476
const COLUMNS := 6
const ROWS := 5
const ROAD_WIDTH := 24.0
const EDGE_MARGIN := 6.0
const PLOT_WIDTH := (SIDE - 2.0 * EDGE_MARGIN - (COLUMNS + 1) * ROAD_WIDTH) / COLUMNS
const PLOT_DEPTH := (SIDE - 2.0 * EDGE_MARGIN - (ROWS + 1) * ROAD_WIDTH) / ROWS
const GRASS_TEXTURES := [
	"res://Textures/Grass/Grass002_1K-JPG_Color.jpg",
	"res://Textures/Grass/Grass002_1K-JPG_NormalGL.jpg",
	"res://Textures/Grass/Grass002_1K-JPG_Roughness.jpg",
	"res://Textures/Grass/Grass002_1K-JPG_AmbientOcclusion.jpg"
]
const ASPHALT_TEXTURES := [
	"res://Textures/Asphalt/Asphalt026C_1K-JPG_Color.jpg",
	"res://Textures/Asphalt/Asphalt026C_1K-JPG_NormalGL.jpg",
	"res://Textures/Asphalt/Asphalt026C_1K-JPG_Roughness.jpg",
	"res://Textures/Asphalt/Asphalt026C_1K-JPG_AmbientOcclusion.jpg"
]
const REMOVED := [
	"res://scenes/world_ground_rocky.tscn",
	"res://scenes/world_ground_asphalt.tscn",
	"res://scenes/world_ground_interlocked.tscn",
	"res://shaders/world_ground_rocky.gdshader",
	"res://shaders/world_ground_asphalt.gdshader",
	"res://shaders/world_ground_interlocked.gdshader",
	"res://scenes/grass_shrub.tscn",
	"res://scenes/grass_shrub_field.tscn",
	"res://assets/world/grass_shrub_mesh.obj",
	"res://materials/grass_shrub_gradient_material.tres",
	"res://assets/world/ground/asphalt/asphalt_albedo.svg",
	"res://assets/world/ground/asphalt/asphalt_normal.svg"
]

var _world: Node3D


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for path in REMOVED:
		if FileAccess.file_exists(path):
			_fail("Legacy World ground resource still exists: " + path)
			return
	for path in GRASS_TEXTURES + ASPHALT_TEXTURES:
		if not FileAccess.file_exists(path) or load(path) == null:
			_fail("Ground PBR texture is missing or failed to import: " + path)
			return

	var packed := load(WORLD) as PackedScene
	if packed == null:
		_fail("World.tscn failed to load.")
		return
	_world = packed.instantiate() as Node3D
	if _world == null:
		_fail("World.tscn failed to instantiate.")
		return
	root.add_child(_world)
	await process_frame
	await process_frame

	var body := _world.get_node_or_null("WorldGround") as StaticBody3D
	if body == null or body.get_child_count() != 1 or body.get_node_or_null("FloorCollision") == null:
		_fail("WorldGround must retain only its floor collision; plot surfaces are separate authored scenes.")
		return
	var plots := _world.get_node_or_null("WorldPlots") as Node3D
	if plots == null or plots.get_child_count() != 30:
		_fail("The World does not contain its 30 authored plot surfaces.")
		return

	for plot in plots.get_children():
		if not plot is Node3D or plot.get_child_count() != 1:
			_fail("Each plot must keep its one authored grass surface; the shared timber system is batched at World level.")
			return
		if not is_equal_approx(plot.scale.x, PLOT_WIDTH) or not is_equal_approx(plot.scale.z, PLOT_DEPTH):
			_fail("A World plot does not retain the enlarged 6 x 5 layout dimensions.")
			return
		var ground := plot.get_node_or_null("PlotGround") as MeshInstance3D
		var grass_material := ground.material_override as StandardMaterial3D if ground != null else null
		if ground == null or ground.mesh == null or grass_material == null:
			_fail("An authored grass plot surface is not renderable.")
			return
		if grass_material.albedo_texture == null or grass_material.albedo_texture.resource_path != GRASS_TEXTURES[0]:
			_fail("A plot is not using the existing AmbientCG grass color map.")
			return

	if _world.get_node_or_null("WorldPlotFences") != null:
		_fail("The retired World timber fence must not be present.")
		return
	var fence_geometry := _world.get_node_or_null("WorldPlotFenceGeometry") as Node3D
	if fence_geometry == null or not bool(fence_geometry.get_meta("geometry_only", false)) or int(fence_geometry.get_meta("plot_count", 0)) != 30:
		_fail("The authored untextured timber fence must cover all 30 World plots.")
		return
	const EXPECTED_FENCE_CHUNKS := 120
	const EXPECTED_FENCE_BATCHES := 480
	const FENCE_CULL_DISTANCE := 170.0
	if not bool(fence_geometry.get_meta("corner_posts_deduplicated", false)):
		_fail("Plot corner posts must be placed once without overlapping endpoint meshes.")
		return
	if int(fence_geometry.get_meta("chunk_count", 0)) != EXPECTED_FENCE_CHUNKS or int(fence_geometry.get_meta("render_batch_count", 0)) != EXPECTED_FENCE_BATCHES:
		_fail("The timber fence must have four independently culled sides per plot and four component batches per side.")
		return
	if int(fence_geometry.get_meta("texture_count", -1)) != 0 or bool(fence_geometry.get_meta("runtime_mesh_generation", true)):
		_fail("The timber fence must use imported bevelled geometry and no texture maps.")
		return
	if not bool(fence_geometry.get_meta("imported_mesh_lod_enabled", false)):
		_fail("The imported timber source meshes must retain their generated LODs.")
		return
	var source_root := fence_geometry.get_node_or_null("GeometrySources") as Node3D
	if source_root == null or source_root.visible or source_root.get_child_count() != 4:
		_fail("The hidden imported timber geometry source library is incomplete.")
		return
	for source_value in source_root.get_children():
		var source := source_value as MeshInstance3D
		if source == null or source.mesh == null or source.mesh.get_surface_count() == 0:
			_fail("An imported bevelled timber source mesh is missing or empty.")
			return
	var side_chunk_count := 0
	var fence_batch_count := 0
	var total_fence_instances := 0
	var shared_wood_material: StandardMaterial3D
	for chunk_value in fence_geometry.get_children():
		var chunk := chunk_value as Node3D
		if chunk == null or not bool(chunk.get_meta("fence_side_chunk", false)):
			continue
		side_chunk_count += 1
		if chunk.get_child_count() != 4:
			_fail("Each plot-side fence chunk must contain its four authored timber components.")
			return
		for batch_value in chunk.get_children():
			var batch := batch_value as MultiMeshInstance3D
			if batch == null or batch.multimesh == null or batch.multimesh.mesh == null:
				_fail("A plot-side timber component is missing its MultiMesh or imported mesh.")
				return
			fence_batch_count += 1
			total_fence_instances += batch.multimesh.instance_count
			if batch.multimesh.instance_count <= 0 or not batch.multimesh.use_colors:
				_fail("Timber components must use instances with per-piece wood colour variation.")
				return
			if batch.multimesh.custom_aabb.size == Vector3.ZERO or batch.multimesh.custom_aabb.size.x > 120.0 or batch.multimesh.custom_aabb.size.z > 120.0:
				_fail("A fence MultiMesh is not using a tight per-side visibility bound.")
				return
			var chunk_bounds_center: Vector3 = chunk.get_meta("bounds_center")
			if batch.position.distance_to(chunk_bounds_center) > 0.001 or batch.multimesh.custom_aabb.position.distance_to(-batch.multimesh.custom_aabb.size * 0.5) > 0.001:
				_fail("A fence's distance-culling origin or local frustum bounds are not centred on the actual plot-side section.")
				return
			if not is_equal_approx(batch.visibility_range_end, FENCE_CULL_DISTANCE) or batch.visibility_range_begin != 0.0:
				_fail("A timber component lost its 170-metre distance culling range.")
				return
			if batch.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or batch.gi_mode != GeometryInstance3D.GI_MODE_DISABLED or batch.ignore_occlusion_culling:
				_fail("A timber component lost its mobile shadow/GI/occlusion settings.")
				return
			var material := batch.material_override as StandardMaterial3D
			if material == null or material.albedo_texture != null or material.normal_texture != null or material.roughness_texture != null or material.ao_texture != null or material.metallic_texture != null:
				_fail("The timber material must remain completely texture-free.")
				return
			if not material.vertex_color_use_as_albedo or material.roughness < 0.85 or material.metallic != 0.0:
				_fail("The timber material lost its natural matte vertex-colour finish.")
				return
			if shared_wood_material == null:
				shared_wood_material = material
			elif material != shared_wood_material:
				_fail("The world fence must share one material across all batches.")
				return
	if side_chunk_count != EXPECTED_FENCE_CHUNKS or fence_batch_count != EXPECTED_FENCE_BATCHES or total_fence_instances < 20000:
		_fail("The world timber fence is incomplete or contains too few rendered instances.")
		return
	if int(fence_geometry.get_meta("instance_count", 0)) != total_fence_instances:
		_fail("The world fence instance diagnostics do not match the live MultiMeshes.")
		return
	if not bool(fence_geometry.get_meta("frustum_culling", false)) or not bool(fence_geometry.get_meta("distance_culling_enabled", false)) or str(fence_geometry.get_meta("distance_culling_origin", "")) != "center_of_each_plot_side" or not is_equal_approx(float(fence_geometry.get_meta("distance_culling_end_metres", 0.0)), FENCE_CULL_DISTANCE):
		_fail("The world timber fence lost per-side frustum culling or distance culling.")
		return
	
	var roads := _world.get_node_or_null("World_Asphalt_Road_Network") as Node3D
	if roads == null:
		_fail("The authored asphalt road scene is missing.")
		return
	var horizontal := roads.get_node_or_null("HorizontalRoads") as MultiMeshInstance3D
	var vertical := roads.get_node_or_null("VerticalRoads") as MultiMeshInstance3D
	if horizontal == null or vertical == null or horizontal.multimesh == null or vertical.multimesh == null:
		_fail("The authored asphalt MultiMesh road surfaces are missing.")
		return
	if horizontal.multimesh.instance_count != ROWS + 1 or vertical.multimesh.instance_count != (COLUMNS + 1) * ROWS:
		_fail("The authored asphalt scene does not contain all 41 road segments.")
		return
	var horizontal_mesh := horizontal.multimesh.mesh as PlaneMesh
	var vertical_mesh := vertical.multimesh.mesh as PlaneMesh
	if horizontal_mesh == null or vertical_mesh == null or not is_equal_approx(horizontal_mesh.size.y, ROAD_WIDTH) or not is_equal_approx(vertical_mesh.size.x, ROAD_WIDTH) or not is_equal_approx(vertical_mesh.size.y, PLOT_DEPTH):
		_fail("The authored asphalt surfaces are not twice as wide or aligned to the enlarged plots.")
		return
	# MultiMesh visibility is all-or-nothing: both authored road batches must
	# explicitly bound every distant instance, not just the source PlaneMesh.
	var horizontal_bounds: AABB = horizontal.multimesh.custom_aabb
	var vertical_bounds: AABB = vertical.multimesh.custom_aabb
	for bounds in [horizontal_bounds, vertical_bounds]:
		var bounds_end: Vector3 = bounds.position + bounds.size
		if bounds.size == Vector3.ZERO or bounds.position.x > -SIDE * 0.5 or bounds.position.z > -SIDE * 0.5 or bounds_end.x < SIDE * 0.5 or bounds_end.z < SIDE * 0.5 or bounds.position.y > 0.035 or bounds_end.y < 0.035:
			_fail("An asphalt MultiMesh visibility bound does not enclose the complete World road network.")
			return
	# Validate the serialized 3D buffers directly. MultiMesh.buffer is the
	# bulk data used for rendering; get_instance_transform() reads a separate
	# CPU-side cache that is not refreshed by assigning the bulk buffer.
	var horizontal_buffer: PackedFloat32Array = horizontal.multimesh.buffer
	var vertical_buffer: PackedFloat32Array = vertical.multimesh.buffer
	if horizontal.multimesh.transform_format != MultiMesh.TRANSFORM_3D or vertical.multimesh.transform_format != MultiMesh.TRANSFORM_3D or horizontal_buffer.size() != (ROWS + 1) * 12 or vertical_buffer.size() != (COLUMNS + 1) * ROWS * 12:
		_fail("The authored asphalt MultiMesh buffers do not contain 12 floats per 3D road instance.")
		return
	for row in range(ROWS + 1):
		var expected_z := -SIDE * 0.5 + EDGE_MARGIN + ROAD_WIDTH * 0.5 + float(row) * (PLOT_DEPTH + ROAD_WIDTH)
		var buffer_offset := row * 12
		var actual := Vector3(horizontal_buffer[buffer_offset + 3], horizontal_buffer[buffer_offset + 7], horizontal_buffer[buffer_offset + 11])
		if not is_equal_approx(actual.x, 0.0) or not is_equal_approx(actual.y, 0.035) or not is_equal_approx(actual.z, expected_z):
			_fail("An authored horizontal asphalt lane has an incorrect buffer transform. row=%d actual=%s expected=(0.0, 0.035, %.6f)" % [row, str(actual), expected_z])
			return
	for column in range(COLUMNS + 1):
		for row in range(ROWS):
			var instance_index := column * ROWS + row
			var expected_x := -SIDE * 0.5 + EDGE_MARGIN + ROAD_WIDTH * 0.5 + float(column) * (PLOT_WIDTH + ROAD_WIDTH)
			var expected_z := -SIDE * 0.5 + EDGE_MARGIN + ROAD_WIDTH + PLOT_DEPTH * 0.5 + float(row) * (PLOT_DEPTH + ROAD_WIDTH)
			var buffer_offset := instance_index * 12
			var actual := Vector3(vertical_buffer[buffer_offset + 3], vertical_buffer[buffer_offset + 7], vertical_buffer[buffer_offset + 11])
			if not is_equal_approx(actual.x, expected_x) or not is_equal_approx(actual.y, 0.035) or not is_equal_approx(actual.z, expected_z):
				_fail("An authored vertical asphalt lane has an incorrect buffer transform. instance=%d actual=%s expected=(%.6f, 0.035, %.6f)" % [instance_index, str(actual), expected_x, expected_z])
				return
	var floor_collision := _world.get_node_or_null("WorldGround/FloorCollision") as CollisionShape3D
	var floor_shape := floor_collision.shape as BoxShape3D if floor_collision != null else null
	if floor_shape == null or not is_equal_approx(floor_collision.global_position.y + floor_shape.size.y * 0.5, 0.035):
		_fail("The invisible floor collision is not aligned with the asphalt road surface height.")
		return
	var asphalt_material := horizontal.multimesh.mesh.surface_get_material(0) as StandardMaterial3D
	var vertical_material := vertical.multimesh.mesh.surface_get_material(0) as StandardMaterial3D
	if horizontal.material_override != asphalt_material or vertical.material_override != vertical_material:
		_fail("The asphalt road instances must explicitly override with their matching PBR material resources.")
		return
	if asphalt_material == null or asphalt_material.albedo_texture == null or asphalt_material.albedo_texture.resource_path != ASPHALT_TEXTURES[0] or vertical_material == null or vertical_material.albedo_texture == null or vertical_material.albedo_texture.resource_path != ASPHALT_TEXTURES[0]:
		_fail("The Asphalt026C color map is not assigned to the road material.")
		return
	if not asphalt_material.normal_enabled or asphalt_material.normal_texture == null or asphalt_material.normal_texture.resource_path != ASPHALT_TEXTURES[1] or not vertical_material.normal_enabled or vertical_material.normal_texture == null or vertical_material.normal_texture.resource_path != ASPHALT_TEXTURES[1]:
		_fail("The Asphalt026C normal map is not assigned to the road material.")
		return
	if asphalt_material.roughness_texture == null or asphalt_material.roughness_texture.resource_path != ASPHALT_TEXTURES[2] or not asphalt_material.ao_enabled or asphalt_material.ao_texture == null or asphalt_material.ao_texture.resource_path != ASPHALT_TEXTURES[3] or vertical_material.roughness_texture == null or vertical_material.roughness_texture.resource_path != ASPHALT_TEXTURES[2] or not vertical_material.ao_enabled or vertical_material.ao_texture == null or vertical_material.ao_texture.resource_path != ASPHALT_TEXTURES[3]:
		_fail("The Asphalt026C roughness/AO maps are not assigned to the road material.")
		return
	if horizontal.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or horizontal.gi_mode != GeometryInstance3D.GI_MODE_DISABLED or vertical.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or vertical.gi_mode != GeometryInstance3D.GI_MODE_DISABLED:
		_fail("The merged asphalt surface lost its low-overhead render settings.")
		return
	if int(roads.get_meta("road_corridor_count", 0)) != 13 or int(roads.get_meta("road_intersection_count", 0)) != 42 or int(roads.get_meta("asphalt_surface_quad_count", 0)) != 41 or int(roads.get_meta("road_perimeter_side_count", 0)) != 4 or not is_equal_approx(float(roads.get_meta("road_width_metres", 0.0)), ROAD_WIDTH):
		_fail("The merged asphalt grid does not preserve all widened roads and the complete plot perimeter.")
		return
	for node_name in ["GrassShrubField", "RockyGround", "GroundFloor", "AsphaltGround", "InterlockedGround", "Fence", "Gates"]:
		if _world.get_node_or_null(node_name) != null:
			_fail("An unrequested World ground or fence node remains: " + node_name)
			return

	print("WORLD_RENDERING_OPTIMIZATION_SMOKE_TEST: PASS (30 plots, 120 independently culled bevelled timber sides, 480 shared-material MultiMesh batches, no textures)")
	_finish(0)


func _fail(reason: String) -> void:
	push_error("WORLD_RENDERING_OPTIMIZATION_SMOKE_TEST: FAIL - " + reason)
	_finish(1)


func _finish(code: int) -> void:
	if is_instance_valid(_world):
		_world.queue_free()
		_world = null
	await process_frame
	await process_frame
	RenderingServer.force_sync()
	quit(code)
