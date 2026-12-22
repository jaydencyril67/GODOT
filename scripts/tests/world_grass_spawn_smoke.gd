extends SceneTree

const WORLD := "res://scenes/World.tscn"
const SIDE := 707.1067811865476
const WIDTH := SIDE
const DEPTH := SIDE
const EXPECTED_AREA_SQUARE_METRES := 500000.0
const COLUMNS := 6
const ROWS := 5
const PLOT_COUNT := COLUMNS * ROWS
const ROAD_WIDTH := 24.0
const EDGE_MARGIN := 6.0
const PLOT_WIDTH := (WIDTH - 2.0 * EDGE_MARGIN - (COLUMNS + 1) * ROAD_WIDTH) / COLUMNS
const PLOT_DEPTH := (DEPTH - 2.0 * EDGE_MARGIN - (ROWS + 1) * ROAD_WIDTH) / ROWS
const COLUMN_PITCH := PLOT_WIDTH + ROAD_WIDTH
const ROW_PITCH := PLOT_DEPTH + ROAD_WIDTH
const GRASS_COLOR := "res://Textures/Grass/Grass002_1K-JPG_Color.jpg"
const GRASS_NORMAL := "res://Textures/Grass/Grass002_1K-JPG_NormalGL.jpg"
const GRASS_ROUGHNESS := "res://Textures/Grass/Grass002_1K-JPG_Roughness.jpg"
const GRASS_AO := "res://Textures/Grass/Grass002_1K-JPG_AmbientOcclusion.jpg"
const ASPHALT_COLOR := "res://Textures/Asphalt/Asphalt026C_1K-JPG_Color.jpg"
const ASPHALT_NORMAL := "res://Textures/Asphalt/Asphalt026C_1K-JPG_NormalGL.jpg"
const ASPHALT_ROUGHNESS := "res://Textures/Asphalt/Asphalt026C_1K-JPG_Roughness.jpg"
const ASPHALT_AO := "res://Textures/Asphalt/Asphalt026C_1K-JPG_AmbientOcclusion.jpg"
const WOOD_COLOR := "res://Textures/Wood/WoodFloor034_1K-JPG_Color.jpg"
const WOOD_NORMAL := "res://Textures/Wood/WoodFloor034_1K-JPG_NormalGL.jpg"
const WOOD_ROUGHNESS := "res://Textures/Wood/WoodFloor034_1K-JPG_Roughness.jpg"
const WOOD_AO := "res://Textures/Wood/WoodFloor034_1K-JPG_AmbientOcclusion.jpg"
const WOOD_MATERIAL := "res://scenes/world/world_plot_wood_material.tres"

var _world: Node3D


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load(WORLD) as PackedScene
	if packed == null:
		_fail("World.tscn did not load.")
		return
	_world = packed.instantiate() as Node3D
	if _world == null:
		_fail("World.tscn did not instantiate.")
		return
	root.add_child(_world)
	await process_frame
	await process_frame

	var body := _world.get_node_or_null("WorldGround") as StaticBody3D
	var collision := _world.get_node_or_null("WorldGround/FloorCollision") as CollisionShape3D
	if body == null or collision == null or body.get_child_count() != 1:
		_fail("World must retain its single ground collision without a full-field grass mesh.")
		return
	if not (collision.shape is BoxShape3D) or (collision.shape as BoxShape3D).size != Vector3(WIDTH, 0.5, DEPTH):
		_fail("The floor collision no longer covers the complete 50-hectare World.")
		return

	var plots := _world.get_node_or_null("WorldPlots") as Node3D
	if plots == null or plots.get_child_count() != PLOT_COUNT:
		_fail("World must contain exactly 30 authored rectangular plot surfaces.")
		return

	for index in range(PLOT_COUNT):
		var row := int(floor(float(index) / float(COLUMNS)))
		var column := index % COLUMNS
		var plot_id := "WORLD-%02d" % (index + 1)
		var plot := plots.get_node_or_null("Plot_%02d" % (index + 1)) as Node3D
		if plot == null or str(plot.get_meta("plot_id", "")) != plot_id:
			_fail("The authored plot is missing or has an incorrect ID: " + plot_id)
			return
		if plot.get_child_count() != 1:
			_fail("Each plot must remain an authored grass surface; the shared fence network is batched at World level: " + plot_id)
			return
		var ground := plot.get_node_or_null("PlotGround") as MeshInstance3D
		if ground == null or not (ground.mesh is PlaneMesh):
			_fail("The grass PlaneMesh is missing from " + plot_id)
			return
		if (ground.mesh as PlaneMesh).size != Vector2.ONE:
			_fail("The reusable plot ground mesh changed its unit dimensions: " + plot_id)
			return
		var material := ground.material_override as StandardMaterial3D
		if material == null or material.albedo_texture != load(GRASS_COLOR):
			_fail("The Grass002 color map is missing from " + plot_id)
			return
		if not material.normal_enabled or material.normal_texture != load(GRASS_NORMAL):
			_fail("The Grass002 normal map is missing from " + plot_id)
			return
		if material.roughness_texture != load(GRASS_ROUGHNESS) or not material.ao_enabled or material.ao_texture != load(GRASS_AO):
			_fail("The Grass002 roughness or AO map is missing from " + plot_id)
			return
		if not is_equal_approx(plot.scale.x, PLOT_WIDTH) or not is_equal_approx(plot.scale.z, PLOT_DEPTH):
			_fail("Plot dimensions do not match the enlarged 6 x 5 layout: " + plot_id)
			return
		var expected_x := -SIDE * 0.5 + EDGE_MARGIN + ROAD_WIDTH + PLOT_WIDTH * 0.5 + float(column) * COLUMN_PITCH
		var expected_z := -SIDE * 0.5 + EDGE_MARGIN + ROAD_WIDTH + PLOT_DEPTH * 0.5 + float(row) * ROW_PITCH
		if not is_equal_approx(plot.position.x, expected_x) or not is_equal_approx(plot.position.z, expected_z):
			_fail("Plot position does not align with the connected street grid: " + plot_id)
			return

	var fences := _world.get_node_or_null("WorldPlotFences") as Node3D
	if fences == null or not bool(fences.get_meta("fence_network_built", false)):
		_fail("The shared World timber fence network did not finish building.")
		return
	if int(fences.get_meta("plots_fenced", 0)) != PLOT_COUNT or int(fences.get_meta("gate_opening_count", 0)) != PLOT_COUNT * 2:
		_fail("Every World plot must have its own pair of gate openings.")
		return
	if not is_equal_approx(float(fences.get_meta("gate_opening_width_metres", 0.0)), 8.0) or not is_equal_approx(float(fences.get_meta("fence_height_metres", 0.0)), 2.28):
		_fail("The wooden fence dimensions or clear gate width changed.")
		return
	var openings: Array = fences.get_meta("gate_openings", [])
	if openings.size() != PLOT_COUNT * 2:
		_fail("The fence network must expose two recorded openings for each of the 30 plots.")
		return
	var opening_counts: Dictionary = {}
	for opening_value in openings:
		var opening: Dictionary = opening_value
		var opening_plot := str(opening.get("plot_id", ""))
		var opening_edge := str(opening.get("edge", ""))
		if opening_edge != "north" and opening_edge != "south":
			_fail("Gate openings must be on the two opposing plot boundaries.")
			return
		if not is_equal_approx(float(opening.get("clear_width_metres", 0.0)), 8.0):
			_fail("A gate opening is not the specified 8-metre clear width.")
			return
		opening_counts[opening_plot] = int(opening_counts.get(opening_plot, 0)) + 1
	for index in range(PLOT_COUNT):
		var expected_id := "WORLD-%02d" % (index + 1)
		if int(opening_counts.get(expected_id, 0)) != 2:
			_fail("The plot does not have exactly two gate openings: " + expected_id)
			return
	var fence_panels := fences.get_node_or_null("FencePanels") as Node3D
	var fence_posts := fences.get_node_or_null("FencePosts") as Node3D
	var fence_collision := fences.get_node_or_null("FenceCollision") as StaticBody3D
	if fence_panels == null or fence_posts == null or fence_collision == null:
		_fail("The chunked wooden panels, posts or fence collision body is missing.")
		return
	if fence_panels.get_child_count() != 9 or fence_posts.get_child_count() != 9 or int(fences.get_meta("fence_render_chunk_count", 0)) != 9 or int(fences.get_meta("fence_render_batch_count", 0)) != 18:
		_fail("The World fence must retain nine local plot-cluster chunks and eighteen render batches.")
		return
	var shared_wood_material := load(WOOD_MATERIAL) as Material
	var total_panel_instances := 0
	var total_post_instances := 0
	for chunk_index in range(9):
		var panel_chunk := fence_panels.get_node_or_null("Chunk_%02d" % (chunk_index + 1)) as MultiMeshInstance3D
		var post_chunk := fence_posts.get_node_or_null("Chunk_%02d" % (chunk_index + 1)) as MultiMeshInstance3D
		if panel_chunk == null or post_chunk == null or panel_chunk.multimesh == null or post_chunk.multimesh == null:
			_fail("A timber plot-cluster chunk is missing its panel or post MultiMesh.")
			return
		for batch_value in [panel_chunk, post_chunk]:
			var batch := batch_value as MultiMeshInstance3D
			if batch.material_override != shared_wood_material or batch.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or batch.gi_mode != GeometryInstance3D.GI_MODE_DISABLED:
				_fail("Every World timber chunk must share the authored wood material and keep expensive shadows/GI disabled.")
				return
			if not is_equal_approx(batch.visibility_range_end, 260.0) or batch.visibility_range_fade_mode != GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED or batch.ignore_occlusion_culling:
				_fail("Every World timber chunk must use distance culling and remain camera/occlusion-cull eligible.")
				return
			var chunk_bounds: AABB = batch.multimesh.custom_aabb
			if chunk_bounds.size == Vector3.ZERO or chunk_bounds.size.x >= SIDE or chunk_bounds.size.z >= SIDE:
				_fail("A timber render chunk has an empty or whole-world visibility bound.")
				return
		total_panel_instances += panel_chunk.multimesh.instance_count
		total_post_instances += post_chunk.multimesh.instance_count
	if total_panel_instances != int(fences.get_meta("fence_panel_count", -1)) or total_post_instances != int(fences.get_meta("fence_post_count", -1)) or total_panel_instances < 1000 or total_post_instances < 1000:
		_fail("The chunked fence network did not preserve all timber panels and support posts.")
		return
	if fence_collision.get_child_count() != PLOT_COUNT * 6:
		_fail("The World fence must preserve six collision spans per plot.")
		return
	var timber_material := load(WOOD_MATERIAL) as StandardMaterial3D
	if timber_material == null or timber_material.albedo_texture == null or timber_material.albedo_texture.resource_path != WOOD_COLOR:
		_fail("WoodFloor034 color texture is not assigned to the fence material.")
		return
	if not timber_material.normal_enabled or timber_material.normal_texture == null or timber_material.normal_texture.resource_path != WOOD_NORMAL:
		_fail("WoodFloor034 normal map is not assigned to the fence material.")
		return
	if timber_material.roughness_texture == null or timber_material.roughness_texture.resource_path != WOOD_ROUGHNESS or not timber_material.ao_enabled or timber_material.ao_texture == null or timber_material.ao_texture.resource_path != WOOD_AO:
		_fail("WoodFloor034 roughness and ambient-occlusion maps are not assigned to the fence material.")
		return
	var measured_openings: Dictionary = {}
	for collision_value in fence_collision.get_children():
		var fence_shape := collision_value as CollisionShape3D
		if fence_shape == null or not (fence_shape.shape is BoxShape3D):
			_fail("Every fence span must have a real BoxShape3D collision.")
			return
		var opening_side := str(fence_shape.get_meta("gate_opening_side", ""))
		if opening_side == "":
			continue
		var group_key := str(fence_shape.get_meta("plot_id", "")) + ":" + str(fence_shape.get_meta("fence_edge", ""))
		var group: Dictionary = measured_openings.get(group_key, {})
		group[opening_side] = fence_shape
		measured_openings[group_key] = group
	if measured_openings.size() != PLOT_COUNT * 2:
		_fail("The collision system does not preserve two distinct gate openings per plot.")
		return
	for group_key in measured_openings:
		var group: Dictionary = measured_openings[group_key]
		var before_shape := group.get("before") as CollisionShape3D
		var after_shape := group.get("after") as CollisionShape3D
		if before_shape == null or after_shape == null:
			_fail("A gate opening is missing one of its two physical fence boundaries.")
			return
		var before_box := before_shape.shape as BoxShape3D
		var after_box := after_shape.shape as BoxShape3D
		var before_end := before_shape.global_position + before_shape.global_transform.basis.x.normalized() * before_box.size.x * 0.5
		var after_start := after_shape.global_position - after_shape.global_transform.basis.x.normalized() * after_box.size.x * 0.5
		if not is_equal_approx(before_end.distance_to(after_start), 8.0):
			_fail("The physical collision spans do not leave an exact 8-metre clear opening: " + str(group_key))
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
		_fail("The authored asphalt scene does not contain all 41 road segments for the 6 x 5 plot grid.")
		return
	var horizontal_mesh := horizontal.multimesh.mesh as PlaneMesh
	var vertical_mesh := vertical.multimesh.mesh as PlaneMesh
	if horizontal_mesh == null or vertical_mesh == null or not is_equal_approx(horizontal_mesh.size.x, WIDTH - 2.0 * EDGE_MARGIN) or not is_equal_approx(horizontal_mesh.size.y, ROAD_WIDTH) or not is_equal_approx(vertical_mesh.size.x, ROAD_WIDTH) or not is_equal_approx(vertical_mesh.size.y, PLOT_DEPTH):
		_fail("The authored asphalt corridors are not twice as wide or no longer align with the enlarged plots.")
		return
	var road_material := horizontal.multimesh.mesh.surface_get_material(0) as StandardMaterial3D
	var vertical_material := vertical.multimesh.mesh.surface_get_material(0) as StandardMaterial3D
	if road_material == null or road_material.albedo_texture == null or road_material.albedo_texture.resource_path != ASPHALT_COLOR or vertical_material == null or vertical_material.albedo_texture == null or vertical_material.albedo_texture.resource_path != ASPHALT_COLOR:
		_fail("The uploaded Asphalt026C color map is not assigned to the road surface.")
		return
	if not road_material.normal_enabled or road_material.normal_texture == null or road_material.normal_texture.resource_path != ASPHALT_NORMAL or not vertical_material.normal_enabled or vertical_material.normal_texture == null or vertical_material.normal_texture.resource_path != ASPHALT_NORMAL:
		_fail("The uploaded Asphalt026C normal map is not assigned to the road surface.")
		return
	if road_material.roughness_texture == null or road_material.roughness_texture.resource_path != ASPHALT_ROUGHNESS or not road_material.ao_enabled or road_material.ao_texture == null or road_material.ao_texture.resource_path != ASPHALT_AO or vertical_material.roughness_texture == null or vertical_material.roughness_texture.resource_path != ASPHALT_ROUGHNESS or not vertical_material.ao_enabled or vertical_material.ao_texture == null or vertical_material.ao_texture.resource_path != ASPHALT_AO:
		_fail("The uploaded Asphalt026C roughness or AO map is not assigned to the road surface.")
		return
	if int(roads.get_meta("road_corridor_count", 0)) != 13 or int(roads.get_meta("road_intersection_count", 0)) != 42 or not is_equal_approx(float(roads.get_meta("road_width_metres", 0.0)), ROAD_WIDTH):
		_fail("The asphalt grid does not preserve all 13 corridors, 42 junctions and 24-metre roads.")
		return
	if int(roads.get_meta("asphalt_surface_quad_count", 0)) != 41 or int(roads.get_meta("road_perimeter_side_count", 0)) != 4:
		_fail("The asphalt mesh is missing a plot-to-plot corridor or one of its four outer perimeter roads.")
		return
	var road_edge := -SIDE * 0.5 + EDGE_MARGIN
	if not is_equal_approx(float(roads.position.x), 0.0) or not is_equal_approx(float(roads.position.z), 0.0):
		_fail("The authored asphalt network is not aligned to the World origin.")
		return

	var world_dimensions: Vector2 = _world.get_meta("world_dimensions_metres", Vector2.ZERO)
	var world_area_square_metres := float(_world.get_meta("world_area_square_metres", 0.0))
	var world_area_hectares := float(_world.get_meta("world_area_hectares", 0.0))
	if world_dimensions != Vector2(SIDE, SIDE) or not is_equal_approx(world_area_square_metres, EXPECTED_AREA_SQUARE_METRES) or not is_equal_approx(world_area_hectares, 50.0):
		_fail("The World dimensions or area metadata do not describe a 50-hectare square.")
		return
	if _world.get_node_or_null("GrassGround") != null or _world.get_node_or_null("GrassShrubField") != null or _world.get_node_or_null("RockyGround") != null:
		_fail("An old full-field grass or legacy ground node remains.")
		return

	print("WORLD_GRASS_SPAWN_SMOKE_TEST: PASS (30 authored rectangular grass plots, Grass002 PBR maps, 13 asphalt corridors, 41 authored road segments, 24-metre roads, four-sided perimeter roads, 50-hectare floor collision, 30 textured timber fences, 60 physically clear gate openings)")
	_finish(0)


func _fail(reason: String) -> void:
	push_error("WORLD_GRASS_SPAWN_SMOKE_TEST: FAIL - " + reason)
	_finish(1)


func _finish(code: int) -> void:
	if is_instance_valid(_world):
		_world.queue_free()
		_world = null
	await process_frame
	await process_frame
	RenderingServer.force_sync()
	quit(code)
