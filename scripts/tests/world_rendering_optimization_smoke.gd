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
const WOOD_TEXTURES := [
	"res://Textures/Wood/WoodFloor034_1K-JPG_Color.jpg",
	"res://Textures/Wood/WoodFloor034_1K-JPG_NormalGL.jpg",
	"res://Textures/Wood/WoodFloor034_1K-JPG_Roughness.jpg",
	"res://Textures/Wood/WoodFloor034_1K-JPG_AmbientOcclusion.jpg"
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
	for path in GRASS_TEXTURES + ASPHALT_TEXTURES + WOOD_TEXTURES:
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

	var fences := _world.get_node_or_null("WorldPlotFences") as Node3D
	if fences == null or not bool(fences.get_meta("fence_network_built", false)) or int(fences.get_meta("plots_fenced", 0)) != 30 or int(fences.get_meta("gate_opening_count", 0)) != 60:
		_fail("The World does not contain all 30 textured timber fences and 60 gate openings.")
		return
	var fence_panels := fences.get_node_or_null("FencePanels") as Node3D
	var fence_posts := fences.get_node_or_null("FencePosts") as Node3D
	var fence_body := fences.get_node_or_null("FenceCollision") as StaticBody3D
	if fence_panels == null or fence_posts == null or fence_body == null:
		_fail("The World fence system is missing its chunked visual roots or static collision body.")
		return
	if fence_panels.get_child_count() != 9 or fence_posts.get_child_count() != 9 or int(fences.get_meta("fence_render_chunk_count", 0)) != 9 or int(fences.get_meta("fence_render_batch_count", 0)) != 18:
		_fail("The timber fence must use nine independent 2x2-plot render chunks and eighteen total MultiMesh batches.")
		return
	var total_panel_instances := 0
	var total_post_instances := 0
	var shared_wood_material: Material
	for chunk_index in range(9):
		var panel_chunk := fence_panels.get_node_or_null("Chunk_%02d" % (chunk_index + 1)) as MultiMeshInstance3D
		var post_chunk := fence_posts.get_node_or_null("Chunk_%02d" % (chunk_index + 1)) as MultiMeshInstance3D
		if panel_chunk == null or post_chunk == null or panel_chunk.multimesh == null or post_chunk.multimesh == null:
			_fail("A World fence render chunk is missing its panel or post MultiMesh.")
			return
		if chunk_index == 0:
			shared_wood_material = panel_chunk.material_override
		for batch_value in [panel_chunk, post_chunk]:
			var batch := batch_value as MultiMeshInstance3D
			if shared_wood_material == null or batch.material_override != shared_wood_material or batch.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or batch.gi_mode != GeometryInstance3D.GI_MODE_DISABLED:
				_fail("Every timber chunk must share the wood material and keep real-time shadows/GI disabled.")
				return
			if not is_equal_approx(batch.visibility_range_begin, 0.0) or not is_equal_approx(batch.visibility_range_end, 260.0) or not is_equal_approx(batch.visibility_range_end_margin, 12.0) or batch.visibility_range_fade_mode != GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED:
				_fail("Every timber chunk must use the explicit 260 m distance cull without fade overdraw.")
				return
			if batch.ignore_occlusion_culling or not bool(batch.get_meta("frustum_culling_enabled", false)) or not bool(batch.get_meta("distance_culling_enabled", false)) or not bool(batch.get_meta("occlusion_culling_eligible", false)):
				_fail("Every timber chunk must remain eligible for camera frustum and occlusion culling.")
				return
			var bounds: AABB = batch.multimesh.custom_aabb
			var world_bounds: AABB = bounds * batch.transform
			if bounds.size == Vector3.ZERO or bounds.size.x >= SIDE or bounds.size.z >= SIDE or world_bounds.position.y > -0.1 or world_bounds.position.y + world_bounds.size.y < 2.2:
				_fail("A timber chunk has an empty or whole-world culling bound instead of a local plot-cluster bound: %s local=%s world=%s" % [batch.name, str(bounds), str(world_bounds)])
				return
		total_panel_instances += panel_chunk.multimesh.instance_count
		total_post_instances += post_chunk.multimesh.instance_count
	if total_panel_instances != int(fences.get_meta("fence_panel_count", -1)) or total_post_instances != int(fences.get_meta("fence_post_count", -1)) or total_panel_instances < 1000 or total_post_instances < 1000:
		_fail("The nine plot-cluster batches must preserve every original timber panel and post.")
		return
	if fence_body.get_child_count() != 180:
		_fail("The 30 World plots must have six static collision spans each.")
		return
	var timber_material := shared_wood_material as StandardMaterial3D
	if timber_material == null or timber_material.albedo_texture == null or timber_material.albedo_texture.resource_path != WOOD_TEXTURES[0] or not timber_material.normal_enabled or timber_material.normal_texture == null or timber_material.normal_texture.resource_path != WOOD_TEXTURES[1] or timber_material.roughness_texture == null or timber_material.roughness_texture.resource_path != WOOD_TEXTURES[2] or not timber_material.ao_enabled or timber_material.ao_texture == null or timber_material.ao_texture.resource_path != WOOD_TEXTURES[3]:
		_fail("The wood color, normal, roughness and ambient-occlusion maps are not all applied.")
		return
	# Each local MultiMesh bound is checked above; the old full-world bound
	# would force every distant fence to render as soon as one section is visible.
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

	print("WORLD_RENDERING_OPTIMIZATION_SMOKE_TEST: PASS (30 authored plots, 30 textured timber fences, 60 gate openings, nine local 2x2 plot clusters, 18 MultiMesh render batches, 260 m distance and camera-frustum culling, static collision spans)")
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
